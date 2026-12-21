"""Tests for require.py: the required-checks step runs only after the owner's yes (U54).

  python3 -I templates/ci/tests/test_require.py
"""
import json
import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
REQUIRE = os.path.join(HERE, "..", "require.py")
FAKE = os.path.join(HERE, "fake_gh.py")
R = "acme/host"
failures = passes = 0


def check(name, ok, detail=""):
    global failures, passes
    if ok:
        passes += 1
        print("ok    %s" % name)
    else:
        failures += 1
        print("FAIL  %s%s" % (name, ("\n      " + detail) if detail else ""))


def world(rulesets=(), ran=("checks ok", "checks"), pr_ran=("paperwork",), refuse_writes=False):
    d = tempfile.mkdtemp(prefix="fake-gh-")
    answers = {"repos/%s" % R: {"default_branch": "main"},
               "repos/%s/commits/main/check-runs" % R: {"check_runs": [{"name": n} for n in ran]},
               "repos/%s/pulls" % R: [{"head": {"sha": "abc123"}}],
               "repos/%s/commits/abc123/check-runs" % R: {"check_runs": [{"name": n} for n in pr_ran]},
               "repos/%s/rulesets" % R: [{"id": rs["id"], "target": rs["target"]} for rs in rulesets]}
    for rs in rulesets:
        answers["repos/%s/rulesets/%d" % (R, rs["id"])] = rs
    json.dump({"answers": answers, "refuse_writes": refuse_writes}, open(os.path.join(d, "state.json"), "w"))
    gh = os.path.join(d, "gh")
    open(gh, "w").write("#!/bin/sh\nexec %s -I %s \"$@\"\n" % (sys.executable, FAKE))
    os.chmod(gh, 0o755)
    return d


def run(d, *args):
    env = dict(os.environ, FAKE_GH=d, ATELIER_GH=os.path.join(d, "gh"))
    p = subprocess.run([sys.executable, "-I", REQUIRE, "--repo", R] + list(args), capture_output=True, text=True, env=env)
    path = os.path.join(d, "calls.jsonl")
    calls = [json.loads(l) for l in open(path)] if os.path.exists(path) else []
    return p.returncode, p.stdout + p.stderr, calls


def writes(calls):
    return [c for c in calls if c["method"] != "GET"]


OLD = {"id": 7, "name": "main", "target": "branch", "enforcement": "active",
       "conditions": {"ref_name": {"include": ["~DEFAULT_BRANCH"], "exclude": []}},
       "bypass_actors": [],
       "rules": [{"type": "deletion"}, {"type": "pull_request", "parameters": {"required_approving_review_count": 0}},
                 {"type": "required_status_checks", "parameters": {"strict_required_status_checks_policy": False,
                  "required_status_checks": [{"context": "checks ok", "integration_id": 15368}]}}]}

d = world([OLD])
code, out, calls = run(d)
check("no yes: nothing written, exit 3, and the line to ask the owner is printed",
      code == 3 and not writes(calls) and "Nothing changed." in out
      and "Turn on required checks for main in acme/host: paperwork?" in out, out)
code, out, calls = run(d, "--yes")
w = writes(calls)
body = w[0]["body"] if w else {}
rsc = [r for r in body.get("rules", []) if r.get("type") == "required_status_checks"]
check("yes: one PUT to the branch's ruleset, adding only the missing check",
      code == 0 and len(w) == 1 and w[0]["method"] == "PUT" and w[0]["path"] == "repos/acme/host/rulesets/7"
      and [c["context"] for c in rsc[0]["parameters"]["required_status_checks"]] == ["checks ok", "paperwork"], out + json.dumps(w))
check("yes: every other rule of the ruleset is kept",
      [r["type"] for r in body.get("rules", [])] == ["deletion", "pull_request", "required_status_checks"]
      and body.get("conditions") == OLD["conditions"], json.dumps(body))

d = world()
code, out, calls = run(d, "--yes")
w = writes(calls)
check("no ruleset on the branch: one POST makes \"main checks\", requiring both from GitHub Actions",
      code == 0 and len(w) == 1 and w[0]["method"] == "POST" and w[0]["body"]["name"] == "main checks"
      and w[0]["body"]["conditions"]["ref_name"]["include"] == ["refs/heads/main"]
      and w[0]["body"]["rules"][0]["parameters"]["required_status_checks"]
      == [{"context": "checks ok", "integration_id": 15368}, {"context": "paperwork", "integration_id": 15368}], out)

done = dict(OLD, rules=[{"type": "required_status_checks", "parameters": {"required_status_checks": [
    {"context": "checks ok"}, {"context": "paperwork"}]}}])
code, out, calls = run(world([done]), "--yes")
check("both already required: nothing written, exit 0", code == 0 and not writes(calls) and "Nothing to do." in out, out)

code, out, calls = run(world([OLD], pr_ran=()), "--yes")
check("a check that never ran on the branch or its last PRs is refused, even with yes",
      code == 1 and not writes(calls) and '"paperwork" never ran on main or its last PRs' in out and "Accepts:" in out, out)

off = dict(OLD, id=8, enforcement="disabled")
code, out, calls = run(world([off]), "--yes")
check("a disabled ruleset doesn't count: a new one is made", code == 0 and writes(calls)[0]["method"] == "POST", out)

code, out, calls = run(world([OLD], refuse_writes=True), "--yes")
check("no admin rights: says the owner has to run it", code == 1 and "needs admin rights" in out, out)

print("\n%d passed, %d failed" % (passes, failures))
sys.exit(1 if failures else 0)
