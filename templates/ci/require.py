"""Turn on the host's required checks for a branch, only on the owner's yes (U54).

  python3 ~/.claude/atelier/templates/ci/require.py [--repo owner/name] [--branch main] [--yes]

Without --yes it changes nothing: it reads the repo's rulesets and the checks that
have run on the branch, prints what it would do, and exits 3 so the session asks
the owner first. With --yes it adds "checks ok" and "paperwork" to the branch's
active ruleset (keeping every rule and check already there), or creates a
ruleset named "<branch> checks" when none targets the branch.

It refuses a check that has never run on the branch: GitHub would wait for it
forever and no PR could merge. It needs admin rights on the repo; without them
GitHub answers 403 or 404, and it says the owner has to run it.

The GitHub CLI is the only way out: `gh api`, or the binary named in $ATELIER_GH.
"""
import argparse
import json
import os
import re
import subprocess
import sys

CHECKS = ["checks ok", "paperwork"]
ACTIONS_APP = 15368  # GitHub Actions, so a check by the same name from another app doesn't count
GH = os.environ.get("ATELIER_GH", "gh")
ACCEPTS = ("Accepts: require.py [--repo owner/name] [--branch <name>] [--yes], run from the host repo "
           "after both checks have run once on the branch.")


class Refuse(Exception):
    pass


def gh(*args, body=None):
    p = subprocess.run([GH, "api", *args] + (["--input", "-"] if body is not None else []),
                       input=json.dumps(body) if body is not None else None, capture_output=True, text=True)
    if p.returncode != 0:
        err = (p.stderr or p.stdout).strip()
        if re.search(r"\b(403|404)\b|Not Found|Must have admin", err):
            raise Refuse("GitHub refused %s (%s). Setting rules needs admin rights on the repo, so the owner "
                         "has to run this, or give the session admin." % (" ".join(args[:2]), err.splitlines()[0]))
        raise Refuse("gh api %s failed: %s" % (" ".join(args), err.splitlines()[0] if err else p.returncode))
    return json.loads(p.stdout or "null")


def repo_of_origin():
    p = subprocess.run(["git", "remote", "get-url", "origin"], capture_output=True, text=True)
    m = re.search(r"github\.com[:/]([\w.-]+/[\w.-]+?)(?:\.git)?$", p.stdout.strip())
    if not m:
        raise Refuse("couldn't read owner/name from the origin remote. Pass --repo owner/name.")
    return m.group(1)


def targets(rs, branch, default):
    inc = ((rs.get("conditions") or {}).get("ref_name") or {}).get("include") or []
    return ("refs/heads/%s" % branch in inc or "~ALL" in inc
            or (branch == default and "~DEFAULT_BRANCH" in inc))


def plan(repo, branch):
    default = gh("repos/%s" % repo)["default_branch"]
    # "paperwork" runs on PRs only, so look at the branch's head and the last few PRs into it.
    heads = [branch] + [p["head"]["sha"] for p in
                        gh("repos/%s/pulls?state=all&base=%s&per_page=5" % (repo, branch)) or []]
    ran = set()
    for ref in heads:
        ran |= {c["name"] for c in gh("repos/%s/commits/%s/check-runs?per_page=100" % (repo, ref))["check_runs"]}
    missing = [c for c in CHECKS if c not in ran]
    if missing:
        raise Refuse("%s never ran on %s or its last PRs, so GitHub would wait for it forever. Merge one PR "
                     "with the kit's workflows first, then run this again."
                     % (" and ".join('"%s"' % c for c in missing), branch))
    found = None
    for summary in gh("repos/%s/rulesets?per_page=100" % repo) or []:
        if summary.get("target") != "branch":
            continue
        rs = gh("repos/%s/rulesets/%d" % (repo, summary["id"]))
        if rs.get("enforcement") == "active" and targets(rs, branch, default):
            found = rs
            break
    if found is None:
        body = {"name": "%s checks" % branch, "target": "branch", "enforcement": "active",
                "conditions": {"ref_name": {"include": ["refs/heads/%s" % branch], "exclude": []}},
                "rules": [{"type": "required_status_checks", "parameters": {
                    "strict_required_status_checks_policy": False,
                    "required_status_checks": [{"context": c, "integration_id": ACTIONS_APP} for c in CHECKS]}}]}
        return ("create the ruleset \"%s checks\" on %s, requiring %s" % (branch, branch, ", ".join(CHECKS)),
                "POST", "repos/%s/rulesets" % repo, body, CHECKS)
    rules = [r for r in found.get("rules") or [] if r]
    rsc = next((r for r in rules if r.get("type") == "required_status_checks"), None)
    if rsc is None:
        rsc = {"type": "required_status_checks", "parameters": {
            "strict_required_status_checks_policy": False, "required_status_checks": []}}
        rules.append(rsc)
    have = rsc["parameters"].setdefault("required_status_checks", [])
    add = [c for c in CHECKS if c not in {h.get("context") for h in have}]
    if not add:
        return ("nothing: the ruleset \"%s\" already requires %s" % (found["name"], ", ".join(CHECKS)), None, None, None, [])
    have.extend({"context": c, "integration_id": ACTIONS_APP} for c in add)
    body = {k: found[k] for k in ("name", "target", "enforcement", "conditions", "bypass_actors") if k in found}
    body["rules"] = rules
    keep = ", ".join(h["context"] for h in have if h["context"] not in add) or "no other checks"
    return ("add %s to the ruleset \"%s\" (it keeps %s and its %d other rule(s))"
            % (", ".join(add), found["name"], keep, len(rules) - 1),
            "PUT", "repos/%s/rulesets/%d" % (repo, found["id"]), body, add)


def main(argv):
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--repo")
    ap.add_argument("--branch", default="main")
    ap.add_argument("--yes", action="store_true", help="the owner said yes: change the repo's rules")
    args = ap.parse_args(argv)
    try:
        repo = args.repo or repo_of_origin()
        what, method, path, body, add = plan(repo, args.branch)
        if method is None:
            print("require: %s. Nothing to do." % what)
            return 0
        if not args.yes:
            print("require: would %s in %s. Nothing changed." % (what, repo))
            print("Ask the owner first, in one line: \"Turn on required checks for %s in %s: %s?\" "
                  "On their yes, run this again with --yes." % (args.branch, repo, ", ".join(add)))
            return 3
        gh("-X", method, path, body=body)
    except Refuse as e:
        print("require: nothing changed: %s" % e, file=sys.stderr)
        print(ACCEPTS, file=sys.stderr)
        return 1
    print("require: done, %s in %s. A PR now merges only once %s pass." % (what, repo, " and ".join(CHECKS)))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
