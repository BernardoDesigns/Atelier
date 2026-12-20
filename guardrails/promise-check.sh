#!/bin/bash
# guardrails/promise-check.sh <SPEC>
#
# Runs every `Check:` under the SPEC's promises (U21, U26) and records the result. No Critic is involved: a
# check is a command, and a promise holds only while its command exits 0. The commands come from the SPEC the
# user agreed to. Run from the host repo's root, on the committed files, as the only command on the line.
#
# U41: a check's `Kept when:` strings come from the SPEC and have to be in a file the command names (UNTIED when it
# names none, LOOSE when one is missing). The checks are held to .atelier/promise-lock.json, written when the build
# opened: a changed check stops the run (exit 1, `promises: changed`). `--relock <SPEC>` moves the lock, on the user's word.
#
# Writes .atelier/promises.json: { "spec", "ranAt", "tree", "checks": [{ "promise", "command", "against", "exitCode" }] }
# Prints one line per check, then `promises: ok` (exit 0), `promises: broken` (exit 1), or
# `promises: nothing to run` (exit 0) for a SPEC whose promises are all read. Exit 2 for bad usage.

relock=0
[ "${1:-}" = --relock ] && { relock=1; shift; }
spec=${1:-}
[ $# -eq 1 ] && [ -f "$spec" ] || { printf '%s\n' "usage: promise-check.sh [--relock] <SPEC>" "Accepts: the path of one SPEC file that is there, after --relock or alone, and nothing else on the line." >&2; exit 2; }
[ -d .atelier ] || { printf '%s\n' "promise-check: no .atelier/ in $PWD. Run it from the repo root of an open build." "Accepts: the same command from a folder that has an .atelier/ directory." >&2; exit 2; }
command -v jq >/dev/null 2>&1 || { printf '%s\n' "promise-check: needs jq" "Accepts: the same command once jq is installed." >&2; exit 2; }
here=$(cd "$(dirname "$0")" && pwd)
. "$here/tree-lib.sh" || exit 2
checks=$(python3 -I -B "$here/../skills/spec/tests/spec_gate.py" --promises "$spec") || { printf '%s\n' "promise-check: couldn't read $spec" "Accepts: a SPEC the spec gate can read, with each promise's 'Check:' line in the shape disciplines/spec-writing.md gives." >&2; exit 2; }

# U41: the checks are the SPEC's, as they read when the build opened (session-open.sh wrote the lock). A check the
# Builder added, changed, loosened or dropped since is refused before anything runs. Only the user moves the lock.
lock=.atelier/promise-lock.json
if [ "$relock" -eq 1 ]; then
    printf '%s\n' "$checks" >"$lock" || { printf '%s\n' "promise-check: couldn't write $lock" "Accepts: the same command once .atelier/ can be written." >&2; exit 2; }
    echo "promises: locked to the SPEC's $(jq length <<<"$checks") check(s) as they read now. Run this only on the user's word."
    exit 0
fi
if [ -f "$lock" ] && ! jq -e --argjson now "$checks" '. == $now' "$lock" >/dev/null 2>&1; then
    echo "promise-check: the SPEC's checks changed since the build opened, so none of them ran:"
    jq -r --argjson now "$checks" '(. - $now)[] | "- was: \(.promise) | `\(.command)` | against: \(.against)\(if .keptWhen then " | kept when: " + (.keptWhen | join(" + ")) else "" end)"' "$lock" 2>/dev/null
    jq -r --argjson now "$checks" '($now - .)[] | "- now: \(.promise) | `\(.command)` | against: \(.against)\(if .keptWhen then " | kept when: " + (.keptWhen | join(" + ")) else "" end)"' "$lock" 2>/dev/null
    echo "Accepts: the SPEC's checks as they read when the build opened (.atelier/promise-lock.json). Changing a check is the user's call: once they have changed it in the SPEC, they run promise-check.sh --relock <SPEC> themselves."
    echo "promises: changed"
    exit 1
fi

tree=$(atelier_tree)
n=$(jq length <<<"$checks"); bad=0; i=0
while [ "$i" -lt "$n" ]; do
    command=$(jq -r ".[$i].command" <<<"$checks")
    bash -c "$command" </dev/null; code=$?
    checks=$(jq --argjson i "$i" --argjson c "$code" '.[$i].exitCode = $c' <<<"$checks")
    [ "$code" -eq 0 ] && word=holds || { word="BROKEN (exit $code)"; bad=1; }
    # U41: the SPEC's own answer has to be in the test the command names, word for word.
    if jq -e --argjson i "$i" '.[$i].keptWhen' <<<"$checks" >/dev/null; then
        # The SPEC holds its own Kept when line, so it never counts as the test.
        files=(); set -f; for w in $command; do [ -f "$w" ] && ! [ "$w" -ef "$spec" ] && files+=("$w"); done; set +f
        tied=true
        if [ "${#files[@]}" -eq 0 ]; then
            word="UNTIED (names no file)"; tied=false
        else
            while IFS= read -r q; do
                grep -qF -- "$q" "${files[@]}" || { word="LOOSE (the test doesn't hold \"$q\")"; tied=false; }
            done < <(jq -r --argjson i "$i" '.[$i].keptWhen[]' <<<"$checks")
        fi
        [ "$tied" = true ] || bad=1
        checks=$(jq --argjson i "$i" --argjson t "$tied" '.[$i].kept = $t' <<<"$checks")
    fi
    jq -r --argjson i "$i" --arg w "$word" '.[$i] | "\($w): \(.promise) | `\(.command)` | against: \(.against)"' <<<"$checks"
    i=$((i + 1))
done
jq -n --arg spec "$spec" --arg at "$(date -u +%Y-%m-%dT%H:%M:%SZ)" --arg tree "$tree" --argjson checks "$checks" \
    '{spec: $spec, ranAt: $at, tree: $tree, checks: $checks}' >.atelier/promises.json || { printf '%s\n' "promise-check: couldn't write .atelier/promises.json" "Accepts: the same command once .atelier/ can be written." >&2; exit 2; }
if [ "$bad" -ne 0 ]; then
    echo "Accepts: every 'Check:' command under the SPEC's promises exiting 0 on the committed files, and the test it names holding each 'Kept when:' string from the SPEC word for word. Fix the build until each BROKEN, LOOSE or UNTIED line above holds; changing a check is the user's call."
    echo "promises: broken"
    exit 1
fi
if [ "$n" -eq 0 ]; then echo "promises: nothing to run"; else echo "promises: ok"; fi
