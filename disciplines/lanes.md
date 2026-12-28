# Lanes

A build's lane says how much ceremony the work gets. Whoever runs the build command settles the lane first, with the user, and the PR says which one it was.

Lanes are for the Build for real track only. A Sketch has no lane: `~/.claude/atelier/disciplines/tracks.md` (U64).

## Which lane

| Lane | For | `--lane` | Line in the PR body |
|---|---|---|---|
| Quick fix | A bug, or a value the user already picked. Visual ones too | `quick-fix` | `Lane: quick fix` |
| Logic | Work with nothing new to look at: data, rules, plumbing | `logic` | `Lane: logic` |
| Sketch first | Anything new that a person will look at | `sketch-first` | `Lane: sketch first` |
| Sketch first, on its heavy setting | The same, when the piece carries risk | `sketch-first-heavy` | `Lane: sketch first, heavy` |

- Name the lane you would take and why, in one line, and wait for the answer. If the user's message already names a lane, take it and don't ask. With nobody to ask, take `sketch-first-heavy` when there is a SPEC, and stop when there is none.
- A quick fix never chooses a new behaviour. If the fix needs one chosen (what happens on a second click, where the panel opens), ship the fix without it and put that choice to the user as a pick of its own.
- Sketch first goes heavy when the user asks for it, when the sketch was a playable one or a promoted Sketch (`Kind: promoted`, `tracks.md`), or when the piece carries risk: it can lose someone's work, or many screens share it. It starts only after a sketch the user approved. If the SPEC says `Sketch: none` for something new and visible, say so and offer the sketch round before building.

## What each lane runs

| | Quick fix | Logic | Sketch first | Heavy |
|---|---|---|---|---|
| SPEC | none | short | short, with its states | short, with its states |
| Gap test, before the build opens | no | yes | yes | yes |
| Who builds | this session | Builder | Builder | Builder |
| Tests, recorded by `run-tests.sh` | yes | yes, they are the proof | yes | yes |
| The floor (below) | yes | yes | yes | yes |
| Assumptions log | no | yes | yes | yes |
| Renders and motion checks | no | no | yes | yes |
| Check against the sketch | no | no | yes | by the Critic |
| Walk | no | no | no | yes |
| Critic | no | code only | code only | full |

A short SPEC has every heading of the template. The parts that don't apply say so in the template's own words, such as `none, not data-driven` and `none, no motion`. A logic SPEC also says `Nothing visible: <reason>` above its states and `Sketch: none, <reason>`.

**The gap test (U65).** A fresh Builder reads everything a build reads and writes no code, only the questions it would have to guess at. The owner answers them before the build opens. The steps are in `~/.claude/atelier/disciplines/gap-test.md`.

**Quick fix.** Open the marker with the word `none` where the SPEC path goes. Read `~/.claude/atelier/conventions.md`, then make the fix yourself with the Write and Edit tools, on a branch. Show a bug before you fix it, as below. Add or change the test that would have caught it, or say why none can. Run the tests through the recorder, commit, and report what changed and what you could not test. Change nothing beside it.

**Logic.** Run the Builder, then the Critic on the diff alone: tell it this is a code-only review, and give it the SPEC path, the saved diff (`.atelier/branch.diff`, without it the Critic refuses) and the line `not walked: logic lane, the tests are the proof`. Check its critique with `--code-only` added to the usual command. The three-pass cap holds.

**Sketch first.** Run the Builder. Then do the one check yourself: open the pick's stills in the SPEC's `Sketch:` folder beside the renders of the same states, and write down every difference in structure, order or behaviour. One the SPEC asks for is fine. Any other goes back to the Builder, at most twice. Report it as `Sketch check: matches <folder>` or `Sketch check: <what still differs>`, and carry that line into the PR body. Run the Critic on the diff alone, as in the logic lane, with `not walked: sketch first lane, the sketch check judged the look`. Then put the pick beside the page for the owner, as below.

**Heavy.** Every step of the build command, as written there.

**Say what ran (U66).** In every lane but a quick fix, also without the build command, two lines name each step once:

- Logic: SPEC, gap test, Builder, assumptions log, Critic
- Sketch first: the same, with renders and sketch check
- Heavy: the same, with renders and walk

`Steps run: SPEC, gap test, Critic`
`Steps not run: Builder, assumptions log. Why: built directly in one session`
`Gap test: 3 gaps, 3 answered`

All ran: `Steps not run: none`. The log goes in the body (U76): `Assumptions: 1 logged`, then `- A1: <choice>`.

**Two are never skipped (U69):** the gap test and the Critic, also when a session builds directly. A fresh agent each, given `gap-test.md` and `agents/critic.md`. The check refuses a PR without them, unless it says `Nothing built: <reason>` (only a sketch, a SPEC or docs) or `Skipped on the owner's word: "<their words>"`.

**A second reader (U104, U107, U109).** The Critic's last fix and a quick fix in a locked folder get one, and a cloud build names the checks it dropped. Read `~/.claude/atelier/disciplines/second-reader.md` before the PR: it has their lines.

**Read off the files (U70), in every lane.** A locked file that changed, by script or by hand, needs the owner's yes in the PR body: `Locked files: <rule, rule> | asked: "<the question>" | "<their words>" | <yyyy-mm-dd hh:mm>`. The question names each rule (U80): a yes to something else opens no file. A new sketch folder names the real components it is drawn from, or says `none, everything is new`.

### The pick beside the page (U58)

In both sketch first lanes, once the last pass is committed, run `~/.claude/atelier/guardrails/sketch-pair.sh make <sketch folder> <still> <render png>`, show the owner both pictures, and commit `built.png`. The PR body carries them under `## Sketch beside build`, printed by `sketch-pair.sh show <commit>`, with two lines:

- `Changed since the pick:` what a person would notice, colour, line weight, size and density included, even when the sketch was `structure only`. A SPEC that asked for the change doesn't take it off this line.
- `Rough walk:` only when the blind walk hit a dead end, was unsure twice or went back twice, with where it struggled. A task that got done in the end was still hard to do.

### Show the bug first

A bug is anything wrong now: a review comment, a failing walk, a "this looks off". In every lane, and while a PR is open, it is shown before it is fixed, and the fix has to flip that proof. Name it, and before the first edit run one of these as the only command on the line:

- Logic: write the test that fails, then `~/.claude/atelier/guardrails/fix-proof.sh before <name> test <command>`.
- Anything you can see: render the bad state, then `fix-proof.sh before <name> shot <the .png> <what is wrong>`. Pick the one shot that shows it best.
- What only a reader can judge, such as a wrong word in a comment: `fix-proof.sh before <name> line <file> <the text>`. Never use it for something a test or a shot can show.

After the fix, render the same plan again if it was a shot, and run `fix-proof.sh after <name>`. It names any other shot that changed: look at each one. Commit the two pictures it leaves in `docs/fixes/<name>/` with the fix. Then run all the tests, last. `fix-proof.sh show <commit>`, once that commit is pushed, prints the before and after for the PR body or the reply. Paste it unchanged. A value the user picked is not a bug.

## The floor

Every lane stands on the same floor, quick fixes included. No build is called ready until it holds.

**Before the marker opens**, name two commands from the host's `package.json`, its CI file or its README, and say them back: the gate e2e (the browser tests CI gates a merge on) and the production-mode build. If you can't find one, ask. With no answer and no reason, don't start.

**When the work is done and committed**, run each through the recorder, as the only command on the line:

`~/.claude/atelier/guardrails/run-tests.sh --as e2e <command>`
`~/.claude/atelier/guardrails/run-tests.sh --as build <command>`

Run the e2e against the production build where the host can. If it needs a server nobody has started, ask for one. Then write `.atelier/floor.md` with the Write tool, all six lines, and run `~/.claude/atelier/guardrails/floor-check.sh` as the only command on the line. On exit 1, fix what it names. Report the build as ready only after `floor: ok`.

```
## Floor

- Gate e2e: `npm run test:e2e` passed
- Production build: `npm run build` passed
- Throwaway content: the proof ran on a page made for it and deleted after
- Sketch: matches docs/sketches/edit-bar
- Carry: none, only site files changed
- Could not test: the keyboard on a real phone
```

- A line that doesn't apply says `none, <reason>` in three words or more. `Could not test:` may say `nothing, <reason>`.
- **Throwaway content.** A proof never edits, publishes or deletes content somebody uses. Make your own, prove it there, and remove it.
- **Sketch.** When the SPEC names a sketch, compare the build with it and say what you found. `none` is refused. In a quick fix on a surface that has a sketch under `docs/sketches/`, check that the fix didn't move away from it.
- **Could not test** is what a reader would otherwise assume you did. An emulator is not a phone.
- A commit after a recorded run makes it stale, so run it again.
- **A check that never ran is said so (U60).** Before you ask for a merge, run `~/.claude/atelier/guardrails/never-ran.sh <owner/repo> <head commit>` when a GitHub check is red or cancelled. What it lists as `never ran` got no machine from GitHub, so nothing was tested. Write it on the `Could not test` line in those words, with where the same tests did run: `Could not test: Safari on GitHub never ran, no machine was free. The same tests passed on the owner's Mac`. One more try is enough. The merge may go ahead on the owner's yes, and the host's nightly job asks for it again.

## The carry

Work with two halves in two lanes, such as a site page and the cms field that feeds it, goes in one PR.

Say it before you start: which other lane, and which of its files. Put those files through the open PR check too. Before the PR opens, run the other lane's own gate through the recorder, `run-tests.sh --as carry <command>`, and write `- Carry: <the other lane>, \`<command>\` passed`. A carry opens no protected path: that still takes the user's yes in the SPEC.

## What was found

Every lane leaves what it learned, quick fixes included. The PR body carries a line under its lane:

`Finding: a fixed bar hides the focused field on a phone. Instead: scroll the field into view when it takes focus.`

- Write what bit and what to do instead, for somebody who wasn't there. A bug's cause is a finding. "Fixed the bar" is not.
- With nothing to report: `Finding: none, <reason>`, three words or more. Never make one up.
- **The same words go in `docs/atelier-findings.md` in the host repo**, in the same PR, as `- <yyyy-mm-dd>, <lane>: <the words>`. Start the file from `~/.claude/atelier/templates/atelier-findings.md`. Commit it by name. The PR gate blocks a finding that isn't in the committed file, and the commit leaves the recorded tests good.
- **The next build reads the file before it starts**, and names the lines that touch its work.
- Delete a line in the PR that makes its trap impossible.
- The one owner rule below doesn't cover this file or the status files. On a conflict, keep both sides.
- **Lessons reach Atelier through the audit, never through the owner (U53).** Each audit reads this file and carries every line marked `Kept by the owner` into Atelier's `failures/` pages, with a `Source:` tag, and asks nobody twice (U61). It ends with one card that lists the findings nobody marked and asks the owner which to keep (U59). So the host never writes an Owed line that asks the owner to take a lesson to Atelier: the status check refuses one.

**A test that fails now and then, or that you can't make pass (U82, U83),** goes there once, under `## Known failures`: `- <test file> <its name> | <yyyy-mm-dd> #<PR>`. The second time, add the date, and fixing it comes before the next feature. A rerun until green is no fix. Only the owner lets one stand: `| left: "<their words>"`.

## What flipped

When a call that was made gets reversed (a pick, a layout, a rule, a scope), log it as one row:

```
## Reversals

| When | What flipped | Caught at | Cost |
|---|---|---|---|
| 2026-12-16 10:48 | Photo layout: built B, the owner picked A, centred | preview, before merge | 2 minutes of CSS |
```

- **What flipped** names both sides. **Caught at** says where (sketch, build, preview, review), before or after the merge. **Cost** is time or rework, and `none` is an answer.
- A bug isn't a reversal. Neither is a pick between options nobody had built or promised yet. Your own flipped recommendation is.
- With none, the body says `Reversals: none`.
- The row goes in the PR body and, word for word, under `## Reversals` in `docs/atelier-findings.md`. The PR gate checks the two match.
- **At the end of a working day**, a thread's last message carries the same table for everything that flipped that day, or the line `Nothing flipped today.`

## What is owed

Every line under `## Owed`, in a PR body and in a status file, holds one debt and ends with who owes it and where:

`- "42 rows": the seeded table lands with the next ticket. Owner: Bernardo, this lane.`
`- The quote's attribution becomes an inline field. Owner: the next cms build, cms lane.`

- **The owner** is a person, a ticket or a named build. "Someone" and "TBD" are refused. If you don't know, ask.
- **The lane** here is a part of the project with its own window, such as site or cms, not one of the three above. Write `this lane` for the one you are in, also in a project with no such parts.
- **A debt addressed to another lane goes in that lane's status file**, word for word, in the same PR. The file is the one titled `# Atelier status, <lane> lane`. If there is none, write `docs/atelier-status-<lane>.md` from the template. That lane's next build reads it at preflight.
- **A proof tool's own failure is never owed by a person** (U56). When a walk stops at preflight, or a render or film was rate limited, the line is in `.atelier/tool-bugs.md` and goes to the Atelier build thread as an Atelier bug.

Two debts are owed by default, and the PR gate blocks a body that leaves one out. They don't hold the merge, they keep the green honest:

- **A promise checked only on a fake.** A SPEC promise whose every `Check:` says `against: fake` gets its hand check, the promise word for word:
  `- "a return can never be lost": only checked against a fake, so close one on the live desk. Owner: Bernardo, this lane.`
- **Touch.** A PR that changes how touch works owes a real phone. An emulator is a preview, so a green one never means tested on a phone:
  `- Touch on a real phone: open the bar with a thumb on the preview. against: preview. Owner: Bernardo, this lane.`
  Once a person says they tried it, the line goes under `Done when, proven` instead, with who, the device and `against: real` at the end. Never write that line on your own word.

### A budget for the owed list (U55)

- **Only three kinds go to a person:** a real phone, by ear, and real time (a clock, a limit that lifts, a day that turns). The line says which, in those words. The PR gate refuses a person-owned check that names none of them.
- **Everything else is Claude's.** Run it, signed in on mock mode when it needs an account, and log the result in the line: `- "a return can never be lost": only checked against a fake, so I closed one signed in, mock run 2026-12-21: the rental stayed on the list. Owner: Claude, this lane.` The gate refuses a Claude-owned check with no `mock run <date>: <what you saw>`.
- **One batch per stretch**, and until then a line in the host's `docs/atelier-try-it.md`: `disciplines/try-it.md` (U85, U100).
- **What Claude owes** is in the status file too, or says `Not filed: <why>` (U105).
- **Focus first.** A focus bug the Builder owes (an Owed line in the status file that names focus, owned by the Builder or Claude) holds the next new piece: `session-open.sh` refuses a sketch-first lane until it is cleared, in a quick fix or a logic build.

### A hand check is run first (U42)

A hand check handed to the owner is run once by Claude before it is handed over, in the owner's browser: through the Mac session, or computer use where there is one. So the PR body carries a `## Hand check` section:

```
## Hand check

Run first: Claude, 2026-12-19 20:10, in Bernardo's browser
Start: signed out, in a fresh window
1. [Tab A] Open /ask and sign in.
2. [Tab B] Open /ask again, and see the limit banner.
```

- **Run first:** who ran it and when. Never write it before the run.
- **Start:** the state it starts from. Sign-in steps always start signed out.
- **Each step names its tab.**

The PR gate refuses an `## Owed` line that hands the owner a check (the two defaults above, or anything to do by hand) when the section is missing or any of the three is. The owner still does the final look, and the Owed line stays until they have.

## One owner per file

Before the marker opens, list the files the work will touch (from the SPEC, or by finding the component) and run this from the host repo, alone on the line:

`~/.claude/atelier/guardrails/open-pr-check.sh <path> <path> ...`

A folder counts as every file in it. Exit 1: an open PR already touches one. The first open PR owns that file until it merges. Stop, show the user what it printed, and offer to take the ask there. Build here only if they say so. Say which PRs weren't checked. Run it again on the files that really changed before you report.

A host's own rule about who may edit what names the setup it was written for, and ends with it (U86).

## When an ask outgrows its lane

Stop as soon as you see it, before the next edit. Say which lane it needs now and what made it grow: a behaviour to choose, a new thing to look at, a risk nobody saw. Go on only on the user's yes. Then do what the new lane asks for first (the pick, the sketch, the SPEC), and open the marker again with the new lane. A build only moves up this way. The script refuses a lighter lane, because work already under way would shed its checks. The PR names the lane it ended in.

## Closing

Before a PR opens, `bash .github/atelier/pr-check.sh <body file>` in the host says what GitHub would refuse (U91).

The wrap command closes every lane, and takes the marker's `lane` from `.atelier/session.json`.

- Quick fix: straight to the pull request. No critique, no verdicts, no learning proposals, so its `Finding:` line is the only place its lesson is kept. The status file changes only when something is owed.
- The other lanes: all the steps.

A marker with no lane is a build opened before lanes existed, or a diverge option. It runs everything the heavy setting runs.
