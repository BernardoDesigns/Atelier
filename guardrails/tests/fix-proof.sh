#!/bin/bash
# Tests for fix-proof.sh (U19): a bug is shown before it is fixed, and the same proof has to flip.
# Prints PASS/FAIL lines for run.sh. Runs in mktemp dirs with hand-made shots, no browser and no network.

G="$(cd "$(dirname "$0")/.." && pwd)"
ROOT=$(mktemp -d); ROOT=$(cd "$ROOT" && pwd -P)
trap 'rm -rf "$ROOT"' EXIT
pass=0; fail=0
ok() { echo "PASS fix-proof/$1"; pass=$((pass + 1)); }
no() { echo "FAIL fix-proof/$1: $2"; fail=$((fail + 1)); }
fp() { out=$(cd "$R" && "$G/fix-proof.sh" "$@" 2>&1); code=$?; }
want() { # <name> <exit code> <text the output must hold>
    if [ "$code" -eq "$2" ] && grep -Fq -- "$3" <<<"$out"; then ok "$1"; else no "$1" "exit $code: $out"; fi
}
newrepo() {
    R=$(mktemp -d "$ROOT/repo.XXXXXX"); mkdir -p "$R/.atelier/renders/s"
    git -C "$R" init -q; echo .atelier >"$R/.gitignore"; echo 'left: -40px' >"$R/a.css"; git -C "$R" add -A
    git -C "$R" -c user.name=t -c user.email=t@example.com commit -qm one
}
P=.atelier/renders/s/default.light.sm.png
render() { # <time> <picture of the state> <picture of another state>
    printf '{"generatedAt":"%s"}' "$1" >"$R/.atelier/renders/s/manifest.json"
    printf '%s' "$2" >"$R/$P"; printf '%s' "$3" >"$R/.atelier/renders/s/empty.light.sm.png"
}

newrepo
fp check cut-off; want "a fix with no before is refused" 1 "cut-off: no before, so nothing shows the bug was there"
fp after cut-off; want "an after with no before is refused" 1 "has no before"
fp check; want "with no fix recorded there is nothing to prove" 0 "fix proof: ok"

# a failing test
fp before t test true; want "test: one that passes shows no bug" 1 "doesn't show the bug"
fp before t test no-such-command-here; want "test: a command that never ran shows nothing" 1 "didn't run"
fp before t test grep -q 'left: 0' a.css; want "test: one that fails is the before" 0 "before: t is shown"
fp before t test false; want "a before is never replaced" 1 "Never replace it"
fp check; want "a before alone is not ready" 1 "t: no after"
fp after t; want "a result with nothing changed is luck" 1 "nothing has changed"
echo 'left: -20px' >"$R/a.css"; fp after t; want "test: a fix that doesn't flip it is refused" 1 "still fails"
echo 'left: 0' >"$R/a.css"; fp after t; want "test: the same command passing is the after" 0 "after: t is fixed"
fp check t; want "both halves are ready" 0 "fix proof: ok"
fp show HEAD; want "show: the test, with both exit codes" 0 '`grep -q left: 0 a.css` exited 1 before the fix and 0 after it.'

# a shot
newrepo; render 1 bad same
fp before cut shot a.css "it is cut off"; want "shot: only a render counts" 1 "under .atelier/renders/"
fp before cut shot $P bad; want "shot: says what is wrong" 1 "three words or more"
fp before cut shot $P "the button is cut off"; want "shot: the bad state is the before" 0 "before: cut is shown"
echo 'left: 0' >"$R/a.css"
fp after cut; want "shot: no new render, no after" 1 "hasn't been rendered since the before"
render 2 bad same; fp after cut; want "shot: one that looks the same is refused" 1 "looks exactly as it did"
render 3 good same; fp after cut; want "shot: one that changed is the after" 0 "Commit docs/fixes/cut/before.png"
if grep -q "changed too" <<<"$out"; then no "shot: a state that stayed the same is not listed" "$out"; else ok "shot: a state that stayed the same is not listed"; fi
if [ "$(cat "$R/docs/fixes/cut/before.png" "$R/docs/fixes/cut/after.png")" = badgood ]; then ok "shot: both pictures are kept, of the same state"; else no "shot: both pictures are kept, of the same state" "wrong files"; fi
mkdir "$ROOT/bin"; printf '#!/bin/sh\necho https://github.com/o/r\n' >"$ROOT/bin/gh"; chmod +x "$ROOT/bin/gh"; PATH="$ROOT/bin:$PATH"
fp show HEAD; want "show: refuses a commit that doesn't hold the shots" 1 "isn't in commit HEAD"
git -C "$R" add -A; git -C "$R" -c user.name=t -c user.email=t@example.com commit -qm two
fp show HEAD; want "show: before and after side by side" 0 '| ![before](https://github.com/o/r/blob/HEAD/docs/fixes/cut/before.png?raw=true) | ![after](https://github.com/o/r/blob/HEAD/docs/fixes/cut/after.png?raw=true) |'
newrepo; render 1 bad same; fp before cut shot $P "the button is cut off"; echo x >"$R/a.css"; render 2 good moved
fp after cut; want "shot: another state that changed is named" 0 "empty.light.sm.png"

# a line only a reader can judge
newrepo
fp before typo line a.css "right: 1px"; want "line: text that isn't there shows nothing" 1 "isn't in a.css"
fp before typo line a.css "left: -40px"; want "line: the faulty text is the before" 0 "before: typo is shown"
echo 'left: -40px ' >"$R/a.css"; fp after typo; want "line: text still there is refused" 1 "is still in a.css"
echo 'left: 0' >"$R/a.css"; fp after typo; want "line: text gone is the after" 0 "after: typo is fixed"
fp show HEAD; want "show: a read is never called a test" 0 "Read, not tested."

# the PR gate
gate() {
    out=$(jq -n --arg cwd "$R" '{cwd: $cwd, session_id: "s", tool_name: "Bash", tool_input: {command: "gh pr create --body-file .atelier/pr-body.md"}}' | bash "$G/pr-gate.sh" 2>&1); code=$?
}
echo '{"spec":"none","branch":"x","sessionId":"s","lane":"quick-fix"}' >"$R/.atelier/session.json"
gate; if grep -q "no before\|no after" <<<"$out"; then no "gate: proven fixes are not named" "$out"; else ok "gate: proven fixes are not named"; fi
fp before other line a.css "left: 0"; gate; want "gate: a PR with a half-proven fix is blocked" 2 "other: no after"

echo "fix-proof: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
