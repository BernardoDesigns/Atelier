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

When the host file, `docs/atelier-host.md`, has a `## Commands` section, its
commands are the checks instead (U54), so CI runs what the builds run. Each of
its five lines (Lint, Typecheck, Test, E2E, Build) becomes a check that runs
the command as written. A line that says `none` is skipped and named, in the
output and at the top of the workflow. A `package.json` check the host file
doesn't list is named as left out. A command that runs Playwright, itself or
through the scripts it calls, gets the browser step, and one that names
`firefox` or `webkit` installs those browsers with their system libraries.
A missing line, a placeholder, or a `${{` in a command and the installer
writes nothing and says why.

The package manager comes from the lockfile: `package-lock.json` is npm,
`pnpm-lock.yaml` is pnpm, `yarn.lock` is yarn (Berry when `.yarnrc.yml` or
`packageManager: yarn@2+` says so). No lockfile, or more than one, and the
installer writes nothing and says why.

## Install

From the host repo's root, on a branch:

```sh
python3 ~/.claude/atelier/templates/ci/install.py
git add .github/workflows/checks.yml .github/workflows/paperwork.yml .github/workflows/nightly.yml .github/atelier
```

Commit, push, open a PR. The PR is the first run. Options: `--branch <name>`
if the default branch isn't `main`, `--force` to overwrite an existing
`checks.yml`. Re-run it with `--force` after adding or removing a script, and
after an Atelier update, to pick up the PR paperwork check as it stands.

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

Or let the kit do it, once both checks have run on `main` and the owner says
yes (U54). From the host repo:

```sh
python3 ~/.claude/atelier/templates/ci/require.py            # says what it would do, changes nothing, exits 3
python3 ~/.claude/atelier/templates/ci/require.py --yes      # only after the owner's yes
```

It adds `checks ok` and `paperwork` to the active ruleset that targets the
branch, keeping every rule and check already there, or makes a ruleset named
`main checks` when there is none. It refuses a check that has never run on the
branch, since GitHub would wait for it forever. It needs admin rights on the
repo, and says so when GitHub refuses. `--branch <name>` for another branch,
`--repo owner/name` when the origin remote can't tell it.

## PR paperwork

A second workflow, `paperwork.yml`, reads every PR's description and fails
when one of four things is missing:

- a `Lane:` line: `quick fix`, `logic`, `sketch first` or `sketch first, heavy`
- in every lane but `quick fix`, a `Steps run:` line and a `Steps not run:
  <steps>. Why: <reason>` line that name each of the lane's steps once between
  them (U66), so a skipped step shows whoever opened the PR
- a `## Owed` section where every line ends `Owner: <who>, <lane> lane.`, or
  that holds the one line `none`
- a `## Floor` section with its six lines, each saying what was done, or
  `none` and why in three words or more

Atelier's PR gate already asks for these on the machine that opens a build's
PR. This check asks on GitHub, for every PR, whoever opened it and from
wherever, so a PR opened by hand or from another tool can't skip them. A
refusal lists what is missing and ends with one `Accepts:` line.

The installer copies two scripts into `.github/atelier/`:
`pr-paperwork.sh` and `paperwork-lib.sh`, straight from Atelier's
`guardrails/`. They are the same reader the PR gate uses, so the two can't
disagree about what an Owed line or a Floor line is. Don't edit the copies.
Re-run the installer with `--force` to refresh them.

It is its own workflow so that editing the description runs it again, in a few
seconds, without running the build again. That makes "paperwork" a second
check to require: in the ruleset above, add `paperwork` beside `checks ok`. It
shows in the picker after its first run.

What it can't see, going by the words alone: whether a step on
`Steps run:` really ran, whether the lane is the one the build was opened in, whether a command a Floor line names was really run, and
whether an Owed line for another lane reached that lane's status file. The PR
gate checks those. A PR that is not a build, such as a dependency bump, still
needs the three: `Lane: quick fix`, `none` under Owed, and six Floor lines
that say `none` and why.

## Checks that never ran

GitHub cancels a job it finds no machine for, and shows it red like any other.
It happens most on macOS, where a job can wait 15 minutes first. Nothing was
tested, so it is neither a failure nor a pass: it never ran (U60).

- `.github/workflows/nightly.yml` looks at the newest commit on the default
  branch once a night, at 07:23 UTC, and asks GitHub to run those jobs again.
  With several in one run it asks for one a night, because GitHub refuses a
  second while the first is going. It covers every workflow in the repo, a
  host's own Safari job included. When everything ran, it takes seconds.
- `.github/atelier/never-ran.sh` is its script, copied from `guardrails/`. Run
  it by hand on any commit: `never-ran.sh <owner/repo> <commit>`.

It looks at the default branch only. A PR whose check never ran says so in its
description and may merge on the other checks, and the night after covers it.
GitHub turns scheduled workflows off after 60 days without activity in a
public repo, and starts them late when it is busy.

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
rewrites the expected files. Read the diff before you commit it. The same run
installs the paperwork check into a fixture host and feeds its copy the PR
bodies in `guardrails/tests/fixtures/pr-paperwork/`: each `bad-*.md` is
refused for what it lacks, and the full ones pass. `tests/test_require.py`
runs `require.py` against a stand-in for `gh` (`tests/fake_gh.py`): no write
without `--yes`, other rules kept, a never-run check refused, and a refusal
without admin rights.
