# Walk fixtures

Static prototypes for the task walk (`render/src/walk.mjs`). Plain HTML, a little inline JS, no build step, no external requests.

- `clean/`: Gear Desk, a small rental desk app shell with Inventory and Settings. Settings is a list: Profile, Notifications, Billing, Desk rules.
- `flawed/`: the same prototype with one planted navigation flaw.
- `outline/`, `origin/`, `hidden-done/`, `busy/`, `escape/`: small probes for the outline and its names, the other-origin block, doneWhen's idea of visible text, a page that freezes, and the ways out of the tab (`window.open`, a `target=_blank` form, a service worker, a socket). They are test aids, not part of the pair.
- `preflight/`: U56's preflight. `index.html` fetches `/api/suggested.json`; `limited.html` fetches `/api/answer`, which `_status.json` answers with 429 (the fixture routes read `_status.json` as a test aid).

Both plan files use `fixturesDir` with a made-up base URL, so nothing listens on a port. `fixturesDir` is read from the working directory, so run from `render/`.

```
cd render
node walk.mjs --plan tests/fixtures/walk/clean.walk-plan.json --script tests/fixtures/walk/clean.script.json --allow-outside
```

## The task

"Turn off text messages for overdue alerts, then save."

`doneWhen` is `{ "text": "Saved. Overdue alerts: email only." }`. Save always confirms with what the page now holds: on the page with the overdue alert switches it says `Saved. Overdue alerts: text messages and email.`, `... email only.`, `... text messages only.` or `... none.`, so the sentence above is only on screen when text messages are off and email is still on. Saving after changing something else (the grace days field, the email switch) shows a different sentence, so it does not count. The Desk rules page in `clean/` has no alert switches and just says `Saved.`.

## clean

Four honest steps from the start page: Settings, Notifications, the Text messages switch under "Overdue alerts", Save. `clean.script.json` does exactly that.

## flawed

Two pages differ from `clean/`, and together they make one flaw. The "Notifications" entry in Settings opens an inbox page (`notifications.html`) that says there are no new notifications, with no controls on it. The alert switches are on the "Desk rules" page, under an "Overdue alerts" heading, and nothing on the way suggests it: the Settings list describes Desk rules as "Hold times and late fees".

So the flaw is one: the obvious entry is a dead end and the real controls sit behind a label that does not suggest them. In files, `flawed/notifications.html` is a stub and `flawed/rules.html` carries the switches and Save. Every other file is byte for byte the same as in `clean/`. The top navigation still works on the stub page, so the way out is the shell, not the page.

The task can still be finished in `flawed/`: Settings, Desk rules, Text messages switch, Save (`flawed-detour.script.json`).

## The three scripts and what the log says about them

Each starts with a `look`, which is not a step.

| script | steps | summary (`steps, unsure, backtracks, deadEnds, errors, rejected`) | doneWhen |
| --- | --- | --- | --- |
| `clean.script.json`: click Settings, click Notifications, click Text messages, click Save, finish done | 4 | 4, 0, 0, 0, 0, 0 | `metAtStep` 4, `met` true |
| `flawed.script.json`: click Settings, click Notifications, scroll down, back, finish done | 4 | 4, 2, 1, 1, 0, 0 | `metAtStep` null, `met` false |
| `flawed-detour.script.json`: click Settings, click Desk rules, click Text messages, click Save, finish done | 4 | 4, 1, 0, 0, 0, 0 | `metAtStep` 4, `met` true |

In the flawed obvious path the scroll is the dead end (the stub page cannot scroll, and the result says so) and `back` is the backtrack.
