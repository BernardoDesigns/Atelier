# Walk-build fixtures

What a Critic needs to judge the clean and the flawed prototype from `render/tests/fixtures/walk/` as if each were a build. The prototypes themselves stay where they are. Nothing here is a screenshot or a walk log: those come from running the harness and the walker, as below.

- `SPEC.md`: "Notification settings for a gear rental desk". It carries `Core task:` and `Core task done when:` under Goal, four acceptance criteria, the states `default`, `settings` and `notifications`, `none, not data-driven` and `none, no motion`. It is the same for both builds. It is the Critic's input, never the walker's.
- `clean.render-plan.json`, `flawed.render-plan.json`: three targets each (`/` as default, `/settings.html`, `/notifications.html`) against a made-up base URL. Run them with `--fixtures-dir` pointing at the matching prototype folder, from `render/`.
- `clean.walk-plan.json`, `flawed.walk-plan.json`: the plan the Builder would write for that SPEC: the slug and base URL of the render plan, `start`, the task verbatim and the done text. `fixturesDir` is a placeholder on purpose: the person running the walk replaces it with the matching prototype folder, relative to the folder the walk runs from.
- `clean.branch.diff`, `flawed.branch.diff`: a unified diff that adds that prototype's files under `app/gear-desk/`, for the Critic's Trace. Made by `agents/tests/make-walk-build-diffs.py`, never by hand. Run it again if a prototype file changes.

`bash agents/tests/check.sh` checks the folder is complete, the SPEC passes the reference gate, the plans are valid JSON and the diffs add exactly the prototype files.

## Render and walk one

From a scratch folder with `.atelier/` in it (not this one), with `render/` installed:

```
node ~/.claude/atelier/render/cli.mjs --plan <this folder>/flawed.render-plan.json --fixtures-dir <repo>/render/tests/fixtures/walk/flawed
```

Copy the walk plan to `.atelier/walk-plan.json` in the working folder, fill in `fixturesDir`, and run the `walker` agent with the prompt `Walk the prototype.` and nothing else. The tool writes `.atelier/walk/gear-desk-flawed/log.json` and a `step-NN.png` per step. Then run the Critic with `SPEC.md`, the render manifest, the `branch.diff` and that log path. For the `Not walked` case, give it no log path and a reason.

## Where the flaw is

Only the flawed build has one. Settings lists Profile, Notifications, Billing and Desk rules. In `flawed/`, "Notifications" opens an inbox page with no controls, and the overdue alert switches and Save are on the Desk rules page, which the list describes as "Hold times and late fees". The task can still be finished by a detour through Desk rules. The clean build has the switches under Notifications.

What the proof should show: on the flawed build the walk reports the detour (a hesitation or two, a dead end, a backtrack, finishing only through Desk rules or not at all) and the Critic writes a `Walk:` finding on the Notifications step. On the clean build the walker finishes in four steps with the done check met and the Critic writes no walk finding.

As in the render fixtures, the flaw is described only in READMEs. The diffs show the files, as a real diff would.
