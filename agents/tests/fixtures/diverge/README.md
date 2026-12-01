# Diverge fixtures

Four small static options for one screen, "Rentals out now" at a gear rental desk, plus the SPEC they answer. They exist so a diverge run has something real to trace, compare and rank. All data is invented. Nothing here makes a network request, and nothing needs a build step.

| Option | Structure |
|---|---|
| `opt-1` | One table, one row per rental, sorted by due date, with a Mark returned button on each row. |
| `opt-2` | Three stacked sections (Overdue, Due today, Later), each a grid of cards. |
| `opt-3` | Two panes: a compact list on the left, the selected rental's detail and its Mark returned button on the right. |
| `opt-4` | A repaint of `opt-1`: the same table, columns, order and primary action, with another colour scheme, font and radius. |

`opt-4` is the one the Critic should flag. It is named here and nowhere else in this folder.

## Files

- `SPEC.md`: ten headings, one state (`default`), valid for `skills/spec/tests/spec_gate.py`.
- `opt-<n>/index.html`: the option, one file with its CSS inline.
- `opt-<n>.render-plan.json`: the render plan for that option. The base URL is made up, so the harness runs with `--fixtures-dir`.
- `opt-<n>.branch.diff`: a unified diff that adds that option's file, as the Builder's `.atelier/branch.diff` would, so the Critic can trace it.

## Render one

From the repo root, with `render/` installed:

```
node render/cli.mjs --plan agents/tests/fixtures/diverge/opt-1.render-plan.json --fixtures-dir agents/tests/fixtures/diverge/opt-1 --out <dir>
```

`<dir>` is relative and has no `..`. Do the same for `opt-2` to `opt-4`. Do not commit the shots.
