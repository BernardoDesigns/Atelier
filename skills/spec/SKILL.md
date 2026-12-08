---
name: spec
description: Interviews the user, then writes a complete SPEC.md for a UI build into the current repo. Use only when the user types /spec or explicitly asks to write or draft a spec ("write a spec", "spec this out"). Do not use it on your own initiative for a vague idea or a general design question.
---

# Spec interview

**Atelier ref.** Once, at the start, run `bash ~/.claude/atelier/guardrails/live-check.sh --ref` as the only command on the line and show the user what it prints, warning included. It names the Atelier this session reads; don't run it again in this command.

Read both of these files before your first question, and follow them:

- `~/.claude/atelier/disciplines/interview.md`: how to run the interview.
- `~/.claude/atelier/disciplines/spec-writing.md`: what the SPEC holds, what to ask for each heading, and how to write it.

Never write a SPEC without having read `spec-writing.md`. If you have read only one of the two, read the other before going on.

If either file is missing, stop and tell the user the Atelier checkout is missing or out of date: pull the repo, or run setup on a new machine. Do not rebuild them from memory.

If Eames or Rand is running this session, run the interview in its voice and carry over what the session already knows. If a spec interview is already under way, continue it. Do not start over.
