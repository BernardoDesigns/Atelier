#!/usr/bin/env python3
"""Do the browser tests a PR adds or changes pass five times in a row? (U89)

    python3 -I -B new-tests.py [<base>]         run them; from the host repo's root
    python3 -I -B new-tests.py list [<base>]    only name the files, one a line
    python3 -I -B new-tests.py browsers         what "playwright install" has to be given

A browser test that passes once on its own PR and fails on a later run turns main red for everybody:
the portfolio's main stood red for 2 h 42 min on Dec 24 2026 over one that two PRs had changed that day.
So a Playwright file a PR adds or changes runs five times before the merge, each time as a fresh run with
its own server, with retries at 0. It stops at the first failure.

<base> can be left out on a merge commit, where it is HEAD^1: GitHub checks out a PR merged into its
base. Anywhere else name the base branch, such as origin/main.

A time cap (NEW_TESTS_MINUTES, 12 when unset) holds the runs. The first run times each file. Files that
don't fit four more runs are left out, the longest first, and named. It never leaves one out silently.

How to run a file comes from package.json: the script that calls "playwright test" with the config that
owns it, and what the script does before that (a build). When that isn't enough, the host says it in
.github/new-tests.json, which the installer never writes over:
    {"suites": [{"config": "playwright.config.ts", "before": "npm run build-storybook",
                 "args": "--project=chromium", "env": {"NAME": "value"}}]}

Exit 0: all passed, or there were none. Exit 1: one failed. Exit 2: it couldn't run them, never an ok.
What it can't see: a test the PR didn't change, even when the PR's code or a shared helper made it
shaky (the portfolio's second red main, Dec 25: a test from Dec 13 that no PR had touched for three
days); and a rare failure. A test that fails one time in five is caught about two times in three.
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

RUNS = 5
SETTINGS = ".github/new-tests.json"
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


def one_run(suite, files, report, seconds):
    """({file: seconds}, [(file, title)] that failed, the files it didn't finish, did it end by itself, the exit code)"""
    data, code, _ = playwright(suite, files, report, ("--reporter=list,json", "--global-timeout=%d" % max(1000, seconds * 1000)))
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


def run(suite, files, report, ends):
    """([failures as lines], {file: times it passed}, [notes])"""
    done, notes = {f: 0 for f in files}, []
    for i in range(1, RUNS + 1):
        left = ends - time.monotonic()
        if not files or left <= 0 or (i > 1 and wall > left):
            break
        print("\n== Run %d of %d: %s" % (i, RUNS, ", ".join(files)), flush=True)
        began = time.monotonic()
        took, failed, cut, by_itself, code = one_run(suite, files, report, left)
        wall = time.monotonic() - began
        if failed:
            return ["%s \"%s\" failed on run %d of %d" % (f, t, i, RUNS) for f, t in failed], done, notes
        if cut and by_itself:
            raise Stop("Playwright ended with %d before it finished %s. The lines above say why." % (code, ", ".join(cut)),
                       "a run that ends by itself, such as after a server that starts.")
        if code and by_itself:
            raise Stop("no test failed, but Playwright ended with %d. The lines above say why." % code,
                       "a run that ends with 0.")
        for f in files:
            done[f] += f not in cut
        files = [f for f in files if f not in cut]
        if i == 1 and files:  # what fits four more times: the shortest files first
            start = max(0, wall - sum(took.values()))  # the server, and the tests' own overlap
            fits, planned = [], start
            for f in sorted(files, key=lambda x: took.get(x, 0)):
                if (planned + took.get(f, 0)) * (RUNS - 1) <= ends - time.monotonic():
                    fits.append(f)
                    planned += took.get(f, 0)
            notes = ["%s takes %s a run" % (f, clock(took.get(f, 0))) for f in files if f not in fits]
            files = [f for f in files if f in fits]
            wall = planned
    return [], done, notes


def summary(lines):
    print("\n" + "\n".join(lines))
    path = os.environ.get("GITHUB_STEP_SUMMARY")
    if path:
        with open(path, "a", encoding="utf-8") as f:
            f.write("### New browser tests, %d runs each\n\n%s\n" % (RUNS, "\n".join("- " + x for x in lines)))


def main(argv):
    what = argv.pop(0) if argv and argv[0] in ("list", "browsers") else "run"
    if len(argv) > 1 or (argv and argv[0].startswith("-")):
        raise Stop("it takes one base at most.", "new-tests.py [list] [<base>], or new-tests.py browsers.")
    found = suites()
    if what == "browsers":
        said = " ".join(s.get("args", "") for s in found)
        named = [b for b in ("chromium", "firefox", "webkit") if re.search(r"\b%s\b" % b, said, re.I)]
        # GitHub's machine has Chrome's system libraries already. The other two need theirs.
        print(" ".join(named) + " --with-deps" if set(named) - {"chromium"} else "chromium")
        return 0
    files = browser_tests(changed(argv[0] if argv else None), found)
    if what == "list":
        print("\n".join(files), end="\n" if files else "")
        return 0
    if not files:
        summary(["new-tests: ok, this PR adds or changes no browser test"])
        return 0
    try:
        minutes = float(os.environ.get("NEW_TESTS_MINUTES") or 12)
    except ValueError:
        raise Stop("NEW_TESTS_MINUTES isn't a number.", "NEW_TESTS_MINUTES=12, or leave it out.")
    lines, failures, homeless, spent = [], [], list(files), 0
    with tempfile.TemporaryDirectory() as tmp:
        report = os.path.join(tmp, "report.json")
        for suite in found:
            mine = owned(suite, homeless, report) if homeless else []
            if not mine:
                continue
            homeless = [f for f in homeless if f not in mine]
            if suite.get("before"):
                print("\n== First: %s" % suite["before"], flush=True)
                env = dict(os.environ, **{k: str(v) for k, v in suite.get("env", {}).items()})
                if subprocess.run(suite["before"], shell=True, env=env).returncode:
                    raise Stop("'%s' failed, and the tests need it first." % suite["before"], "a repo where that command passes.")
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
