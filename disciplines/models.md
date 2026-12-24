# Which model does the work

Atelier follows Anthropic's published advice for each model and names models by alias (`fable`, `opus`, `sonnet`), so a new release arrives without an edit here. Read this before the Builder starts, for the gap test's dry run too.

Checked against Anthropic's pages: 2026-12-24
Models then: Fable 5.2, Opus 5.6, Sonnet 5.6, Haiku 5.5

## Pick the Builder's model

Take the first line that fits.

1. **The owner named one.** In the message that starts the build ("on opus"), or as a standing line in the host repo's `AGENTS.md` or `CLAUDE.md`: `Builder model: fable for lib/, app/api/ | <why>`. Work that touches those paths takes it. If two fit, the stronger model wins.
2. **`fable`** for the longest and hardest work: hours long, a new architecture, a mistake that is costly and hard to spot (publishing, syncing, sign-in), or a build that failed on `opus`: the same blocker twice, though the Builder had all it needed. If it skipped a step or lacked an answer, a stronger model is not the fix.
3. **`sonnet`** for a small, well-scoped view: the sketch first lane (not heavy), a picked sketch, parts the host already has, and nothing saved, published, sent or signed in.
4. **`opus`** for everything else, and whenever you can't tell.

Say it in one line before the build opens, and go on without waiting: `Builder on Fable: touches lib/, the owner's standing pick.` Pass the alias as `model` each time you run the `builder` agent. Keep it for every pass, unless line 2 moves it up. When one part is clearly harder than another, `~/.claude/atelier/disciplines/pieces.md` says when to give each its own model. Put `Models: Builder <alias>, Critic opus` in the report and in the PR body.

**A quick fix** has no Builder: this session does the work, on the model it was started with. If line 1 names another for these files, say so once before the first edit (`This session is on Opus and lib/ is set to Fable: switch with /model fable, or say go on`) and wait.

**If a model isn't available**, use the next one down, `fable` to `opus` to `sonnet`, and say so in the same line.

## The other agents

- **Critic, Eames, Rand, Design Director:** `opus`. Judging is complex work.
- **Walker:** `sonnet`. One short task.

## What Anthropic says

| Model | In their words | Price per million tokens, in and out |
|---|---|---|
| Fable | "your hardest and longest-running tasks" | $8, $40 |
| Opus | "the recommended starting point for most coding and other complex, multi-step work" | $4, $20 |
| Sonnet | "lighter, well-scoped tasks" | $2, $10 |

- On moving up: when the model "clearly tried and still got it wrong". Leave effort at the model's default.
- Sources: <https://code.claude.com/docs/en/model-config>, <https://platform.claude.com/docs/en/about-claude/models/choosing-a-model>, <https://claude.com/blog/claude-model-and-effort-level-in-claude-code>, and the announcement of each release.

When a new model ships, read those pages again, change the lines above that no longer match, and move the date. Then do the Model change step in `RELEASING.md`.
