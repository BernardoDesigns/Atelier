#!/usr/bin/env python3
"""Is a GitHub check close to its own time limit? (U81)

    python3 -I -B check-times.py [--post] <owner/repo> <run id>

A job that grows a little with every PR is cut off one day, in the middle of somebody else's work.
Canon's browser check took 17 to 20 minutes against a limit of 20 until a PR was cut off. So this reads
the jobs of one finished run and names each that used more than 80% of its timeout-minutes, or ran out,
with the test files that took the longest. When a suite is split in parts and one takes far longer than
another, it says so, because moving a file across is the cheapest fix.

A warning only: exit 0 whatever it finds. --post also puts it on the commit as a neutral check, which
shows on the PR and never fails it. Exit 2: usage, or GitHub gave no answer.
A job with no limit of its own is left alone (GitHub's is 6 hours). So is one whose limit is an expression.
Needs gh. Reads only, apart from --post. Tests: bash guardrails/tests/check-times.sh.
"""
import collections
import datetime
import json
import re
import subprocess
import sys

SHARE = 0.8
UNEVEN = 1.5
TOOK = re.compile(r"(?:^|\s)[✓✘×❯]\s.*?([\w@./()\[\]-]+\.(?:spec|test|e2e|replay|cy)\.[cm]?[jt]sx?)\b.*?\(?([\d.]+)(ms|s|m)\)?\s*$")


def gh(path, *more, raw=False):
    for flag in ([], ["--allow-escape-sequences"]):
        p = subprocess.run(["gh", "api", *flag, path, *more], capture_output=True, text=True, encoding="utf-8", errors="replace")
        # A newer gh prints a log with colours in it only when asked, and an older one doesn't know the flag.
        if not p.returncode or "--allow-escape-sequences" not in p.stderr:
            break
    if p.returncode:
        return None
    if raw:
        return p.stdout
    try:
        return json.loads(p.stdout)
    except ValueError:
        return None


def limits(text):
    """[(a pattern for the job's name on GitHub, its minutes)] from a workflow file, without a YAML library."""
    m = re.search(r"^jobs:[ \t]*(?:#.*)?\n((?:[ \t].*\n|[ \t]*\n|#.*\n)*)", text.replace("\r", "") + "\n", re.M)
    lines = [x for x in (m.group(1).split("\n") if m else []) if x.strip() and not x.strip().startswith("#")]
    if not lines:
        return []
    step = len(lines[0]) - len(lines[0].lstrip())
    jobs, inner = [], None
    for line in lines:
        deep = len(line) - len(line.lstrip())
        if deep == step:
            jobs.append({"id": line.strip().rstrip(":").strip("\"'")})
            inner = None
            continue
        inner = inner or deep
        hit = re.match(r"(name|timeout-minutes):\s*(.*?)\s*(?:\s#.*)?$", line.strip())
        if deep == inner and hit and jobs:
            jobs[-1][hit.group(1)] = hit.group(2).strip("\"'")
    out = []
    for j in jobs:
        if re.fullmatch(r"\d+(?:\.\d+)?", j.get("timeout-minutes", "")):
            parts = re.split(r"\$\{\{.*?\}\}", j.get("name", ""))
            # A job with no name shows as its id, with the matrix in brackets after it.
            name = ".*".join(map(re.escape, parts)) if j.get("name") else re.escape(j["id"]) + r"(?: \(.*\))?"
            out.append((re.compile(name), float(j["timeout-minutes"])))
    return out


def minutes(job):
    try:
        a, b = (datetime.datetime.strptime(job[k], "%Y-%m-%dT%H:%M:%SZ") for k in ("started_at", "completed_at"))
    except (KeyError, TypeError, ValueError):
        return 0
    return (b - a).total_seconds() / 60


def slowest(log):
    """The test files that took the longest, from Playwright's list and Vitest's: ['a.spec.ts 8 min', ...]"""
    took = collections.Counter()
    for line in re.sub(r"\x1b\[[\d;]*m", "", log or "").splitlines():
        hit = TOOK.search(line)
        if hit:
            took[hit.group(1)] += float(hit.group(2)) * {"ms": 0.001, "s": 1, "m": 60}[hit.group(3)]
    return ["%s %s" % (f, "%.0f min" % (s / 60) if s >= 90 else "%.0f s" % s) for f, s in took.most_common(3) if s >= 10]


def look(repo, run):
    sha, path = run.get("head_sha", ""), (run.get("path") or "").split("@")[0]
    text = gh("repos/%s/contents/%s?ref=%s" % (repo, path, sha), "-H", "Accept: application/vnd.github.raw+json", raw=True)
    jobs = gh("repos/%s/actions/runs/%s/jobs?per_page=100" % (repo, run["id"]))
    if text is None or jobs is None:
        return None
    rules, said, split = limits(text), [], collections.defaultdict(list)
    for job in jobs.get("jobs", []):
        spent = minutes(job)
        part = re.search(r"\b(\d+)/(\d+)\b", job.get("name", ""))
        if part and job.get("conclusion") == "success":
            split[job["name"][:part.start()] + job["name"][part.end():]].append((spent, job["name"]))
        limit = next((n for rule, n in rules if rule.fullmatch(job.get("name", ""))), None)
        if limit is None or spent <= limit * SHARE:
            continue
        slow = slowest(gh("repos/%s/actions/jobs/%s/logs" % (repo, job["id"]), raw=True))
        said.append("%s used %.1f of its %g minutes%s.%s" % (
            job["name"], spent, limit, ", and was cut off" if spent >= limit else "",
            " The slowest test files: %s." % ", ".join(slow) if slow else ""))
    if said:
        for parts in split.values():
            (low, quick), (high, slow) = min(parts), max(parts)
            if len(parts) > 1 and low and high / low > UNEVEN:
                said.append("The parts are uneven: %s took %.1f minutes and %s took %.1f. Move a slow file across, or split it."
                            % (slow, high, quick, low))
    return said


def main(argv):
    post = argv[:1] == ["--post"]
    argv = argv[post:]
    if len(argv) != 2 or not re.fullmatch(r"[\w.-]+/[\w.-]+", argv[0]) or not argv[1].isdigit():
        print("check-times: give a repo and a run id.\nAccepts: check-times.py [--post] <owner/repo> <run id>, with gh signed in.", file=sys.stderr)
        return 2
    repo = argv[0]
    run = gh("repos/%s/actions/runs/%s" % (repo, argv[1]))
    said = look(repo, run) if run else None
    if said is None:
        print("check-times: GitHub gave no answer about run %s.\nAccepts: the id of a run in that repo, with gh signed in." % argv[1], file=sys.stderr)
        return 2
    if not said:
        print("check-times: ok, no job of %s used more than %d%% of its time" % (run.get("name"), SHARE * 100))
        return 0
    for line in said:
        print("::warning::check-times: " + line)
    if post:
        done = gh("repos/%s/check-runs" % repo, "-X", "POST", "-f", "name=time limit: %s" % run.get("name"),
                  "-f", "head_sha=" + run["head_sha"], "-f", "status=completed", "-f", "conclusion=neutral",
                  "-f", "output[title]=Close to its time limit", "-f",
                  "output[summary]=" + "\n".join("- " + x for x in said) + "\n\nA warning, not a failure. The next test somebody adds may be the one that is cut off.")
        print("check-times: %s" % ("on the commit as a neutral check" if done else "couldn't put it on the commit"))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
