#!/bin/bash
# Tests for the session binding: session-open.sh, session-close.sh and the claim
# step in pr-gate.sh (session-claim.sh). Prints PASS/FAIL lines for run.sh.
# Everything runs in mktemp dirs; no real marker is ever written.
#
# Flow under test, as in a real session: the PreToolUse hook (pr-gate.sh) sees
# the Bash command and the session_id, then the command runs. Here `call` does
# both steps: feed the hook the command as <sid>, then run the same command.

G="$(cd "$(dirname "$0")/.." && pwd)"
ROOT=$(mktemp -d)
export ATELIER_BUILDS_DIR="$ROOT/builds"   # session-open.sh lists each build here, never in the real ~/.claude
pass=0; fail=0
ok() { echo "PASS session-scripts/$1"; pass=$((pass + 1)); }
no() { echo "FAIL session-scripts/$1: $2"; fail=$((fail + 1)); }
expect() { # <name> <condition-exit> [why]
    if [ "$2" -eq 0 ]; then ok "$1"; else no "$1" "${3:-condition false}"; fi
}

newrepo() { # -> path
    local r
    r=$(mktemp -d "$ROOT/repo.XXXXXX"); r=$(cd "$r" && pwd -P)
    git -C "$r" init -q
    echo "$r"
}

hook() { # <repo> <sid> <command>  -> runs pr-gate.sh with that Bash call
    jq -n --arg cwd "$1" --arg sid "$2" --arg c "$3" \
        '{cwd: $cwd, session_id: $sid, tool_name: "Bash", tool_input: {command: $c}}' \
        | bash "$G/pr-gate.sh" >"$ROOT/hook.out" 2>"$ROOT/hook.err"
}

OPEN="$G/session-open.sh"
CLOSE="$G/session-close.sh"

# call <repo> <sid> <command...>: hook first, then the command, cwd = repo.
call() {
    local r=$1 sid=$2; shift 2
    hook "$r" "$sid" "$*"
    (cd "$r" && eval "$*") >"$ROOT/call.out" 2>"$ROOT/call.err"
}
sid_of() { jq -r '.sessionId // ""' "$1/.atelier/session.json" 2>/dev/null; }

# 0. U41: a fresh open holds the SPEC's promise checks as they read then; a re-claim never moves the lock
r=$(newrepo)
printf '# SPEC: Returns\n\n## User and core tension\n\nPromises:\n\n- a return can never be lost\n  Check: `true` | against: fake\n  Kept when: "Return kept"\n' >"$r/SPEC.md"
call "$r" sess-A "$OPEN" SPEC.md feat/x; code=$?
expect "lock: a fresh open holds the SPEC's checks and their answers" "$([ $code -eq 0 ] && jq -e '. == [{promise: "a return can never be lost", command: "true", against: "fake", keptWhen: ["Return kept"]}]' "$r/.atelier/promise-lock.json" >/dev/null; echo $?)" "exit $code: $(cat "$r/.atelier/promise-lock.json" 2>&1)"
sed -i.bak 's/against: fake/against: real/' "$r/SPEC.md"
call "$r" sess-A "$OPEN" SPEC.md feat/x; code=$?
expect "lock: a re-claim after the SPEC changed leaves the lock as it was" "$([ $code -eq 0 ] && jq -e '.[0].against == "fake"' "$r/.atelier/promise-lock.json" >/dev/null; echo $?)" "exit $code"
r=$(newrepo)
call "$r" sess-A "$OPEN" none fix/x --lane quick-fix; code=$?
expect "lock: a quick fix has no SPEC and no lock" "$([ $code -eq 0 ] && [ ! -e "$r/.atelier/promise-lock.json" ]; echo $?)" "exit $code: $(cat "$ROOT/call.err")"

# 0b. U65: a build opens only once the gap test ran and every gap has the owner's answer
gapspec() { printf '# SPEC: Returns\n\n%s\n\n## Goal\n\nReturns stay put.\n- Gap 9: a line under a heading is not a gap\n' "$1" >"$r/SPEC.md"; }
gapopen() { rm -rf "$r/.atelier/session.json"; call "$r" sess-A "$OPEN" SPEC.md feat/x "$@"; code=$?; }
refused() { # <name> <text>
    expect "gaps: $1" "$([ $code -ne 0 ] && [ ! -e "$r/.atelier/session.json" ] && grep -Fq -- "$2" "$ROOT/call.err" && grep -q '^Accepts: ' "$ROOT/call.err"; echo $?)" "exit $code: $(cat "$ROOT/call.err")"; }
opened() { # <name> <text>
    expect "gaps: $1" "$([ $code -eq 0 ] && grep -Fq -- "$2" "$ROOT/call.out"; echo $?)" "exit $code: $(cat "$ROOT/call.out" "$ROOT/call.err")"; }
r=$(newrepo); A1='- Gap 1: What does the empty list say? | answer: "Nothing here yet" | Bernardo, 2026-12-24 09:10'
gapspec ""; gapopen --lane logic; refused "a SPEC with no gap test is refused" "the gap test has not run"
gapopen; opened "with no lane, as in diverge mode, it isn't asked" "opened: "
gapspec "<!-- Gaps: 0 -->"; gapopen --lane logic; refused "a commented line is not one" "the gap test has not run"
gapspec "Gaps: 0"; gapopen --lane sketch-first; opened "no gaps is ready" "Ready for Development: no gaps"
gapspec "Gaps: 1, 1 answered
$A1"; gapopen --lane sketch-first-heavy; opened "every gap answered is ready" "Ready for Development: 1 gap, all answered"
gapspec "Gaps: 2, 1 answered
$A1
- Gap 2: Which icon for archived?"; gapopen --lane logic; refused "an open gap is refused by name" "Gap 2 has no answer: Which icon for archived?"
gapspec "Gaps: 0"; gapopen --lane logic; gapspec "Gaps: 1, 0 answered
- Gap 1: Which icon for archived?"; call "$r" sess-A "$OPEN" SPEC.md feat/x --lane logic; code=$?
expect "gaps: a build that is already open isn't asked again" "$code" "$(cat "$ROOT/call.err")"
gapspec "Gaps: 1, 1 answered
- Gap 1: Which icon for archived? | answer: your picks, shown the full list: the outlined box | Bernardo, 2026-12-24 09:11"; gapopen --lane logic; opened "your picks is an answer" "all answered"
gapspec "Gaps: 1, 1 answered
- Gap 1: Which icon for archived? | answer: the outlined box | the Builder, 2026-12-24 09:11"; gapopen --lane logic; refused "the Builder can't answer its own gap" "only the owner answers a gap"
gapspec "Gaps: 1, 1 answered
- Gap 1: Which icon for archived? | answer: the outlined box"; gapopen --lane logic; refused "an answer with nobody's name is refused" "doesn't say who answered"
gapspec "Gaps: 2, 2 answered
$A1"; gapopen --lane logic; refused "a count that doesn't match the list is refused" "the count says 2 and the list has 1"
gapspec "Gaps: 11, 0 answered"; gapopen --lane logic; refused "more than 10 goes back to the SPEC" "Take the list back to /spec"
# A SPEC whose PR is open isn't asked, as /tend does: lanes.sh, "so a session can open on it".

GAP="$G/gap-test.sh"; r=$(newrepo); gapspec "Gaps: 0"; printf '.atelier/\nsecret\n' >"$r/.gitignore"; echo a >"$r/a.txt"
git -C "$r" add -A; git -C "$r" -c user.name=t -c user.email=t@t commit -qm base; echo mine >"$r/untracked.txt"; before=$(git -C "$r" status --porcelain)
gap() { out=$(cd "$r" && bash "$GAP" "$@" 2>&1); code=$?; }
gap before SPEC.md; gapopen --lane logic; refused "a dry run nobody compared is refused" "nobody checked whether"
gap after; expect "dry run: a clean one says so, also with the user's own edits lying around" "$([ $code -eq 0 ] && [ "$out" = "gap test: no file changed" ] && [ "$(git -C "$r" status --porcelain)" = "$before" ]; echo $?)" "$out"
gapspec "Gaps: 1, 1 answered
$A1"; gapopen --lane logic; opened "after a clean dry run it opens, with the block written since" "all answered"
expect "dry run: opening archives nothing for its note" "$([ ! -e "$r/.atelier/archive" ]; echo $?)"
gap before SPEC.md; echo b >"$r/a.txt"; echo n >"$r/new.txt"; gap after
expect "dry run: a changed and a new file are named" "$([ $code -eq 1 ] && grep -q '^a.txt$' <<<"$out" && grep -q '^new.txt$' <<<"$out" && grep -q '^Accepts: ' <<<"$out"; echo $?)" "$out"
gapopen --lane logic; refused "a dry run that changed a file is refused at the open too" "a.txt,new.txt"
gap before SPEC.md; git -C "$r" checkout -qb build/x; gap after
expect "dry run: a new branch is a change" "$([ $code -eq 1 ] && grep -q 'the branch or commit' <<<"$out"; echo $?)" "$out"
gap before SPEC.md; echo x >"$r/.atelier/notes.md"; gap after
expect "dry run: scratch in .atelier/ is not the repo" "$code" "$out"
r=$(newrepo); mkdir "$r/sub"; echo x >"$r/SPEC.md"; gap after
expect "dry run: after with no before is a usage error" "$([ $code -eq 2 ]; echo $?)" "$out"
gap before SPEC.md; gap after; expect "dry run: works in a repo with no commit yet" "$code" "$out"

# 1. claim of an unowned (absent) marker
r=$(newrepo)
call "$r" sess-A "$OPEN" SPEC.md feat/x; code=$?
expect "claim: absent marker is claimed" "$([ $code -eq 0 ] && [ "$(sid_of "$r")" = sess-A ]; echo $?)" "exit $code, sid=$(sid_of "$r")"
expect "claim: marker has spec, branch, sessionId" "$(jq -e '.spec=="SPEC.md" and .branch=="feat/x" and .sessionId=="sess-A"' "$r/.atelier/session.json" >/dev/null; echo $?)"
expect "claim: claim note is consumed" "$([ ! -e "$r/.atelier/session-claim" ]; echo $?)"

# 2. re-claim by the owner
call "$r" sess-A "$OPEN" SPEC.md feat/y; code=$?
expect "claim: owner re-claims (same spec)" "$([ $code -eq 0 ] && [ "$(sid_of "$r")" = sess-A ] && [ "$(jq -r .branch "$r/.atelier/session.json")" = feat/y ]; echo $?)" "exit $code"

# 3. refusal when owned by another session, marker untouched
before=$(cat "$r/.atelier/session.json")
call "$r" sess-B "$OPEN" SPEC.md feat/z; code=$?
expect "claim: other session is refused" "$([ $code -eq 1 ] && grep -q 'already open' "$ROOT/call.err"; echo $?)" "exit $code: $(cat "$ROOT/call.err")"
expect "claim: other session's marker is not overwritten" "$([ "$(cat "$r/.atelier/session.json")" = "$before" ]; echo $?)"
expect "claim: owner with a different spec is refused" \
    "$(call "$r" sess-A "$OPEN" OTHER.md feat/x; [ $? -eq 1 ] && [ "$(jq -r .spec "$r/.atelier/session.json")" = SPEC.md ]; echo $?)"

# 4. marker with no sessionId (old format): claimable for the same spec, not for another
r=$(newrepo); mkdir -p "$r/.atelier"; echo '{"spec":"SPEC.md","branch":"feat/x"}' >"$r/.atelier/session.json"
call "$r" sess-A "$OPEN" SPEC.md feat/x; code=$?
expect "claim: old-format marker is claimed by the first session" "$([ $code -eq 0 ] && [ "$(sid_of "$r")" = sess-A ]; echo $?)"
r=$(newrepo); mkdir -p "$r/.atelier"; echo '{"spec":"SPEC.md","branch":"feat/x"}' >"$r/.atelier/session.json"
call "$r" sess-A "$OPEN" OTHER.md feat/x; code=$?
expect "claim: old-format marker for another spec is refused" "$([ $code -eq 1 ] && [ -z "$(sid_of "$r")" ]; echo $?)"

# 5. commands that only MENTION the script do not claim
mention() { # <name> <command>
    local r
    r=$(newrepo)
    hook "$r" sess-X "$2"
    expect "no claim: $1" "$([ ! -e "$r/.atelier/session-claim" ] && [ ! -e "$r/.atelier/session.json" ]; echo $?)"
}
mention "echo mentions the script" "echo $OPEN SPEC.md feat/x"
mention "script inside a longer command (&&)" "ls && $OPEN SPEC.md feat/x"
mention "script after a semicolon" "true; $OPEN SPEC.md feat/x"
mention "script piped" "$OPEN SPEC.md feat/x | cat"
mention "script in a quoted string" "bash -c \"$OPEN SPEC.md feat/x\""
mention "script in a comment" "ls # $OPEN SPEC.md feat/x"
mention "script as an argument" "cat $OPEN"
mention "command substitution" "echo \$($OPEN SPEC.md feat/x)"
mention "heredoc line" "cat <<EOF
$OPEN SPEC.md feat/x
EOF"
mention "same name, different directory" "/tmp/elsewhere/session-open.sh SPEC.md feat/x"
mention "too many arguments" "$OPEN SPEC.md feat/x dir extra"
mention "newline-joined second command" "$OPEN SPEC.md feat/x
ls"
r=$(newrepo)
jq -n --arg cwd "$r" --arg c "$OPEN SPEC.md feat/x" '{cwd:$cwd,tool_name:"Bash",tool_input:{command:$c}}' | bash "$G/pr-gate.sh" >/dev/null 2>&1
expect "no claim: hook input without session_id" "$([ ! -e "$r/.atelier/session-claim" ]; echo $?)"

# 6. running the script with no hook claim writes nothing
r=$(newrepo)
(cd "$r" && "$OPEN" SPEC.md feat/x) >/dev/null 2>"$ROOT/err"; code=$?
expect "open without a claim: exit 1, no marker" "$([ $code -eq 1 ] && [ ! -e "$r/.atelier/session.json" ]; echo $?)"
mkdir -p "$r/.atelier"; printf 'sess-A\n%s\n' "$(( $(date +%s) - 600 ))" >"$r/.atelier/session-claim"
(cd "$r" && "$OPEN" SPEC.md feat/x) >/dev/null 2>&1; code=$?
expect "open with a stale claim: refused" "$([ $code -eq 1 ] && [ ! -e "$r/.atelier/session.json" ]; echo $?)"

# 7. explicit target dir (diverge: option worktree), tilde-free absolute path
r=$(newrepo); w=$(newrepo)
call "$r" sess-A "$OPEN" SPEC.md feat/x-opt-1 "$w"; code=$?
expect "target dir: marker lands in the option worktree only" "$([ $code -eq 0 ] && [ "$(sid_of "$w")" = sess-A ] && [ ! -e "$r/.atelier/session.json" ]; echo $?)" "exit $code: $(cat "$ROOT/call.err")"

# 8. close
r=$(newrepo)
call "$r" sess-A "$OPEN" SPEC.md feat/x >/dev/null
call "$r" sess-A "$CLOSE" --check; chk=$(cat "$ROOT/call.out")
expect "close --check: mine" "$([ "$chk" = mine ]; echo $?)" "got $chk"
call "$r" sess-B "$CLOSE" --check; chk=$(cat "$ROOT/call.out")
expect "close --check: other" "$([ "$chk" = other ]; echo $?)" "got $chk"
call "$r" sess-B "$CLOSE"; code=$?
expect "close: other session refused plainly, marker kept" "$([ $code -eq 1 ] && grep -q 'belongs to a different session' "$ROOT/call.err" && [ "$(sid_of "$r")" = sess-A ]; echo $?)"
call "$r" sess-A "$CLOSE"; code=$?
expect "close: owner closes, closed file keeps sessionId" "$([ $code -eq 0 ] && [ ! -e "$r/.atelier/session.json" ] && [ "$(jq -r .sessionId "$r/.atelier/session.closed.json")" = sess-A ]; echo $?)"
call "$r" sess-A "$CLOSE" --check; chk=$(cat "$ROOT/call.out")
expect "close --check: none after closing" "$([ "$chk" = none ]; echo $?)" "got $chk"
r=$(newrepo); mkdir -p "$r/.atelier"; echo '{"spec":"S","branch":"b"}' >"$r/.atelier/session.json"
call "$r" sess-A "$CLOSE" --check; chk=$(cat "$ROOT/call.out")
expect "close --check: unowned (old format)" "$([ "$chk" = unowned ]; echo $?)" "got $chk"
(cd "$r" && "$CLOSE" --check) >"$ROOT/call.out" 2>&1
expect "close --check: unknown without a claim" "$([ "$(cat "$ROOT/call.out")" = unknown ]; echo $?)"

# 9. claim step does not change the PR gate: a build-session PR create still blocks
r=$(newrepo)
call "$r" sess-A "$OPEN" SPEC.md feat/x >/dev/null
hook "$r" sess-A "gh pr create --fill"; code=$?
expect "pr gate still blocks the owner" "$([ $code -eq 2 ]; echo $?)" "exit $code"
hook "$r" sess-B "gh pr create --fill"; code=$?
expect "pr gate lets another session through, silently" "$([ $code -eq 0 ] && [ ! -s "$ROOT/hook.out" ] && [ ! -s "$ROOT/hook.err" ]; echo $?)"

# 10. archive of a finished build's artefacts on open
FIX="$G/tests/fixtures/dod-gate/complete-session/repo/.atelier"
closedrepo() { # [branch] -> repo holding a wrapped build's artefacts
    local r
    r=$(newrepo); mkdir -p "$r/.atelier"; cp -R "$FIX/." "$r/.atelier/"
    rm -f "$r/.atelier/session.json"
    echo "fast gate output" >"$r/.atelier/fast-gate.tsc.out"; echo stamp >"$r/.atelier/conventions-injected"
    [ -n "${1:-}" ] && jq -n --arg b "$1" '{spec:"OLD.md",branch:$b,sessionId:"sess-old"}' >"$r/.atelier/session.closed.json"
    echo "$r"
}
missing_of() { # <repo> -> dod_missing output, one line per missing requirement
    ( . "$G/dod-check.sh"; dod_missing "$1/.atelier"; printf '%s\n' "$DOD_MISSING" )
}
r=$(closedrepo feat/old-thing)
expect "archive: fixture build is complete before the open" "$([ -z "$(missing_of "$r")" ]; echo $?)" "$(missing_of "$r")"
call "$r" sess-A "$OPEN" SPEC.md feat/new; code=$?
out=$(cat "$ROOT/call.out")
arch=$(ls "$r/.atelier/archive" 2>/dev/null)
expect "archive: open succeeds and says what it archived, before opened:" \
    "$([ $code -eq 0 ] && [ "$(sed -n 1p "$ROOT/call.out")" = "archived the previous build's artefacts to .atelier/archive/$arch/" ] && sed -n 2p "$ROOT/call.out" | grep -q '^opened: '; echo $?)" "exit $code: $out"
expect "archive: only archive/ and the new session.json are left" \
    "$([ "$(ls -A "$r/.atelier" | sort | tr '\n' ' ')" = "archive session.json " ]; echo $?)" "$(ls -A "$r/.atelier")"
expect "archive: one folder, named <UTC timestamp>-<closed branch slug>" \
    "$([ "$(printf '%s\n' "$arch" | wc -l | tr -d ' ')" = 1 ] && printf '%s' "$arch" | grep -Eq '^[0-9]{8}T[0-9]{6}Z-feat-old-thing$'; echo $?)" "$arch"
expect "archive: everything came across (renders, notes, tests, closed marker, stamps)" \
    "$(d="$r/.atelier/archive/$arch"; [ -d "$d/renders" ] && [ -f "$d/critique.md" ] && [ -f "$d/tests.json" ] && [ -f "$d/assumptions.md" ] && [ -f "$d/session.closed.json" ] && [ -f "$d/fast-gate.tsc.out" ] && [ -f "$d/conventions-injected" ]; echo $?)" "$(ls -A "$r/.atelier/archive/$arch")"
expect "archive: new marker is bound to the opener" "$([ "$(sid_of "$r")" = sess-A ] && [ "$(jq -r .branch "$r/.atelier/session.json")" = feat/new ]; echo $?)"
m=$(missing_of "$r")
expect "archive: dod-check reports screenshots, assumptions, tests and critique missing again" \
    "$(grep -q '^- screenshots:' <<<"$m" && grep -q '^- assumptions:' <<<"$m" && grep -q '^- tests:' <<<"$m" && grep -q '^- critique:' <<<"$m"; echo $?)" "$m"

# the owner refreshing the same spec archives nothing, even with artefacts present
echo "mine" >"$r/.atelier/assumptions.md"
call "$r" sess-A "$OPEN" SPEC.md feat/new2; code=$?
expect "archive: refresh by the owner (same spec) archives nothing" \
    "$([ $code -eq 0 ] && [ "$(ls "$r/.atelier/archive" | wc -l | tr -d ' ')" = 1 ] && [ "$(cat "$r/.atelier/assumptions.md")" = mine ] && ! grep -q archived "$ROOT/call.out"; echo $?)" "exit $code: $(cat "$ROOT/call.out")"

# refused opens archive nothing
snap() { ls -A "$1/.atelier"; ls -A "$1/.atelier/archive" 2>/dev/null; }
before=$(snap "$r")
call "$r" sess-B "$OPEN" SPEC.md feat/z; code=$?
expect "archive: refused (owned by another session) archives nothing" "$([ $code -eq 1 ] && [ "$(snap "$r")" = "$before" ]; echo $?)"
call "$r" sess-A "$OPEN" OTHER.md feat/z; code=$?
expect "archive: refused (different spec) archives nothing" "$([ $code -eq 1 ] && [ "$(snap "$r")" = "$before" ]; echo $?)"
r2=$(closedrepo feat/old-thing); echo '{"spec":"S","branch":"b"}' >"$r2/.atelier/session.json"
call "$r2" sess-A "$OPEN" OTHER.md feat/z; code=$?
expect "archive: refused (old-format marker, different spec) archives nothing" "$([ $code -eq 1 ] && [ ! -d "$r2/.atelier/archive" ] && [ -f "$r2/.atelier/critique.md" ]; echo $?)"
r2=$(closedrepo feat/old-thing)
(cd "$r2" && "$OPEN" SPEC.md feat/z) >/dev/null 2>&1; code=$?
expect "archive: refused (no claim) archives nothing" "$([ $code -eq 1 ] && [ ! -d "$r2/.atelier/archive" ] && [ -f "$r2/.atelier/critique.md" ]; echo $?)"

# no closed marker: branch is "unknown"; an old archive is never swept into the new one
r2=$(closedrepo)
mkdir -p "$r2/.atelier/archive/20200101T000000Z-older"; echo keep >"$r2/.atelier/archive/20200101T000000Z-older/x"
call "$r2" sess-A "$OPEN" SPEC.md feat/new; code=$?
expect "archive: no closed marker names the folder -unknown" "$([ $code -eq 0 ] && ls "$r2/.atelier/archive" | grep -Eq '^[0-9]{8}T[0-9]{6}Z-unknown$'; echo $?)"
expect "archive: earlier archive folders stay where they are" "$([ -f "$r2/.atelier/archive/20200101T000000Z-older/x" ] && [ "$(ls "$r2/.atelier/archive" | wc -l | tr -d ' ')" = 2 ]; echo $?)"

# an existing folder with the same name gets a numeric suffix
r2=$(closedrepo feat/old-thing)
stub="$ROOT/date-stub"; mkdir -p "$stub"
printf '#!/bin/sh\nif [ "$1" = "-u" ]; then echo 20261119T181500Z; else exec /bin/date "$@"; fi\n' >"$stub/date"; chmod +x "$stub/date"
mkdir -p "$r2/.atelier/archive/20261119T181500Z-feat-old-thing"
hook "$r2" sess-A "$OPEN SPEC.md feat/new"
(cd "$r2" && PATH="$stub:$PATH" "$OPEN" SPEC.md feat/new) >"$ROOT/call.out" 2>"$ROOT/call.err"; code=$?
expect "archive: same-name folder gets a numeric suffix" \
    "$([ $code -eq 0 ] && [ -f "$r2/.atelier/archive/20261119T181500Z-feat-old-thing-2/critique.md" ] && [ -z "$(ls -A "$r2/.atelier/archive/20261119T181500Z-feat-old-thing")" ]; echo $?)" "exit $code: $(cat "$ROOT/call.err")"

# a failing move stops the open and writes no marker. The refusal is made by a stand-in mkdir, not a
# read-only folder: a cloud container runs as root, and root writes to those anyway.
deny="$ROOT/mkdir-deny"; mkdir -p "$deny"
printf '#!/bin/sh\nfor a in "$@"; do case "$a" in $DENY) echo "mkdir: $a: Permission denied" >&2; exit 1 ;; esac; done\nexec /bin/mkdir "$@"\n' >"$deny/mkdir"; chmod +x "$deny/mkdir"
r2=$(closedrepo feat/old-thing)
DENY='*/.atelier/archive' PATH="$deny:$PATH" call "$r2" sess-A "$OPEN" SPEC.md feat/new; code=$?
expect "archive: unwritable archive parent exits non-zero, no marker, nothing moved" \
    "$([ $code -ne 0 ] && [ ! -e "$r2/.atelier/session.json" ] && [ -f "$r2/.atelier/critique.md" ] && [ ! -d "$r2/.atelier/archive" ]; echo $?)" "exit $code: $(cat "$ROOT/call.err")"
r2=$(closedrepo feat/old-thing); mkdir -p "$r2/.atelier/archive"
DENY='*/.atelier/archive/*' PATH="$deny:$PATH" call "$r2" sess-A "$OPEN" SPEC.md feat/new; code=$?
expect "archive: unwritable archive folder exits non-zero, no marker" \
    "$([ $code -ne 0 ] && [ ! -e "$r2/.atelier/session.json" ] && [ -f "$r2/.atelier/critique.md" ]; echo $?)" "exit $code: $(cat "$ROOT/call.err")"

# diverge: the same rule applies to the option worktree directory
r=$(newrepo); w=$(closedrepo feat/opt-old)
call "$r" sess-A "$OPEN" SPEC.md feat/opt-1 "$w"; code=$?
expect "archive: option worktree is archived like any other dir" \
    "$([ $code -eq 0 ] && [ "$(ls -A "$w/.atelier" | sort | tr '\n' ' ')" = "archive session.json " ] && ls "$w/.atelier/archive" | grep -Eq -- '-feat-opt-old$' && [ ! -e "$r/.atelier/archive" ]; echo $?)" "exit $code: $(cat "$ROOT/call.err")"

# gates look at the live files only: a complete build sitting in archive/ satisfies nothing
r2=$(newrepo); mkdir -p "$r2/.atelier/archive/old"; cp -R "$FIX/." "$r2/.atelier/archive/old/"
m=$(missing_of "$r2")
expect "archive: dod-check ignores what is under archive/" "$(grep -q '^- screenshots:' <<<"$m" && grep -q '^- critique:' <<<"$m" && grep -q '^- tests:' <<<"$m" && grep -q '^- assumptions:' <<<"$m"; echo $?)" "$m"

# The list of builds per session, so the walk finds a build in another repo (render/src/worktree.mjs).
rm -rf "$ATELIER_BUILDS_DIR"
ra=$(newrepo); rb=$(newrepo)
call "$ra" sess-L "$OPEN" SPEC.md feat/a; call "$ra" sess-L "$OPEN" SPEC.md feat/a2; call "$rb" sess-L "$OPEN" SPEC.md feat/b
expect "builds list: each folder the session opened is listed once, under its id" \
    "$([ "$(cat "$ATELIER_BUILDS_DIR/sess-L")" = "$(printf '%s\n%s' "$ra" "$rb")" ]; echo $?)" "$(cat "$ATELIER_BUILDS_DIR/sess-L" 2>&1)"
call "$ra" sess-L "$CLOSE"
expect "builds list: closing a build takes its folder off the list" "$([ "$(cat "$ATELIER_BUILDS_DIR/sess-L")" = "$rb" ]; echo $?)" "$(cat "$ATELIER_BUILDS_DIR/sess-L" 2>&1)"
call "$rb" sess-L "$CLOSE"
expect "builds list: the last close removes the session's file" "$([ ! -e "$ATELIER_BUILDS_DIR/sess-L" ]; echo $?)"
call "$ra" sess-M "$OPEN" SPEC.md feat/m; call "$ra" sess-N "$CLOSE"
expect "builds list: another session's close leaves the list alone" "$([ "$(cat "$ATELIER_BUILDS_DIR/sess-M")" = "$ra" ]; echo $?)"
call "$ra" 'bad/../id' "$OPEN" SPEC.md feat/q
expect "builds list: a session id that isn't a plain name writes nothing outside the list folder" "$([ "$(ls "$ATELIER_BUILDS_DIR" | tr '\n' ' ')" = "sess-M " ]; echo $?)" "$(ls -R "$ATELIER_BUILDS_DIR")"
chmod 500 "$ATELIER_BUILDS_DIR"; rc=$(newrepo)
call "$rc" sess-P "$OPEN" SPEC.md feat/p; code=$?
expect "builds list: a list that can't be written never stops the open" "$([ $code -eq 0 ] && [ "$(sid_of "$rc")" = sess-P ]; echo $?)" "exit $code: $(cat "$ROOT/call.err")"
chmod 700 "$ATELIER_BUILDS_DIR"

# U55: a focus bug the Builder owes holds a new piece (sketch first) until it is cleared; a fix may still open.
rf=$(newrepo); mkdir -p "$rf/docs"
printf '# Atelier status\n\n## Next\n- S2a\n\n## Owed\n- Focus is lost when the menu re-mounts. Owner: Builder, this lane.\n' >"$rf/docs/atelier-status.md"
call "$rf" sess-F "$OPEN" SPEC.md feat/f --lane sketch-first; code=$?
expect "focus budget: a new piece is held while the Builder owes a focus bug, and the line is named" \
  "$([ $code -eq 1 ] && grep -Fq "the Builder owes a focus bug" "$ROOT/call.err" && grep -Fq "Focus is lost when the menu re-mounts" "$ROOT/call.err" && [ ! -e "$rf/.atelier/session.json" ]; echo $?)" "exit $code: $(cat "$ROOT/call.err")"
call "$rf" sess-F "$OPEN" SPEC.md feat/f --lane logic; code=$?
expect "focus budget: a logic build that clears it still opens" "$([ $code -eq 0 ]; echo $?)" "exit $code: $(cat "$ROOT/call.err")"
rg=$(newrepo); mkdir -p "$rg/docs"
printf '# Atelier status\n\n## Next\n- S2a\n\n## Owed\n- Focus ring on a real phone. Owner: Bernardo, this lane.\n' >"$rg/docs/atelier-status.md"
call "$rg" sess-G "$OPEN" SPEC.md feat/g --lane sketch-first; code=$?
expect "focus budget: a focus line owed by a person doesn't hold the Builder" "$([ $code -eq 0 ]; echo $?)" "exit $code: $(cat "$ROOT/call.err")"

# U82: a test down twice under Known failures holds a new piece too, until it is fixed or the owner lets it stand.
rk=$(newrepo); mkdir -p "$rk/docs"
printf '# Atelier findings\n\n## Known failures\n\n- e2e/lock.e2e.ts images | 2026-12-24 #247 | 2026-12-26 #282\n' >"$rk/docs/atelier-findings.md"
call "$rk" sess-K "$OPEN" SPEC.md feat/k --lane sketch-first; code=$?
expect "known failures: a new piece is held by a test down twice, and the test is named" \
  "$([ $code -eq 1 ] && grep -Fq "e2e/lock.e2e.ts images" "$ROOT/call.err" && grep -q "^Accepts:" "$ROOT/call.err" && [ ! -e "$rk/.atelier/session.json" ]; echo $?)" "exit $code: $(cat "$ROOT/call.err")"
call "$rk" sess-K "$OPEN" SPEC.md feat/k --lane logic; code=$?
expect "known failures: a logic build that fixes it still opens" "$([ $code -eq 0 ]; echo $?)" "exit $code: $(cat "$ROOT/call.err")"
rk=$(newrepo); mkdir -p "$rk/docs"
printf '# Atelier findings\n\n## Known failures\n\n- e2e/a.e2e.ts x | 2026-12-24 #1\n- e2e/b.e2e.ts y | 2026-12-24 #1 | 2026-12-26 #2 | left: "leave it"\n' >"$rk/docs/atelier-findings.md"
call "$rk" sess-K "$OPEN" SPEC.md feat/k --lane sketch-first; code=$?
expect "known failures: one down once, or left on the owner's words, holds nothing" "$([ $code -eq 0 ]; echo $?)" "exit $code: $(cat "$ROOT/call.err")"

echo "session-scripts: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
