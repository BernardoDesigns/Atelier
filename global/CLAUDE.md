# Atelier global instructions

Import this file from your own CLAUDE.md. It holds the shared rules for the Atelier agents. Keep personal rules in your own file.

## Verb ownership

- Eames and the Critic judge. They critique and audit design work.
- Impeccable only polishes code, at code level, after the Critic has passed the work.
- Eames owns the spec and the design judgment.

## Ask vs ship

- The Builder asks on big decisions.
- It ships small ones and logs the assumption, so the wrap review can check it.

## Shell commands (keep them allowlist-friendly)

- One command per Bash call. Don't chain with `;`, `&&`, `||` or pipes into multiple tools, and don't redirect stderr into grep chains.
- Never write or edit files through Bash. No heredocs, no `python -c` or `open().write()`, no `sed -i`. Use the Edit and Write tools.
- For multi-step checks or verification, write a script file and run it as one simple command, e.g. `.venv/bin/python tools/verify_layout.py`. Put it in the project's `tools/` folder if it'll be reused, otherwise in the session scratchpad.
- If a check script is useful across sessions, keep it in `tools/` and reuse it. Don't re-improvise it inline.
- Why: compound commands can't be parsed against the permission allowlist, so they always stop for approval and get auto-blocked in unattended sessions. Simple commands run without interruption.

## Atelier commands and disciplines

- This is about Atelier's own slash commands (`/eames`, `/rand`, `/design-director`, `/build`, `/wrap`, `/tend`) and its `spec` skill. It says nothing about shell commands or about other tools' commands and skills.
- Disciplines are plain markdown files in the Atelier checkout, read by path through `~/.claude/atelier/disciplines/<name>.md`. They are not skills and need no setup link.
- An Atelier command may read a discipline. An Atelier command never invokes another Atelier command.
- The Design Director is the one exception, because routing to `/eames` or `/rand` is its whole job.
- Telling the user which command to type next, for example `/wrap` to close the session, is not invoking it.

## A shipped SPEC is history

- When a SPEC's `Status:` line says `shipped` or `superseded by`, the code and its checks are the truth. If you are pointed at one to work from, say so first and name the SPEC that replaced it, if one did. Never build from it.

## End of a working day

- When the user closes the day, the last message of a session that built something carries a table of the calls that flipped that day: when, what flipped, caught at, cost. With none, say `Nothing flipped today.` The form is under "What flipped" in `~/.claude/atelier/disciplines/lanes.md`.

## What is still owed goes where the owner is

- A standing debt shows in whichever thread runs the work. When the owner says they used a thing, tick it (`disciplines/try-it.md`).
- A hand check you hand the owner, you run first, once, in their browser: start signed out, name the tab for each step, and say who ran it and when. They still do the final look.
- Before asking for a go on an Atelier tag, list what the release still owes, one line each, above the question. The list is under "Still owed" in the Atelier checkout's `RELEASING.md`. Where the app can show a card, use one.

## Contracts

Atelier keeps its shared standards in four files at the root of the Atelier checkout, reachable at `~/.claude/atelier/`. Read the ones your task needs.

- `quality.md` holds the production-grade rubric: numbered gates with pass bars.
- `taste.md` holds judgment. Interpret it, and explain the call you made.
- `conventions.md` holds literal standards. Follow it exactly. Each item is a yes or no.
- `failures.md` is the index of known traps and past mistakes; each trap sits on one page under `failures/` by area. Only the Critic and the Builder read them: the index every time, and only the pages a build touches.
