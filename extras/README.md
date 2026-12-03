# Atelier extras

Five small add-ons, each one on trial. They came out of a batch of articles about how people get the most out of Claude (Dec 2026), filtered down to the ideas Atelier didn't already have. None of them is on until you turn it on, and each one has its own off switch that is a full uninstall.

Think of them as attachments for a tool you already own. Clip one on, use it for a week, unclip it if it doesn't earn its keep.

## The switchboard

```bash
bash ~/.claude/atelier/extras/extras.sh status          # what's on
bash ~/.claude/atelier/extras/extras.sh on all          # try all five
bash ~/.claude/atelier/extras/extras.sh off brief-style # drop one (full uninstall)
bash ~/.claude/atelier/extras/extras.sh off all         # drop them all
```

Restart Claude Code (and the desktop app) after a change.

- **on** adds links into `~/.claude` and entries to `~/.claude/settings.json`. Nothing is copied.
- **off** removes exactly what **on** added: the links (only ones pointing into this repo) and the settings entries (only Atelier's). Your other keys, hooks, skills and mod folders stay. If **on** switched your output style, **off** puts the old one back.
- `settings.json` is backed up beside itself before every change, as `settings.json.bak.<date>-<time>-extras-<name>`.
- What's on is remembered per machine in `~/.claude/atelier-extras.json`, and `setup.sh` re-applies it, so a `git pull` plus `setup.sh` keeps the same extras on. A machine that never turned one on is left alone.
- The files themselves stay in the repo. To remove an extra for good, turn it off and delete its folder in a PR.

## The five

| Name | What you get | Quick off, without uninstalling |
|---|---|---|
| `setup-audit` | `/setup-audit`: reads your last 30 Claude Code sessions, finds what you keep retyping, what Claude keeps tripping on and what never gets used, then proposes a prune list you approve line by line | Just don't type it |
| `brief-style` | The **Atelier Brief** output style: every report opens with what needs you, whether it's done, a short summary and what went wrong. Batched questions come with recommended answers. Replaces the "same working rules" block in pickup prompts | `/config`, then pick another output style |
| `planner-link` | A chat or project thread with folder access plans, Claude Code builds, and nobody copy-pastes. `/checkpoint` writes `.atelier/checkpoint.md` for the planner to read; the planner writes `.atelier/planner-note.md`, which the next session picks up on start | Start one session with `ATELIER_PLANNER=off claude` |
| `article-intake` | `/article-intake`: read a batch of articles, compare every idea with Atelier, rank what's new, and keep a reading log so the next batch doesn't re-pitch old ideas | Just don't type it |
| `cache-clock` | A second row above the prompt: `cache ▸ 42:10 left (1h)`. It turns yellow under 10 minutes and red when the cache has gone cold, with a Compact button | `/cache-clock off` (remembered in every session) |

### setup-audit

Files: `skills/setup-audit/SKILL.md`, `skills/setup-audit/digest.py`. The digest is read-only and stdlib Python. It reads transcripts from `~/.claude/projects/`, so its output can hold anything you typed: the report is written to `~/.claude/atelier-audits/`, outside this public repo. Changes to Atelier files go through a branch and a PR, other files get a `.bak` first, and nothing is ever deleted.

### brief-style

File: `output-styles/atelier-brief.md`. It keeps Claude Code's coding instructions (`keep-coding-instructions: true`) and adds the reply order on top. For claude.ai chats, paste the "Reply order" section into Settings > Profile > personal preferences.

### planner-link

Files: `planner-link/inbox.sh` (a SessionStart hook on startup, resume and clear) and `skills/checkpoint/SKILL.md`. The loop:

1. In Claude Code, type `/checkpoint` at a stopping point.
2. In the planner chat or project thread (with folder access to the repo), say "read my checkpoint in ~/LocalDev/<repo>". It reviews against the plan and writes its next instructions to `.atelier/planner-note.md`.
3. The next Claude Code session in that repo starts with the note as context, says it picked it up, and files it under `.atelier/planner-notes/` so it's delivered once.

The hook fails open: no note, bad input or a missing `jq` means no output and a normal start. `.atelier/` is scratch in every Atelier repo and should be in that repo's `.gitignore`.

### article-intake

File: `skills/article-intake/SKILL.md`. The reading log lives in `~/LocalDev/plans/reading-log.md` (Claude Code) or `research/reading-log.md` in a claude.ai project's files.

### cache-clock

Folder: `aurora-usage/cache-clock/`, a mod beside the Aurora billboard rather than inside it, so either can go without the other. It assumes the 1-hour cache a subscription gets; `/cache-clock ttl 5m` switches to the 5 minutes an API key gets. It counts from the last answer in this session, which is when the cache was last refreshed. It makes no network call and reads no files.

## Tests

```bash
bash extras/tests/check.sh                     # switchboard, inbox hook, digest
claude plugin test aurora-usage/cache-clock    # the mod
```
