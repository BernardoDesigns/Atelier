---
description: Run the build loop for a SPEC. Builder makes it, Critic judges it, up to 3 passes, then report.
---
# /build

Usage: `/build <path to SPEC.md>`. Add "diverge" and a number (4 to 6) to get options instead of one build.

This command runs the loop in the parent session. It never creates a PR, never starts a server or tunnel, and never edits `~/.claude/atelier/quality.md`, `taste.md`, `conventions.md` or `failures.md`.

## Open the build session

Before the Builder starts, bind a marker to this session. Skip this in diverge mode: there the main checkout gets no marker and each option worktree gets its own (see Diverge mode).

1. Pick the branch name: the current branch (`git branch --show-current`) unless it is `main` or `master`, then `build/<short-slug-from-the-SPEC-name>`. The Builder will use that name.
2. Run exactly this, as the only command on the line (no `&&`, no pipe, no quotes around the whole thing), with the SPEC path and the branch name filled in:

```
~/.claude/atelier/guardrails/session-open.sh <SPEC path> <branch>
```

   The guardrail hook notes which session runs it, and the script writes `.atelier/session.json` as `{"spec":...,"branch":...,"sessionId":...}`. The `sessionId` is what makes the gates apply to this session and no other. If an earlier build left artefacts in `.atelier/`, the script moves them to `.atelier/archive/` when it opens the new build, so nothing from an earlier build can satisfy the gates. It also records the commit the build started from and a baseline of the repo's existing type errors (one `baseline:` line says how many), so the fast gate reports only errors the Builder adds. If the baseline couldn't be taken the build still opens and the gate reports every error in changed files.
3. If it exits non-zero, stop and tell the user what it printed. "Already open ... belongs to another session" means someone else's build is open in this checkout: do not touch it. "Couldn't tell which session is calling" means the enforce hooks aren't installed (`guardrails/install.sh --enforce`).
4. Read the marker back: `jq -r '.sessionId // empty' .atelier/session.json`. If that prints nothing, stop and tell the user the build session is not bound to this session, so the gates would not apply. Do not start the Builder.

## Loop

If the user changes what is wanted while the build is running (a new requirement, a dropped or changed criterion, a new state), the SPEC is edited first. Stop the loop, show the exact line to add, change or remove in the SPEC, and apply it to the SPEC file only on the user's yes. Then send the Builder back in with the SPEC path. A verbal change that is not in the SPEC is never passed to the Builder. Findings from the Critic are not requirement changes and go to the Builder as before.

1. Run the `builder` subagent with the SPEC path. Wait for its hand-back.
   - If it reports nothing answering at the base URL, stop. Ask the user to start the server and give the base URL. Do not start one.
   - If it stops on a big decision or a split proposal (its hand-back reports a source-line count over 400 with PR 1 and what stacks on it), pass that to the user and stop. This includes a revise pass: do not send the Builder back in to keep going past the cap.
   - If it hands back saying the SPEC has to be edited first, stop. Show the user what it was told and the SPEC line that would be needed, and wait. In a run with nobody to ask, stop and report. Never guess the edit.
2. Walk, on every pass. The walk runs once per Builder pass, up to the plan's step cap (30 by default), so up to three walks in a build. If `.atelier/walk-plan.json` exists, read it and the SPEC's Goal first: walk only if the plan's `task` equals the SPEC's `Core task:` sentence exactly and its `doneWhen.text` equals the `Core task done when:` text (or both are absent), otherwise record `not walked: the walk plan does not match the SPEC's Core task line`. Then run the `walker` subagent with the prompt `Walk the prototype.` and nothing else: no SPEC path, no criteria, no file paths, no hints. Wait for its hand-back. Run only the `walker` agent type. If it is missing (no such agent in this install), refused with zero tools, or its tool fails to start, never run another agent type in its place and never walk the prototype yourself, with any tool: do not stop the build and do not count it as a pass, record `not walked: <the reason>` and go on. A missing agent means `setup.sh` was not re-run, so the reason says to re-run it from the Atelier checkout, which links `~/.claude/agents/walker.md`. A log with zero steps, or one the walker said it could not open, is `not walked: the walk tool could not open the prototype`, and its path is not given to the Critic. With no plan, record `not walked: the SPEC has no Core task line`. The walk is a pre-filter for real user sessions, never a replacement.
3. Run the `critic` subagent. Give it the SPEC path, the render manifest path from the Builder's hand-back, and the branch diff (`git diff main...HEAD`), as text or saved under `.atelier/`, and the walk log path (`.atelier/walk/<slug>/log.json`) or the `not walked` line. If the SPEC lists transitions under `Motion to cover`, the Critic reads their frame strips and checks from the same manifest, and from `.atelier/motion-baseline/` when the Builder made one. The baseline is made on the first Builder pass only, so tell a revise-pass Builder that this is a revise pass and that it must neither make nor touch a baseline. The Critic also traces that diff back to the SPEC. If its reply has no `## Trace` section, or no `## Walk` section when it was given a walk log, send it back once, as the wrap command does for a missing Verdict line. A `Not walked` body is a valid Walk section and is never sent back. Save its reply, unchanged, to `.atelier/critique.md`.
4. Read the `Verdict:` line. If it is `revise`, send the ranked findings back to the Builder and go to step 2 again after it hands back. At most 3 Builder passes in total. After the third, stop even if the verdict is still `revise`.
5. Report to the user:
   - the verdict, and how many passes it took
   - the top findings, each with its evidence line (screenshot path or diff location)
   - the assumptions count from `.atelier/assumptions.md`
   - the trace summary from the Critic's Trace section: how many changes trace to a criterion, how many are scope creep, how many are spec gaps, and the criteria with no change
   - when the SPEC has motion: how many transitions have a frame strip, and which checks failed or were not checked (read from the Critic's Motion section)
   - the walk: the outcome as the walker claimed it, whether the tool's own done check was met, and the counts of unsure steps, backtracks and dead ends from the log's `summary`, plus the Builder's note when it said the core task names a control or a place, so the walk was not blind on that point; or the `not walked` line
   - the source lines and the total lines from the Builder's last hand-back (the numbers it ran `git diff --shortstat` for; tests, stories and fixtures do not count as source), and a note if the source lines are over 400
   - the line "Run /wrap to close."

## Diverge mode

Only on request, and never walked in this release. First, if `.atelier/kill-lines.md` exists, move it to `.atelier/archive/kill-lines-<its Run date>.md` with `mv` (never delete it; make the folder first if it is not there), so an old file never sits under a new critique. Run the Builder in diverge mode with N options. No marker for the main checkout. The Builder opens each option worktree's marker itself with `session-open.sh <SPEC> <option branch> <worktree path>`; the Builder is a subagent of this session, so its hooks carry this session's id and every option marker is bound to it. After the Builder hands back, read each option's marker (`jq -r '.sessionId // empty' <worktree>/.atelier/session.json`); if one has no `sessionId`, tell the user which option and stop. Then make one Critic call with all the option worktree paths and each option's `.atelier/branch.diff` from the Builder's hand-back, so it traces each option and returns one critique per option and a ranking. Save the reply to `.atelier/critique.md` in the main checkout. Report the top 2 or 3 options with their branches, worktree paths and `Structure:` lines, and name any option the Critic flagged as a repaint. The 3-pass cap does not apply to options: report after one Builder run and one Critic call.

### Kill lines

After the report, ask the owner for one line per option, in one reply: `keep opt-<n>`, `kill opt-<n>: <reason>`, or `kill all: <reason>` on its own, which kills every option with that one reason. Tokens are separated by new lines, or by a comma only when the next word is `keep` or `kill`; a comma inside a reason stays in the reason. A reason is required, at least three words, and the owner's own. Every option in the ranking gets exactly one token. Killing every option one by one is fine.

Never parse the reply by eye. Write it unchanged to `.atelier/kill-reply.txt` with the Write tool, then run this as the only command on the line, with the option ids in ranking order: `bash ~/.claude/atelier/agents/tests/parse-kill-lines.sh --file .atelier/kill-reply.txt opt-1 opt-2 ...`. Its output is the option lines for the file. A non-zero exit means unparseable: show the owner its message and the grammar, and ask once more. On the second failed reply run it again with `--partial`, which records what parsed and leaves the rest `undecided`; say so, and stop asking.

Write the result to `.atelier/kill-lines.md` in the main checkout: a first line `SPEC: <path>`, a second line `Run: <yyyy-mm-dd>`, then the parser's option lines in ranking order: `- opt-<n> | kept`, `- opt-<n> | killed | <reason> | <yyyy-mm-dd>`, `- opt-<n> | killed (all) | <reason> | <yyyy-mm-dd>` (from `kill all`) or `- opt-<n> | undecided`. It is scratch like `critique.md`: never staged or committed. Never write a reason for the owner, never soften or summarise one, and never kill an option the owner did not kill. The Critic's repaint flag is information for the owner, not a kill. Tell the owner the kill lines will be offered as learning proposals when they close the session.
