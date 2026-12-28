#!/bin/bash
# Tests for pr-steps.sh (U98), and for the lines it shares with pr-paperwork.sh: the last fix (U104)
# and what a cloud container can't check (U109). Prints PASS/FAIL lines for run.sh. No network.

unset CLAUDE_CODE_REMOTE GITHUB_ACTIONS   # both change what is said, so each case sets its own
G="$(cd "$(dirname "$0")/.." && pwd)"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
pass=0; fail=0
try() { # <name> <exit code> <text the output must hold> <body>
    printf '%b\n' "$4" >"$tmp/body.md"
    out=$(bash "$G/pr-steps.sh" "$tmp/body.md" 2>&1); code=$?
    if [ "$code" -eq "$2" ] && grep -Fq -- "$3" <<<"$out"; then echo "PASS pr-steps/$1"; pass=$((pass + 1)); else echo "FAIL pr-steps/$1: exit $code: $out"; fail=$((fail + 1)); fi
}
NONE='Last fix: none, the last pass asked for nothing'
RAN='Steps run: SPEC, gap test, Critic\nSteps not run: Builder, assumptions log. Why: built in one session\nGap test: 0 gaps'

try "a logic PR in the host's own words, with no steps lines, is refused" 1 "SPEC, gap test, Builder, assumptions log, Critic" 'Lane: site and cms, logic (the picker).'
try "a sketch first one too" 1 "sketch check" 'Lane: site, sketch first, with a cms-approved test wait'
try "heavy is read as heavy" 1 "renders, walk, Critic" 'Lane: site, sketch first, heavy'
try "a quick fix isn't asked, whatever else its line says" 0 "steps: ok" 'Lane: site, quick fix (no logic changed)'
try "both steps named goes through" 0 "steps: ok" "Lane: cms, logic\n$RAN\n$NONE"
try "a skipped Critic is refused" 1 "this one skipped: Critic" 'Lane: cms, logic\nSteps run: SPEC, gap test\nSteps not run: Builder, assumptions log, Critic. Why: it was a small one\nGap test: 0 gaps'
try "no lane at all is refused" 1 "no 'Lane:' line" 'A small thing'
try "steps nobody can see are no steps" 1 "nothing says which" "Lane: cms, logic\n<!--\n$RAN\n$NONE\n-->"
try "U104: a last fix nobody read is refused" 1 "last fix:" "Lane: cms, logic\n$RAN\nLast fix: not read again, it was small"
try "U104: saying nothing about it is refused" 1 "last fix:" "Lane: cms, logic\n$RAN"
try "U104: a none needs its reason" 1 "last fix:" "Lane: cms, logic\n$RAN\nLast fix: none"
try "U104: read by a fresh Critic goes through" 0 "steps: ok" "Lane: cms, logic\n$RAN\n- Last fix: read by a fresh Critic, it holds"
try "U104: the owner can let it stand" 0 "steps: ok" "Lane: cms, logic\n$RAN\nSkipped on the owner's word: \"leave that one\""

quiet() { # <name> <body>: goes through with no warning
    try "$1" 0 "steps: ok" "$2"
    if grep -q "arning" <<<"$out"; then echo "FAIL pr-steps/$1, and quietly: $out"; fail=$((fail + 1)); else echo "PASS pr-steps/$1, and quietly"; pass=$((pass + 1)); fi
}
L="Lane: cms, logic\n$RAN\n$NONE"
try "U97: no word on the test proof is a warning" 0 "Warning: nothing says whether a new test" "$L"
try "U97: and the PR still goes through" 0 "steps: ok" "$L"
quiet "U97: the counts" "$L\nTest proof: 4 tests, 3 went red, 1 stayed green.\n- Stayed green: no-sheet (\`a.test.ts\`), with this broken: it comes twice. The clock can't be reached from a test"
try "U97: one that stayed green says why" 0 "doesn't say why it can't notice" "$L\nTest proof: 1 tests, 0 went red, 1 stayed green.\n- Stayed green: no-sheet (\`a.test.ts\`), with this broken: it comes twice. <why it can't notice>"
quiet "U97: none, with its reason" "$L\nTest proof: none, no new test says refused, gone or not repeated"
quiet "U97: a quick fix is never asked" 'Lane: site, quick fix'
quiet "U97: a PR with nothing built neither" "Lane: cms, logic\nSteps run: SPEC\nSteps not run: gap test, Builder, assumptions log, Critic. Why: only a SPEC here\nNothing built: only a SPEC here"
GITHUB_ACTIONS=true try "U97: on GitHub it is a yellow note" 0 "::warning title=Test proof::" "$L"

SKETCH="Steps run: SPEC, gap test, renders, sketch check, Critic\nSteps not run: Builder, assumptions log. Why: built in one session\nGap test: 0 gaps\n$NONE"
HEAVY="Steps run: SPEC, gap test, renders, Critic\nSteps not run: Builder, assumptions log, walk. Why: a cloud build in one session\nGap test: 0 gaps\n$NONE"
try "U109: off the cloud nothing is asked" 0 "steps: ok" "Lane: sketch first\n$SKETCH"
export CLAUDE_CODE_REMOTE=true
try "U109: a sketch first PR from the cloud says what it couldn't check" 1 "Not checked in the cloud: motion check" "Lane: sketch first\n$SKETCH"
try "U109: with the line it goes through" 0 "steps: ok" "Lane: sketch first\n$SKETCH\nNot checked in the cloud: motion check"
try "U109: a build with no motion says that" 0 "steps: ok" "Lane: sketch first\n$SKETCH\nNot checked in the cloud: none, nothing here moves"
try "U109: heavy names the walk too" 1 "Not checked in the cloud: blind walk, motion check" "Lane: sketch first, heavy\n$HEAVY\nNot checked in the cloud: motion check"
try "U109: heavy with both goes through" 0 "steps: ok" "Lane: sketch first, heavy\n$HEAVY\nNot checked in the cloud: blind walk, motion check"
try "U109: a logic PR has neither check" 0 "steps: ok" "Lane: logic\n$RAN\n$NONE"
[ "$fail" -eq 0 ]
