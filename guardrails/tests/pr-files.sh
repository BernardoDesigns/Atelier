#!/bin/bash
# Tests for pr-files.sh (U70): a locked file needs the owner's yes, a new sketch its real components.
# Prints PASS/FAIL lines for run.sh. Runs in a mktemp repo, no network.

unset CLAUDE_CODE_REMOTE   # a cloud container sets it, and the paperwork asks for one line more there (U109)
G="$(cd "$(dirname "$0")/.." && pwd)"
ROOT=$(mktemp -d); trap 'rm -rf "$ROOT"' EXIT
R="$ROOT/repo"; B="$ROOT/body.md"
pass=0; fail=0
g() { git -C "$R" -c user.name=t -c user.email=t@example.com "$@"; }
put() { mkdir -p "$R/$(dirname "$1")"; printf '%b' "$2" >"$R/$1"; }
commit() { g add -A; g commit -qm x; }
start() { g checkout -q -f -B pr main; } # a fresh PR branch
try() { # <name> <exit code> <text the output must hold> <body>
    printf '%b\n' "${4:-nothing}" >"$B"; [ -n "$LISTS" ] || printf 'Finding: none, only a test repo\nReversals: none\n' >>"$B"
    out=$(cd "$R" && bash "$G/pr-files.sh" "$B" main 2>&1); code=$?
    if [ "$code" -eq "$2" ] && grep -Fq -- "$3" <<<"$out"; then echo "PASS pr-files/$1"; pass=$((pass + 1)); else echo "FAIL pr-files/$1: exit $code: $out"; fail=$((fail + 1)); fi
}
mkdir -p "$R"; git -C "$R" init -q -b main
put .claude/lane-rules.json '{"protected":["engine/","lib/kb/"]}\n'
put engine/a.ts 'a\n'; put lib/kb/b.ts 'b\n'; put app/c.ts 'c\n'; put components/Card.tsx 'x\n'
put docs/sketches/old/sketch.md '# Sketch: old\n'; commit
YES='| "yes to both" | 2026-12-23 17:01'; LISTS=""
ASK() { printf '| asked: "May I change %s for the fix?" %s' "$1" "$YES"; }

start; put app/c.ts 'c2\n'; commit; try "an open file asks nothing" 0 "files: ok"
start; put engine/a.ts 'a2\n'; put engine/new.ts 'n\n'; commit
try "a locked file with no yes is refused" 1 "engine/a.ts and 1 more under 'engine/'"
try "with the owner's words it goes through" 0 "files: ok" "Locked files: engine/ $(ASK engine/)"
try "U80: a yes with no question on the line is refused" 1 "doesn't say what the owner was asked" "Locked files: engine/ $YES"
try "U80: a question that doesn't name the rule is refused" 1 "the question on its line doesn't name 'engine/'" "Locked files: engine/ $(ASK 'anything I need')"
try "U80: a folder that only starts the same isn't the rule" 1 "doesn't name 'engine/'" "Locked files: engine/ $(ASK engine-room/)"
try "U80: the name in a sentence, without its slash, counts" 0 "files: ok" "Locked files: engine/ $(ASK 'Engine, and nothing else,')"
try "U80: a file inside the folder names it too" 0 "files: ok" "Locked files: engine/ $(ASK engine/a.ts)"
try "U80: the template's question is no question" 1 "under 'engine/'" "Locked files: engine/ | asked: \"<the question>\" $YES"
try "a yes for another rule is no yes" 1 "under 'engine/'" "Locked files: lib/kb/ $(ASK lib/kb/)"
try "the template's placeholder is no yes" 1 "under 'engine/'" "Locked files: engine/ | \"<the owner's words>\" | 2026-12-23 17:01"
try "a yes with no time is refused" 1 "under 'engine/'" 'Locked files: engine/ | "yes"'
put lib/kb/b.ts 'b2\n'; commit
try "two rules take two names" 1 "under 'lib/kb/'" "Locked files: engine/ $(ASK engine/)"
try "U80: two rules on one line, and a question about one, opens one" 1 "doesn't name 'lib/kb/'" "Locked files: engine/, lib/kb/ $(ASK engine/)"
try "one line can name both" 0 "files: ok" "- Locked files: \`engine/\`, lib/kb/ $(ASK 'engine/ and lib/kb/')"
# U107: a quick fix skips the reviews, except in a locked folder.
start; put engine/a.ts 'a9\n'; commit; OK="Locked files: engine/ $(ASK engine/)"; QF="Lane: quick fix\\n$OK"; NONE='Last fix: none, the pass asked for nothing'
try "U107: a quick fix in a locked folder with no Critic is refused" 1 "changes engine/a.ts, a locked file, still gets a fresh Critic" "$QF"
try "U107: in a host's own lane words too" 1 "still gets a fresh Critic" "Lane: cms, quick fix (one check)\\n$OK"
try "U107: with the Critic and the last fix it goes through" 0 "files: ok" "$QF\\nSteps run: Critic\\n$NONE"
try "U107: the Critic with no word on the last fix is refused" 1 "last fix:" "$QF\\nSteps run: Critic"
try "U107: nothing built is no way out" 1 "still gets a fresh Critic" "$QF\\nNothing built: only one small thing"
try "U107: the owner's word is" 0 "files: ok" "$QF\\nSkipped on the owner's word: \"skip the review\""
try "U107: another lane isn't asked here, its steps are asked elsewhere" 0 "files: ok" "Lane: logic\\n$OK"
start; put app/c.ts 'c9\n'; commit; try "U107: a quick fix outside the locked folders isn't asked" 0 "files: ok" "Lane: quick fix"
start; put .github/atelier/pr-files.sh 'echo\n'; commit; try "U107: refreshing the kit's own copies isn't asked" 0 "files: ok" "Lane: quick fix\\nLocked files: .github/atelier/ $(ASK .github/atelier/)"
start; g rm -q engine/a.ts; commit; try "a deleted locked file counts" 1 "engine/a.ts under 'engine/'"
start; g mv engine/a.ts app/a.ts; commit; try "a locked file moved away counts" 1 "engine/a.ts under 'engine/'"
start; put .claude/lane-rules.json '{"protected":[]}\n'; put engine/a.ts 'a3\n'; commit
try "dropping the rule in the same PR doesn't open it" 1 "engine/a.ts under 'engine/'"
try "the list of locks is locked too" 1 "under '.claude/lane-rules.json'" "Locked files: engine/ $(ASK engine/)"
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
try "a yes nobody can see is no yes" 1 "under 'engine/'" "<!--\\nLocked files: engine/ $(ASK engine/)\\n-->"
start; put .github/atelier/pr-files.sh 'echo\n'; commit; try "the check itself is locked" 1 "under '.github/atelier/'"
start; put app/c.ts 'c4\n'; commit; try "nothing built, with code in it, is refused" 1 "says 'Nothing built:', and this PR changes app/c.ts" "Nothing built: only a small thing"
start; put docs/a.md 'd\n'; put stories/x.stories.tsx 'd\n'; commit; try "nothing built holds for docs and stories" 0 "files: ok" "Nothing built: only a sketch"
g checkout -q main; put engine/late.ts 'l\n'; commit; g checkout -q pr; try "what main changed since is not this PR's" 0 "files: ok"
out=$(cd "$R" && bash "$G/pr-files.sh" "$B" 2>&1); code=$?
if [ $code -eq 2 ] && grep -Fq "not a merge commit" <<<"$out"; then echo "PASS pr-files/no base off a merge commit is never an ok"; pass=$((pass + 1)); else echo "FAIL pr-files/no merge: $code $out"; fail=$((fail + 1)); fi
start; put $S "$HEADS"; commit; mkdir -p "$ROOT/bin"; printf '#!/bin/sh\ncase "$*" in *sketch-check*) echo broken; exit 1 ;; esac\nexec %s "$@"\n' "$(command -v python3)" >"$ROOT/bin/python3"; chmod +x "$ROOT/bin/python3"
real=$PATH; PATH="$ROOT/bin:$PATH"; try "a sketch check that broke is never an ok" 2 "couldn't run"; PATH=$real
g checkout -q main; put .claude/lane-rules.json '{"protected":["lib/a,b/"]}\n'; put lib/a,b/x.ts 'x\n'; commit; start; put lib/a,b/x.ts 'y\n'; commit
try "a rule with a comma can be named" 0 "files: ok" "Locked files: lib/a,b/ $(ASK lib/a,b/)"

g checkout -q main; put .claude/lane-rules.json 'broken'; commit; start; put app/c.ts 'c3\n'; commit
try "a list of locks it can't read is never an ok" 2 "can't be read"
g checkout -q main; g rm -q .claude/lane-rules.json; commit; start; put engine/a.ts 'a4\n'; commit
try "a repo with no list has no locks" 0 "files: ok"
out=$(cd "$R" && bash "$G/pr-files.sh" "$B" nowhere 2>&1); code=$?
if [ $code -eq 2 ] && grep -Fq "can't find the base" <<<"$out"; then echo "PASS pr-files/no base is never an ok"; pass=$((pass + 1)); else echo "FAIL pr-files/no base: $code $out"; fail=$((fail + 1)); fi

# The repo's own lists (U82, U83, U85).
LISTS=1; F=docs/atelier-findings.md; OK='Finding: none, nothing bit here\nReversals: none'
BIT='a fixed bar hides the field. Instead: scroll it into view'; ROW='| 2026-12-24 10:00 | Built B, picked A | preview | an hour |'
g checkout -q main; put $F "# Atelier findings\n\n## Findings\n\n## Reversals\n\n| When | What flipped | Caught at | Cost |\n|---|---|---|---|\n\n## Known failures\n"; commit
start; put app/c.ts 'c9\n'; commit
FAST='This makes the browser check quicker.'
try "U95: a claimed speedup with no numbers is refused" 1 "speed: this PR says it makes something faster" "$OK\n\n$FAST"
try "U95: with both times and the runs it goes through" 0 "files: ok" "$OK\nSpeed: the browser check | before 14.2 min | after 7.5 min | its GitHub job, 5 runs each\n\n$FAST"
try "U95: one run of each is not enough" 1 "the middle one of three runs" "$OK\nSpeed: the browser check | before 14.2 min | after 7.5 min | its GitHub job, 1 runs\n\n$FAST"
try "U95: the template's line is not a number" 1 "speed: this line needs" "$OK\nSpeed: <what> | before <time> | after <time> | <how>\n\n$FAST"
try "U95: words about something else say so" 0 "files: ok" "$OK\nSpeed: none, the words are about typing\n\n$FAST"
try "U95: a PR that claims nothing isn't asked, as on Canon PR 134" 0 "files: ok" "$OK\n\n- A1: A second press, or another tab that was faster, never adds twice"
try "U85: no Finding line is refused" 1 "finding: no 'Finding:' line" "Reversals: none"
try "U85: nothing about reversals is refused" 1 "reversals: nothing says" "Finding: none, nothing bit here"
try "U85: a none with no reason is refused" 1 "a none needs its reason" "Finding: none\nReversals: none"
try "U85: both said goes through" 0 "files: ok" "$OK"
try "U85: a finding that isn't in the file is refused" 1 "these words aren't in a file in docs/atelier-findings/" "Finding: $BIT\nReversals: none"
try "U85: a reversal that isn't in the file is refused" 1 "this row isn't under ## Reversals" "Finding: none, nothing bit here\n\n## Reversals\n\n| When | What flipped | Caught at | Cost |\n|---|---|---|---|\n$ROW"
put $F "# Atelier findings\n\n## Findings\n\n- 2026-12-24, logic: $BIT\n\n## Reversals\n\n| When | What flipped | Caught at | Cost |\n|---|---|---|---|\n$ROW\n\n## Known failures\n"; commit
try "U85: with both in the file it goes through" 0 "files: ok" "Finding: $BIT\n\n## Reversals\n\n| When | What flipped | Caught at | Cost |\n|---|---|---|---|\n$ROW"
g checkout -q main; start; put docs/atelier-findings/feat-x.md "# Atelier findings: feat/x\n\n## Findings\n\n- 2026-12-28, logic: $BIT\n\n## Reversals\n\n| When | What flipped | Caught at | Cost |\n|---|---|---|---|\n$ROW\n"; commit
try "U116: with both in the branch's own file it goes through, the shared one untouched" 0 "files: ok" "Finding: $BIT\n\n## Reversals\n\n| When | What flipped | Caught at | Cost |\n|---|---|---|---|\n$ROW"
try "U116: words in no file are still refused" 1 "these words aren't in a file in docs/atelier-findings/" "Finding: nobody wrote this one down anywhere\nReversals: none"
g checkout -q main; start; put $F "# Atelier findings\n\n## Findings\n\n- 2026-12-24, logic: $BIT\n\n## Known failures\n"; put app/c.ts 'c9\n'; commit
PHONE='\n## Owed\n\n- A look on a real phone, in Safari\n  and with VoiceOver. Owner: Bernardo, this lane.'
try "U85: a check a person owes, in no list, is refused" 1 "try-it list: '- A look on a real phone" "$OK\n$PHONE"
try "U85: a line Claude owes asks for no list" 0 "files: ok" "$OK\n\n## Owed\n\n- A look on a real phone, mock run 2026-12-21: fine. Owner: Claude, this lane."
try "U85: a look another thread or lane owes asks for no list" 0 "files: ok" "$OK\n\n## Owed\n\n- Look at it on a real phone. Owner: Polish portfolio thread\n- Try it by hand. Owner: cms"
try "U85: a decision a person owes is no check" 0 "files: ok" "$OK\n\n## Owed\n\n- The plan for the next stretch. Owner: Bernardo, this lane."
put docs/eyeball-list.md '# Try it\n\n- Open /ask in Safari on a phone\n'; commit
try "U85: with a new line in the list it goes through, the portfolio's name for it too" 0 "files: ok" "$OK\n$PHONE"

CL='\n\n## Owed\n\n- A clause with three versions\n  lists only two on its page. Owner: Claude, this lane.'; ST=docs/atelier-status.md
stat() { put $ST "# Atelier status\n\n## Next\n\nThe next ticket.\n\n## Owed\n\n$1\n\n## Decisions\n\n$2\n\n## Splits\n"; commit; }
start; put app/c.ts 'c12\n'; commit
try "U105: a debt of Claude's with no status file is refused" 1 "owed: Claude owes '- A clause with three versions" "$OK$CL"
stat '- Another debt. Owner: Claude, this lane.' '- A clause with three versions lists only two on its page.'
try "U105: said under another heading isn't filed" 1 "owed: Claude owes" "$OK$CL"
stat '- A clause with three versions lists only\n  two on its page. Owner: Builder, this lane.'
try "U105: filed, whoever of ours it names and wherever it wraps, it goes through" 0 "files: ok" "$OK$CL"
try "U105: not filed, with a reason, goes through" 0 "files: ok" "$OK\n\n## Owed\n\n- The next two pages. Not filed: their own PRs are open today. Owner: the next build, this lane."
try "U105: not filed with no reason is refused" 1 "owed: Claude owes" "$OK\n\n## Owed\n\n- The next two pages. Not filed: later. Owner: Builder, this lane."
try "U105: a ticket's debt isn't asked" 0 "files: ok" "$OK\n\n## Owed\n\n- The next two pages. Owner: ticket S4, this lane."
g checkout -q main; put docs/atelier-try-it.md '# Try it\n\n- Old line, no reason\n'; commit
start; put docs/atelier-try-it.md '# Try it\n\n- Old line, no reason\n- Open the menu and look\n'; commit
try "U100: a new line that Claude could run is refused" 1 "doesn't say why it has to be the owner" "$OK"
put docs/atelier-try-it.md '# Try it\n\n- Open the menu and look. Needs: their eyes on the new color\n- Tap the plus on your iPhone\n\n## Done\n\n- [x] Old line, no reason, 2026-12-28\n'; commit
try "U100: with the reason it goes through, and a ticked line isn't asked" 0 "files: ok" "$OK"
g checkout -q main; g rm -q docs/atelier-try-it.md; commit

T='lib/__tests__/actions.test.ts'; EXC="\n\n## Floor\n\n- Could not test: \`$T\` read-only folder fails only in this container, it runs as root"
start; put app/c.ts 'c10\n'; commit
try "U83: a failure explained away and not written down is refused" 1 "$T fails and $F has no line for it" "$OK$EXC"
try "U83: an excuse that names no test is refused" 1 "doesn't name its file" "$OK\n\n## Floor\n\n- Tests: 1 failed, and it fails only in this container"
try "U83: a proof that a test fails without the fix is no excuse" 0 "files: ok" "$OK\n\n## Floor\n\n- Tests: \`$T\` fails without the fix and passes with it"
top="# Atelier findings\n\n## Findings\n\n## Known failures\n\n"
put $F "$top- $T read-only folder | 2026-12-25 #268\n"; commit; try "U83: written down the first time, it goes through" 0 "files: ok" "$OK$EXC"
g checkout -q main; put $F "$top- $T read-only folder | 2026-12-25 #268\n"; commit
start; put $F "$top- $T read-only folder | 2026-12-25 #268 | 2026-12-26 #271\n"; commit
try "U83: the second PR that explains it away is refused" 1 "was already written down (2026-12-25" "$OK$EXC"
try "U83: a short name for the same file is the same test" 1 "was already written down" "$OK\n\nKnown failure: actions.test.ts"
put $F "$top- $T read-only folder | 2026-12-25 #268 | left: \"fine, only the container\"\n"; commit
try "U83: the owner's words let it stand" 0 "files: ok" "$OK$EXC"
put $F "$top"; commit; try "U83: fixed, with its line taken out, it goes through" 0 "files: ok" "$OK"
g checkout -q main; put $F "$top- e2e/lock.e2e.ts images | 2026-12-24 #247 | 2026-12-26 #282\n"; commit
start; put app/c.ts 'c11\n'; commit
try "U82: a test down twice holds a new piece" 1 "e2e/lock.e2e.ts has failed 2 times now and then" "Lane: sketch first\n$OK"
try "U82: and lets a quick fix through" 0 "files: ok" "Lane: quick fix\n$OK"
put $F "$top"; commit; try "U82: the piece that takes its line out goes through" 0 "files: ok" "Lane: sketch first\n$OK"
real=$PATH; printf '#!/bin/sh\ncase "$*" in *pr-ledgers*) echo broken; exit 1 ;; esac\nexec %s "$@"\n' "$(PATH=${PATH#"$ROOT/bin:"} command -v python3)" >"$ROOT/bin/python3"
PATH="$ROOT/bin:$PATH"; try "a list reader that broke is never an ok" 2 "pr-ledgers.py couldn't run" "$OK"; PATH=$real

# U91: the same two scripts, on a draft, before the PR opens.
draft() { out=$(cd "$R" && bash "$G/pr-check.sh" "$@" 2>&1); code=$?; }
is() { if [ "$2" -eq "$3" ] && grep -Fq -- "$4" <<<"$out"; then echo "PASS pr-check/$1"; pass=$((pass + 1)); else echo "FAIL pr-check/$1: exit $2: $out"; fail=$((fail + 1)); fi; }
full="$G/tests/fixtures/pr-paperwork/full.md"; { cat "$full"; printf '\nFinding: none, nothing bit here\nReversals: none\n'; } | grep -v '^Finding: [^n]' >"$B"
start; put app/c.ts 'c12\n'; commit
printf 'nothing\n' >"$ROOT/bare.md"; draft "$ROOT/bare.md" main; is "a bare draft hears from both scripts" $code 1 "- lane: "; is "in one run" $code 1 "- finding: "
draft "$B" main; is "U113: a draft hears that it doesn't name the version its Critic read" $code 1 "doesn't say which version"
draft "$ROOT/none.md" main; is "no draft is never an ok" $code 2 "Accepts:"
draft "$B" nowhere; is "no base is never an ok" $code 2 "can't find the base"
g checkout -q main; put .github/published-content.json '{"published":["content/"]}\n'; put content/z.json '{}\n'; commit
start; put content/a.json '{}\n'; commit
draft "$B" main; is "U112: a host with a CMS hears about its published files too" $code 1 "content/a.json: added"
start; g rm -q .github/published-content.json; commit
draft "$B" main; is "U112: and about its list, when the PR deletes it" $code 1 "published-content.json: deleted"

echo "pr-files: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
