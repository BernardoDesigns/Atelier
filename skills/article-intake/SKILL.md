---
name: article-intake
description: Read a batch of articles (PDFs, links or pasted text) about Claude, Claude Code or AI design tooling, summarize each, compare every idea against Bernardo's current setup (Atelier, Eames, Rand, his aliases and mods), and hand back a ranked shortlist of what's genuinely new, plus a running reading log. Use when the user shares articles and asks what's worth adopting, or types /article-intake.
---

# Article intake

Bernardo reads a lot about Claude and AI design tooling, then asks which ideas are worth adopting. Most articles sell tools he already owns. The job is to find the few that are new or better for him, and to remember the verdicts so the next batch doesn't start from scratch.

## 1. Find the batch

The user names a folder, files or links. With no folder named: in Claude Code, the current directory; in a claude.ai project, the project files. Read **every** article in the batch, all the way through. Convert PDFs to text first when you can (`pdftotext -layout`), which is cheaper than reading pages as images. If the user said a number and you find a different one, say so.

## 2. Load what he already has

Read only what you need, from the first place that exists:

- **Atelier** (his public Claude Code config): `~/.claude/atelier/README.md` (the "What's in the repo" and release notes sections), the top of `CHANGELOG.md`, `global/CLAUDE.md`, the names in `commands/`, `skills/`, `agents/`, `guardrails/`, `extras/`. In a project without the repo, use the project's knowledge files and memory about Atelier.
- **Plans:** `~/LocalDev/plans/` (STATUS.md, BUILD-PLAN.md) or the project's plan docs.
- **His installed skills, plugins and MCP servers:** the skill list this session shows, and `mcp/servers.json` in Atelier.
- **The reading log** (step 5). Anything already marked adopted, declined or parked is not pitched again unless the article adds something new about it, and then you say what changed.

## 3. Sort every idea

For each article, pull out every concrete idea (a technique, tool, skill, setting, habit). Put each in exactly one bucket:

- **New:** he doesn't have it, and it fits how he works.
- **Better:** he has a version, and this one is clearly better in a way you can name.
- **Already have:** name where it lives in his setup.
- **Skip:** not his lane, or hype. One line why.

Claims in articles are the author's, often dated and sometimes wrong. Anything that depends on a current product feature, price or plan gets a "check first" note, and you search the web for it when the answer would change the ranking.

## 4. Hand it back

Write one markdown file (his default format), casual and plain: no em dashes, no hype, a metaphor where it helps. Shape:

1. **The short version:** two or three sentences.
2. **The articles:** a table with one row each: title and author, the gist in two sentences, signal for him (high, medium, low).
3. **The shortlist:** "New" and "Better" items only, ranked by value for effort. Each has: what it is, the source article(s), why it fits *him* (with evidence from his setup, such as a file, a habit or a past decision), and effort (S under 2 hours, M half a day, L several sessions).
4. **Already in your kit:** a table mapping each skipped idea to where he already has it.
5. **Next step:** "pick the numbers you want and I'll write the plan."

Don't build anything. He approves items first.

## 5. Update the reading log

Append the batch to the reading log: in Claude Code `~/LocalDev/plans/reading-log.md`, in a claude.ai project `research/reading-log.md` in the project files. Create it with a one-line header if it's missing. Per batch:

```
## <YYYY-MM-DD> batch, <n> articles
- Shortlist: <path to the file from step 4>
- Pitched: <item>, <item>, ...
- Decisions: pending
```

When he picks, update `Decisions:` with what he adopted, declined or parked. That line is what stops the next batch from pitching the same thing twice.
