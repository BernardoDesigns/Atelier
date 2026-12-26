#!/bin/bash
# Opens a build session: writes .atelier/session.json bound to the calling
# session. Run by /build (and by the Builder, once per option worktree in
# diverge mode) through Bash, as the ONLY command on the line:
#
#   ~/.claude/atelier/guardrails/session-open.sh <spec> <branch> [<dir>] [--lane <lane>]
#
# <lane> is quick-fix, logic, sketch-first or sketch-first-heavy (disciplines/lanes.md), written to
# the marker as "lane". dod-check.sh reads it to know what this build owes. With no lane it owes
# everything. A quick fix has no SPEC: its <spec> is the word none, and no other lane takes that.
#
# <dir> defaults to the current directory (the repo or option worktree that gets
# the marker). The marker is { "spec": ..., "branch": ..., "sessionId": ... }, plus
# "startCommit" (HEAD when the build opened, if the repo has one) and "baseline"
# (see below).
#
# Baseline: on a fresh open (not a refresh) it also runs the repo's type check
# (see typecheck-lib.sh) and stores the errors it finds in .atelier/baseline.tsc.txt,
# as file, error code and message, no line numbers. fast-gate.sh then reports only
# errors the Builder adds. The check gets the same time limit as the gate
# (ATELIER_GATE_TIMEOUT, default 60s). If it can't run (no tsc, timeout, crash) the
# open still succeeds, no baseline is stored and one line says so. It prints
# "baseline: N type errors recorded". A refresh keeps the first open's baseline.
#
# The script can't see its caller's session id. pr-gate.sh (PreToolUse on Bash)
# can: just before this command runs it recognises exactly this command and
# writes <dir>/.atelier/session-claim (session_id, epoch). This script reads that
# claim, uses it, and deletes it. A claim older than 2 minutes is ignored.
#
# Rules:
#   - no marker, or one with no sessionId and the same spec: claimed for this session
#   - a marker with no sessionId for a different spec: exit 1 (ask the user)
#   - marker owned by this session, same spec: refreshed (re-claim), exit 0
#   - marker owned by this session, different spec: exit 1 (ask the user), unless it is a quick fix
#     moving up to a lane that has a SPEC
#   - a lane lighter than the open marker's: exit 1. A build moves up a lane, never down
#   - marker owned by another session: never touched, exit 1, says so
#   - a SPEC that shipped or was superseded: exit 1, spec-status.sh says which
#   - a logic or sketch first build of a SPEC with a gap nobody answered, or with no gap test: exit 1 (U65)
#   - no claim at all: exit 1 (the enforce hooks aren't installed, or the command
#     wasn't the bare script call); nothing is written
#
# Archive: opening a build when no session.json is present first moves whatever
# an earlier build left in <dir>/.atelier/ (everything except archive/ itself)
# into .atelier/archive/<UTC timestamp>-<branch of the closed build, or unknown>/,
# so the gates can't be satisfied by the previous build's screenshots, tests or
# critique. Moved with mv, never deleted; a name that exists gets a -2, -3 suffix.
# Refreshing your own marker, and every refusal, archive nothing. If any move
# fails the script stops (exit 2) and writes no marker.
#
# Exit 0 prints "opened: ..." (after an "archived ..." line when it archived);
# every refusal prints why on stderr.
# Needs jq. Writes <dir>/.atelier/session.json (via a temp file), moves old
# artefacts into .atelier/archive/, and deletes the claim.

usage() {
    echo "usage: session-open.sh <spec> <branch> [<dir>] [--lane quick-fix|logic|sketch-first|sketch-first-heavy]" >&2
    echo "Accepts: the SPEC's path (or the word none for a quick fix), the branch, at most one folder, and after --lane one of the four lane names." >&2
    exit 2
}
# stop <exit code> <what went wrong> <what it would accept>
stop() { printf '%s\n' "session-open: $2" "Accepts: $3" >&2; exit "$1"; }
# How much a lane asks for. A marker with no lane runs everything, so it ranks with the heaviest.
lane_rank() { case "$1" in quick-fix) echo 0 ;; logic) echo 1 ;; sketch-first) echo 2 ;; *) echo 3 ;; esac; }
lane=""; words=()
while [ $# -gt 0 ]; do
    if [ "$1" = --lane ]; then
        case "${2:-}" in quick-fix|logic|sketch-first|sketch-first-heavy) lane=$2 ;; *) usage ;; esac
        shift 2
    else
        words+=("$1"); shift
    fi
done
set -- "${words[@]}"
spec=${1:-}; branch=${2:-}; dir=${3:-.}
if [ -z "$spec" ] || [ -z "$branch" ] || [ $# -gt 3 ]; then usage; fi
if [ "$lane" = quick-fix ] && [ "$spec" != none ]; then
    stop 2 "a quick fix has no SPEC. Write the word none in its place, or name another lane." "none as the first word with --lane quick-fix, or this SPEC with --lane logic, sketch-first or sketch-first-heavy."
fi
if [ "$spec" = none ] && [ "$lane" != quick-fix ]; then
    stop 2 "only the quick-fix lane opens with no SPEC." "none with --lane quick-fix, or a SPEC's path with any other lane."
fi
command -v jq >/dev/null 2>&1 || stop 2 "needs jq" "the same command once jq is installed."
here=$(cd "$(dirname "$0")" && pwd)
dir=$(cd "$dir" 2>/dev/null && pwd -P) || stop 2 "no such directory: ${3:-.}" "a folder that is there, the repo or option worktree that gets the build marker."
a="$dir/.atelier"
claim="$a/session-claim"
marker="$a/session.json"

sid=""
if [ -f "$claim" ]; then
    csid=$(sed -n 1p "$claim"); cts=$(sed -n 2p "$claim")
    rm -f "$claim"
    now=$(date +%s)
    if [ -n "$csid" ] && [ "${cts:-0}" -ge $((now - 120)) ] 2>/dev/null; then sid=$csid; fi
fi
if [ -z "$sid" ]; then
    {
        echo "session-open: couldn't tell which session is calling, so no build was opened and nothing was written."
        echo "Either the session-binding hook isn't running (re-run guardrails/install.sh --enforce) or this wasn't the bare command on its own line."
        if [ -f "$marker" ]; then
            echo "A build marker already exists here: spec $(jq -r '.spec // "?"' "$marker" 2>/dev/null), branch $(jq -r '.branch // "?"' "$marker" 2>/dev/null)."
        fi
        echo "Accepts: the script as the only command on its line, with the session-binding hook installed, so the hook can say who is calling."
    } >&2
    exit 1
fi

# Only a plan gets built. A SPEC that is missing or unreadable is not this check's business.
if [ "$spec" != none ]; then
    said=$(cd "$dir" && "$here/spec-status.sh" "$spec" 2>/dev/null)
    # spec-status.sh ends its refusal with the Accepts: line, so $said carries it.
    if [ $? -eq 1 ]; then echo "session-open: no build was opened. $said" >&2; exit 1; fi
fi

# U55: the Builder clears its own owed focus bugs before a new piece starts (Canon audit 2: lost focus was 3 of
# 8 majors, and the stretch moved on to new pieces with two of them owed). A sketch-first lane is a new piece.
if [ "$lane" = sketch-first ] || [ "$lane" = sketch-first-heavy ]; then
    focus=$(for f in "$dir"/docs/atelier-status*.md; do
        [ -f "$f" ] && awk '/^## /{ on = ($0 ~ /^## Owed[[:space:]]*$/); next } on && /^- /' "$f"
    done | grep -Ei 'focus' | grep -Ei 'Owner:[[:space:]]*(the )?(Builder|Claude)' | head -3)
    if [ -n "$focus" ]; then
        stop 1 "the Builder owes a focus bug, and a new piece waits until it is cleared:
$focus
Fix it first in a quick fix or a logic build, then open this one." "a status file with no focus line owed by the Builder or Claude, or a quick-fix or logic build that clears it."
    fi
fi

# U82: a test that has failed now and then twice is fixed before the next new piece.
if [ "$lane" = sketch-first ] || [ "$lane" = sketch-first-heavy ]; then
    shaky=$(python3 -I -B "$here/pr-ledgers.py" --twice "$dir/docs/atelier-findings.md" 2>/dev/null)
    if [ -n "$shaky" ]; then
        stop 1 "a test has failed now and then more than once, and a new piece waits until it is fixed:
$shaky
Fix it first in a quick fix or a logic build, which takes its line out. Then open this one." "a docs/atelier-findings.md with no test down twice under ## Known failures, or the owner's words on its line: | left: \"<their words>\"."
    fi
fi

if [ -f "$marker" ]; then
    owner=$(jq -r 'if (.sessionId | type) == "string" then .sessionId else "" end' "$marker" 2>/dev/null)
    mspec=$(jq -r '.spec // ""' "$marker" 2>/dev/null)
    if [ -n "$owner" ] && [ "$owner" != "$sid" ]; then
        stop 1 "a build is already open here (spec $mspec) and it belongs to another session. Not touching it. Tell the user; they can close it from that session with /wrap, or remove $marker by hand." "a folder with no open build, or one this session opened."
    fi
    mlane=$(jq -r '.lane // ""' "$marker" 2>/dev/null)
    # A quick fix that outgrew its lane gets a SPEC, so its marker may take one.
    if [ "$mspec" != "$spec" ] && ! { [ -n "$owner" ] && [ "$mlane" = quick-fix ] && [ -n "$lane" ]; }; then
        stop 1 "a build marker for a different spec ($mspec) already exists here. Stop and ask the user; do not overwrite it." "the spec the marker names, $mspec, or any spec once the user has closed that build with /wrap."
    fi
    if [ "$spec" = none ] && [ "$(jq -r '.branch // ""' "$marker" 2>/dev/null)" != "$branch" ]; then
        stop 1 "another quick fix is open here. Close it first, then open this one." "the open quick fix's own branch, or a new quick fix once that one is closed."
    fi
    if [ -n "$lane" ] && [ "$(lane_rank "$lane")" -lt "$(lane_rank "$mlane")" ]; then
        stop 1 "this build is open in a heavier lane (${mlane:-no lane, so every check}), and a build only moves up. Stop and ask the user." "the lane the build is open in, a heavier one, or no --lane at all."
    fi
fi

# U65: the gap test. What the Builder would have had to guess is asked and answered before a build opens. A
# refresh doesn't ask again. A quick fix has no SPEC and diverge mode has no lane, so neither is asked. A SPEC
# with a shipped line is built and its PR is open (/tend), so it isn't asked either.
if [ "$spec" != none ] && [ -n "$lane" ] && { [ ! -f "$marker" ] || [ "$mspec" != "$spec" ]; }; then
    gapspec=$spec; case "$spec" in /*) ;; *) gapspec="$dir/$spec" ;; esac
    if [ -f "$gapspec" ] && ! sed '/^## /,$d' "$gapspec" | grep -q '^Status: shipped '; then
        # The script ends its refusal with the Accepts: line, so $said carries it.
        said=$(python3 -I -B "$here/../skills/spec/tests/spec_gate.py" --gaps "$gapspec" 2>&1) \
            || { printf '%s\n' "session-open: not ready for development, so no build was opened. Run the gap test in /build, then ask the user what is open:" "$said" >&2; exit 1; }
        dry=$(jq -r --arg s "$spec" 'select(.spec == $s) | .result // empty' "$a/gap-test.json" 2>/dev/null)
        case "$dry" in
            changed) stop 1 "the gap test's dry run changed something, so its list can't be trusted: $(jq -r '.changed' "$a/gap-test.json" | paste -sd, -)" "a dry run that changed nothing: gap-test.sh before, the dry run, gap-test.sh after." ;;
            "not compared") stop 1 "nobody checked whether the gap test's dry run changed a file." "the same command after gap-test.sh after says no file changed." ;;
        esac
        echo "$said"
    fi
fi

if [ ! -f "$marker" ] && [ -d "$a" ]; then
    # The claim is already consumed above, so anything left is an earlier build's, but for this build's gap test.
    left=$(find "$a" -mindepth 1 -maxdepth 1 ! -name archive ! -name gap-test.json 2>/dev/null | head -n 1)
    if [ -n "$left" ]; then
        cb=""
        [ -f "$a/session.closed.json" ] && cb=$(jq -r 'if (.branch | type) == "string" then .branch else "" end' "$a/session.closed.json" 2>/dev/null)
        cb=$(printf '%s' "$cb" | tr -c 'A-Za-z0-9._-' '-')
        [ -n "$cb" ] || cb=unknown
        base="$(date -u +%Y%m%dT%H%M%SZ)-$cb"
        mkdir -p "$a/archive" || stop 2 "couldn't create $a/archive, so nothing was archived and no build was opened." "the same command once $a can be written."
        name=$base; n=1
        until mkdir "$a/archive/$name" 2>/dev/null; do
            [ -e "$a/archive/$name" ] || stop 2 "couldn't create $a/archive/$name, so nothing was archived and no build was opened." "the same command once $a/archive can be written."
            n=$((n + 1)); name="$base-$n"
        done
        while IFS= read -r entry; do
            [ -n "$entry" ] || continue
            mv "$entry" "$a/archive/$name/" || {
                stop 2 "couldn't move $entry into $a/archive/$name/. No build was opened. Part of the old artefacts may already be in that folder; sort it out by hand, then open again." "the same command once nothing but archive/ is left in $a."
            }
        done < <(find "$a" -mindepth 1 -maxdepth 1 ! -name archive ! -name gap-test.json)
        echo "archived the previous build's artefacts to .atelier/archive/$name/"
    fi
fi

mkdir -p "$a" || exit 2
tmp="$marker.tmp.$$"
if [ -f "$marker" ]; then
    # Refresh: keep what the first open recorded (starting commit, baseline), so
    # the Builder's own errors never become part of the baseline.
    fresh=0
    jq --arg spec "$spec" --arg branch "$branch" --arg sid "$sid" --arg lane "$lane" \
        '. + {spec: $spec, branch: $branch, sessionId: $sid} + (if $lane != "" then {lane: $lane} else {} end)' "$marker" >"$tmp" && mv -f "$tmp" "$marker" \
        || { rm -f "$tmp"; stop 2 "couldn't write $marker" "the same command once that file can be written."; }
else
    fresh=1
    start=$(cd "$dir" && git rev-parse --verify -q HEAD 2>/dev/null) || start=""
    jq -n --arg spec "$spec" --arg branch "$branch" --arg sid "$sid" --arg start "$start" --arg lane "$lane" \
        '{spec: $spec, branch: $branch, sessionId: $sid} + (if $lane != "" then {lane: $lane} else {} end) + (if $start != "" then {startCommit: $start} else {} end)' >"$tmp" && mv -f "$tmp" "$marker" \
        || { rm -f "$tmp"; stop 2 "couldn't write $marker" "the same command once that file can be written."; }
fi
echo "opened: $marker (spec $spec, branch $branch${lane:+, lane $lane}, bound to this session)"

# U41: hold the SPEC's promise checks as they read now, so a check the Builder adds or loosens later is refused
# by promise-check.sh and the PR gate. Taken once, on a fresh open; only the user moves it (promise-check.sh --relock).
if [ "$fresh" -eq 1 ] && [ "$spec" != none ]; then
    locked=$(cd "$dir" && python3 -I -B "$here/../skills/spec/tests/spec_gate.py" --promises "$spec" 2>/dev/null) \
        && printf '%s\n' "$locked" >"$a/promise-lock.json" \
        || echo "promise lock: none (couldn't read the checks in $spec); promise-check.sh will run whatever the SPEC says"
fi

# List the folder under this session, so the walk server finds the build even when it sits in another repo than
# the session runs from (render/src/worktree.mjs, buildRoot). Best effort: a list that can't be written never
# stops the open, and the walk then says it found no build.
case "$sid" in
    *[!A-Za-z0-9._-]* | "") ;;
    *)
        builds=${ATELIER_BUILDS_DIR:-$HOME/.claude/atelier-builds}
        if mkdir -p "$builds" 2>/dev/null; then
            grep -qxF -- "$dir" "$builds/$sid" 2>/dev/null || printf '%s\n' "$dir" >>"$builds/$sid" 2>/dev/null || true
        fi ;;
esac

# Baseline: the type errors the repo already has, so the fast gate only reports
# what the Builder causes. Taken once, on a fresh open. Never stops the open:
# any failure prints one line and the gate falls back to reporting every error
# in the files the Builder changed.
if [ "$fresh" -eq 1 ]; then
    TIMEOUT=${ATELIER_GATE_TIMEOUT:-60}
    trap 'rm -f "$a"/.fast-gate.$$.*' EXIT
    if ! . "$(dirname "$0")/typecheck-lib.sh" 2>/dev/null; then
        echo "baseline: none (typecheck-lib.sh is missing); the fast gate will report every error in changed files"
    elif [ ! -x "$dir/node_modules/.bin/tsc" ]; then
        echo "baseline: none (tsc is not installed in node_modules/.bin)"
    else
        out="$a/baseline.tsc.out"
        atelier_tsc_check "$dir" "$out"
        keys="$a/baseline.tsc.txt.tmp.$$"
        atelier_tsc_norun <"$out" >"$out.norun"
        atelier_tsc_keys <"$out" >"$keys"
        n=$(wc -l <"$keys" | tr -d ' ')
        if [ "$TC_CODE" -eq 124 ]; then
            echo "baseline: none (the type check timed out after ${TIMEOUT}s); the fast gate will report every error in changed files"
        elif [ -s "$out.norun" ]; then
            echo "baseline: none (the type check can't run for this layout: $(head -n 1 "$out.norun" | cut -c1-160); the fast gate will block until that is fixed)"
        elif [ "$TC_CODE" -ne 0 ] && [ "$n" -eq 0 ]; then
            echo "baseline: none (the type check failed to run: $(head -n 1 "$out")); the fast gate will report every error in changed files"
        elif [ "$TC_CODE" -eq 0 ] && [ "$TC_ZERO" -eq 1 ]; then
            echo "baseline: none (the type check covers no files; the fast gate will say so)"
        elif mv -f "$keys" "$a/baseline.tsc.txt" \
            && jq --argjson n "$n" --arg cmd "$TC_CMD" '. + {baseline: {file: "baseline.tsc.txt", errors: $n, command: $cmd}}' "$marker" >"$tmp" \
            && mv -f "$tmp" "$marker"; then
            echo "baseline: $n type error$([ "$n" -eq 1 ] || echo s) recorded ($TC_CMD); the fast gate will report only new ones"
        else
            rm -f "$a/baseline.tsc.txt" "$tmp"
            echo "baseline: none (couldn't write it); the fast gate will report every error in changed files"
        fi
        rm -f "$keys" "$out" "$out.norun" "$tmp"
    fi
fi
exit 0
