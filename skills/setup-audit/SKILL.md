---
name: setup-audit
description: Audit Bernardo's Claude Code setup against his own recent sessions. Finds instructions he keeps retyping (mod, skill or output-style candidates), rules Claude keeps tripping on, and parts of the setup that never get used, then proposes a prune list he approves line by line. Use only when the user types /setup-audit or asks for a setup audit.
disable-model-invocation: true
---

# Setup audit

The idea, from Anthropic's study of top Claude users and from people who mined their own transcripts for mod ideas: a setup grows layers, and some of them start working against you. Clear out what doesn't earn its place, and turn what you keep retyping into something that runs on its own. Evidence first, opinions second.

This skill only reads and proposes. It changes nothing without a line-by-line yes, and every change it makes is reversible.

## 1. Gather

Run the digest, as the only command on the line:

```
python3 -I -B ~/.claude/skills/setup-audit/digest.py --sessions 30
```

If the user named a number of sessions, pass that instead. Then read, in this order and only as far as you need:

- `~/.claude/CLAUDE.md` and `~/.claude/atelier/global/CLAUDE.md`
- each skill and command the digest's inventory lists, the frontmatter and first screen only
- `~/.claude/settings.json` (hooks, permissions, plugins, mod folders)

## 2. Find

Sort what you find into these buckets. Every finding cites its evidence: a count from the digest, a quoted line, or a file and line.

1. **Retyped instructions.** Lines or rules typed in 3 or more sessions. For each, say where it belongs:
   - a CLAUDE.md line, for a fact that always applies
   - a skill or command, for a procedure that applies sometimes
   - the Atelier Brief output style, for how replies should be shaped
   - a hook or mod, only when it must happen every time, change what Claude sees, or show something while it works
2. **Rules Claude trips on.** Hook blocks and refusals that repeat, and corrections the user keeps making for the same thing. Say whether the rule is wrong, unclear or missing.
3. **Dead weight.** Skills, commands, agents, plugins, MCP servers and mod folders with zero use in the window. Note that 30 sessions may miss something seasonal, and say so for anything that looks occasional rather than dead.
4. **Clashes and shouting.** Rules that repeat or contradict each other across CLAUDE.md files, skills and project instructions. Rules written in capitals or as "MUST", "never ever", "no exceptions": newer models take instructions seriously and over-apply shouted ones, so propose a calm wording.
5. **Mod and skill ideas.** At most five, ranked, each tied to evidence from bucket 1 or 2.

## 3. Report

Write the report to `~/.claude/atelier-audits/<YYYY-MM-DD>.md` with the Write tool, then show it in the session. Lead with a short summary: how many sessions, the three biggest findings. Then one table per bucket. End with the **prune list**: numbered lines, each with the exact change (file, what goes, what replaces it), why, and how to undo it.

## 4. Apply, only on a yes

Ask the user to answer the prune list in one line, for example `1 yes, 2 no, 3 later`. Apply only the lines marked yes:

- Files in the Atelier checkout change only through a branch and a pull request, never on `main` directly. Use a git worktree, as the other Atelier skills do.
- A file outside the checkout: back it up beside itself as `<file>.bak.<YYYYmmdd-HHMMSS>-audit` before editing it.
- Turning a plugin off is `/plugin` in Claude Code or `enabledPlugins` in settings.json, never deleting its files.
- An Atelier extra goes off with `bash ~/.claude/atelier/extras/extras.sh off <name>`.

Never delete a skill, plugin, MCP server or session transcript. Finish with the list of what changed and the undo for each.

## Suggested rhythm

Once a month, and again after a new model ships: try a session with a lighter setup and see what the model does without the extra instructions.
