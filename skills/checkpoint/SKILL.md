---
name: checkpoint
description: Write .atelier/checkpoint.md, a short status report a planner in Claude chat or a project thread can read through folder access, instead of Bernardo copy-pasting Claude Code output into chat. Use only when the user types /checkpoint or asks for a checkpoint for the planner.
disable-model-invocation: true
---

# Checkpoint

The planner is a Claude chat or project thread with folder access to this repo. It holds the plan and the context across days; this session holds the code. A checkpoint is how this session reports back without a copy-paste. The planner answers by writing `.atelier/planner-note.md`, which the next session picks up on start.

## Write it

Write `.atelier/checkpoint.md` at the root of the current git repo with the Write tool, replacing any earlier one. Keep it under about 60 lines. Use exactly these headings:

```
# Checkpoint <YYYY-MM-DD HH:MM>, <branch>

## Goal
One line: what this session was trying to do.

## Done
What changed, as short bullets. Name files and PRs.

## Not done
What's left, skipped or failed, said plainly.

## Assumptions
Calls you made that nobody confirmed, one per bullet.

## Open questions
Numbered, each with your recommended answer.

## Evidence
Test or check results (command and pass/fail), screenshot paths, PR links.

## Suggested next step
One or two lines.
```

Fill each heading from what actually happened in this session: the git log and diff since the session started, test output you saw, and the conversation. Never claim a check passed unless you saw it pass. Write "nothing" under a heading that is empty.

Then run `git status --short .atelier` once. If the checkpoint shows up as untracked, tell the user in one line that `.atelier/` should be in the repo's `.gitignore`, and don't stage anything.

## Hand it over

Tell the user, in two lines: the checkpoint is at `.atelier/checkpoint.md`, and in the planner chat they can say "read my checkpoint in <repo folder>". The planner's reply, saved as `.atelier/planner-note.md`, reaches the next Claude Code session here by itself.
