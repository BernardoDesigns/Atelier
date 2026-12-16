"""Checks the walk-build fixtures under agents/tests/fixtures/walk-build/.

  python3 -I -B agents/tests/check-walk-build.py

- The folder is complete: SPEC.md, README.md, and a render plan, a walk plan and a branch diff for
  each of clean and flawed.
- SPEC.md passes the reference gate in skills/spec/tests/spec_gate.py, has the three states default,
  settings and notifications, carries the Core task and Core task done when lines under Goal, and has
  a criterion that says the overdue alert switches are reached from Settings under Notifications.
- Each render plan is JSON with a made-up .test base URL and one target per state.
- Each walk plan is JSON holding exactly the keys the Builder writes (slug, baseUrl, fixturesDir, start,
  task, doneWhen), the task and the done text copied verbatim from the SPEC, the render plan's slug and
  base URL, and a fixturesDir that is still a placeholder (the person running the walk fills it in).
- Each branch diff adds exactly the files of render/tests/fixtures/walk/<name>/, line for line.
Prints one line per problem and exits 1 on any. Standard library only, writes nothing.
"""
import importlib.util
import json
import os
import re
import sys

here = os.path.dirname(os.path.abspath(__file__))
root = os.path.abspath(os.path.join(here, "..", ".."))
d = os.path.join(here, "fixtures", "walk-build")
protos = os.path.join(root, "render", "tests", "fixtures", "walk")
problems = []

spec = importlib.util.spec_from_file_location("spec_gate", os.path.join(root, "skills", "spec", "tests", "spec_gate.py"))
gate = importlib.util.module_from_spec(spec)
spec.loader.exec_module(gate)

wanted = ["SPEC.md", "README.md"] + [n + s for n in ("clean", "flawed") for s in (".render-plan.json", ".walk-plan.json", ".branch.diff")]
for name in wanted:
    if not os.path.isfile(os.path.join(d, name)):
        problems.append("missing %s" % name)
if problems:
    for p in problems:
        print(p)
    sys.exit(1)

with open(os.path.join(d, "SPEC.md"), encoding="utf-8") as f:
    text = f.read()
missing = gate.spec_gate(text)
if missing:
    problems.append("SPEC.md fails the reference gate: " + str(missing))
_, body = gate.sections(text)
if gate.active_states(body) != ["default", "settings", "notifications"]:
    problems.append("SPEC.md states that get a render are not exactly: default, settings, notifications")
goal = [l.strip() for l in body.get("Goal", []) if l.strip()]
task = next((l[len("Core task: "):] for l in goal if l.startswith("Core task: ")), None)
done = next((l[len("Core task done when: "):] for l in goal if l.startswith("Core task done when: ")), None)
if task != "Turn off text messages for overdue alerts, then save.":
    problems.append("SPEC.md Goal has no Core task line with the agreed sentence: %r" % task)
if done != "Saved. Overdue alerts: email only.":
    problems.append("SPEC.md Goal has no Core task done when line with the agreed text: %r" % done)
criteria = gate.meaningful(body.get("Acceptance criteria", []))
if not 3 <= len(criteria) <= 4:
    problems.append("SPEC.md has %d acceptance criteria, expected 3 or 4" % len(criteria))
if not any("Settings under Notifications" in c and "overdue alert switches" in c for c in criteria):
    problems.append("SPEC.md has no criterion that puts the overdue alert switches under Settings, Notifications")
if gate.meaningful(body.get("Data to cover", [])) != [gate.NONE_LITERAL]:
    problems.append("SPEC.md Data to cover is not the none literal")
if gate.meaningful(body.get("Motion to cover", [])) != [gate.NONE_MOTION]:
    problems.append("SPEC.md Motion to cover is not the none literal")

for name in ("clean", "flawed"):
    def load(suffix):
        try:
            with open(os.path.join(d, name + suffix), encoding="utf-8") as f:
                return json.load(f)
        except (OSError, ValueError) as e:
            problems.append("%s%s: %s" % (name, suffix, e))
            return None

    render = load(".render-plan.json")
    walk = load(".walk-plan.json")
    if render is not None:
        if not re.fullmatch(r"http://[a-z0-9.-]+\.test", render.get("baseUrl", "")):
            problems.append("%s render plan: baseUrl is not a made-up .test host" % name)
        if render.get("slug") != "gear-desk-" + name:
            problems.append("%s render plan: unexpected slug %r" % (name, render.get("slug")))
        targets = [(t.get("state"), t.get("url")) for t in render.get("targets", [])]
        if targets != [("default", "/"), ("settings", "/settings.html"), ("notifications", "/notifications.html")]:
            problems.append("%s render plan: targets are %r" % (name, targets))
    if walk is not None:
        if sorted(walk) != sorted(["slug", "baseUrl", "fixturesDir", "start", "task", "doneWhen"]):
            problems.append("%s walk plan: keys are %r" % (name, sorted(walk)))
        if walk.get("task") != task:
            problems.append("%s walk plan: task is not the SPEC's Core task, verbatim" % name)
        quoted = re.findall(r'"([^"]+)"', done or "")
        if walk.get("doneWhen") != ({"all": quoted} if quoted else {"text": done}):
            problems.append("%s walk plan: doneWhen is not just the SPEC's done text (or its quoted strings as all)" % name)
        if walk.get("start") != "/":
            problems.append("%s walk plan: start is not /" % name)
        if render is not None and (walk.get("slug") != render.get("slug") or walk.get("baseUrl") != render.get("baseUrl")):
            problems.append("%s walk plan: slug or baseUrl differs from the render plan" % name)
        if not str(walk.get("fixturesDir", "")).startswith("<fill in"):
            problems.append("%s walk plan: fixturesDir is not the placeholder for the runner to fill in" % name)

    folder = os.path.join(protos, name)
    files = sorted(f for f in os.listdir(folder) if os.path.isfile(os.path.join(folder, f)))
    with open(os.path.join(d, name + ".branch.diff"), encoding="utf-8") as f:
        diff = f.read()
    parts = re.split(r"^diff --git ", diff, flags=re.M)[1:]
    seen = {}
    for part in parts:
        lines = part.split("\n")
        m = re.match(r"a/app/gear-desk/(\S+) b/app/gear-desk/(\S+)$", lines[0])
        if not m or m.group(1) != m.group(2):
            problems.append("%s diff: odd file header %r" % (name, lines[0]))
            continue
        added = [l[1:] for l in lines if l.startswith("+") and not l.startswith("+++")]
        seen[m.group(1)] = added
    if sorted(seen) != files:
        problems.append("%s diff: adds %r, the prototype has %r" % (name, sorted(seen), files))
    for f in files:
        with open(os.path.join(folder, f), encoding="utf-8", newline="") as fh:
            want = fh.read().split("\n")
        if want and want[-1] == "":
            want = want[:-1]
        if seen.get(f) != want:
            problems.append("%s diff: the added lines of %s differ from the prototype file" % (name, f))
    if "<<<<" in diff or "\r" in diff:
        problems.append("%s diff: holds a conflict marker or a carriage return" % name)

for p in problems:
    print(p)
sys.exit(1 if problems else 0)
