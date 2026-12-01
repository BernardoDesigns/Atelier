# Walk fixtures

Static prototypes for the task walk (`render/src/walk.mjs`). Plain HTML, a little inline JS, no build step, no external requests.

- `clean/`: Gear Desk, a small rental desk app shell with Inventory and Settings. Settings is a list: Profile, Notifications, Billing, Desk rules.
- `flawed/`: the same prototype with one planted navigation flaw.
- `outline/` and `origin/`: small probes for the outline and the other-origin block. They are test aids, not part of the pair.

Both plan files use `fixturesDir` with a made-up base URL, so nothing listens on a port. `fixturesDir` is read from the working directory, so run from `render/`.

```
cd render
node walk.mjs --plan tests/fixtures/walk/clean.walk-plan.json --script tests/fixtures/walk/clean.script.json --allow-outside
```

## The task

"Turn off text messages for overdue alerts, then save."

`doneWhen` is `{ "text": "Saved" }`. Save shows "Saved" only when a switch changed and "Nothing to save" otherwise. It cannot tell which switch was flipped, so flipping Email instead of Text messages also meets it.

## clean

Four honest steps from the start page: Settings, Notifications, the Text messages switch under "Overdue alerts", Save. `clean.script.json` does exactly that.

## flawed

Two pages differ from `clean/`, and together they make one flaw. The "Notifications" entry in Settings opens an inbox page (`notifications.html`) that says there are no new notifications, with no controls on it. The alert switches are on the "Desk rules" page, under an "Overdue alerts" heading, and nothing on the way suggests it: the Settings list describes Desk rules as "Hold times and late fees".

So the flaw is one: the obvious entry is a dead end and the real controls sit behind a label that does not suggest them. In files, `flawed/notifications.html` is a stub and `flawed/rules.html` carries the switches and Save. Every other file is byte for byte the same as in `clean/`. The top navigation still works on the stub page, so the way out is the shell, not the page.

The task can still be finished in `flawed/`: Settings, Desk rules, Text messages switch, Save (`flawed-detour.script.json`). `flawed.script.json` takes the obvious path instead: Settings, Notifications, scroll, back, then finishes "done" on a page where nothing was changed.
