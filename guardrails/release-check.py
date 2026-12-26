#!/usr/bin/env python3
"""Is this exact commit green, so a release can be tagged on it? (U79)

    python3 -I -B release-check.py <commit> [<owner/repo>]

Canon 1.0.0 was tagged 12 minutes after main's checks failed on that commit, because "main is green" was
remembered and not asked. So this asks GitHub about the one commit the tag will point to: every check and
every status on it. The commit has to be on GitHub, and it is the merge commit, not the PR's last one.

Exit 0: at least one check passed, and none is red or still running.
Exit 1: a check is red, was stopped, or is still running (each is named), or the commit has no checks at all.
Exit 2: usage, or GitHub gave no answer. That is never a yes.
A run that was repeated counts as its last try. Skipped and neutral checks don't count either way.
It says nothing about a check that should be there and isn't. Needs gh. Reads only.
Tests: bash guardrails/tests/release-check.sh.
"""
import json
import re
import subprocess
import sys

ACCEPTS = "Accepts: a commit on GitHub whose checks have all ended, with none red and at least one that passed."


def ask(path):
    p = subprocess.run(["gh", "api", path], capture_output=True, text=True, encoding="utf-8", errors="replace")
    try:
        return json.loads(p.stdout) if p.returncode == 0 else None
    except ValueError:
        return None


def pages(path, key):
    out, page = [], 1
    while True:
        got = ask("%s?per_page=100&page=%d" % (path, page))
        if not isinstance(got, dict) or not isinstance(got.get(key), list):
            return None
        out += got[key]
        if len(got[key]) < 100:
            return out
        page += 1


def main(argv):
    if len(argv) not in (1, 2) or not re.fullmatch(r"[0-9a-fA-F]{7,40}", argv[0]) \
            or (len(argv) == 2 and not re.fullmatch(r"[\w.-]+/[\w.-]+", argv[1])):
        print("release-check: give the commit the tag will point to, not a branch or a tag.\n"
              "Accepts: release-check.py <commit> [<owner/repo>], with gh signed in.", file=sys.stderr)
        return 2
    at = "repos/%s/commits/%s" % (argv[1] if len(argv) == 2 else "{owner}/{repo}", argv[0])
    runs, statuses = pages(at + "/check-runs", "check_runs"), pages(at + "/status", "statuses")
    if runs is None or statuses is None:
        print("release-check: GitHub gave no answer about %s, so this is not a yes.\n"
              "Accepts: a commit that is on GitHub, with gh signed in." % argv[0], file=sys.stderr)
        return 2
    red, going, passed = [], [], 0
    for r in runs:
        end = r.get("conclusion")
        if r.get("status") != "completed":
            going.append(r["name"])
        elif end == "success":
            passed += 1
        elif end not in ("skipped", "neutral"):
            red.append("%s (%s)" % (r["name"], (end or "no result").replace("_", " ")))
    for s in statuses:
        if s["state"] == "success":
            passed += 1
        elif s["state"] == "pending":
            going.append(s["context"])
        else:
            red.append("%s (%s)" % (s["context"], s["state"]))
    short = argv[0][:7]
    if red:
        print("release-check: %s is red: %s" % (short, ", ".join(sorted(red))))
    if going:
        print("release-check: %s is still running: %s" % (short, ", ".join(sorted(going))))
    if not red and not going and not passed:
        print("release-check: %s has no check that passed, so nothing says it works" % short)
    if red or going or not passed:
        print(ACCEPTS)
        return 1
    print("release-check: ok, %d checks passed on %s and none is red or running" % (passed, short))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
