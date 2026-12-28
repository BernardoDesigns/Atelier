# Can this test fail?

A smoke alarm is tested with smoke. A new test that says something doesn't happen passes just as well when it looks in the wrong place, so before the build is called ready, the thing it guards is broken once and the test has to notice (U97).

On the first replay, 132 new tests from ten builds, 129 noticed. The three that didn't all said something was refused, gone or not repeated: one handed over a sample that was unreadable for another reason, one looked after the thing had already left, one read the source for a name. So only that kind is tried.

## When, and which tests

In the logic and sketch first lanes, once the last pass is committed and before the floor. Never in a quick fix, a Sketch or diverge mode. A frozen walk is skipped: it was already tried on a planted break.

From the tests this build added or changed, take each one that says something is refused, blocked, hidden, removed, gone, or doesn't happen again. Go by what the test claims, not by its name alone. None: skip to "What the PR says".

## The step

For the session that runs the build. Run each script from the host repo's root, as the only command on its line, and change nothing else while a break is in.

1. For each test: `~/.claude/atelier/guardrails/test-proof.sh start <name> <test file> <command that runs this test>`. A test that leans on the ones before it runs with its whole file. A browser test's command has to build the code again, or it runs on the old one.
2. Give all of them to one fresh `builder` subagent, never the one that wrote the tests, one test at a time, with each name, test file and command, and these words: `This is not a build: no SPEC, no marker, no commit. For each test, read the code it guards and break what it claims, in one line of one file that isn't a test: flip a condition, drop a line or change a value, so that the code still loads. Then run test-proof.sh broken <name> <file> <what you broke>, which runs the test and puts the file back. Read the log it names: a red has to be about what the test checks. Look for the break a person would notice, not the one the test is sure to catch. Hand back what each run printed.`
3. A break that changed nothing a person could see, because another line does the same job, wasn't a fair one. Start that test again, with a new break.
4. A test that stayed green is a finding. The Builder makes it stronger and the step runs again on it: hand over a sample that is good in every other way, watch the whole time instead of looking at the end, make the gesture instead of reading the source. Or the PR says why it can't notice.
5. `git status` is as it was before. The script puts each file back and says so loudly if it can't.

It warns and never blocks: a test that stays green doesn't hold the build or the merge.

## What the PR says

`test-proof.sh show` prints it, under `Last fix:`. Fill in the reason on each line that stayed green.

```
Test proof: 4 tests, 3 went red, 1 stayed green.
- Stayed green: no-second-sheet (`e2e/entry.e2e.ts`), with this broken: the sheet comes down twice. <why it can't notice>
```

With no such test: `Test proof: none, no new test says refused, gone or not repeated`. A PR without the line gets a warning from `pr-steps.sh`, and still passes.
