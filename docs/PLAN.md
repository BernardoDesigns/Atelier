# Atelier plan

Planned changes that need a design before any rule or code. Each entry says what it is, why, the design, how we'd know it worked, and its status. A rule or a fix with no open design question skips this file and goes straight to a PR.

## P1. A project status file written by `/wrap`

**Status:** built in `feat/wrap-status-tend-note`, approved 2026-12-06 (Canon rehearsal R5, item 2). Waiting on the Done when below.

**Why.** Between sessions, the state of a project lived in a status file outside any repo. It fell behind GitHub three times in one rehearsal (Canon findings 1, 6 and 18), and a ticket split lived only in an agent's memory (finding 7). The session that merges or wraps never wrote it, so the next gate always found it stale.

**The design.**

- `/wrap` writes `docs/atelier-status.md` in the host repo during step 5, before the PR is created, and commits it on the build branch by name. It lands on `main` when the owner merges the PR, so the merge carries the status, and nothing has to be updated afterwards.
- It holds only what GitHub can't tell you. Four sections, in this order, at most 40 lines in all:
  - `## Next`: one line, the next ticket or step and who moves.
  - `## Owed`: one line per item another ticket owes, taken from this PR's Deferred section and the ones still open from the previous file, each naming the ticket it's owed to.
  - `## Decisions`: one dated line per owner call made in this session that outlives the PR (a split, a scope cut, an exception), newest last. Older lines stay.
  - `## Splits`: one line per ticket split, with what each half carries and its estimate. A split decided in a session goes here the same day.
- **It never holds a commit hash, a PR's state or a branch head.** `/wrap` runs before the merge, so any of those would be stale the moment the owner merges. Whoever needs heads or PR states reads them from GitHub at that moment.
- A check, `guardrails/status-check.sh`, rejects the file when it has a run of 7 or more hex characters with at least one digit and at least one a-f letter (so "defaced" and a date like 2026-12-06 pass), a PR-state phrase (`#12 merged`, `#12 is open`, `open PR`, `PR #12 is`, `head is`, `branch head`; the bare word "merged", as in "merged the two tickets", passes), more than 40 lines, a missing or out-of-order section, or a `## Next` that isn't one line. It runs before the commit, and a failing file is fixed, never committed.
- The commit that carries the file ships nothing, so the definition-of-done checks don't count it when they ask whether the tests or the walk ran after the last commit.
- Readers: `/build`'s preflight and the spec interview's homework read the file when it exists and say back its `Next` and `Owed` lines. A ticket that depends on something under `Owed` is flagged before work starts (finding 1).
- A project with no file is fine: the first `/wrap` creates it.

**Done when.** After the next `/wrap` in a host project, the build PR's diff adds or updates `docs/atelier-status.md` with a `## Next` line and no 7-character hex string, and the gate that follows logs no status correction.

## P2. What the system answers without its designer (U65)

**Status:** built 2026-12-23, waiting on the Done when below. Three things differ from the design: the rule and trap ledgers have a ceiling per item, because they grow with each lesson the owner keeps; the contract check covers the parts of the host's folder that two or more files use; and C107 stays an approved rule, whose removal half the script checks. Build for real only, confirmed by the owner on 2026-12-23 ("yes" to "1 and 2 being Build for real only"). Effort: gap test M, contracts M, agent file checks S.

**Why.** Article #132 ("Design system to code with Claude Code: what 563 commits taught me"): a design system is only as complete as the questions it can answer without its designer. Atelier already answers a lot of them: the three behavior lines for toasts, sheets and dialogs (U50), the per-part Figma compare (U52), the host file, protected paths, and the rule for adding a prop (C71). Three holes are left. The Builder still finds its open questions while it builds, so they land in `.atelier/assumptions.md` as guesses the owner reads after the fact. A shared component can lose a prop, slot or variant with nobody asked, because C71 only covers adding one. And the agent files have no ceiling: `critic.md` is 39,158 bytes and `spec-writing.md` 42,882, the two biggest files Atelier loads.

**Not in scope.** The Sketch track. A Sketch has no SPEC and never lands on a host's main, so neither part 1 nor part 2 applies to it. Part 3 checks the agent files themselves, so it covers the files both tracks load.

### 1. The gap test

- **When.** After the SPEC is written and before `/build` opens the session, on the logic and sketch first lanes. The quick fix lane has no SPEC and skips it. The best moment is the rebuild of a promoted Sketch: the Sketch answered its questions by guessing in throwaway code, and the rebuild is where those guesses should come back as questions.
- **Who.** A fresh Builder in dry run: same agent file, one extra instruction, no code. It reads the SPEC, `docs/atelier-host.md`, the frames its `- Frames:` list names for this build, the picked sketch when the SPEC has a `Sketch:` line, and the conventions. It writes nothing but its list. The session open script checks `git status` before and after and refuses a dry run that changed a file.
- **What counts as a gap.** A question the Builder would have to answer by guessing, where a wrong guess would show on the page or mean redoing work: a state the SPEC and the frames don't draw, a part the host file doesn't list, a token the direction doesn't give, a behavior with no line. A choice nobody would notice still goes to the assumptions log as today, so the list stays short.
- **Where it's recorded.** One block in the SPEC, under the title and above the first `##` heading, beside the `Status:` and `Replaces:` lines:

  ```
  Gaps: 3, 3 answered
  - Gap 1: What does the empty list say? | answer: "Nothing here yet" | Bernardo, 2026-12-24 09:10
  - Gap 2: Does the sheet close on a swipe down on desktop? | answer: no, phones only | Bernardo, 2026-12-24 09:10
  - Gap 3: Which icon for "archived"? | answer: your picks, shown the full list | Bernardo, 2026-12-24 09:11
  ```

  "your picks" works here as everywhere else, only right after the full list was shown, and it's recorded with his words and the time.
- **Ready for Development.** `Gaps: 0`, or every gap with an answer from the owner, means the SPEC is ready, and the session open script says `Ready for Development` and opens the build. Any gap without an answer refuses the build, with an `Accepts:` line naming the gap. An answer that changes the SPEC goes into the SPEC as well, so the Builder never has to read the gap list to know what to build.
- **Too many gaps.** More than 10 means the SPEC isn't done. The dry run hands back to `/spec` instead of asking 11 questions.
- **Where it lands.** `agents/builder.md` (a dry run section), `commands/build.md` (the step before session open), `guardrails/session-open.sh` (the refusal and the no-files-changed check), `templates/SPEC.md` (the block), `disciplines/lanes.md` (which lanes run it).
- **Rivals row.** Mechanism: the dry run before the build. Plain version: the Builder logs its guesses in `.atelier/assumptions.md` as it goes, as today. Compared on: how many assumption entries (`A1`, `A2`...) the build's log ends with, leaving out warning lines and "noticed and not done" lines. Baseline: the same count on the last five Canon build logs. Cost: one extra Builder call with no code, and one round of questions to the owner. It wins only if the logs get shorter and the owner's question round stays under about 5 minutes.

### 2. Components are contracts

- **The rule (C107).** On a shared component (a `components/ui` file, or the folder the host file's `- Wrappers:` line names), removing or renaming a prop, a slot or a variant needs the owner's yes before the change, and the PR names it in one line: `Contract change: <component> drops <prop> | "<his words>" | <yyyy-mm-dd hh:mm>`. One shared component contract change per PR. Adding a prop stays under C71's four conditions.
- **The trap (F126).** Name: Patching the app around the system. Trap: a shared component is wrong, and the build fixes it in the app, with an override, a wrapper of a wrapper or a one-off class, so the next screen hits the same bug. Instead: fix it in the host's own design system first, in its own PR when it's a contract change. When an app patch can't wait, log it in the PR under `## Owed` with an owner, naming the system fix it's waiting for. Source: article #132 (plan U65). Status: approved when it lands, since it's the owner's own rule (2026-12-23).
- **Not for vendor systems.** A host whose `- Kind: package` design system is someone else's (Carbon, Mantine, MUI) can't change the package. The rule and the trap cover the host's own wrappers around it, never the package. A host with `- Kind: none` has nothing shared to protect.
- **A script instead of a rule, if it holds.** `guardrails/contract-check.sh` compares the shared component files between the branch's base and its head: each exported component's props, its named slots, and its variant keys and values (cva `variants`, or a union type on a `variant`/`size` prop). A name that's gone and not in a `Contract change:` line in the PR body fails the check, and so does a second component's contract change in the same PR. It reads the props through the TypeScript compiler the host already has, not with a regex. If it reads the props of the portfolio's and Canon's shared parts right with nothing missed, the removal half of C107 retires into it the way traps retire (`Status: retired`, a `Check:` line). If it misses one, C107 stays a rule that the Critic checks, and the script waits.
- **Where it lands.** `conventions.md` (C107), `failures/design-system.md` and `failures.md` (F126), `guardrails/contract-check.sh` with its tests, `guardrails/pr-paperwork.sh` (the `Contract change:` line), `agents/critic.md` (one line, only while the check isn't there).
- **Rivals row.** Mechanism: the contract check on shared components. Plain version: C71 plus the Critic reading the diff. Result to look for: a removed or renamed prop that would have reached main. Cost: one script run per PR, a second or two.

### 3. Two light checks on the agent files, for both tracks

- **Which files.** Everything an agent or command loads: `agents/*.md`, `disciplines/*.md`, `commands/*.md`, `skills/*/SKILL.md`, `global/CLAUDE.md`, `conventions.md`, `failures.md` and `failures/*.md`.
- **A size budget.** `tests/agent-files/budget.json` holds one ceiling per file, in bytes, starting at today's size. A file that grows past its ceiling fails `tests/agent-files/check.sh`. A PR that trims a file lowers its ceiling in the same change, so the budget only ever goes down; raising one needs the owner's yes, named in the PR like a contract change. A new file starts at its own size. The first trims are `agents/critic.md` (39,158 bytes) and `disciplines/spec-writing.md` (42,882), to about 30,000 each, by moving material into parts that load only when a build needs them, as U48 did with `size.md`. A trim PR lists every rule it moved, kept or cut, with a reason for each cut, so a trim never loses a rule quietly.
- **A shouting lint.** The same check flags a shouted word outside backticks, code blocks and quotes: MUST, NEVER, ALWAYS, CRITICAL, IMPORTANT, REQUIRED, ONLY, INSTEAD, BEFORE, DO NOT, NOT. Acronyms (SPEC, PR, CI, HTML) aren't on the list, so they pass. Today it would flag 6 words in 4 files (`agents/builder.md`: INSTEAD, ONLY, BEFORE; `skills/setup-audit/SKILL.md`: MUST; `commands/eames.md` and `commands/rand.md`: one NOT each), so it lands as a guard with a one-line fix per file, not a cleanup.
- **Where it lands.** `tests/agent-files/check.sh`, `budget.json`, the test runner and CI, and the two trims as their own PRs.
- **Rivals row.** Mechanism: the budget and the lint. Plain version: trim by hand when a file feels long. Cost: a few milliseconds per run, and one number to change per trim.

**Done when.**

- A promoted Sketch rebuild or a sketch first build runs the gap test, its SPEC carries a `Gaps:` line, and its assumptions log is shorter than the five-build Canon baseline. Until then the Rivals row says not tested.
- A planted PR that drops a prop from a shared component fails the contract check, and the same PR with a `Contract change:` line passes. On a vendor host, a change inside the package's folder is never flagged.
- `tests/agent-files/check.sh` passes on main, `critic.md` and `spec-writing.md` sit at or under their new ceilings, and the lint finds nothing.

## P3. Walk the house before a sketch is picked (U72)

**Status:** built 2026-12-24 on the owner's word ("Once 259 is green build it", 00:20 ET), waiting on the Done when below. One thing differs from the design: the record's own check passes an older record with no walk, and a host's CI holds new sketch folders to it through `sketch-check.py --new`, so the rule bites on new work only. The design itself was approved at 00:13 ET. Not timed to any one host: Canon's front door is the worked example below, and the first real run can be whatever new surface comes next. Effort: S for the discipline and the template, S for the sketch check.

**Why.** Atelier inspects every room and never walks the house. Each piece gets its states: the SPEC's five (default, empty, least room, selected, shortest content), the gap test's questions, Rand's prompts on button states and long headlines, Eames's possible, meaningful and reachable check. Two questions are asked by nobody, and both come before the sketch, where an answer is cheapest:

- **How does the whole view live?** The sketch round asks where a person arrives from (`Arrives from:`), and says itself that a playable sketch "says nothing about the empty, crowded or failed state". Nothing asks how a view grows from empty to its first item to crowded to broken, and what the person can do next at each stop. So the options on a sheet differ in layout but all assume the happy middle, and the SPEC's `empty` state is the empty state of each piece, not of the view.
- **What is each part's job across the product?** C71 and C107 guard a component's props. Nothing asks what a part is for, where else it will live, or what it must never do, so a part grows a second job on its second screen and nobody chose it.

For a view whose empty state is the product (a demo that starts with nothing, a first-run screen, an inbox), the first question is the whole design.

**Not in scope.** A quick fix, and logic with nothing to see. Both never had a sketch, so they never walk.

### 1. The walk: two short blocks, written before anything is drawn

Eames runs it for product views, Rand for brand surfaces (a landing page, an email, a campaign page). It sits in the sketch round right after the `User:` and `Arrives from:` lines and before the five inputs, and on the Sketch track with one working sketch, before the first line of code. It's a conversation like the rest of the round: say back what the session knows, ask only what's missing, one question at a time, each with a `Recommended:` line. The owner's time: about 5 minutes for a new view, less for a change.

**Life: the view from its first visit to its worst day.** Six stops, always these six, in this order. Each line says what the person sees, what they can do next, and how they should feel there (Eames's emotional register, one word or a short phrase):

```
## Life
- Arrive: <what is there before they do anything> | next: <what they can do> | feels: <word>
- Empty: <the view with nothing in it yet, or "same as Arrive"> | next: ... | feels: ...
- First: <the moment the first thing lands: the first success> | next: ... | feels: ...
- Crowded: <the view at the real "many", with the number> | next: ... | feels: ...
- Broken: <each way it fails, split by semicolons> | next: ... | feels: ...
- Return: <coming back later: what is kept, what is gone> | next: ... | feels: ...
```

- **No dead ends.** Every stop has a `next:`. `next: nothing` is refused, because a stop with no way forward and no way out is the bug this step exists to catch. The way out counts as a next.
- **A stop that can't happen says why.** `- Return | does not happen: <reason, three words or more>`, on the owner's yes. Same shape as the SPEC's `does not apply`.
- **Crowded carries a number.** The real "many", from the owner, never from the size of a seed file (the spec interview's rule, moved earlier). Unknown is allowed here as `Crowded: many = unknown, asked in the SPEC`.
- **Broken lists the real failures, not "error".** A file it can't read, a network drop, a model with no answer, a limit hit. One stop, as many failures as it has.
- **Rand's version** reads the stops for a brand surface: Empty is the page before its images or content arrive, First is the hero loaded, Crowded is the longest headline and the most cards, Broken is a missing image or an email client that strips styles. Same six names, so one check reads both.

**Jobs: what each part is for, here and elsewhere.** One line per new or changed part on the view. Parts that already exist and don't change their job are left out.

```
## Jobs
- <part> | job: <one verb phrase> | also on: <other views it lives on or will, or "this view only"> | never: <what it must never do>
```

- **One job.** A part whose job needs "and" gets a question: split it, or say which job wins.
- **Also on is a promise to the system.** A part that will live on a second view is designed for both now, or the sheet says `also on: <view>, designed later` so the second view starts from a question, not a surprise. This is Eames's "Systems over one-offs" put on a line.
- **A part that already exists with a different job** is named and asked about before anything is drawn: reuse it as it is, change its job (a contract change, C107), or make a new part.

### 2. What the walk changes downstream

- **The sheet.** Each option's first frame is still the arrival. Each option also draws the one stop the walk marked hardest (`Hardest: <stop>, because <reason>` under the Life block), so the owner picks between options on the day they're most likely to fail, not only on the happy middle. Options may disagree about how they handle a stop; that's a structure difference and counts as an option.
- **The pick.** The picked option's folder gets a still for every stop that happens (six at most), before the SPEC is written. A stop the sketch fakes says so on a `Faked:` line, as the Sketch track already does.
- **The SPEC.** The homework reads `## Life` and says back each stop as a state it maps to (`Found: Broken → error, upload-refused (docs/sketches/<surface>/sketch.md)`), so the stops become states without being asked twice. The five visible states stay: they're per piece, the walk is per view.
- **The gap test.** A stop with no still and no SPEC line is a gap, and so is a `Jobs` line whose `also on:` view the host file doesn't know.
- **The Sketch track.** The same two blocks, in the hand-over, above the `Faked:` lines. Its small floor adds one check: the sketch opens empty (the `Empty` stop) without a red line in the console.

### 3. Where it lands

- `disciplines/walk-the-house.md` (new, about 3 KB): the two blocks, the rules above, and Rand's reading of the stops.
- `disciplines/sketch-round.md`: one paragraph after "Who, and from where" pointing to it, and the `Hardest:` frame under "Draw the options".
- `disciplines/tracks.md`: one line in the Sketch track, and the empty check in its small floor.
- `templates/sketch.md`: `## Life` and `## Jobs` between Inputs and Options.
- `guardrails/sketch-check.py`: all six stops present in order, each with `next:` and `feels:` or a `does not happen:` reason of three words or more; `next: nothing` refused; a `Hardest:` line naming one of the six; each Jobs line with `job:`, `also on:` and `never:`. A record written before this lands (no `## Life`) still passes, the way older SPECs do.
- `disciplines/spec-writing.md` (homework, one bullet) and `disciplines/gap-test.md` (one bullet).
- `commands/eames.md` and `commands/rand.md`: one Disciplines bullet each. Both files have a size ceiling (U65 part 3), so each bullet is paid for by a trim in the same file, or the owner says yes to raising the ceiling.

### 4. Worked example: Canon's front door

A drag and drop screen where the demo starts empty, takes uploads, then answers truthfully from them. These lines are this design's guess, to show the shape; Canon's own round writes the real ones.

```
## Life
- Arrive: an empty room with one drop zone and one line on what Canon does | next: drop files or pick them | feels: invited, not tested
- Empty: same as Arrive
- First: one file in, reading progress, then the ask box wakes with a suggested question from that file | next: ask | feels: it worked
- Crowded: many = unknown, asked in the SPEC; the list of files folds, the ask box stays in reach | next: ask, remove a file | feels: in control
- Broken: a scanned PDF with no text; a file over the size limit; a type it can't read; reading fails halfway; a question the files can't answer | next: each failure names the file and one fix, and "not in your documents" is an answer, not an error | feels: told the truth
- Return | does not happen: the demo forgets on purpose
Hardest: Broken, because "answers truthfully" is the product, and the no-answer case is where it proves it

## Jobs
- Drop zone | job: take files in | also on: the files list, as "add more", designed later | never: hide the files already in
- Ask box | job: take a question | also on: this view only | never: wake before there is something to ask about
```

What the walk already caught in a guess: Return has to be an owner call (the demo forgetting on purpose is a design decision, and it should say so on screen), the drop zone has a second home coming, and the hardest stop isn't the empty state at all but the honest "not in your documents".

**Rivals row.** Mechanism: the two blocks before the sketch, the hardest stop on every option, a still per stop. Plain version: today's `Arrives from:` frame plus the SPEC's five states per piece. Compared on: the view-level state findings that land after the pick (gap test gaps about a stop, Critic findings about an empty, crowded, failed or returning view, and fix PRs for them after merge), counted per new surface. Baseline: the same count on the last three new surfaces in Canon or the portfolio, counted by the audit thread before the first run. Cost: about 5 minutes of the owner's time per new view, and one extra frame per option. It wins if those findings drop and the owner says the hardest-stop frame changed or confirmed a pick at least once in the first three runs.

**Done when.**

- The next new surface in any host runs the walk: its `sketch.md` has `## Life` and `## Jobs`, `sketch-check.py` passes it, and every option on its sheet shows its hardest stop.
- Its SPEC's states trace back to the stops, and its gap test finds no gap about a stop.
- A planted `sketch.md` with `next: nothing`, a missing stop or a Jobs line with no `never:` fails the check, and one written before this lands still passes.

## P4. Prove a new test can fail (U97)

**Status:** the replay ran 2026-12-28 on the owner's go ("Merge it and run the trial"). 3 of 132 tests stayed green (section 3). The owner kept it on 2026-12-28, narrowed to tests that say something is refused, gone or not repeated (section 4). Built in `claude/test-proof`. Waiting on the last Done when below: a real build's PR.

**Why.** A test written by the same agent that wrote the code tends to repeat its assumptions, so it can pass and still catch nothing. 2.15.0 runs a new browser test five times to catch shaky ones (U89), but nothing checks that a new test can go red. Source: article learnings #140 (mutation testing).

**Not in scope.** The Sketch track and the quick fix lane. A full mutation run: this is one planted break per test.

### 1. The step

For each test a build adds or changes that says something is refused, gone or not repeated (section 4), on the logic and sketch first lanes:

1. Run the test on the finished code. It has to pass, or there is nothing to prove yet.
2. Plant one break in the code that test covers: flip a condition, drop a line or change a value. The test file itself is never touched.
3. Run only that test. It has to fail on what it checks. A break that stops the code from loading (a syntax error, a missing import) turns every test red and proves nothing, so it doesn't count.
4. Restore the code and confirm the files are exactly what they were before the break.

**A test that stays green against the break is a finding.** The Builder strengthens it and runs the step again, or says why it can't be broken.

**The pull request gains one line:** `Test proof: <n> tests, <n> went red, <n> stayed green.` The counts are the final ones. A test that stayed green is named under the line, with the Builder's reason.

### 2. What it reuses

- `guardrails/fix-proof.sh` already records a command that fails and then passes, and refuses an "after" when no file changed. The step has the same shape, but needs a record of its own: `fix-proof.sh show` lists every record in the PR as a bug that was fixed.
- `guardrails/run-tests.sh` already runs a chosen test and records the result. The planted run can't go to its usual record, `.atelier/tests.json`, because that would log the build's tests as failing. It needs a separate name, the way `--as` keeps the floor checks apart.
- `atelier_tree` in `guardrails/tree-lib.sh` already gives one fingerprint of the files as they stand. The same fingerprint before and after is the "tree is clean" check, and it works with uncommitted work in the folder.
- A frozen walk already has to fail on a planted break before it is kept (U22, `render/freeze.mjs`). It is proven, so this step skips it.

### 3. The replay that decides it

Before this becomes a permanent step, replay it over the tests added or changed in the last ten merged builds in Canon and the portfolio, read as ten in all, the newest first, quick fixes left out. Work in throwaway copies, and push nothing to either repo. Report the builds used, the tests tried, how many went red, how many stayed green (each one named), how many couldn't be run, and the minutes it took.

**If none stay green, say so and propose dropping the step.**

**Rivals row.** Mechanism: one planted break per new or changed test. Plain version: today's tests, trusted because they pass. Compared on: how many tests in the replay stayed green against a break in the code they cover. Cost: the minutes per test, from the same replay. Result: 3 of 132 tests stayed green, 1 of them on something no other test noticed.

**What the replay found (2026-12-28).**

- **Builds:** portfolio pull requests 296, 297, 299, 301, 304, 305, 306, 307, 308 and 310. The ten newest that weren't quick fixes were all in the portfolio. Canon's newest one (its pull request 157) is just older, so Canon isn't in this count.
- **Tests:** 132 added or changed, each tried once, at the newest of the ten builds that touched it: 109 unit and 23 browser. 129 went red, 3 stayed green, none couldn't be run. Every file came back identical.
- **Stayed green, no other test noticed:** "refuses an SVG and a file that isn't an image, in words" (`lib/media/__tests__/image.test.ts`). Its sample SVG has no size, so it is unreadable whatever the code does. With the refusal broken, a real SVG was taken.
- **Stayed green, another test noticed:** "the sheet seen on the way to the sign-in dialog does not come down again after the password" (`e2e/gate/entry-and-pin.e2e.ts`). It waits up to five seconds for the sheet to be gone, and a wrongly repeated sheet leaves by itself before that. A unit test caught the same break.
- **Stayed green, another test noticed:** "follows the pointer itself: the browser's own drag and drop ... is gone" (`lib/edit/__tests__/photo-roll-editor.test.ts`). It reads the source for the names of the handlers, so it passes when letting go moves nothing. The browser test of the roll caught the same break, tried on pull request 306.
- **Cost:** about 2 seconds of machine time a unit test and 24 a browser test, and about 22 minutes in all with the browser tests' before runs. Picking a fair break means reading the code under each test, and that was most of the work.
- **Two breaks needed a second go.** One changed nothing, because another line did the same job, so a fair one was planted and the test went red. Three tests lean on the tests before them in their file, so they ran with the whole file.
- **Limits.** One plain break per test, so a subtler one could still slip by. The breaks were picked by one agent that wrote none of the tests but had read them.

### 4. What the owner decided (2026-12-28)

1. **Which tests?** Only the ones that say something is refused, gone or not repeated. All three misses were of that kind. Three is a small sample, so other weak tests can slip by.
2. **Who plants the break?** A fresh agent, so the test's author doesn't pick an easy one.
3. **Does a test that stays green block the pull request?** No, it warns.

**Done when.**

- The replay's numbers are in the Rivals table, and the owner has said keep or drop. Both done 2026-12-28.
- A planted test that checks nothing is caught, a good test goes red and the files come back identical, a break that only stops the code from loading isn't counted, and a build's PR carries the `Test proof:` line. A quick fix and a Sketch are never asked for it.

## P5. A build never changes published content

**Status:** added 2026-12-28 on the owner's word ("yes add that to the plan, I dont want a build to the portfolio itself to ever mess with it's content"). Built the same day on their card pick, "Build it now". Released in 2.17.0, and a required check in the portfolio since that morning (portfolio PR 315).

**Why.** In a host with a CMS, the owner's published words and the code share one repo and one branch. Portfolio pull request 314 sat on top of a publish made 19 minutes earlier, and its one commit put back the page's title, client and role from the version before it. The likely cause is an old copy of the file carried along with the code. Git saw no conflict, because the commit reads as a deliberate edit. The description didn't mention it, all its checks were green, and its Critic line didn't name it. The words were test text this time. Real copy would have gone the same way.

**Not in scope.** The CMS's own publishes, which go straight to main with no pull request.

### 1. The rule

- **A pull request that changes a file the CMS publishes is refused.** Added, edited and deleted files all count. It blocks, it doesn't warn, because the owner asked for never.
- **The host names its published paths.** In the portfolio these are `content/` and `public/media/`. The tests' own files (`content/case-studies/sample-*`, `content/fixtures/`) are named as exceptions, so work on tests isn't stopped.
- **The refusal shows the words.** For each file: the path, and each changed field before and after. It gives the fix for the common case, which is to put the file back as main has it.
- **One way through.** Some builds have to change content, such as a new field every study needs. That takes the owner's yes, quoted in the description beside the question that named the files, in the shape the `Locked files:` line already has (U80). A general yes to the build doesn't count.
- **The Builder checks before it pushes.** The same script runs on the branch, so a stale copy is put back before the pull request opens.

### 2. What it reuses

- `guardrails/pr-files.sh` already refuses a locked path without a quoted yes (U70, U80), and reads the list from the base, so a pull request can't unlock itself. Listing `content/` there is the plain version.
- The portfolio can't use that as it stands. It has the tests-only kit, which leaves out `pr-files.sh`, and the lock names the file but not the words that change. So this ships in the tests-only kit too, as `pr-steps.sh` does (U98).
- The check only blocks once the owner makes it required in the host's GitHub settings.

### 3. What the owner settled, on the same card

1. **Photos too.** `public/media/` holds what the CMS uploads, and the same rule covers it.
2. **Any host that names published paths.** A host that names none is never asked.

**Rivals row.** Mechanism: the published content check, with the words before and after. Plain version: `content/` on the locked files list. Compared on: a replay over the portfolio's merged pull requests that touched `content/`, plus 314, counting what each one stops and how many of those stops were content changes the owner had asked for. Cost: a few seconds per pull request, and one question to the owner when a build has to change content.

**Done when.**

- Portfolio pull request 314's first commit (`471d78d`) is refused, and the refusal shows the three fields before and after.
- A pull request that touches no published file passes without a word, and so does one that changes only a `sample-*` study.
- A pull request that changes a study passes only with the owner's yes that names it, and a deleted study is refused like an edited one.
- It is a required check in the portfolio.

## Later

Approved as later on 2026-12-06 (Canon rehearsal R5). Not designed yet.

- **A second user on demo SPECs** (item 14, Canon finding 5). An optional SPEC line naming the visitor who judges a demo and their one takeaway per showcase question, so the Critic can check it. Closer to Eames's product judgment than to a gate.
- **The render harness films Storybook iframes** (item 17, Canon finding 21). Motion mode skips Storybook targets today, so a Storybook-only host can't make a strip. Until then, a SPEC marks those transitions `not filmable: <reason>`.
- **Figma flows, with the in-between states** (U65 follow-on, article #132, approved as later on 2026-12-23). Group `docs/figma/frames.json` into flows that include the states between frames, so the gap test sees a missing in-between state as a gap. Waits for a second project that starts in Figma. The Custom CMS is not a second Figma-first project, since that part of the portfolio is largely done (owner, 2026-12-27). Parked until the owner names a new project that starts in Figma.
- **A second real run of the Figma compare** (U52, U65 follow-on, approved as later on 2026-12-23). Run the per-part compare on real work a second time before it says anything louder than a warning. Waits for the same second Figma project. The Custom CMS is not a second Figma-first project, since that part of the portfolio is largely done (owner, 2026-12-27). Parked until the owner names a new project that starts in Figma.
