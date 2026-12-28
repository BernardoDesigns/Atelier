#!/bin/bash
# Tests for read-up-to.py (U113): code pushed after the Critic's last read is refused.
# Prints PASS/FAIL lines for run.sh. Runs in a mktemp repo, no network.

unset GITHUB_ACTIONS   # only on GitHub may the base be left out, so each case sets its own
G="$(cd "$(dirname "$0")/.." && pwd)"
ROOT=$(mktemp -d); trap 'rm -rf "$ROOT"' EXIT
R="$ROOT/repo"; B="$ROOT/body.md"
pass=0; fail=0
g() { git -C "$R" -c user.name=t -c user.email=t@example.com "$@"; }
put() { mkdir -p "$R/$(dirname "$1")"; printf '%b' "$2" >"$R/$1"; }
commit() { g add -A; g commit -qm "${1:-x}"; }
at() { g rev-parse --short=7 HEAD; }
n=0
start() { g checkout -q -f -B pr main; n=$((n + 1)); put app/a.ts "built $n\\n"; commit "The build"; READ=$(at); }
ok() { echo "PASS read-up-to/$1"; pass=$((pass + 1)); }
no() { echo "FAIL read-up-to/$1: exit $code: $out"; fail=$((fail + 1)); }
run() { out=$(cd "$R" && python3 -I -B "$G/read-up-to.py" "$B" ${BASE-main} 2>&1); code=$?; }
try() { # <name> <exit code> <text the output must hold> <body>
    printf '%b\n' "${4-Steps run: SPEC, Critic\nCritic read up to: $READ}" >"$B"; run
    if [ "$code" -eq "$2" ] && grep -Fq -- "$3" <<<"$out"; then ok "$1"; else no "$1"; fi
}
hushed() { if grep -Fq -- "$2" <<<"$out"; then no "$1"; else ok "$1"; fi; }

mkdir -p "$R"; git -C "$R" init -q -b main; put app/a.ts 'a\n'; put app/b.ts '1\n2\n3\n4\n5\n6\n7\n8\n9\n'; commit

start
try "the version the Critic read is the one that merges" 0 "read up to: ok"
try "a full name, in backticks, is read too" 0 "read up to: ok" "Steps run: Critic\n- Critic read up to: \`$(g rev-parse HEAD)\`."
try "no line is refused" 1 "doesn't say which version" "Steps run: Critic\nLast fix: read by a fresh Critic, holds"
try "nor is a placeholder one" 1 "doesn't say which version" "Steps run: Critic\nCritic read up to: <commit>"
try "nor one in a comment" 1 "doesn't say which version" "Steps run: Critic\n<!--\nCritic read up to: $READ\n-->"
try "a PR with no Critic is asked nothing" 0 "no Critic ran" "Lane: quick fix"
try "nor one whose Critic didn't run" 0 "no Critic ran" "Steps run: SPEC\nSteps not run: Critic. Why: only a sketch"
try "words after the commit are fine" 0 "read up to: ok" "Steps run: Critic\nCritic read up to: $READ, the fix for the menu"
try "a Critic with a full stop and more words after it still ran" 1 "doesn't say which version" "Steps run: Critic. Read the diff code-only"
try "and so did one with a tab after it" 1 "doesn't say which version" "Steps run: SPEC, gap test, Critic\t"

put app/a.ts 'after\n'; commit "A late change"
try "code after it is refused, with its commit and file" 1 "$(at) A late change: app/a.ts"
put docs/findings.md 'd\n'; put README.md 'r\n'; put app/CHANGELOG.md 'c\n'; commit "Only docs"
try "docs beside it aren't named" 1 "A late change"; hushed "not one of them" "Only docs"
try "the owner's word lets it through, and it is still listed" 0 "A late change: app/a.ts" "Steps run: Critic\nCritic read up to: $READ, the rest on the owner's word: \"merge it, I'll look\""
try "an empty word doesn't" 1 "A late change" "Steps run: Critic\nCritic read up to: $READ, the rest on the owner's word: \"<their words>\""
try "nor does their word about another step" 1 "A late change" "Steps run: Critic\nSkipped on the owner's word: \"skip the gap test\"\nCritic read up to: $READ"
try "with two lines the last one counts" 0 "read up to: ok" "Steps run: Critic\nCritic read up to: $READ\nCritic read up to: $(at)"
keep=$R; R="$R/app"; try "it sees the same from a folder inside the repo" 1 "A late change: app/a.ts"; R=$keep
g checkout -q "$READ" -- app/a.ts; commit "Undone"
try "a change taken back is asked about too, both halves" 1 "Undone: app/a.ts"
if grep -Fq "A late change: app/a.ts" <<<"$out"; then ok "and the first half is listed"; else no "and the first half is listed"; fi
start; put docs/a.md 'd\n'; put .github/atelier/x.sh 'x\n'; commit; try "docs and the kit's own copies don't count" 0 "read up to: ok"
start; put commands/build.md 'd\n'; commit "Words that steer"; try "a Markdown file outside docs/ does" 1 "commands/build.md"
start; g mv app/a.ts app/z.ts; commit "Moved"; try "a move is code nobody read" 1 "app/z.ts"
start; chmod +x "$R/app/a.ts"; g update-index --chmod=+x app/a.ts; g commit -qm "Mode"; try "and so is a file made runnable" 1 "app/a.ts"
start; put app/new.ts 'n\n'; commit "More of the build"; READ=$(at); g rm -q app/new.ts; commit "Gone"
try "deleting code the Critic read is named" 1 "Gone: app/new.ts"
start; g checkout -q main -- app/a.ts; commit "Back to main"; try "and so is putting it back as main has it" 1 "Back to main: app/a.ts"
start; put app/a.ts 'x\n'; commit "##[error]Late"; try "a title can't give GitHub's log an order" 1 "# #[error]Late"
start; put 'app/a *b.ts' 'x\n'; commit "Odd"; try "an odd name is named" 1 "app/a *b.ts"

g checkout -q -f main; put app/other.ts 'theirs\n'; put app/b.ts '1\n2\n3\n4\n5\n6\n7\n8\nnine\n'; commit "Theirs"
g checkout -q -f -B pr main~1; put app/b.ts 'one\n2\n3\n4\n5\n6\n7\n8\n9\n'; commit "The build"; READ=$(at)
g merge -q --no-edit main; try "the base merged in is nobody's new code" 0 "read up to: ok"
put app/b.ts 'one\n2\n3\n4\nfive\n6\n7\n8\nnine\n'; g add -A; g commit -q --amend --no-edit
try "a merge that changed something by hand is" 1 "app/b.ts"
late() { g checkout -q -f -B pr "$READ"; }
late; g merge -q -s ours --no-edit main; try "a merge that threw main's work away is refused" 1 "app/other.ts"
late; g merge -q --no-edit main; g checkout -q "$READ" -- app/b.ts; commit "Stale"
try "and so is an old copy put over main's new one" 1 "Stale: app/b.ts"
late; put app/other.ts 'mine\n'; commit "Mine"; READ=$(at); g merge -q --no-edit main >/dev/null 2>&1
g checkout -q --ours -- app/other.ts; g add -A; g commit -q --no-edit
try "a conflict settled by keeping ours is code nobody read" 1 "app/other.ts"
READ=$(at); try "until a Critic has read the merge" 0 "read up to: ok"
g checkout -q -f -B twice main; start; put app/a.ts 'B\n'; commit "A to B"; READ=$(at)
g checkout -q -f twice; put app/a.ts 'B\n'; commit "The same on main"; g checkout -q pr; g merge -q --no-edit twice
g checkout -q -f twice; put app/a.ts 'C\n'; commit "Then C"; g checkout -q pr; g merge -q --no-edit twice
BASE=twice try "main merged in twice, cleanly, isn't refused for a conflict nobody had" 0 "read up to: ok"
put app/a.ts 'D\n'; commit "Then D"; BASE=twice try "and a late commit after both still is" 1 "Then D: app/a.ts"
start; printf 'P\0mine' >"$R/app/p.png"; commit "A picture"; READ=$(at)
g checkout -q -f -B pic main; printf 'P\0theirs' >"$R/app/p.png"; commit "Theirs"; g checkout -q pr; g merge -q --no-edit pic >/dev/null 2>&1
g checkout -q --ours -- app/p.png; g add -A; g commit -q --no-edit
BASE=pic try "a picture kept as ours in a conflict is named too" 1 "app/p.png"
BASE=pic try "and the command it gives" 1 "git show -m <commit>"; if g show -m --format= --name-only HEAD | grep -Fxq app/p.png; then ok "shows that picture"; else no "shows that picture"; fi
start; put docs/n.md 'mine\n'; commit; READ=$(at); g checkout -q -f -B words main; put docs/n.md 'theirs\n'; commit
g checkout -q pr; g merge -q --no-edit words >/dev/null 2>&1; put docs/n.md 'both\n'; g add -A; g commit -q --no-edit
keep=$R; R="$R/app"; BASE=words try "a conflict in docs/ isn't, from any folder" 0 "read up to: ok"; R=$keep
g checkout -q -f -B side main; put app/side.ts 's\n'; commit "Side"; g checkout -q -f main; g checkout -q -f -b third; put app/third.ts 't\n'; commit "Third"
start; g merge -q --no-edit side third; put app/a.ts 'by hand\n'; g add -A; g commit -q --amend --no-edit
try "a merge of three branches can't hide a change" 1 "a merge of three branches"

start; OLD=$READ; g commit -q --amend -m "Renamed"; try "a commit that was rebased away is refused, with why" 1 "isn't in this PR" "Steps run: Critic\nCritic read up to: $OLD"
try "and so is one that never was" 1 "isn't in this PR" "Steps run: Critic\nCritic read up to: deadbee"
READ=$(at); BASE=nowhere try "no base is never an ok" 2 "Accepts:"
BASE="" try "nor is leaving it out by hand" 2 "no base branch"
rm "$B"; run; if [ "$code" -eq 2 ]; then ok "nor no body"; else no "nor no body"; fi
git clone -q --depth 1 "file://$R" "$ROOT/shallow" 2>/dev/null; keep=$R; OLD=$(g rev-parse --short=7 HEAD~1); R="$ROOT/shallow"
BASE=HEAD try "a commit a shallow copy doesn't have is never an ok" 1 "isn't in this PR" "Steps run: Critic\nCritic read up to: $OLD"; R=$keep

start; g checkout -q -f -B ren main; put app/m.ts '1\n2\n3\n4\n5\n6\n7\n8\n'; commit "A longer file"
g checkout -q -f -B pr ren; put app/k.ts 'k\n'; commit "The build"; READ=$(at); put app/m.ts 'one\n2\n3\n4\n5\n6\n7\n8\n'; commit "Late edit"
g checkout -q -f ren; g mv app/m.ts app/z.ts; commit "Main moves it"; g checkout -q pr; g merge -q --no-edit ren
BASE=ren try "a late edit to a file main moved is refused" 1 "Late edit: app/m.ts"

# On GitHub HEAD is the PR merged into its base: the PR's own last commit is what counts.
start; g checkout -q -f main; g merge -q --no-ff -m m pr; export GITHUB_ACTIONS=true
BASE="" try "on GitHub the merge it made isn't unread" 0 "read up to: ok"
start; put app/a.ts 'late\n'; commit "Late"; g checkout -q -f main; g merge -q --no-ff -X theirs -m m pr
BASE="" try "and a late commit still is" 1 "Late: app/a.ts"

echo "read-up-to: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
