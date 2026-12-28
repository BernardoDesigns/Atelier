# Releasing

Every version gets two write-ups: the technical one in `CHANGELOG.md` and a plain-English one in the README. A release isn't ready until both exist.

**After any Atelier PR merges, release or not:** the linked checkout has to be pulled. A new Claude Code session does it, unless a build is open (`guardrails/session-start.sh`, U115). By hand: `git -C ~/LocalDev/Atelier pull --ff-only`. Merged on GitHub isn't installed until then, and every command reads the installed one. Its ref line says `N commits behind origin/main` until you do.

## Checklist

1. **CHANGELOG.md:** move the `[Unreleased]` entries under a new `## [x.y.z] - YYYY-MM-DD` heading, with a one-paragraph summary, and add the link at the bottom.
   Under that heading goes a `### Rivals` section, as "The simplest rival" below says. The release notes check fails a version from 2.6.0 on without one.
2. **README release notes:** add an entry at the top of the `## Release notes` section, newest first, in this shape:

   ```
   **[x.y.z](https://github.com/BernardoDesigns/atelier/releases/tag/vx.y.z), Month D, YYYY: a short title**

   A few sentences for a non-technical reader: what changed and why it matters.
   ```

   Write it for someone who has never opened a terminal. Say what the agents or tools can now do, not which files changed. No file names, flags or jargon, and no em dashes. If a technical term is unavoidable, explain it in the same sentence.
3. **Release notes for GitHub:** the release body can reuse the README entry plus the CHANGELOG detail.
4. **Checks:** run every suite (`bash guardrails/tests/run.sh` needs a one-time `cd guardrails/tests && npm ci` first, or its real-compiler cases fail), including `bash tests/release-notes/check.sh`, which fails if any CHANGELOG version is missing its README entry or the newest one isn't first. CI runs the suites a PR touches and every suite on each push to `main` (`.github/workflows/suites.yml`), so a green `suites ok` on main covers the rest; the aurora-usage plugin tests still run locally with `claude plugin test`, and run `bash tests/dev-aliases/check.sh` on the Mac.
5. **Render shard times:** refresh `.github/ci/render-times.json`, which splits the render tests across CI shards. Take the latest green push to `main`: `gh run download <run id> --pattern 'render-report-*' --dir /tmp/render-reports`, then `python3 -I .github/ci/render_times.py /tmp/render-reports/*/render-report.json --source "main run <run id>"`. Commit the new table in a PR. No CI job rewrites it, and a render file missing from it only gets a warning in the shard logs, so a stale table is slow but never red.
6. **Model change (U51):** did the model behind the Builder, the Critic or the walker change since the last release? Look at the `model:` line in `agents/builder.md`, `agents/critic.md` and `agents/walker.md`, and at what those names point to today: `sonnet` and `opus` are aliases, so a new model can arrive with no line in this repo changing. Read Anthropic's pages named in `disciplines/models.md` again, bring its picks in line with them, and move its date. If one changed, rerun one benchmark ticket with a known answer (`evals/tickets/04-destructive-confirm`, scored with `evals/calibration/SCORING.md`) on the new model, and compare it with the last scored run. Then read the agent and skill files for instructions written around the old model's habits (a warning it no longer needs, a step it now skips, a workaround for a mistake it stopped making). Fix them one at a time, and rerun the ticket after each fix, so a fix that makes things worse is caught on its own. The CHANGELOG section says what happened in one line, `Model change: none` or `Model change: <agent> moved from <old> to <new>; reran <ticket>: <result before and after>`. The release notes check fails a version from 2.10.0 on without that line, and a line that names a change but no rerun.
7. **Tag:** first ask GitHub about the exact commit, `python3 -I -B guardrails/release-check.py <merge commit>` (U79). It refuses a commit that is red, still running or never checked, and names the check. Wait or fix, and never tag past it. Then tag only after the owner says go. The message that asks for the go lists what the release still owes, one line each, above the question. A debt that is only in the notes is easy to miss. Annotated tag on the merge commit, pushed, then publish the GitHub release.

## The simplest rival

A new mechanism earns its place by beating the plain version, or by tying it at lower cost. A mechanism is anything that adds a step, an agent call or a check to how the work runs: a second ranking, an extra Critic pass, a new gate. A new rule in a contract file is not one.

Every release that adds a mechanism says so in its CHANGELOG section, one row each:

```
### Rivals

| Mechanism | Plain version | Result | Cost |
|---|---|---|---|
| A second Critic ranks too (U18) | One Critic ranks | <what each did on the same set, in numbers> | <what the mechanism adds per run> |
```

- **The plain version** is what was there before, or the least that could do the job. Name it so somebody could run it.
- **Same set, both sides.** Use the calibration set (`evals/calibration/`) or a fixture in the repo, and say which. Say how many runs, because one run of each proves little.
- **Run each side more than once before blaming the mechanism's cause.** Two Critics given the same thing in the same order can disagree. A difference only counts for the mechanism when it is bigger than the difference between two plain runs.
- **Result** is numbers, then one word: `wins`, `ties` or `loses`. Say what the set can't show. An easy set that ties is a tie, not a win.
- **Cost** is what the mechanism adds each time it runs: agent calls, tokens, seconds.
- **A mechanism that loses, or ties at higher cost, is cut or reworked.** That is the owner's call. Bring it with the row, before the tag, and never tag past it.
- A mechanism nobody has tested yet gets a row too, with `not tested, <reason>` as its result, and the test goes under what the release still owes.
- A release with no new mechanism writes `None, no new mechanism.` under the heading.
