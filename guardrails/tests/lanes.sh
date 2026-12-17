#!/bin/bash
# Tests for the three lanes (N9, T1 to T3): session-open.sh --lane, what dod-check.sh asks of each
# lane, the Lane line in the PR body, and open-pr-check.sh. Prints PASS/FAIL lines for run.sh.
# Everything runs in mktemp dirs, and gh is a stub on PATH: no network, no real PR is read.

G="$(cd "$(dirname "$0")/.." && pwd)"
ROOT=$(mktemp -d); ROOT=$(cd "$ROOT" && pwd -P)
trap 'rm -rf "$ROOT"' EXIT
pass=0; fail=0
ok() { echo "PASS lanes/$1"; pass=$((pass + 1)); }
no() { echo "FAIL lanes/$1: $2"; fail=$((fail + 1)); }
expect() { if [ "$2" -eq 0 ]; then ok "$1"; else no "$1" "${3:-condition false}"; fi; }

OPEN="$G/session-open.sh"
newrepo() {
    local r
    r=$(mktemp -d "$ROOT/repo.XXXXXX")
    git -C "$r" init -q -b feat/x
    echo "$r"
}
# hook <repo> <command>: pr-gate.sh sees the Bash call, as in a real session.
hook() {
    jq -n --arg cwd "$1" --arg c "$2" '{cwd: $cwd, session_id: "sess-A", tool_name: "Bash", tool_input: {command: $c}}' \
        | bash "$G/pr-gate.sh" >"$ROOT/hook.out" 2>"$ROOT/hook.err"
}
# open <repo> <args>: the hook, then the script. Sets code and err.
open() {
    local r=$1; shift
    hook "$r" "$OPEN $*"
    (cd "$r" && "$OPEN" "$@") >"$ROOT/out" 2>"$ROOT/err"; code=$?
    err=$(cat "$ROOT/err")
}
mark() { jq -r "$2 // \"\"" "$1/.atelier/session.json" 2>/dev/null; }

# 1. opening in a lane
r=$(newrepo); open "$r" none feat/x --lane quick-fix
expect "open: a quick fix opens with no SPEC and records its lane" "$([ $code -eq 0 ] && [ "$(mark "$r" .lane)" = quick-fix ] && [ "$(mark "$r" .spec)" = none ]; echo $?)" "exit $code: $err"
r=$(newrepo); w=$(newrepo); open "$r" SPEC.md feat/x "$w" --lane logic
expect "open: a lane goes beside a target folder, and the claim lands there" "$([ $code -eq 0 ] && [ "$(mark "$w" .lane)" = logic ]; echo $?)" "exit $code: $err"
r=$(newrepo); open "$r" SPEC.md feat/x
expect "open: no lane still opens, and the marker has none" "$([ $code -eq 0 ] && [ -z "$(mark "$r" .lane)" ]; echo $?)" "exit $code: $err"
for bad in "SPEC.md feat/x --lane light" "SPEC.md feat/x --lane" "SPEC.md feat/x --lane quick-fix" "none feat/x --lane logic" "none feat/x"; do
    r=$(newrepo); open "$r" $bad
    expect "open: refused, no marker: $bad" "$([ $code -ne 0 ] && [ ! -e "$r/.atelier/session.json" ]; echo $?)" "exit $code"
done

# 2. a build moves up a lane, never down (T3)
r=$(newrepo); open "$r" none feat/x --lane quick-fix; open "$r" SPEC.md feat/x --lane logic
expect "grow: a quick fix takes a SPEC and the logic lane" "$([ $code -eq 0 ] && [ "$(mark "$r" .spec) $(mark "$r" .lane)" = "SPEC.md logic" ]; echo $?)" "exit $code: $err"
open "$r" SPEC.md feat/x --lane sketch-first-heavy
expect "grow: logic moves up to sketch first, heavy" "$([ $code -eq 0 ] && [ "$(mark "$r" .lane)" = sketch-first-heavy ]; echo $?)" "exit $code: $err"
open "$r" SPEC.md feat/x --lane logic
expect "grow: moving down is refused and the lane stays" "$([ $code -eq 1 ] && grep -q 'only moves up' <<<"$err" && [ "$(mark "$r" .lane)" = sketch-first-heavy ]; echo $?)" "exit $code: $err"
open "$r" SPEC.md feat/x
expect "grow: a refresh with no lane keeps the one it has" "$([ $code -eq 0 ] && [ "$(mark "$r" .lane)" = sketch-first-heavy ]; echo $?)" "exit $code: $err"
r=$(newrepo); open "$r" SPEC.md feat/x; open "$r" SPEC.md feat/x --lane sketch-first
expect "grow: a build with no lane can't take a lighter one" "$([ $code -eq 1 ] && [ -z "$(mark "$r" .lane)" ]; echo $?)" "exit $code: $err"
r=$(newrepo); open "$r" none feat/x --lane quick-fix; open "$r" SPEC.md feat/x
expect "grow: a quick fix can't take a SPEC and stay a quick fix" "$([ $code -eq 1 ] && [ "$(mark "$r" .spec)" = none ]; echo $?)" "exit $code: $err"
open "$r" none feat/y --lane quick-fix
expect "open: a second quick fix waits for the first to close" "$([ $code -eq 1 ] && [ "$(mark "$r" .branch)" = feat/x ]; echo $?)" "exit $code: $err"

# 3. what each lane owes, read off an empty build
owes() { # <lane> -> the names of the missing requirements
    local r
    r=$(newrepo); mkdir -p "$r/.atelier"
    jq -n --arg l "$1" '{spec: "none", branch: "feat/x", sessionId: "sess-A"} + (if $l != "" then {lane: $l} else {} end)' >"$r/.atelier/session.json"
    ( . "$G/dod-check.sh"; dod_missing "$r/.atelier"; printf '%s\n' "$DOD_MISSING" ) | sed -n 's/^- \([a-z]*\):.*/\1/p' | sort -u | paste -sd' ' -
}
all=$(owes "")
owe() { local got; got=$(owes "$1"); expect "owes: $1 owes $2" "$([ "$got" = "$2" ]; echo $?)" "got $got"; }
owe quick-fix "tests"
owe logic "assumptions critique tests"
expect "owes: sketch first owes renders and no critique" "$(got=$(owes sketch-first); grep -q screenshots <<<"$got" && grep -q assumptions <<<"$got" && grep -q tests <<<"$got" && ! grep -q critique <<<"$got"; echo $?)" "got $(owes sketch-first)"
expect "owes: heavy owes what a build with no lane owes" "$([ "$(owes sketch-first-heavy)" = "$all" ] && grep -q critique <<<"$all" && grep -q screenshots <<<"$all"; echo $?)" "got $(owes sketch-first-heavy), no lane: $all"
expect "owes: a lane nobody knows owes everything" "$([ "$(owes tiny)" = "$all" ]; echo $?)" "got $(owes tiny)"

# 4. the Lane line in the PR body, through the real gate
# pr <lane> <body line...>: a build whose tests passed, then gh pr create. Sets code and err.
pr() {
    local r lane=$1; shift
    r=$(newrepo); mkdir -p "$r/.atelier"
    jq -n --arg l "$lane" '{spec: (if $l == "quick-fix" then "none" else "SPEC.md" end), branch: "feat/x", sessionId: "sess-A", lane: $l}' >"$r/.atelier/session.json"
    echo '{"pass":true,"command":"npm test","ranAt":"2026-12-16T10:00:00Z","exitCode":0}' >"$r/.atelier/tests.json"
    echo "A1 nothing to log" >"$r/.atelier/assumptions.md"; echo "Verdict: pass" >"$r/.atelier/critique.md"
    printf '## Goal\n\nCore task: Export the list.\nCore task done when: "42 rows"\n' >"$r/SPEC.md"
    printf '%s\n' "$@" "Merge danger: two-way door. A revert restores it." "How to undo: revert the merge commit." >"$r/.atelier/pr-body.md"
    hook "$r" "gh pr create --title x --body-file .atelier/pr-body.md"; code=$?
    err=$(cat "$ROOT/hook.err")
}
pr quick-fix "Lane: quick fix"
expect "pr: a quick fix with its lane named and tests passed goes through" "$([ $code -eq 0 ]; echo $?)" "exit $code: $err"
pr quick-fix "A fix."
expect "pr: no Lane line is blocked, and the message gives it" "$([ $code -eq 2 ] && grep -Fxq -- "- pr body: no line that names this build's lane. Add: Lane: quick fix" <<<"$err"; echo $?)" "exit $code: $err"
pr logic "Lane: quick fix" '## Owed' '- "42 rows": no seeded data here yet'
expect "pr: a Lane line that isn't the marker's is blocked" "$([ $code -eq 2 ] && grep -q 'Add: Lane: logic$' <<<"$err"; echo $?)" "exit $code: $err"
PROOF='- "42 rows": `npm test -- export` printed `42 rows`'
pr logic "Lane: logic" "## Done when, proven" "$PROOF"
expect "pr: in the logic lane a command and its output prove the done-when, with no walk" "$([ $code -eq 0 ]; echo $?)" "exit $code: $err"
pr logic "Lane: logic" "## Done when, proven" "It works."
expect "pr: in the logic lane an unproven done-when is still blocked" "$([ $code -eq 2 ] && grep -q 'neither proven' <<<"$err"; echo $?)" "exit $code: $err"
pr sketch-first-heavy "Lane: sketch first" "## Done when, proven" "$PROOF"
expect "pr: heavy isn't named as the light one, and still needs its walk" "$([ $code -eq 2 ] && grep -q 'Add: Lane: sketch first, heavy$' <<<"$err" && grep -q 'no walk log' <<<"$err"; echo $?)" "exit $code: $err"

# 5. open-pr-check.sh (T2), with a gh that reads canned answers
mkdir -p "$ROOT/bin"
cat >"$ROOT/bin/gh" <<'STUB'
#!/bin/bash
case "$1 $2" in
    "pr list") [ -f "$GH/list.json" ] && cat "$GH/list.json" ;;
    "api --paginate") n=${3#*pulls/}; cat "$GH/${n%%/*}.files" 2>/dev/null ;;
esac
STUB
chmod +x "$ROOT/bin/gh"
export GH="$ROOT/gh"; mkdir -p "$GH"
opc() { (cd "$1" && shift && PATH="$ROOT/bin:$PATH" "$G/open-pr-check.sh" "$@") >"$ROOT/out" 2>&1; code=$?; out=$(cat "$ROOT/out"); }
row() { jq -n --argjson n "$1" --arg b "$2" '{number: $n, title: "PR \($n)", headRefName: $b, isCrossRepository: false, url: "https://x/pull/\($n)"}'; }
{ row 9 feat/b; row 7 feat/a; row 5 feat/x; } | jq -s . >"$GH/list.json"
printf 'src/Bar.tsx\nsrc/kit/Menu.tsx\n' >"$GH/9.files"; printf 'src/Bar.tsx\n' >"$GH/7.files"; printf 'src/Own.tsx\n' >"$GH/5.files"
r=$(newrepo); mkdir -p "$r/src"
opc "$r" src/Bar.tsx
expect "owner: a file an open PR touches stops, the first PR on top" "$([ $code -eq 1 ] && head -n 1 <<<"$out" | grep -q 'pull/7 .*src/Bar.tsx' && grep -q 'pull/9' <<<"$out"; echo $?)" "exit $code: $out"
opc "$r" src/kit/
expect "owner: a folder counts as every file in it" "$([ $code -eq 1 ] && grep -q 'src/kit/Menu.tsx' <<<"$out" && ! grep -q 'pull/7' <<<"$out"; echo $?)" "exit $code: $out"
opc "$r/src" Bar.tsx
expect "owner: paths are read from the current folder" "$([ $code -eq 1 ]; echo $?)" "exit $code: $out"
opc "$r" src/Bar src/Own.tsx
expect "owner: half a name is no match, the branch's own PR is left out, and it says what it read" "$([ $code -eq 0 ] && grep -q 'none of the 2 open PRs read' <<<"$out"; echo $?)" "exit $code: $out"
rm "$GH/9.files"; opc "$r" src/Other.tsx
expect "owner: a PR it couldn't read is named, not passed over" "$([ $code -eq 0 ] && grep -q 'not checked.*pull/9' <<<"$out" && grep -q 'none of the 1 open PRs read' <<<"$out"; echo $?)" "exit $code: $out"
rm "$GH/list.json"; opc "$r" src/Bar.tsx
expect "owner: offline goes on and says it wasn't checked" "$([ $code -eq 0 ] && grep -q '^open-pr-check: not checked' <<<"$out"; echo $?)" "exit $code: $out"

echo "lanes: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
