"""Checks the diverge fixtures under agents/tests/fixtures/diverge/.

  python3 -I -B agents/tests/check-diverge-fixtures.py

- SPEC.md passes the reference gate in skills/spec/tests/spec_gate.py, with one state, default.
- Each render plan is JSON with a made-up base URL, a slug, and one default target.
- Each opt-<n>.branch.diff adds exactly one file, and its added lines are the lines of opt-<n>/index.html.
Prints one line per problem and exits 1 on any. Standard library only, writes nothing.
"""
import importlib.util
import json
import os
import re
import sys

here = os.path.dirname(os.path.abspath(__file__))
root = os.path.abspath(os.path.join(here, "..", ".."))
d = os.path.join(here, "fixtures", "diverge")
problems = []

spec = importlib.util.spec_from_file_location("spec_gate", os.path.join(root, "skills", "spec", "tests", "spec_gate.py"))
gate = importlib.util.module_from_spec(spec)
spec.loader.exec_module(gate)

with open(os.path.join(d, "SPEC.md"), encoding="utf-8") as f:
    text = f.read()
missing = gate.spec_gate(text)
if missing:
    problems.append("SPEC.md fails the reference gate: " + str(missing))
_, body = gate.sections(text)
if gate.active_states(body) != ["default"]:
    problems.append("SPEC.md states that get a render are not exactly: default")

for n in (1, 2, 3, 4):
    try:
        with open(os.path.join(d, "opt-%d.render-plan.json" % n), encoding="utf-8") as f:
            plan = json.load(f)
    except (OSError, ValueError) as e:
        problems.append("opt-%d.render-plan.json: %s" % (n, e))
        continue
    if not re.fullmatch(r"http://[a-z0-9.-]+\.test", plan.get("baseUrl", "")):
        problems.append("opt-%d plan: baseUrl is not a made-up .test host" % n)
    if plan.get("slug") != "rentals-opt-%d" % n:
        problems.append("opt-%d plan: unexpected slug %r" % (n, plan.get("slug")))
    if [t.get("state") for t in plan.get("targets", [])] != ["default"]:
        problems.append("opt-%d plan: targets are not exactly one default state" % n)

    with open(os.path.join(d, "opt-%d" % n, "index.html"), encoding="utf-8") as f:
        html = f.read().splitlines()
    with open(os.path.join(d, "opt-%d.branch.diff" % n), encoding="utf-8") as f:
        diff = f.read().splitlines()
    heads = [l for l in diff if l.startswith("diff --git ")]
    if len(heads) != 1:
        problems.append("opt-%d diff: expected one file, found %d" % (n, len(heads)))
    hunk = [l for l in diff if l.startswith("@@ ")]
    added = [l[1:] for l in diff if l.startswith("+") and not l.startswith("+++")]
    if hunk != ["@@ -0,0 +1,%d @@" % len(html)]:
        problems.append("opt-%d diff: hunk header %r does not match %d lines" % (n, hunk, len(html)))
    if added != html:
        problems.append("opt-%d diff: added lines differ from opt-%d/index.html" % (n, n))

for p in problems:
    print(p)
sys.exit(1 if problems else 0)
