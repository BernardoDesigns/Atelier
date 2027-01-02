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
git add .github/workflows .github/atelier
```

Commit, push, open a PR. The PR is the first run. Options: `--branch <name>`
if the default branch isn't `main`, `--force` to overwrite an existing
`checks.yml`. After an Atelier update, re-run it with `--keep-checks`: that
refreshes the PR paperwork, nightly and new-tests files and leaves `checks.yml` alone, with
whatever you tuned in it. You don't have to remember: a new session and `/build` both say when a
project's copies are older than Atelier's last release (`guardrails/kit-check.sh`), and `--stale` names the files and writes nothing. After adding or removing a script, re-run it with
`--force`, which rewrites `checks.yml` too, so put your own changes back.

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
  them (U66), so a skipped step shows whoever opened the PR. The gap test and
  the Critic can't be skipped (U69) without a `Nothing built: <reason>` line or
  `Skipped on the owner's word: "<their words>"`, and a gap test that ran says
  `Gap test: <n> gaps, <n> answered`. A log of guesses that ran is in the body
  too (U76): `Assumptions: <n> logged`, then `- A1: <the choice>` for each, or
  `Assumptions: <n> logged, listed in #<PR>` in a stack. When the Critic ran, a
  `Last fix:` line says a fresh Critic read the last fix, or `none` and why (U104), and
  `Critic read up to: <commit>` names the version it read (U113). Code committed
  after that is refused, with the commits nobody read. Docs and the base branch
  merged in don't count, but a change made and then taken back does. The owner can let
  the rest through: `Critic read up to: <commit>, the rest on the owner's word:
  "<their words>"`. By hand, with the work committed:
  `python3 .github/atelier/read-up-to.py <file with the description> origin/main`
- a `## Owed` section where every line ends `Owner: <who>, <lane> lane.`, or
  that holds the one line `none`
- a `## Floor` section with its six lines, each saying what was done, or
  `none` and why in three words or more

Atelier's PR gate already asks for these on the machine that opens a build's
PR. This check asks on GitHub, for every PR, whoever opened it and from
wherever, so a PR opened by hand or from another tool can't skip them. A
refusal lists what is missing and ends with one `Accepts:` line.

Then it reads the files the PR changes (U70), with `pr-files.sh`, so it doesn't
matter whether they were edited by hand, by Claude or by a script:

- A locked file, one under a rule in the base branch's
  `.claude/lane-rules.json`, or that file and this check's own, needs the owner's yes on a
  line that names the rule: `Locked files: <rule, rule> | asked: "<the
  question>" | "<their words>" | <yyyy-mm-dd hh:mm>`. The question has to name
  each rule too (U80), so a yes to something else opens nothing. A repo with no
  such file has no locks here.
- A quick fix that changes a locked file says `Steps run: Critic` and has its
  `Last fix:` and `Critic read up to:` lines (U107, U113). Refreshing this kit's own copies isn't counted.
- A new folder under `docs/sketches/` names the real components it is drawn
  from, with where each came from, or says `none, everything is new`. Older
  sketches are left alone.
- `Nothing built:` is refused on a PR that changes code.
- A PR that says it makes something faster carries `Speed: <what> | before
  <time> | after <time> | <how, and how many runs>`, three runs or more (U95).
- What the PR leaves in the repo's own lists (U82, U83, U85), read by
  `pr-ledgers.py`. A `Finding:` line whose words are in
  the branch's own file in `docs/atelier-findings/` (U116), or `none` and why.
  `Reversals: none`, or a table whose rows are in that file. Lines already in the
  shared `docs/atelier-findings.md` still count. A new line in `docs/atelier-try-it.md` when an
  Owed line hands a person a check (`docs/eyeball-list.md` counts too), and that
  line says why it has to be them: a phone, by ear, real time, or `Needs:` and
  what (U100). A line that Claude owes is under `## Owed` in
  `docs/atelier-status.md`, or says `Not filed: <why>` (U105). And a
  failing test that the description explains away is written down once, under
  `## Known failures` in `docs/atelier-findings.md`. The second PR that explains it away is refused until it
  is fixed, or the owner's words say to leave it. A sketch first PR also waits
  for any test that is down twice.

The scripts run as the base branch has them, so a PR can't rewrite the check
that reads it. A new version counts from the PR after the one that brings it.

It can't stop a PR that edits `paperwork.yml` itself, though that shows as a
locked file until it does. It can't tell whether the quoted words were really said, or whether a component
a sketch names was used or redrawn.

Ask before the PR opens (U91), with the work committed and `main` fetched:

```sh
bash .github/atelier/pr-check.sh <file with the description>
```

It runs the same scripts on your draft, so the first run on GitHub is
green. It reads this branch's copy of them, not the base's.

The installer copies eight scripts into `.github/atelier/`:
`pr-paperwork.sh`, `paperwork-lib.sh`, `pr-files.sh`, `pr-ledgers.py`,
`pr-check.sh`, `lane-lib.sh`, `read-up-to.py` and `sketch-check.py`, straight from Atelier's
`guardrails/`. They are the same readers the PR gate and the sketch round use, so the two can't
disagree about what an Owed line or a Floor line is. Don't edit the copies.
Re-run the installer with `--keep-checks` to refresh them.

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

## New browser tests, five runs in a row

A browser test that passes once and fails the next day turns main red for
everybody. So in a repo with `@playwright/test`, a third workflow,
`new-tests.yml`, runs each browser test file a PR adds or changes five times
before the merge (U89), with `.github/atelier/new-tests.py`:

- Five fresh runs, each with its own server, the way the suite really runs.
  Retries are 0 whatever the config says. It stops at the first failure and
  names the test and the run.
- A PR with no such file is done in seconds, before anything is installed.
- A file whose Playwright project depends on another one runs the suite's own
  way the first time, and alone the other four. Otherwise each run brings every
  test of the other project along.
- The runs stop at 20 minutes in all. The first run times each file, and the
  ones that don't fit four more are left out, longest first. Each one left out
  is named, as a warning on the PR, with how often it did run.
- The command comes from `package.json`: the script that calls
  `playwright test` with the config that owns the file, and whatever the script
  does before that, such as a build.

When a suite needs more than that, say so in `.github/new-tests.json`, which is
the host's own file. The installer never writes it:

```json
{"suites": [
  {"config": "playwright.config.ts", "before": "npm run build-storybook", "args": "--project=chromium"},
  {"config": "playwright.hosted.config.ts", "before": "npm run build && if [ -n \"$GITHUB_ACTIONS\" ]; then chmod -R a-w app data; fi", "env": {"DEMO_MODE": "readonly"}}
]}
```

Only `config` is needed. With this file, a suite it doesn't list isn't run, and
its files are named as left out.

**Copy the whole setup, not only the build** (U110). When a workflow already
runs the suite, read every step it has before the tests, and put each one here.
Canon's hosted suite checks that the app can't write to its own folder. Its
merge check made the folder read-only first, this file didn't, and the suite
failed on every run of its first two nights. The second line above shows such a
step, on GitHub only, so nobody's own copy gets locked. The installer names the
workflows to read. Then run the check once by hand and see it pass.

What it can't see: a test the PR doesn't change, even when the PR's code or a
helper file makes it shaky. A test that fails one time in five is caught about
two times in three, and a rarer one less often. The files run by themselves, so
a failure that needs a busy machine may not show: a Canon test that held alone
failed 10 of 12 times on an overloaded one. The nightly hunt runs under the
whole suite's load.

"new browser tests" shows up as its own check. Require it like the other two
once it has run, or leave it as a red mark that stops a merge on green.

A host with checks and paperwork of its own, such as the portfolio, takes this
part alone: `install.py --tests-only`, which also brings the nightly hunt and
the two warnings below. It brings one check on the description too, `pr
steps` (U98), because a host's own check never asks for the gap test and the
Critic. `pr-steps.yml` reads the lane in the host's words, such as `Lane: site
and cms, logic`, and asks for the steps lines above, the version the Critic read included. A host with the kit's
`paperwork.yml` doesn't get it. Ask before the PR opens:
`bash .github/atelier/pr-steps.sh <file with the description>` and
`python3 .github/atelier/read-up-to.py <file with the description> origin/main`.

By hand, before the push, with the work committed:
`python3 .github/atelier/new-tests.py origin/main`.

## Published content, for a host with a CMS

What the owner publishes lives in the repo beside the code. A build that carries
an old copy of a page would undo a publish, and Git sees no conflict (U112). Name
what the CMS writes in `.github/published-content.json`, then run the installer
in any of its ways:

```json
{"published": ["content/", "public/media/"], "except": ["content/case-studies/sample-*"]}
```

It writes `published-content.yml` and its script. A pull request that changes,
adds or deletes a file on the list goes red, and the log shows the words before
and after. An entry that ends in `/` is a folder, and `*` stands for anything in
a file's name. When a pull request writes the list, an entry that matches no
file is an error, because it protects nothing. Leave the tests' own samples out
with `except`. The list is read from the base branch, so a pull request can't
shorten it first.

When the owner asked for content to move, the description says so, with the
question that named the files. Name them by path the first time the owner sees
the change, so their one yes counts (C116):

`Published files: content/site.json | asked: "May I add a field to content/site.json?" | "yes" | 2026-12-28 13:13`

Publishing from the CMS goes straight to the main branch and never meets it.
"published content" is its own check, so require it once it has run. Until then
it only shows red. By hand, before a push, with the work committed:
`python3 .github/atelier/published-content.py - origin/main`.

## The nightly hunt for older shaky tests

A fourth workflow, `shaky-tests.yml` (U92), is for the tests that were there
already. Once a night it runs every browser suite on the default branch, whole,
up to twenty times inside 100 minutes, with no retries. It reads the same
`.github/new-tests.json`. `NIGHT_RUNS` and `NIGHT_MINUTES` in the workflow's
`env` set other limits, such as fewer runs in a private repo.

- A test that fails on some runs and passes on others gets a line under
  `## Known failures` in `docs/atelier-findings.md`, in a pull request of its
  own. Seen again on a later night, the line gets a second date, and then the
  test is fixed before the next feature.
- Beside it, a job of its own reads the runs on the default branch that failed
  since the last hunt (U120). A browser test that failed there and passed on a
  later run goes on the same list, with the day it failed. If a real bug was
  fixed in between, take the line out of that pull request.
- It reads pull requests' runs as well (U127), so it works in a project that runs
  its browser tests only there. A failure on a pull request counts only when the
  same commit had a later run that was green throughout. Pull requests from forks
  are left out, and so is a test file that isn't on the default branch yet.
- A test that fails on every run is broken, not shaky. The night goes red, and
  stops after five runs.
- A rare failure takes more than one night. A test that fails one time in
  twenty is caught by 18 runs about three times in five, and by five runs one
  time in four.
- With more than one suite, a tenth of the time is split evenly and the rest by
  how many tests each suite has (U118). They run in the order the settings give,
  and time a suite doesn't use goes to the ones after it. So put the biggest
  first where the builds allow it.
- A suite too slow for two whole runs is named, with a warning. That can be one
  with few tests that are each very slow, because the split counts tests.

GitHub lets a workflow open a pull request only when the owner allows it once,
under Settings, Actions, General: "Allow GitHub Actions to create and approve pull requests". Until then the night goes red with the branch
that holds the lines. GitHub also starts no checks on a pull request that a
workflow opened: fill in the description, then close and reopen it. In a public
repo the minutes are free. In a private one, a slow suite can use thousands a month.

## One open PR per shared file

A second job in `paperwork.yml`, `shared files` (U86), fails while a PR opened
earlier changes one of the same files, and names that PR. When the earlier one
has merged or closed, edit the description to run it again. The changelog,
the repo's own lists and lockfiles are free, a PR nobody touched for three days holds nothing,
and neither does the PR this one is stacked on. It blocks a merge only once the
owner adds `shared files` to the required checks. Before a build starts, ask
the same thing: `bash .github/atelier/open-pr-check.sh <path>...`.

## Before a release tag

`python3 -I -B .github/atelier/release-check.py <commit>` (U79) asks GitHub
about the exact commit the tag will point to. It refuses one that is red, still
running or never checked, and names the check.

## Two warnings about slow and shaky tests

Neither ever fails a PR.

- **Close to the time limit (U81).** `test-times.yml` waits for the host's other
  workflows to end, and compares each job with its own `timeout-minutes`. Past
  80% it puts a neutral check on the commit, named `time limit: <workflow>`,
  with the slowest test files, and says when the parts of a split suite are
  uneven. A job with no limit set is left alone. GitHub wants the watched
  workflows by name, so re-run the installer with `--keep-checks` after adding
  one. It counts from the merge that brings it, since GitHub runs this kind of
  workflow from the default branch only.
- **Waiting for the wrong thing (U87, U90).** In `new-tests.yml`,
  `wait-check.py` reads the test files a PR changes. It warns on the line that
  waits for a quiet network (`networkidle`) inside a loop, and on a unit test
  that waits in real time with no fake clock. For a whole repo:
  `python3 .github/atelier/wait-check.py --files <file>...`.

## Browser tests in a cloud container

A cloud container has a browser, but often another build than the repo's
Playwright asks for, and it can't download the right one. So the tests got
skipped there, and GitHub found the failures one round at a time. The installer
also brings `.github/atelier/cloud-browsers.sh` (U88), which offers the browser
that is there under the name Playwright looks for:

```sh
PLAYWRIGHT_BROWSERS_PATH="$(bash .github/atelier/cloud-browsers.sh)" npm run e2e
```

Run the whole browser suite with it before the push, and say in the PR's Floor
that the run used the container's browser. On a laptop it changes nothing.
GitHub's own run stays the one that counts, since its browser is the pinned one.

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
