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

## Later

Approved as later on 2026-12-06 (Canon rehearsal R5). Not designed yet.

- **A second user on demo SPECs** (item 14, Canon finding 5). An optional SPEC line naming the visitor who judges a demo and their one takeaway per showcase question, so the Critic can check it. Closer to Eames's product judgment than to a gate.
- **The render harness films Storybook iframes** (item 17, Canon finding 21). Motion mode skips Storybook targets today, so a Storybook-only host can't make a strip. Until then, a SPEC marks those transitions `not filmable: <reason>`.
- **Figma flows, with the in-between states** (U65 follow-on, article #132, approved as later on 2026-12-23). Group `docs/figma/frames.json` into flows that include the states between frames, so the gap test sees a missing in-between state as a gap. Waits for a second project that starts in Figma.
- **A second real run of the Figma compare** (U52, U65 follow-on, approved as later on 2026-12-23). Run the per-part compare on real work a second time before it says anything louder than a warning. Waits for the same second Figma project.
