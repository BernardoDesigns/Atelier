---
description: Close a session. Critic review, assumption check, one-line verdict, learning proposals, then the PR.
---
# /wrap

Close the session in five steps, in order. The review happens here in the session. The PR is the result of the review, never the place for it.

**Atelier ref.** Once, at the start, run `bash ~/.claude/atelier/guardrails/live-check.sh --ref` as the only command on the line and show the user what it prints, warning included. It names the Atelier this session reads; don't run it again in this command.

## Opening check

Run exactly this, as the only command on the line:

```
~/.claude/atelier/guardrails/session-close.sh --check
```

It prints one word. `none`: there is no `.atelier/session.json`, so nothing was built in this session: skip steps 1 to 3 and go straight to step 4. `mine` or `unowned`: this session's build (or an old marker with no `sessionId`): read its lane with `jq -r '.lane // empty' .atelier/session.json`, then start at step 1. The Closing section of `~/.claude/atelier/disciplines/lanes.md` says what a lane leaves out: a quick fix goes straight to step 5, and a light sketch first has no critique. Never run the Critic to fill a step the lane leaves out. `other`: the open build belongs to a different session. Say so plainly ("the build open here belongs to another session; run /wrap there, I haven't closed it"), skip steps 1 to 3 and step 5's close, and do only step 4. Never close or edit another session's marker. `unknown`: tell the user the guardrail hook that identifies this session isn't running (`guardrails/install.sh --enforce`) and stop.

Steps 1 to 3 never create or push a PR. Step 4 may open one PR in the Atelier repo for learning edits. The PR for the build, in the host repo, is created only in step 5.

## Step 1. Critic

First check for a reusable critique. If `.atelier/critique.md` exists, has a `Verdict:` line, and no commits were made on the branch after it was written, reuse it and do not run the Critic again. To tell: compare the file's modification time with the last commit time (`git log -1 --format=%ct`, against `stat -f %m .atelier/critique.md` on macOS). If you are unsure, ask the user. A critique that says `No diff given, nothing traced` is never reused.

Otherwise save the diff, `git diff main...HEAD --output=.atelier/branch.diff`, and run the `critic` subagent. Give it the SPEC path from `.atelier/session.json`, the render manifest path, and the path `.atelier/branch.diff`. In the logic lane there is no manifest: say it is a code-only review. A reply that starts `Refused: no diff` is not a critique: save the diff it names, check the file isn't empty, and run the Critic again. If it refuses twice, stop and tell the user what it said. A reply that starts `Refused: no shots` is not a critique either: check the manifest path you gave and run it again, and stop on a second refusal. Save its reply, unchanged, to `.atelier/critique.md`.

Post the ranked findings in the session. Each finding keeps its number, severity, one-line reason and evidence line (`Screenshot:`, `Diff:` or `Walk:`). If the reply has no `Verdict:` line, or a finding has no evidence line, send it back to the Critic once. Ask once, the same way, for a missing Trace section, but only on a reply the Critic just wrote. A critique reused above that was written before the Trace existed stays valid, so do not ask for one.

## Step 2. Assumptions

Read `.atelier/assumptions.md`. List every entry with its id (`A1`, `A2`, ...), its choice, and its kind. The user marks each one right or wrong in step 3. Entries not mentioned count as right.

## Step 3. Verdict line

Ask for the verdict in one line. Parse it with the grammar below, apply the actions, re-render, and have the Critic re-check only the items that were fixed. Append the final verdicts to `.atelier/assumptions.md` (the `Verdict:` line of each entry).

### Verdict grammar

Tokens are separated by commas. Whitespace around a token is ignored. Words are lowercase.

| Token | Meaning | Action |
|---|---|---|
| `<n> fix` | Finding `<n>` is right | Fix it, re-render, Critic re-checks it |
| `<n> disagree` | Finding `<n>` is wrong | Record the disagreement, drop the finding |
| `<n> later` | Finding `<n>` is real but not now | List it in the PR as deferred |
| `A<n> right` | Assumption `A<n>` is fine | Keep it |
| `A<n> wrong` | Assumption `A<n>` is wrong | Fix it, re-render, Critic re-checks it |

Rules:

- A finding with no token is not dropped. It gets no fix, and it is listed in the PR description under "Not addressed". An assumption with no token counts as right.
- An unknown id, a repeated id, an unknown word or an empty line is unparseable. Ask once for the line again. Do not guess.
- When the user hands the verdicts to you instead ("you decide", "you have the context"), that is not unparseable: decide each one, and mark it (U57). Its `Verdict:` line in `.atelier/assumptions.md` ends `, Claude's call`, as in `- Verdict: right, Claude's call`, and the PR body carries one line for the handover, naming every id you decided: `Claude's call: A1 to A4 right, 2 fix. Handed over: "<the user's words>"`. The PR gate blocks a Claude's call verdict with no such line, and the paperwork check blocks a `Claude's call:` line that doesn't quote the user. The call stays visible in the PR. No later card asks about it.

Example: `1 fix, 2 disagree, 3 later, A2 wrong` gives these actions, in this order:

- Finding 1: fix, re-render, re-check
- Finding 2: record the disagreement, drop it
- Finding 3: list as deferred in the PR
- Assumption A2: fix, re-render, re-check

If the critique also had a finding 4, it was not mentioned, so it goes under "Not addressed" in the PR.

## Step 4. Learning proposals

Draw proposals only from the user's verdicts and corrections in this session, and from the host's findings file. Never from your own opinion, and never from the Critic.

In `docs/atelier-findings.md`, take the lines with no `Offered` on them that would bite in another project too, and offer each one quoted, as "from the findings file". It is something a build ran into, not the user's verdict, so it may target `failures.md` or a check only. A kept one is tagged `wrap:<yyyy-mm-dd>`. Once the user has answered the pick, end each line you offered with `Offered <yyyy-mm-dd>.`, so it is never offered twice, and commit that with the findings in step 5.

Look for `.atelier/kill-lines.md` (a diverge run) in the current checkout, and when it is not there, in the main worktree: the first entry of `git worktree list --porcelain`, run as the only command on the line. A kept option is wrapped in its own worktree, and the diverge run wrote the file in the main one. Read it from wherever it is, and archive it where it is. Use it only when it belongs to the build being wrapped: when this checkout has `.atelier/session.json`, the file's `SPEC:` line must name the same SPEC file as the marker's `spec` (the same file, however the path is spelled). If it names another SPEC it is another run's: leave it where it is, take no proposal from it, do not archive it, and tell the owner in one line. Every `killed` line is the owner's verdict, in the owner's words, and a source for proposals exactly like a verdict or a correction. A `kept` or `undecided` option never feeds a proposal, and neither does the Critic's repaint flag: it is the owner's verdict only when the owner's own kill reason says it. `killed (all)` rows are ONE verdict about the whole set: offer it once, tagged `wrap:<yyyy-mm-dd> kill all`.

When any option was killed, at least one proposal must come from a kill line: the reason that says the most about how the owner judges, one that would apply to the next build too. Offer it, quoting the kill line verbatim, with its target file and the exact line it would add. The line stays close to the owner's own words. If you have to generalise beyond what the reason says, say so in the proposal ("my generalisation of your reason"), and if it is kept the marker goes into its `Source:` line too, so the item never reads as the owner's own words. If every kill reason is about this one screen only, say so and still offer the one that comes closest, labelled weak in the list. A weak candidate may target `failures.md` only, never `taste.md` or `conventions.md`. A kill line does not prove a taste, so the bar for `taste.md` stays high. A kill reason usually fits `taste.md` (a judgment) or `failures.md` (a trap): say which and why. Like every proposal, nothing from a kill line is kept without a pick.

Each proposal names its target file and quotes the exact line it would add:

- `~/.claude/atelier/failures.md`: a trap that bit this build. Low bar. It is written on the page for its area under `~/.claude/atelier/failures/`, with its one line added to the index in `failures.md` in the same change.
- `~/.claude/atelier/conventions.md`: the user set an exact, yes-or-no standard. Medium bar.
- `~/.claude/atelier/taste.md`: a judgment that generalizes, or the user says it should be kept. High bar.
- Make it a check: a repeat mistake a script can answer yes or no, such as a number in the render manifest or a pattern in the diff. Medium bar. It targets the Atelier repo, not a contract file, and it quotes one line in the form `Proposed check: <kind> | tests: <what it would test> | retires: <F id, or none>`. Only `failures.md` items can be retired this way. The kind is exactly one of three: a lint rule, a fast-gate or definition-of-done check (`guardrails/fast-gate.sh` or `guardrails/dod-check.sh`), or a Critic fixture. If a script cannot answer it, it is not a check: propose a prose item instead.

If the session produced no proposals, say so in one line, write no file, ask nothing, and continue to step 5.

Otherwise list them numbered, then ask the user to pick. Parse the reply with the grammar below. A reply that is not a pick is never read as "none".

Before you ask, write the numbered proposals to `.atelier/learning-proposals.md`, each with its target file and the exact quoted line, so they outlive the session. This file is scratch, like `critique.md`: never stage or commit it. `.atelier/kill-lines.md` is scratch too and is never staged or committed. Key this on the opening check's word. For `mine` or `unowned`, write the file. For `none` or `other`, skip it and tell the user you skipped it: there is no folder of this session's to write into, and you never write into another session's folder. One exception: when the word is `none` and `.atelier/kill-lines.md` exists, this is a diverge run, the folder belongs to it, and you write the file. `none` with no kill lines, and `other`, keep skipping it.

### Pick grammar

Tokens are separated by commas. Whitespace around a token is ignored. Words are matched without regard to case. A quoted line after `becomes` is one token, commas inside it included.

| Reply | Meaning | Action |
|---|---|---|
| `keep <n>, <n>, ...` or bare numbers (`1, 3`) | Keep those proposals | Apply them below. Proposals not listed are dropped. |
| the same, with new wording for a proposal (`keep 1, 3, 3 becomes "<line>"`) | Keep those, with the edit | Apply them with the edited line. |
| `none` | Keep nothing | Do nothing below. |

Rules:

- Anything else is not an answer. That means silence on the question, a reply about something else, "continue", "ok", "ship it", or a number that is not on the list. Ask once more, show the grammar (`keep <n>, ...`, `<n> becomes "<line>"`, `none`), and say plainly that nothing has been kept or dropped yet.
- If the second reply is still not an answer, do not ask a third time and do not treat it as `none`. Mark the proposals undecided. Put them verbatim in the build PR description under the heading "Learning proposals, undecided". If this session opens no build PR (`none` or `other`), put them in the final message to the user instead. Either way, say in the final message that they are undecided. Do nothing below.
- Write "none accepted" or "no learning PR" only when the user said `none`.

Example: `keep 1, 3` keeps proposals 1 and 3 and drops the rest. `ok` is not an answer.

Once the owner has answered the pick (kept some, `none`, or left them undecided after the second ask), or step 4 ended with nothing to pick, move the `kill-lines.md` you read to `.atelier/archive/kill-lines-<yyyy-mm-dd>.md` beside it with `mv`, so the same kill lines are never offered twice. The date is the file's `Run:` date. If that name is taken add `-2`, `-3` and so on: never overwrite an archived file.

Never write accepted lines into the working tree of `~/.claude/atelier`. That checkout is live config and its `main` branch changes only through pull requests. Instead:

1. In `~/.claude/atelier`, create a branch `learn/<yyyy-mm-dd>-<short-slug>` in a new git worktree (`git worktree add`). The worktree lives at `~/.claude/atelier/.claude/worktrees/learn-<yyyy-mm-dd>-<slug>` (that path is git-ignored locally in the Atelier checkout), never under a temp or scratch directory: a worktree in a folder that later gets cleaned leaves a dangling entry. Call it `WT` below.
2. Apply the accepted lines in `WT`, in the item format each file documents in its own header and in `skills/taste-review/SKILL.md` ("What an item is"). A new item takes the next free number in its file (one above the highest `### F<n>`, `### C<n>` or `### T<n>` there, gaps from cut items are never reused) and `Status: approved`, because the owner just kept it (U61). It is `Status: draft` only when it states something nobody has proven yet, and then a `Verify:` line says what. It goes at the end of the file. In `taste.md` that is under the heading `## From builds`; if an older checkout lacks that heading, add it first. Every item carries a `Source:` line, and the check rejects free text. For an item born from a verdict in this session use the wrap form: `Source: wrap:<yyyy-mm-dd> finding <n>` or `Source: wrap:<yyyy-mm-dd> assumption A<n>`. For an item born from a kill line, the tag is `wrap:<yyyy-mm-dd> kill opt-<n>`, or `wrap:<yyyy-mm-dd> kill all` for a `kill all` verdict. When the kept line was offered as your generalisation of what the user said, in a kill reason or anywhere else, the tag ends with ` (my generalisation)`, for example `Source: wrap:2026-12-01 kill opt-3 (my generalisation)`; a line the owner reworded with `becomes` is the owner's and takes no marker. One filled example per file:

```
### F<n>
Name: Flag gates the control, not the layout
Trap: A feature flag hides the button but the column built for it still renders.
Shows up as: An empty column in production while the feature ships dark.
Instead: Derive the layout from the flag, and test the flag-off render.
Source: wrap:2026-11-19 finding 1
Status: approved
```

```
### C<n>
In a segmented control, the default option is the first segment.
Source: wrap:2026-11-19 finding 3
Check: Is the default the first segment in every segmented control?
Status: approved
```

```
### T<n>
A blocked row action keeps its trigger visible, and the dialog explains the block.
Source: wrap:2026-11-19 finding 10
Status: approved
Applied as: Don't flag a visible-but-blocked trigger as an extra round trip when the SPEC asks for it.
```

   A kept check proposal is applied differently. The proposal in step 4 only describes the check. When a kept one is applied here in the learning PR, write the check and its fixture in `WT`, in the style of the checks next to it. A check may only add a requirement. It never relaxes or removes an existing one. Run only the new check's own test, for a guardrail fixture `bash WT/guardrails/tests/run.sh <hook-name>` (for example `dod-gate`), because the wider suites can be red for other reasons. The prose item it retires is retired only in the same PR that ships a passing check with a test. If that test fails, commit neither the script nor the retirement, keep the prose item as it is, and list the check as "not shipped" in the PR body. To retire an item, keep its `### <id>` heading, `Name:` and `Source:`, drop the other prose fields, set `Status: retired`, and add one `Check:` line. That line names the script and the test as repo-relative paths, each in backticks, and each must exist in the repo (`skills/taste-review/tests/check.sh` enforces it). Never renumber, and the number is never reused. A retired item is not pending review.

3. Regenerate the review state from the generator, so every new item enters `taste-review/state.json` with the status its file shows, and check the result:

```
python3 -I -B WT/skills/taste-review/tests/gen-state.py WT > WT/taste-review/state.json
bash WT/skills/taste-review/tests/check.sh
bash WT/packaging/tests/check.sh
```

Do not commit until both checks pass. The packaging check builds the claude.ai bundles from the contract files, and it fails on wording that only works in Claude Code, such as a slash command name inside an item. If it fails on a line this PR added, reword that line (for example "the wrap review" for the command name), tell the user what changed, and run both checks again. If the diff of `state.json` removes or changes any existing entry, other than a `pending` entry turning `retired` for an item this PR retires, stop: a review has started, so do not overwrite the file. Run `python3 -I -B WT/skills/taste-review/tests/gen-state.py --sync WT` instead, which only appends the new keys.
4. Commit by file name: the changed contract file or files, `taste-review/state.json`, and for a check proposal its script and test files, each staged by name, never `git add -A`. Push the branch and open a PR in the Atelier repo. This PR is created from the build session too, so the PR gate reads its body like the build PR's. Write the body to a file first, with the Write tool: `.atelier/learning-pr-body.md` for `mine` or `unowned` (scratch: never stage or commit it), or a temp file outside any repo for `none` or `other`. The body holds the accepted lines and why, one line that names the build they came from, `Source build: <the host repo and its branch or PR>`, and the same two lines the build PR carries, `Merge danger:` and `How to undo:` (the form and the rules are in step 5). It carries no "Done when, proven" section: the gate reads the branch, and a PR that changes only the four contract files and `taste-review/state.json` is not asked for the build's proof. It is checked for the `Source build:` line and for every item being in `state.json`. A learning PR that also ships a check script and its test touches other files, so the gate treats it as a build PR and asks for the proof: carry the build's "Done when, proven" lines in that one. A learning PR is usually a two-way door: reverting it restores the old files. Give `--body-file` an absolute path, because the command may run from `WT`:

```
gh pr create --title "<title>" --body-file <absolute path of the body file>
```

5. Report the PR URL. The build's own PR in step 5 links to it.

This is the only way those four files change.

## Step 5. Pull request

If this session had no build, there is no host PR: stop here.

First, the project status. Write `docs/atelier-status.md` in the host repo with the Write tool, from `~/.claude/atelier/templates/atelier-status.md`, or update the one that is there. `## Next` is one line, the next ticket or step and who moves. `## Owed` carries this PR's Deferred findings, each naming the ticket it is owed to, what the PR body will list as Owed, plus the previous file's lines still open. One debt per line, each ending `Owner: <who>, this lane.`, as "What is owed" in `~/.claude/atelier/disciplines/lanes.md` says. A line addressed to another lane goes in that lane's status file instead, word for word as in the PR body, and gets the same check and commit. Split an old line that holds several debts, and ask the user who owns one that names nobody. `## Decisions` gets one line, dated YYYY-MM-DD, per owner call this session that outlives the PR, below the older lines. `## Splits` gets any split decided today. It never holds a commit hash, a PR's state or a branch head: this runs before the merge. Run `~/.claude/atelier/guardrails/status-check.sh docs/atelier-status.md` as its own command, fix every line it prints and run it again until it prints `status: ok`. Never commit a failing file. Then commit it by name on the build branch (`git add docs/atelier-status.md`, then `git commit -m "Project status"`) and push. The definition-of-done checks ignore a commit that only touches this file.

Then, in every lane, what was found. Write the PR's `Finding:` line and add the same words to `docs/atelier-findings.md`, as "What was found" in `lanes.md` says. Show the user the line. Then look back over the session for calls that flipped (a pick, a layout, a rule, a scope), an `A<n> wrong` that changed one included, and log each as a row under `## Reversals` in the same file and in the PR body, as "What flipped" there says. Show the user the rows, or say `Nothing flipped.` Commit the file by name (`git add docs/atelier-findings.md`, then `git commit -m "Findings"`) and push. The checks ignore this commit too.

Only now create the PR for the build, in the host repo. Check the branch is not `main` first. The description opens with the lane on its own line, `Lane: quick fix`, `Lane: logic`, `Lane: sketch first` or `Lane: sketch first, heavy`, matching the marker (the PR gate blocks otherwise; a marker with no lane needs no line). The `Finding:` line goes under it. In the light lanes a done-when string is proven by the command you ran and what it printed, with no walk log. When the marker has a lane, the `## Floor` section of `.atelier/floor.md` goes in as it is. A fix made in this wrap leaves its recorded runs stale, so run both floor commands again the way `lanes.md` says, then `~/.claude/atelier/guardrails/floor-check.sh` as its own command, until it prints `floor: ok` (the PR gate blocks otherwise). Then it holds, first, "Done when, proven": each quoted string of the SPEC's `Core task done when:` line as `- "<string>": \`<walk command>\` printed \`<met line>\``, proven by the last walk's log only if it met its check and ended after the last commit, or else the string under "Owed" with why in three words or more (the PR gate blocks otherwise). Every line under "Owed" names its owner and lane, or the gate blocks too. Two are owed by default, in the forms under "What is owed" in `lanes.md`: the hand check of a promise checked only against a fake, and a real phone for touch work. Only a real phone, by ear or real time goes to a person; any other check is yours, run and logged in the line as `mock run <yyyy-mm-dd>: <what you saw>`, `Owner: Claude` (U55, the budget in `lanes.md`). Any hand check handed to the owner is run by you first, once, in the owner's browser, and goes under `## Hand check` with its `Run first:` line, its `Start:` state and a tab on every step (U42, the form is in `lanes.md`). The gate blocks without them. When the SPEC names a sketch, the body carries `## Sketch beside build` (U58): run `~/.claude/atelier/guardrails/sketch-pair.sh show <commit>` once `built.png` is pushed, paste it, and fill `Changed since the pick:` and, after a rough walk, where it struggled. If a fix in this wrap changed the page, render again and run its `make` form first. Show the user both pictures again when you ask for the merge. When the SPEC's promises carry `Check:` lines, run `~/.claude/atelier/guardrails/promise-check.sh <SPEC path>` again after the last commit, as its own command: the gate blocks on a broken promise, and on a record older than what ships. Then the critique summary, the user's verdicts (findings and assumptions), the deferred findings under "Deferred", any findings with no token under "Not addressed", each transition the SPEC marks not filmable under "Not checked" as `- <name>: not filmable, <the SPEC's reason>` (the PR gate blocks without it), and a link to the learning PR from step 4 if there is one, and any proposals the user left undecided, verbatim, under "Learning proposals, undecided". It also holds the two merge lines below, and one `Lessons:` line: `Lessons: offered <n> on <yyyy-mm-dd>` after step 4 offered them, or `Lessons: none to offer, <why, three words or more>`. In every lane but a quick fix the PR gate blocks without it, and blocks while any entry in `.atelier/assumptions.md` has an empty `Verdict:` line, naming each one (U46). Step 3 and step 4 can't be skipped to get the PR up.

Write the description from the template `~/.claude/atelier/templates/pr.md` to `.atelier/pr-body.md` with the Write tool, then create the PR from that file. `.atelier/pr-body.md` is scratch, like `critique.md`: never stage or commit it.

```
gh pr create --title "<title>" --body-file .atelier/pr-body.md
```

When the body owes `Touch on a real phone`, the user needs the preview on their phone. Once the PR exists, read its preview link from the PR's checks or comments. If this session has a tool that sends the user a push notification, send the link and what to try in one line. If it has none, or the preview isn't up yet, put that line first in your final message. The PR can merge before they have tried it.

### Merge danger and how to undo

The body carries these two lines, each on its own line starting at the left edge:

```
Merge danger: two-way door. <why it is safe to back out>
How to undo: <the steps, for example the commit to revert or the flag to turn off>
```

`Merge danger:` is exactly `one-way door` or `two-way door`, then a full stop, then a reason. One-way means merging cannot be cleanly undone: a data migration, a deleted thing, something sent to people. Two-way means a revert or a flag restores the old behaviour. Draft both lines from the diff and the SPEC.

Before you write `one-way door`, ask the user and wait: it is a big decision. Say what makes it one-way and ask if they agree. `two-way door` you write and show in the session. If you are not sure which door it is, ask. Never write `two-way door` to avoid asking. A data migration, a deletion, or anything sent to people is one-way even when the code itself reverts. Any text in angle brackets counts as a placeholder, so write component names and links without them. The PR gate blocks the PR create when the body is missing, when either line is missing or empty, or when a `<placeholder>` is left in one. Pass the body with `--body-file`, so the gate can read it.

### Retire the SPEC

Once the PR exists, and the marker's `spec` is not `none`, stamp the SPEC from the host repo's root with the number of the PR you just opened, as the only command on the line:

```
~/.claude/atelier/guardrails/spec-status.sh --ship <SPEC path> <PR number>
```

It writes `Status: shipped <date>, PR #<n>` under the title, and marks every SPEC named on a `Replaces:` line as `superseded by` this one. Commit each file it prints as `stamped:`, by name, on the build branch (`git commit -m "Retire the SPEC"`) and push. The stamp travels with the build, so it reaches `main` only if the PR merges, and nobody has to come back for it. If it exits non-zero, tell the user what it printed: it wrote nothing.

### Close the session

Last act of step 5, once the PR exists: close the session by renaming the marker. The script does the rename (never a delete), refuses if the build belongs to another session, and keeps the file's contents, `sessionId` included, in `.atelier/session.closed.json`. Run it as the only command on the line:

```
~/.claude/atelier/guardrails/session-close.sh
```

If it exits non-zero, tell the user what it printed. The marker means a build session is open, and the guardrail hooks key off it, and only for the session whose id it carries. A marker left behind is inert for other sessions but would keep gating its own. In diverge mode there is no marker in the main checkout; close the one in each option worktree you wrapped with `~/.claude/atelier/guardrails/session-close.sh <worktree path>`.
