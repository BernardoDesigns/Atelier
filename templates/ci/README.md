# Host CI kit

Gives a host repo (the portfolio first) CI from day one. One command reads the
host's `package.json` and writes `.github/workflows/checks.yml` with only the
checks it has a script for.

| Check | Scripts that count, first match wins |
|---|---|
| typecheck | `typecheck`, `type-check`, `check-types`, `tsc` |
| lint | `lint` |
| test | `test:unit`, `test` |
| build | `build` |
| storybook | `build-storybook`, `build:storybook`, `storybook:build` |

A check with no script is left out and listed, in the installer's output and at
the top of the workflow. npm's placeholder `test` script ("no test specified")
counts as missing. Nothing is faked to get green.

The package manager comes from the lockfile: `package-lock.json` is npm,
`pnpm-lock.yaml` is pnpm, `yarn.lock` is yarn (Berry when `.yarnrc.yml` or
`packageManager: yarn@2+` says so). No lockfile, or more than one, and the
installer writes nothing and says why.

## Install

From the host repo's root, on a branch:

```sh
python3 ~/.claude/atelier/templates/ci/install.py
git add .github/workflows/checks.yml
```

Commit, push, open a PR. The PR is the first run. Options: `--branch <name>`
if the default branch isn't `main`, `--force` to overwrite an existing
`checks.yml`. Re-run it with `--force` after adding or removing a script.

No checks on the first PR of a brand-new repo? GitHub sometimes misses a PR
opened right after the repo was created. Close and reopen the PR.

## What each run does

Every check is its own job on `ubuntu-latest`, in parallel, so a red check
names what broke. Each one installs from the lockfile with the package
manager's cache. When the host has Playwright and a test check, the test job
caches the Chromium download, keyed on the Playwright version. A Next.js host
also keeps `.next/cache` between builds. Node comes from `.nvmrc`,
`.node-version` or `engines.node`, else 24. The target is a typical PR checked
in under 3 minutes. Jobs carry no fixed sleeps, and the 20-minute job timeout
only catches a hang.

The test job installs Chromium only. If the host's tests need Firefox or
WebKit, change that step to install them with `--with-deps`.

## Require "checks ok"

"checks ok" waits for every check and fails if any of them failed or was
skipped. It's the one check to require, so adding or dropping a check never
means editing branch rules.

It only shows up in the picker after it has run once, so open the first PR
before you start.

1. On GitHub, open the repo's **Settings**, then **Rules**, then **Rulesets**.
2. **New ruleset**, then **New branch ruleset**. Name it `main`, set
   **Enforcement status** to **Active**.
3. Under **Target branches**, **Add target**, then **Include default branch**.
4. Tick **Require status checks to pass**.
5. **Add checks**, type `checks ok`, pick it (source: GitHub Actions).
6. **Create**.

After that, GitHub refuses a direct push to `main` unless "checks ok" already
passed on that commit, so changes go through a PR.

## Vercel previews

Preview deployments come from Vercel's GitHub app, not this workflow. They
show up as their own check on the PR. The workflow doesn't deploy, and it
needs no Vercel token.

## Frozen walks (N5)

When `e2e/frozen/` holds replays frozen from passed walks (see
`render/README.md`, Frozen walks), the installer adds an `e2e` check. It
installs, restores the cached Chromium, and runs
`playwright test --config e2e/frozen/playwright.config.ts`. A static replay
runs the build script first, since it serves the built folder. A server-mode
replay leaves the build to Playwright's `webServer`. Like every other check,
it feeds "checks ok". The target is under 90 seconds added on a small host.

The installer adds the check only when the folder has replays, so re-run it
with `--force` after the first freeze. It refuses, writing nothing, when there
are replays but `@playwright/test` isn't a dependency or the config is
missing, so frozen walks never silently stop running.

## Tests

`bash templates/ci/tests/check.sh` runs each `tests/fixtures/<name>/` host
through the installer and compares the result with `tests/expected/<name>.yml`.
After a deliberate change, `UPDATE=1 python3 -I templates/ci/tests/test_install.py`
rewrites the expected files. Read the diff before you commit it.
