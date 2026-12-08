# Releasing

Every version gets two write-ups: the technical one in `CHANGELOG.md` and a plain-English one in the README. A release isn't ready until both exist.

**After any Atelier PR merges, release or not:** pull the linked checkout, `git -C ~/LocalDev/Atelier pull --ff-only`. Merged on GitHub isn't installed until then, and every command reads the installed one. Its ref line says `N commits behind origin/main` until you do.

## Checklist

1. **CHANGELOG.md:** move the `[Unreleased]` entries under a new `## [x.y.z] - YYYY-MM-DD` heading, with a one-paragraph summary, and add the link at the bottom.
2. **README release notes:** add an entry at the top of the `## Release notes` section, newest first, in this shape:

   ```
   **[x.y.z](https://github.com/BernardoDesigns/atelier/releases/tag/vx.y.z), Month D, YYYY: a short title**

   A few sentences for a non-technical reader: what changed and why it matters.
   ```

   Write it for someone who has never opened a terminal. Say what the agents or tools can now do, not which files changed. No file names, flags or jargon, and no em dashes. If a technical term is unavoidable, explain it in the same sentence.
3. **Release notes for GitHub:** the release body can reuse the README entry plus the CHANGELOG detail.
4. **Checks:** run every suite (`bash guardrails/tests/run.sh` needs a one-time `cd guardrails/tests && npm ci` first, or its real-compiler cases fail), including `bash tests/release-notes/check.sh`, which fails if any CHANGELOG version is missing its README entry or the newest one isn't first. CI runs the suites a PR touches and every suite on each push to `main` (`.github/workflows/suites.yml`), so a green `suites ok` on main covers the rest; the aurora-usage plugin tests still run locally with `claude plugin test`, and run `bash tests/dev-aliases/check.sh` on the Mac.
5. **Render shard times:** refresh `.github/ci/render-times.json`, which splits the render tests across CI shards. Take the latest green push to `main`: `gh run download <run id> --pattern 'render-report-*' --dir /tmp/render-reports`, then `python3 -I .github/ci/render_times.py /tmp/render-reports/*/render-report.json --source "main run <run id>"`. Commit the new table in a PR. No CI job rewrites it, and a render file missing from it only gets a warning in the shard logs, so a stale table is slow but never red.
6. **Tag:** only after the owner says go. Annotated tag on the merge commit, pushed, then publish the GitHub release.
