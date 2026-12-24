#!/bin/bash
# Tests for pr-files.sh (U70): a locked file needs the owner's yes, a new sketch its real components.
# Prints PASS/FAIL lines for run.sh. Runs in a mktemp repo, no network.

G="$(cd "$(dirname "$0")/.." && pwd)"
ROOT=$(mktemp -d); trap 'rm -rf "$ROOT"' EXIT
R="$ROOT/repo"; B="$ROOT/body.md"
pass=0; fail=0
g() { git -C "$R" -c user.name=t -c user.email=t@example.com "$@"; }
put() { mkdir -p "$R/$(dirname "$1")"; printf '%b' "$2" >"$R/$1"; }
commit() { g add -A; g commit -qm x; }
start() { g checkout -q -f -B pr main; } # a fresh PR branch
try() { # <name> <exit code> <text the output must hold> <body>
    printf '%b\n' "${4:-nothing}" >"$B"
    out=$(cd "$R" && bash "$G/pr-files.sh" "$B" main 2>&1); code=$?
    if [ "$code" -eq "$2" ] && grep -Fq -- "$3" <<<"$out"; then echo "PASS pr-files/$1"; pass=$((pass + 1)); else echo "FAIL pr-files/$1: exit $code: $out"; fail=$((fail + 1)); fi
}
mkdir -p "$R"; git -C "$R" init -q -b main
put .claude/lane-rules.json '{"protected":["engine/","lib/kb/"]}\n'
put engine/a.ts 'a\n'; put lib/kb/b.ts 'b\n'; put app/c.ts 'c\n'; put components/Card.tsx 'x\n'
put docs/sketches/old/sketch.md '# Sketch: old\n'; commit
YES='| "yes to both" | 2026-12-23 17:01'

start; put app/c.ts 'c2\n'; commit; try "an open file asks nothing" 0 "files: ok"
start; put engine/a.ts 'a2\n'; put engine/new.ts 'n\n'; commit
try "a locked file with no yes is refused" 1 "engine/a.ts and 1 more under 'engine/'"
try "with the owner's words it goes through" 0 "files: ok" "Locked files: engine/ $YES"
try "a yes for another rule is no yes" 1 "under 'engine/'" "Locked files: lib/kb/ $YES"
try "the template's placeholder is no yes" 1 "under 'engine/'" "Locked files: engine/ | \"<the owner's words>\" | 2026-12-23 17:01"
try "a yes with no time is refused" 1 "under 'engine/'" 'Locked files: engine/ | "yes"'
put lib/kb/b.ts 'b2\n'; commit
try "two rules take two names" 1 "under 'lib/kb/'" "Locked files: engine/ $YES"
try "one line can name both" 0 "files: ok" "- Locked files: \`engine/\`, lib/kb/ $YES"
start; g rm -q engine/a.ts; commit; try "a deleted locked file counts" 1 "engine/a.ts under 'engine/'"
start; g mv engine/a.ts app/a.ts; commit; try "a locked file moved away counts" 1 "engine/a.ts under 'engine/'"
start; put .claude/lane-rules.json '{"protected":[]}\n'; put engine/a.ts 'a3\n'; commit
try "dropping the rule in the same PR doesn't open it" 1 "engine/a.ts under 'engine/'"
try "the list of locks is locked too" 1 "under '.claude/lane-rules.json'" "Locked files: engine/ $YES"
start; put auth/x.ts 'x\n'; commit; try "Atelier's own defaults count" 1 "under 'auth/'"

S=docs/sketches/new/sketch.md
HEADS='# Sketch: new\n\n## Inputs\n\n- Look: hand-drawn\n'
WALK='\n## Life\n\n- Arrive: one drop zone | next: drop a file | feels: invited\n- Empty: same as Arrive\n- First: one file in | next: ask | feels: it worked\n- Crowded: 40 files, folded | next: ask | feels: in control\n- Broken: a scan with no text | next: name the file and a fix | feels: told the truth\n- Return | does not happen: the demo forgets\nHardest: Broken, because the truth is the product\n\n## Jobs\n\nnone, no new parts\n'
start; put $S "$HEADS"; commit; try "a new sketch that names no parts is refused" 1 "docs/sketches/new: no \"- Real components:\" line"
start; put $S "$HEADS- Real components: Card\n\n## Pick\n"; commit; try "a named part needs its source" 1 "no ## Existing UI section"
start; put $S "$HEADS- Real components: Card\n\n## Existing UI\n\n- Card | from: components/Gone.tsx | states: default\n"; commit; try "a source that isn't there is refused" 1 "nothing at components/Gone.tsx"
start; put $S "$HEADS- Real components: Card\n\n## Existing UI\n\n- Card | from: components/Card.tsx | states: default\n$WALK"; commit; try "real parts go through, whatever the rest looks like" 0 "files: ok"
start; put $S "$HEADS- Real components: none, everything is new\n\n## Existing UI\n\nnone, everything is new\n$WALK"; commit; try "all new goes through" 0 "files: ok"
start; put $S "$HEADS- Real components: none, everything is new\n\n## Existing UI\n\nnone, everything is new\n"; commit; try "U72: a new sketch that never walked the house is refused" 1 "no ## Life and ## Jobs"
start; put $S "$HEADS- Real components: none, everything is new\n\n## Existing UI\n\nnone, everything is new\n${WALK/next: ask | feels: it worked/next: nothing | feels: it worked}"; commit; try "U72: a dead end in a new sketch is refused" 1 "First is a dead end"
start; put docs/sketches/new/pick.png 'x'; commit; try "a sketch with no record is refused" 1 "cannot read docs/sketches/new/sketch.md"
start; put docs/sketches/old/sketch.md '# Sketch: old, touched\n'; commit; try "an older sketch is left alone" 0 "files: ok"

start; put 'engine/q"b.ts' 'x\n'; commit; try "a name git has to quote is never an ok" 2 "a name it can't read"
start; put 'engine/é b.ts' 'x\n'; commit; try "a name with a space and an accent is read" 1 "under 'engine/'"
start; put engine/a.ts 'a5\n'; commit
try "a yes nobody can see is no yes" 1 "under 'engine/'" "<!--\\nLocked files: engine/ $YES\\n-->"
start; put .github/atelier/pr-files.sh 'echo\n'; commit; try "the check itself is locked" 1 "under '.github/atelier/'"
start; put app/c.ts 'c4\n'; commit; try "nothing built, with code in it, is refused" 1 "says 'Nothing built:', and this PR changes app/c.ts" "Nothing built: only a small thing"
start; put docs/a.md 'd\n'; put stories/x.stories.tsx 'd\n'; commit; try "nothing built holds for docs and stories" 0 "files: ok" "Nothing built: only a sketch"
g checkout -q main; put engine/late.ts 'l\n'; commit; g checkout -q pr; try "what main changed since is not this PR's" 0 "files: ok"
out=$(cd "$R" && bash "$G/pr-files.sh" "$B" 2>&1); code=$?
if [ $code -eq 2 ] && grep -Fq "not a merge commit" <<<"$out"; then echo "PASS pr-files/no base off a merge commit is never an ok"; pass=$((pass + 1)); else echo "FAIL pr-files/no merge: $code $out"; fail=$((fail + 1)); fi
start; put $S "$HEADS"; commit; mkdir -p "$ROOT/bin"; printf '#!/bin/sh\ncase "$*" in *sketch-check*) echo broken; exit 1 ;; esac\nexec %s "$@"\n' "$(command -v python3)" >"$ROOT/bin/python3"; chmod +x "$ROOT/bin/python3"
real=$PATH; PATH="$ROOT/bin:$PATH"; try "a sketch check that broke is never an ok" 2 "couldn't run"; PATH=$real
g checkout -q main; put .claude/lane-rules.json '{"protected":["lib/a,b/"]}\n'; put lib/a,b/x.ts 'x\n'; commit; start; put lib/a,b/x.ts 'y\n'; commit
try "a rule with a comma can be named" 0 "files: ok" "Locked files: lib/a,b/ $YES"

g checkout -q main; put .claude/lane-rules.json 'broken'; commit; start; put app/c.ts 'c3\n'; commit
try "a list of locks it can't read is never an ok" 2 "can't be read"
g checkout -q main; g rm -q .claude/lane-rules.json; commit; start; put engine/a.ts 'a4\n'; commit
try "a repo with no list has no locks" 0 "files: ok"
out=$(cd "$R" && bash "$G/pr-files.sh" "$B" nowhere 2>&1); code=$?
if [ $code -eq 2 ] && grep -Fq "can't find the base" <<<"$out"; then echo "PASS pr-files/no base is never an ok"; pass=$((pass + 1)); else echo "FAIL pr-files/no base: $code $out"; fail=$((fail + 1)); fi

echo "pr-files: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
