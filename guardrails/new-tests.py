#!/usr/bin/env python3
"""Do the browser tests a PR adds or changes pass five times in a row? (U89)

    python3 -I -B new-tests.py [<base>]         run them; from the host repo's root
    python3 -I -B new-tests.py list [<base>]    only name the files, one a line
    python3 -I -B new-tests.py browsers         what "playwright install" has to be given
    python3 -I -B new-tests.py night            the whole suite, again and again (U92)
    python3 -I -B new-tests.py red              what failed on main or a pull request, and passed on a later run (U120, U127)
    python3 -I -B new-tests.py note <run>       write what those two found on the Known failures list

A browser test that passes once on its own PR and fails on a later run turns main red for everybody:
the portfolio's main stood red for 2 h 42 min on Dec 24 2026 over one that two PRs had changed that day.
So a Playwright file a PR adds or changes runs five times before the merge, each time as a fresh run with
its own server, with retries at 0. It stops at the first failure.

<base> can be left out on a merge commit, where it is HEAD^1: GitHub checks out a PR merged into its
base. Anywhere else name the base branch, such as origin/main.

A Playwright project can depend on another one, and then each run of its files brings every test of the
other along: one run of the portfolio's site lock test was the whole suite, six minutes. So the first run
goes the suite's own way, and the other four run such a file alone (--no-deps), away from the files that
don't depend on anything. When it fails alone twice in a row it needs what comes before it, and gets it.

A time cap (NEW_TESTS_MINUTES, 20 when unset) holds the runs. The first run times each file. Files that
don't fit four more runs are left out, the longest first, and named. It never leaves one out silently.

How to run a file comes from package.json: the script that calls "playwright test" with the config that
owns it, and what the script does before that (a build). When that isn't enough, the host says it in
.github/new-tests.json, which the installer never writes over:
    {"suites": [{"config": "playwright.config.ts", "before": "npm run build-storybook",
                 "args": "--project=chromium", "env": {"NAME": "value"}}]}

Exit 0: all passed, or there were none. Exit 1: one failed. Exit 2: it couldn't run them, never an ok.
"night" is for the tests that were there already. It runs every suite as often as fits, up to NIGHT_RUNS (20
when unset), retries at 0, inside NIGHT_MINUTES (100 when unset), and tells a test that failed on some runs
from one that failed on all of them. A tenth of the time is split evenly between the suites and the rest by
how many tests each has (U118): with even halves, Canon's 706 tests got 3 runs, its 27 got 20, and 38 of the
100 minutes went unused. The first kind goes to GITHUB_OUTPUT as "shaky", a JSON list, and "note" reads that
list from SHAKY and writes each one in docs/atelier-findings.md, under ## Known failures, or adds the date
to the line it has. The second kind is broken, not shaky, so the night ends with 1, and after five runs it
stops there.

"red" reads the runs a push to the main branch started, through gh, with GITHUB_REPOSITORY and GITHUB_RUN_ID
set. The hunt has a quiet machine and one commit; those runs have the real load. On Dec 28 2026 three of the
portfolio's tests turned main red seven times, and 27 whole runs that night found none of them. A browser test
that failed there, in a job that was green in a later run that was green throughout, goes to GITHUB_OUTPUT as "red", with the date it
failed, and "note" reads that from RED. Each failure is told once: by the first hunt after the green run ended. It
can't tell a shaky test from a real bug that a later push fixed, so the pull request asks. It names what it
leaves out: a failure with no green run yet (after a week it stops waiting), a test file or a log that is gone. What it can't see:
a test that passed on a retry in a run that ended green, a suite that doesn't run on a push, and a reporter
that doesn't end with Playwright's own "1 failed" and the names under it.
It reads pull requests' runs too (U127), because the portfolio stopped running its browser tests on main on Dec 30
2026 and the hunt had nothing left to read there. A pull request's failure is usually its own unfinished work, so
one counts only when a later run of the same commit was green throughout, and any other is left out without a
word. A pull request from a fork is never read: a stranger would be writing the list. Main comes first, and is kept
when the pull requests can't all be read in time (RED_MINUTES, 7) or in 500 asks. More than 20 tests failing in one
job there is an outage, and gets one line. What it can't see there: a test file that isn't on
main yet, which is named once and not looked at again, a run that somebody stopped, and a commit that went green only because main moved.

What it can't see on a PR: a test the PR didn't change, even when the PR's code or a shared helper made it
shaky (the portfolio's second red main, Dec 25: a test from Dec 13 that no PR had touched for three
days); and a rare failure. Five runs catch a test that fails one
time in five about two times in three. Eighteen catch one that fails one time in twenty just as often.
Tests: bash guardrails/tests/new-tests.sh.
"""
import json
import os
import re
import shlex
import subprocess
import sys
import tempfile
import time
from datetime import datetime, timedelta, timezone
from urllib.parse import quote

RUNS = 5
SETTINGS = ".github/new-tests.json"
FINDINGS = "docs/atelier-findings.md"  # read by pr-ledgers.py
NAMED = re.compile(r"\.(?:spec|test|e2e|replay)\.[cm]?[jt]sx?$")
CONFIG = re.compile(r"(?:^|/)playwright[\w.-]*\.config\.[cm]?[jt]s$|(?:^|/)playwright\.[\w.-]*config\.[cm]?[jt]s$")
DEFAULT_CONFIG = re.compile(r"^playwright\.config\.[cm]?[jt]s$")


class Stop(Exception):
    """(what is wrong, what would work)"""


def git(*args):
    p = subprocess.run(["git", *args], capture_output=True, text=True)
    return p.stdout if p.returncode == 0 else None


def read(path):
    try:
        with open(path, encoding="utf-8") as f:
            return f.read()
    except (OSError, UnicodeDecodeError):
        return ""


def changed(base):
    if base is None:
        if git("rev-parse", "-q", "--verify", "HEAD^2") is None:
            raise Stop("this isn't a merge commit, so it can't tell what the PR changes.",
                       "new-tests.py <base>, such as origin/main, after fetching it.")
        spec = ["HEAD^1", "HEAD"]
    else:
        spec = [base + "...HEAD"]
    out = git("diff", "--name-only", "-z", "--diff-filter=AMR", *spec)
    if out is None:
        raise Stop("can't compare with '%s'." % (base or "HEAD^1"),
                   "a branch or commit that is in this checkout, such as origin/main, with its history fetched.")
    return [f for f in out.split("\0") if f]


def configs():
    return [f for f in (git("ls-files", "-z") or "").split("\0") if CONFIG.search(f)]


def suites():
    """[{config, before, args, env}]: the host's own list, or what package.json and the configs say."""
    if os.path.exists(SETTINGS):
        try:
            found = json.loads(read(SETTINGS))["suites"]
            assert found and all(isinstance(s, dict) and isinstance(s["config"], str) and os.path.isfile(s["config"])
                                 and isinstance(s.get("before", ""), str) and isinstance(s.get("args", ""), str)
                                 and isinstance(s.get("env", {}), dict) for s in found)
            return found
        except (ValueError, KeyError, TypeError, AssertionError):
            raise Stop("%s can't be read, or names a config that isn't here." % SETTINGS,
                       '{"suites": [{"config": "<a Playwright config>", "before": "<command>", "args": "<flags>", "env": {}}]}, '
                       "where only config is needed.")
    try:
        scripts = json.loads(read("package.json")).get("scripts") or {}
    except (ValueError, AttributeError):
        scripts = {}
    here = configs()
    default = next((c for c in here if DEFAULT_CONFIG.match(c)), None)
    out = {}
    for body in scripts.values():
        steps = [s.strip() for s in body.split("&&")]
        for i, step in enumerate(steps):
            m = re.match(r"(?:npx\s+|pnpm\s+exec\s+|yarn\s+)?playwright\s+test\b(.*)$", step)
            if not m:
                continue
            try:
                words = shlex.split(m.group(1))
            except ValueError:
                continue
            config, args = default, []
            while words:
                w = words.pop(0)
                if w in ("-c", "--config") and words:
                    config = os.path.normpath(words.pop(0))
                elif w.startswith("--config="):
                    config = os.path.normpath(w.split("=", 1)[1])
                elif w.startswith("-"):  # a file or folder it names would hide the PR's own files
                    args.append(w)
                    if words and w in ("--project", "--grep", "-g", "--timeout", "--workers", "-j"):
                        args.append(words.pop(0))
            if config in here and config not in out:
                out[config] = {"config": config, "before": " && ".join(steps[:i]), "args": shlex.join(args)}
    for c in here:
        out.setdefault(c, {"config": c})
    return list(out.values())


def browser_tests(files, found):
    """The changed files that look like browser tests, told from unit tests before anything is installed."""
    homes = set()
    for s in found:
        d = os.path.dirname(s["config"])
        m = re.search(r"testDir:\s*[\"'`]([^\"'`$]+)[\"'`]", read(s["config"]))
        home = os.path.normpath(os.path.join(d, m.group(1) if m else "."))
        if home != ".":  # a config at the root with no folder of its own says nothing about a file
            homes.add(home + "/")
    return [f for f in files if NAMED.search(f)
            and (any(f.startswith(h) for h in homes) or "playwright" in read(f))]


def specs(node, above=()):
    """Every (file, title, spec) in Playwright's JSON report."""
    for s in node.get("specs", []):
        yield s.get("file", ""), " > ".join(above[1:] + (s.get("title", ""),)), s
    for s in node.get("suites", []):
        yield from specs(s, above + (s.get("title", ""),))


def playwright(suite, files, report, extra=(), quiet=False):
    """(the JSON report or None, exit code, what it printed when quiet)"""
    if os.path.exists(report):
        os.remove(report)
    env = dict(os.environ, **{k: str(v) for k, v in suite.get("env", {}).items()})
    env.update(PATH=os.path.abspath("node_modules/.bin") + os.pathsep + env.get("PATH", ""),
               PLAYWRIGHT_JSON_OUTPUT_FILE=report, PLAYWRIGHT_JSON_OUTPUT_NAME=report)
    # Playwright reads a file argument as a pattern, so it is escaped and tied to the end.
    cmd = ["playwright", "test", "--config", suite["config"], *shlex.split(suite.get("args", "")), "--retries=0",
           *extra, *[re.escape(os.path.abspath(f)) + "$" for f in files]]
    try:
        p = subprocess.run(cmd, env=env, text=True, stdout=subprocess.PIPE if quiet else None,
                           stderr=subprocess.STDOUT if quiet else None)
    except OSError:
        raise Stop("Playwright isn't installed here.", "the same command after the repo's install (npm ci).")
    try:
        return json.loads(read(report)), p.returncode, p.stdout or ""
    except ValueError:
        return None, p.returncode, p.stdout or ""


def owned(suite, files, report):
    """Which of the files this config runs."""
    data, _, said = playwright(suite, files, report, ("--list", "--reporter=json"), quiet=True)
    if data is None:
        raise Stop("Playwright couldn't read %s: %s" % (suite["config"], said.strip()[-600:]),
                   "a config that 'playwright test --list' can read.")
    root = data.get("config", {}).get("rootDir", ".")
    has = {os.path.relpath(os.path.join(root, f), os.path.realpath(".")) for f, _, _ in specs(data)}
    errors = [e.get("message", "") for e in data.get("errors", []) if "No tests found" not in e.get("message", "")]
    if errors and not has:
        raise Stop("Playwright couldn't read the tests under %s: %s" % (suite["config"], errors[0][:600]),
                   "test files that 'playwright test --list' can read.")
    return [f for f in files if f in has]


def one_run(suite, files, report, seconds, extra=()):
    """({file: seconds}, [(file, title)] that failed, the files it didn't finish, did it end by itself, the exit code)"""
    data, code, _ = playwright(suite, files, report, (*extra, "--reporter=list,json", "--global-timeout=%d" % max(1000, seconds * 1000)))
    if data is None:
        return {}, [], list(files), True, code
    root = data.get("config", {}).get("rootDir", ".")
    took, failed, cut = {}, [], set()
    for f, title, spec in specs(data):
        f = os.path.relpath(os.path.join(root, f), os.path.realpath("."))
        for t in spec.get("tests", []):
            results = t.get("results", [])
            took[f] = took.get(f, 0) + sum(r.get("duration", 0) for r in results) / 1000
            if t.get("status") == "skipped" and t.get("expectedStatus") != "skipped":
                cut.add(f)  # it was going, or waiting its turn, when the run ended
            elif t.get("status") == "unexpected":
                failed.append((f, title))
    timed_out = any("Timed out waiting" in e.get("message", "") for e in data.get("errors", []))
    return took, failed, sorted(cut), not timed_out, code


def clock(seconds):
    return "%d min %02d s" % divmod(round(seconds), 60) if seconds >= 60 else "%d s" % round(seconds)


def batches(suite, files, report):
    """[(files, extra flags)]: the ones that stand alone together, and each set whose project depends on another."""
    data, _, _ = playwright(suite, files, report, ("--list", "--reporter=json"), quiet=True)
    root = (data or {}).get("config", {}).get("rootDir", ".")
    homes = {}
    for f, _, spec in specs(data or {}):
        f = os.path.relpath(os.path.join(root, f), os.path.realpath("."))
        if f in files:
            homes.setdefault(f, set()).update(t.get("projectName", "") for t in spec.get("tests", []))
    sets = {}
    for f in files:
        sets.setdefault(frozenset(homes.get(f, ())), []).append(f)
    alone, out = [], []
    for projects, mine in sets.items():
        data, _, _ = playwright(suite, mine, report, ("--list", "--reporter=json"), quiet=True)
        brought = {t.get("projectName", "") for _, _, spec in specs(data or {}) for t in spec.get("tests", [])}
        if projects and brought - projects:
            out.append((mine, ("--no-deps",)))
        else:
            alone += mine
    return ([(alone, ())] if alone else []) + out


def run(suite, files, report, ends):
    """([failures as lines], {file: times it passed}, [notes])"""
    done, notes, plan, wall = {f: 0 for f in files}, [], [(list(files), ())], 0
    for i in range(1, RUNS + 1):
        if not any(mine for mine, _ in plan) or ends - time.monotonic() <= 0 or (i > 1 and wall > ends - time.monotonic()):
            break
        began, spent = time.monotonic(), {}
        for n, (mine, extra) in enumerate(plan):
            left = ends - time.monotonic()
            if not mine or left <= 0:
                continue
            print("\n== Run %d of %d: %s%s" % (i, RUNS, ", ".join(mine), " on its own" if extra else ""), flush=True)
            took, failed, cut, by_itself, code = one_run(suite, mine, report, left, extra)
            if failed and extra and i == 2:
                print("\n== Again, to tell a shaky test from one that needs what runs before it", flush=True)
                _, again, _, _, _ = one_run(suite, mine, report, max(1, ends - time.monotonic()), extra)
                if set(again) & set(failed):
                    notes.append("%s needs the project it depends on" % ", ".join(mine))
                    plan[n] = (mine, ())
                    took, failed, cut, by_itself, code = one_run(suite, mine, report, max(1, ends - time.monotonic()))
            if failed:
                return ["%s \"%s\" failed on run %d of %d" % (f, t, i, RUNS) for f, t in failed], done, notes
            if cut and by_itself:
                raise Stop("Playwright ended with %d before it finished %s. The lines above say why." % (code, ", ".join(cut)),
                           "a run that ends by itself, such as after a server that starts.")
            if code and by_itself:
                raise Stop("no test failed, but Playwright ended with %d. The lines above say why." % code,
                           "a run that ends with 0.")
            for f in mine:
                done[f] += f not in cut
            plan[n] = ([f for f in mine if f not in cut], plan[n][1])
            spent.update(took)
        wall = time.monotonic() - began
        if i == 1 and plan[0][0]:  # what fits four more times: the shortest files first
            whole = plan[0][0]
            plan = batches(suite, whole, report)
            start = max(0, wall - sum(spent.values())) * len(plan)  # the server, and the tests' own overlap
            fits, planned = [], start
            for f in sorted(whole, key=lambda x: spent.get(x, 0)):
                if (planned + spent.get(f, 0)) * (RUNS - 1) <= ends - time.monotonic():
                    fits.append(f)
                    planned += spent.get(f, 0)
            notes += ["%s takes %s a run" % (f, clock(spent.get(f, 0))) for f in whole if f not in fits]
            plan = [([f for f in mine if f in fits], extra) for mine, extra in plan]
            wall = planned
    return [], done, notes


def first(suite):
    """What a suite needs before its tests, such as a build."""
    if suite.get("before"):
        print("\n== First: %s" % suite["before"], flush=True)
        env = dict(os.environ, **{k: str(v) for k, v in suite.get("env", {}).items()})
        if subprocess.run(suite["before"], shell=True, env=env).returncode:
            raise Stop("'%s' failed, and the tests need it first." % suite["before"], "a repo where that command passes.")


def cap(name, usual):
    try:
        return float(os.environ.get(name) or usual)
    except ValueError:
        raise Stop("%s isn't a number." % name, "%s=%d, or leave it out." % (name, usual))


def sizes(found, report):
    """How many tests each suite has, or None when Playwright can't list one, and then the split is even."""
    out = []
    for suite in found:
        data, _, _ = playwright(suite, [], report, ("--list", "--reporter=json"), quiet=True)
        out.append(sum(len(s.get("tests", [])) for _, _, s in specs(data or {})))
    return out if all(out) else None


def share(counts, i):
    """The part of the time that is left that suite i may use. What it doesn't use goes to the ones after it."""
    n = len(counts) - i
    return 0.1 / n + 0.9 * counts[i] / sum(counts[i:])


def night(found):
    """Every suite, whole, as often as fits. A test that fails on some runs and passes on others is shaky."""
    ends, most = time.monotonic() + cap("NIGHT_MINUTES", 100) * 60, int(cap("NIGHT_RUNS", 20))
    lines, shaky, broken = [], [], []
    with tempfile.TemporaryDirectory() as tmp:
        report = os.path.join(tmp, "report.json")
        counts = sizes(found, report)
        if counts is None:
            print("== Playwright couldn't list every suite, so each gets the same time", flush=True)
        for i, suite in enumerate(found):
            # One suite's build can undo another's, so a suite has all its runs before the next one starts,
            # in the host's order, and never comes back for time a later one left over.
            left = ends - time.monotonic()
            mine = left * (share(counts, i) if counts else 1 / (len(found) - i))
            stop = time.monotonic() + mine
            print("\n== %s: %sup to %.3g of the %.3g minutes left" % (
                suite["config"], "%d test%s, " % (counts[i], "" if counts[i] == 1 else "s") if counts else "", mine / 60, left / 60), flush=True)
            first(suite)
            whole, failed, finished, wall = 0, {}, {}, 0
            for n in range(1, most + 1):
                left = stop - time.monotonic()
                if left <= 0 or wall > left or (n > RUNS and any(failed[k] == finished[k[0]] for k in failed)):
                    break
                print("\n== %s, run %d" % (suite["config"], n), flush=True)
                began = time.monotonic()
                took, bad, cut, by_itself, code = one_run(suite, [], report, left)
                wall = time.monotonic() - began
                if by_itself and code and not bad:
                    raise Stop("no test failed under %s, but Playwright ended with %d. The lines above say why." % (suite["config"], code),
                               "a suite that ends with 0, or with a failing test.")
                whole += by_itself
                # In a run that ended by itself, a skipped test comes after a failure in its file, such as a
                # setup that broke. That file had its run. Only the clock cuts one off.
                cut = [] if by_itself else cut
                for f in took:
                    finished[f] = finished.get(f, 0) + (f not in cut)
                for key in set(bad):
                    if key[0] not in cut:
                        failed[key] = failed.get(key, 0) + 1
            for (f, title), n in sorted(failed.items()):
                entry = {"file": f, "title": title, "failed": n, "runs": finished[f]}
                if n < finished[f]:
                    shaky.append(entry)
                else:
                    broken.append(entry)
            lines.append("%s: %d whole run%s" % (suite["config"], whole, "" if whole == 1 else "s"))
            if whole < 2:
                lines[-1] += ", too few to tell a shaky test"
                print("::warning::new-tests: " + lines[-1])
    lines += ["shaky: %(file)s \"%(title)s\" failed on %(failed)d of %(runs)d runs" % e for e in shaky]
    lines += ["broken: %(file)s \"%(title)s\" failed on all %(runs)d of its runs" % e for e in broken]
    summary(["new-tests: the night found %d shaky and %d broken" % (len(shaky), len(broken))] + lines, "The whole suite, again and again")
    out = os.environ.get("GITHUB_OUTPUT")
    if out:
        with open(out, "a", encoding="utf-8") as f:
            f.write("shaky=%s\n" % (json.dumps(shaky) if shaky else ""))
    return 1 if broken else 0


READS, WRITES = "read main's failed runs", "write them on the list"  # the jobs' names in shaky-tests.yml
SHOWN = re.compile(r"^    (?:\[[^\]]+\] › )?(\S.*?):\d+:\d+ › (.+?)[ ─]*$")


STOP_AT = []  # while the pull requests are read: when that has to end, and how many more times it may ask GitHub
# The job has 10 minutes, and the repo about 1,000 asks an hour, which opening the hunt's own pull request needs too.
ASKS, AT_ONCE, AT_MOST = 500, 20, 100  # and past 20 tests in one job it is an outage, not 20 shaky tests


def gh(path, raw=False):
    if STOP_AT and time.time() >= STOP_AT[0]:
        raise Stop("Reading them took too long.", "fewer runs, or a higher RED_MINUTES with a higher timeout-minutes.")
    if STOP_AT:
        STOP_AT[1] -= 1
        if STOP_AT[1] < 0:
            raise Stop("There are too many to ask GitHub about in one night.", "fewer runs.")
    try:
        for flag in ([], ["--allow-escape-sequences"]):
            p = subprocess.run(["gh", "api", *flag, path], capture_output=True, encoding="utf-8", errors="replace",
                               timeout=max(1, STOP_AT[0] - time.time()) if STOP_AT else 120)
            # A newer gh prints a log with colours in it only when asked, and an older one doesn't know the flag.
            if not p.returncode or "--allow-escape-sequences" not in p.stderr:
                break
    except subprocess.TimeoutExpired:
        raise Stop("GitHub took too long to answer %s." % path.split("?")[0], "another try, or the next night.")
    except OSError:
        raise Stop("gh isn't here, and it reads the runs.", "the same command where gh is installed and signed in.")
    if p.returncode:
        if raw and re.search(r"HTTP 4(?:04|10)\b", p.stderr):
            return None  # it is gone. Anything else stops here, and the next hunt tries again.
        raise Stop("GitHub didn't answer %s: %s" % (path.split("?")[0], p.stderr.strip()[-300:]),
                   "a token that may read Actions (permissions: actions: read).")
    return p.stdout if raw else json.loads(p.stdout)


def told(log):
    """[(file, title)] of the tests under "1 failed" and "1 flaky", where Playwright ends its output."""
    out, on = [], False
    for line in log.splitlines():
        line = re.sub(r"\x1b\[[0-9;]*m", "", re.sub(r"^\ufeff?\d{4}-\d\d-\d\dT[\d:.]+Z ", "", line))
        m = SHOWN.match(line)
        if re.match(r"  \d+ \S", line):
            on = bool(re.match(r"  \d+ (?:failed|flaky)\s*$", line))
        elif on and m:
            out.append((m.group(1), m.group(2).replace(" › ", " > ")))
        elif not line.startswith("    "):
            on = False
    return list(dict.fromkeys(out))


def pull_requests(base, repo, day, until, lines):
    """Every try of every run a pull request of this repo started from that day on."""
    stamp, runs = "%Y-%m-%dT%H:%M:%SZ", {}
    while day < until:
        # A day at a time, because GitHub gives a search 1,000 runs at most and a busy week has more.
        end, page = min(day + timedelta(days=1), until), 1
        while page:
            got = gh(base + "runs?event=pull_request&created=%s..%s&per_page=100&page=%d" % (day.strftime(stamp), end.strftime(stamp), page))
            if page == 1 and got["total_count"] > 1000:
                lines.append("left out: %d of the pull request runs of the day from %s, more than GitHub lists"
                             % (got["total_count"] - 1000, day.strftime("%Y-%m-%d %H:%M UTC")))
            runs.update((r["id"], r) for r in got["workflow_runs"] if (r["head_repository"] or {}).get("full_name") == repo)
            page = page + 1 if len(got["workflow_runs"]) == 100 and page < 10 else 0
        day = end
    return [t for r in runs.values()
            for t in [gh(base + "runs/%d/attempts/%d" % (r["id"], n)) for n in range(1, r["run_attempt"])] + [r]]


def red():
    """Every browser test that failed on the main branch or a pull request and was green on a later run, since the last hunt."""
    repo, run = os.environ.get("GITHUB_REPOSITORY"), os.environ.get("GITHUB_RUN_ID")
    if not repo or not run:
        raise Stop("it doesn't know which repo and run this is.", "GITHUB_REPOSITORY and GITHUB_RUN_ID, as GitHub sets them.")
    base, began = "repos/%s/actions/" % repo, time.time()
    at = lambda s: datetime.strptime(s, "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=timezone.utc)
    me = gh(base + "runs/" + run)
    # A hunt covers up to the moment it was made. That doesn't move on a rerun, as its start does.
    until, branch = at(me["created_at"]), quote(me["head_branch"], safe="")
    # From where the last hunt that did its work stopped, so none is told twice or missed when GitHub starts late.
    since = until - timedelta(days=1)
    for r in gh(base + "workflows/%s/runs?branch=%s&status=completed&per_page=20" % (me["workflow_id"], branch))["workflow_runs"]:
        if at(r["created_at"]) < until:
            # Every attempt, because one that did its work keeps it when somebody starts the hunt again.
            did = {(j["name"], j["conclusion"]) for j in gh(base + "runs/%d/jobs?filter=all&per_page=100" % r["id"])["jobs"]}
            if (READS, "success") not in did:
                if (READS, "failure") in did:
                    since = min(since, at(r["created_at"]) - timedelta(days=1))  # what it didn't read is still to be told
                continue
            # A list that was skipped had nothing to write, unless it failed first or somebody stopped the hunt.
            wrote = {how for name, how in did if name == WRITES}
            if "success" in wrote or (wrote == {"skipped"} and r["conclusion"] != "cancelled"):
                since = at(r["created_at"])
                break
            since = min(since, at(r["created_at"]) - timedelta(days=1))  # what it read is still to be told
    tries, page = [], 1
    while page:
        # A failure can wait a week for its green run.
        got = gh(base + "runs?branch=%s&event=push&created=%%3E%%3D%s&per_page=100&page=%d"
                 % (branch, (since - timedelta(days=7)).strftime("%Y-%m-%dT%H:%M:%SZ"), page))["workflow_runs"]
        for r in got:
            tries += [gh(base + "runs/%d/attempts/%d" % (r["id"], n)) for n in range(1, r["run_attempt"])] + [r]
        page = page + 1 if len(got) == 100 else 0
    known, found, lines = {}, [], []

    def follows(r, later):
        """Whether a green later run says the failure in r was chance: on a pull request, only one of the same commit."""
        return (later["workflow_id"] == r["workflow_id"] and later["conclusion"] == "success" and later["event"] == r["event"]
                and (r["event"] == "push" or later["head_sha"] == r["head_sha"]))

    def jobs(r):
        key = (r["id"], r["run_attempt"])
        if key not in known:
            known[key] = gh(base + "runs/%d/attempts/%d/jobs?per_page=100" % key)["jobs"]
        return known[key]

    def ended(r):
        return max((j["completed_at"] for j in jobs(r) if j["completed_at"]), default=r["run_started_at"])

    here = (git("ls-files", "-z") or "").split("\0")

    def tell(tries, on_main):
        tries.sort(key=lambda r: r["run_started_at"])
        for i, r in enumerate(tries):
            # One that the next push stopped can hold a job that had failed already. A pull request's stopped runs
            # are nearly all a description edited twice, too many to open each one.
            if r["conclusion"] not in ("failure", "timed_out", "cancelled" if on_main else "") or at(r["run_started_at"]) >= until:
                continue
            if not on_main:
                greens = [t for t in tries[i + 1:] if follows(r, t)]
                if not greens or all(at(t["updated_at"]) <= since for t in greens + [r]):
                    continue  # there is none, or an earlier hunt told it
            for job in jobs(r):
                if job["conclusion"] != "failure":
                    continue
                # The whole run is green, so a test that moved to another shard passed too, and this job wasn't skipped.
                # What counts is when both runs were over, because until then a hunt couldn't tell.
                green = None
                for later in tries[i + 1:]:
                    if green and (at(green) <= since or later["run_started_at"] >= green):
                        break  # none after this can have ended sooner
                    if follows(r, later) and any(g["name"] == job["name"] and g["conclusion"] == "success" for g in jobs(later)):
                        green = min(filter(None, (green, max(ended(r), ended(later)))))
                if green and at(green) <= since:
                    continue  # an earlier hunt told it
                if not on_main and (not green or at(green) > until):
                    continue  # its own work so far
                where = "run %d on %s" % (r["id"], me["head_branch"] if on_main else "a pull request")
                log = gh(base + "jobs/%d/logs" % job["id"], raw=True)
                if log is None:
                    lines.append("left out: the log of %s, %s can't be read" % (job["name"], where))
                names = told(log or "")
                if not on_main and len(names) > AT_ONCE:
                    lines.append("left out: %d tests failed at once in %s, so something they share was down" % (len(names), where))
                    continue
                for f, title in names:
                    # Playwright names a file from the folder it ran in, or from its config's.
                    full = [f] if f in here else [x for x in here if x.endswith("/" + f)]
                    if len(full) != 1:
                        lines.append("left out: %s \"%s\" failed in %s, and %s" % (
                            f, title, where, "%d files here have that name" % len(full) if full else "that file isn't here now"))
                    elif not green or at(green) > until:
                        lines.append("waiting: %s \"%s\" failed in %s, and no later run is green yet" % (full[0], title, where))
                    else:
                        found.append({"file": full[0], "title": title, "when": r["run_started_at"][:10], "ref": where})

    tell(tries, True)
    main_too = len(found)
    try:
        STOP_AT.extend((began + 60 * cap("RED_MINUTES", 7), ASKS))
        tell(pull_requests(base, repo, max(since - timedelta(days=7), until - timedelta(days=14)), until, lines), False)
        if len(found) > main_too + AT_MOST:  # the list is handed on as one setting, and a machine takes 128 KB in one
            lines.append("left out: %d more failures on pull requests" % (len(found) - main_too - AT_MOST))
            del found[main_too + AT_MOST:]
    except Exception as e:  # whatever it is, an answer GitHub cut off too
        # Main's list is worth more than all of this, so it is kept. The runs are told as not read, never as fine.
        del found[main_too:]
        lines.append("left out: the pull requests' failed runs. %s" % (e.args[0] if isinstance(e, Stop) else repr(e)))
        print("::warning::new-tests: the pull requests' failed runs weren't read, and the next hunt won't go back for them")
    finally:
        STOP_AT.clear()
    lines = ["%(file)s \"%(title)s\" failed on %(when)s, %(ref)s, and passed later" % e for e in found] + lines
    summary(["new-tests: %d failure%s on %s or a pull request, of a test that passed on a later run, since %s"
             % (len(found), "" if len(found) == 1 else "s", me["head_branch"], since.strftime("%Y-%m-%d %H:%M UTC"))] + lines,
            "The failed runs on %s and on pull requests" % me["head_branch"])
    out = os.environ.get("GITHUB_OUTPUT")
    if out:
        with open(out, "a", encoding="utf-8") as f:
            f.write("red=%s\n" % (json.dumps(found) if found else ""))
    return 0


def written(text, entries, when, ref):
    """The findings file with each test on its Known failures list, once, and a date for each day it was seen."""
    if not re.search(r"^## Known failures[ \t]*$", text, re.M):
        text = text.rstrip("\n") + ("\n\n" if text.strip() else "# Findings\n\n") + "## Known failures\n"
    for e in entries:
        day = e.get("when", when)
        # The list splits on "|", and a comment mark would hide the rest of the file.
        name = "- %s %s" % (e["file"], re.sub(r"\s+", " ", e["title"].replace("|", "/").replace("<!--", "")).strip())
        seen = " | %s %s" % (day, e.get("ref", ref))
        rows = text.split("\n")
        start = next(i for i, r in enumerate(rows) if re.match(r"## Known failures[ \t]*$", r))
        end = next((i for i in range(start + 1, len(rows)) if rows[i].startswith("## ")), len(rows))
        at = next((i for i in range(start + 1, end) if rows[i].split(" | ")[0].rstrip() == name), None)
        if at is None:
            while end > start + 1 and not rows[end - 1].strip():
                end -= 1
            new = [name + seen]
            if end == start + 1 or not rows[end - 1].startswith(("- ", "  ")):
                new.insert(0, "")
            rows[end:end] = new
        elif "| left:" not in rows[at] and "| %s " % day not in rows[at]:
            rows[at] = rows[at].rstrip() + seen
        text = "\n".join(rows)
    return text.rstrip("\n") + "\n"


def note(run):
    try:
        entries = json.loads(os.environ.get("RED") or "[]") + json.loads(os.environ.get("SHAKY") or "[]")
        assert entries and all(isinstance(e["file"], str) and isinstance(e["title"], str) for e in entries)
    except (ValueError, KeyError, TypeError, AssertionError):
        raise Stop("SHAKY and RED hold no list of tests.", "the \"shaky\" output of new-tests.py night, the \"red\" output of new-tests.py red, or both.")
    before = read(FINDINGS)
    if os.path.exists(FINDINGS) and not before.strip():
        raise Stop("%s can't be read, so it is left alone." % FINDINGS, "a text file in UTF-8.")
    os.makedirs(os.path.dirname(FINDINGS), exist_ok=True)
    after = written(before, entries, time.strftime("%Y-%m-%d", time.gmtime()), "nightly run " + run)
    with open(FINDINGS, "w", encoding="utf-8") as f:
        f.write(after)
    return 0


def summary(lines, title="New browser tests, %d runs each" % RUNS):
    print("\n" + "\n".join(lines))
    path = os.environ.get("GITHUB_STEP_SUMMARY")
    if path:
        with open(path, "a", encoding="utf-8") as f:
            f.write("### %s\n\n%s\n" % (title, "\n".join("- " + x for x in lines)))


def main(argv):
    what = argv.pop(0) if argv and argv[0] in ("list", "browsers", "night", "red", "note") else "run"
    if len(argv) > 1 or (argv and argv[0].startswith("-")) or (what == "note" and not argv):
        raise Stop("it takes one base at most.", "new-tests.py [list] [<base>], browsers, night, red, or note <run>.")
    if what == "note":
        return note(argv[0])
    if what == "red":
        return red()
    found = suites()
    if what == "browsers":
        said = " ".join(s.get("args", "") for s in found)
        named = [b for b in ("chromium", "firefox", "webkit") if re.search(r"\b%s\b" % b, said, re.I)]
        # GitHub's machine has Chrome's system libraries already. The other two need theirs.
        print(" ".join(named) + " --with-deps" if set(named) - {"chromium"} else "chromium")
        return 0
    if what == "night":
        if not found:
            raise Stop("there is no Playwright config here.", "a repo with one, or its configs named in %s." % SETTINGS)
        return night(found)
    files = browser_tests(changed(argv[0] if argv else None), found)
    if what == "list":
        print("\n".join(files), end="\n" if files else "")
        return 0
    if not files:
        summary(["new-tests: ok, this PR adds or changes no browser test"])
        return 0
    minutes = cap("NEW_TESTS_MINUTES", 20)
    lines, failures, homeless, spent = [], [], list(files), 0
    with tempfile.TemporaryDirectory() as tmp:
        report = os.path.join(tmp, "report.json")
        for suite in found:
            mine = owned(suite, homeless, report) if homeless else []
            if not mine:
                continue
            homeless = [f for f in homeless if f not in mine]
            first(suite)
            began = time.monotonic()
            bad, done, notes = run(suite, mine, report, began + minutes * 60 - spent)
            spent += time.monotonic() - began
            failures += bad
            if bad:
                break
            for f in mine:
                why = next((n for n in notes if n.startswith(f + " takes")), "the time ran out")
                lines.append("%s: passed %d times" % (f, RUNS) if done[f] == RUNS else
                             "left out: %s ran %d of %d times, because %s and the cap is %g minutes" % (f, done[f], RUNS, why, minutes))
    if not failures:
        lines += ["left out: %s was not run, because no Playwright config here runs it" % f for f in homeless]
    for x in lines:
        if x.startswith("left out"):
            print("::warning::new-tests: " + x)
    if failures:
        summary(["new-tests: a browser test this PR adds or changes doesn't hold"] + failures +
                ["Accepts: %d passes in a row. Fix what the test waits for: the thing itself, not a pause, a longer time or a "
                 "retry. If the page is what's slow or late, fix the page." % RUNS])
        return 1
    summary(["new-tests: ok"] + lines)
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv[1:]))
    except Stop as e:
        print("new-tests: %s\nAccepts: %s" % e.args, file=sys.stderr)
        sys.exit(2)
