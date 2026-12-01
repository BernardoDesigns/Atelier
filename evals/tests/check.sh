#!/usr/bin/env bash
# check.sh - Lane 7 checks for the evals folder.
#
# Checks the five benchmark tickets, the metrics schema and sample row,
# any rows in the metrics log, and the Critic calibration set.
#
# Usage:  bash evals/tests/check.sh [repo-root]
# Needs:  bash and python3 (standard library only, no installs).
# Exit:   0 when every check passes, 1 when any check fails, 2 on usage error.

set -u

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
ROOT="${1:-$(cd "$HERE/../.." && pwd)}"

if [ ! -f "$ROOT/quality.md" ]; then
  echo "check.sh: no quality.md under $ROOT" >&2
  exit 2
fi

python3 -I - "$ROOT" <<'PY'
import glob
import json
import os
import re
import sys

root = sys.argv[1]
failures = 0


def report(ok, name, detail=""):
    global failures
    if ok:
        print("PASS  " + name)
    else:
        failures += 1
        print("FAIL  " + name + (": " + detail if detail else ""))


def read_json(path):
    with open(path, encoding="utf-8") as fh:
        return json.load(fh)


def rel(path):
    return os.path.relpath(path, root)


# ---------------------------------------------------------------- tickets

TICKET_HEADINGS = [
    "Goal",
    "User and core tension",
    "Acceptance criteria",
    "States to cover",
    "Visual baseline",
    "Out of scope and protected paths",
    "Definition of done",
    "Open questions",
]

ticket_files = sorted(glob.glob(os.path.join(root, "evals", "tickets", "*", "SPEC.md")))
report(len(ticket_files) == 5, "five ticket SPEC files exist",
       "found %d" % len(ticket_files))

for path in ticket_files:
    name = rel(path)
    with open(path, encoding="utf-8") as fh:
        lines = fh.read().split("\n")

    report(bool(lines) and lines[0].startswith("# ") and not lines[0].startswith("## "),
           name + ": starts with a # title line")

    headings = [l[3:].strip() for l in lines if l.startswith("## ")]
    report(headings == TICKET_HEADINGS,
           name + ": eight ## headings in contract order",
           "got %s" % headings)

    states = []
    inside = False
    for line in lines:
        if line.startswith("## "):
            inside = line[3:].strip() == "States to cover"
            continue
        if inside and line.startswith("- "):
            states.append(line[2:].strip())

    report(len(states) >= 3, name + ": at least three states",
           "found %d" % len(states))

    bare = [s for s in states if not re.fullmatch(r"[a-z][a-z ]*[a-z]", s)]
    report(not bare, name + ": each state is a bare name on its own line",
           "odd lines: %s" % bare)

    dod_lines = []
    inside = False
    for line in lines:
        if line.startswith("## "):
            inside = line[3:].strip() == "Definition of done"
            continue
        if inside:
            dod_lines.append(line)
    dod_text = "\n".join(dod_lines)
    dod_gates = {int(g) for g in re.findall(r"\bG([0-9]+)\b", dod_text)}
    missing_g = [g for g in range(1, 11) if g not in dod_gates]
    report(not missing_g, name + ": Definition of done mentions G1 to G10",
           "missing G%s" % missing_g)
    report("Playwright" in dod_text, name + ": Definition of done names the Playwright e2e test")

    if os.path.basename(os.path.dirname(path)).startswith("02-"):
        for needed in ("loading", "empty", "error", "paginated"):
            report(needed in states, name + ": states include " + needed)

# ---------------------------------------------------------------- metrics

TYPE_OK = {
    "string": lambda v: isinstance(v, str),
    "boolean": lambda v: isinstance(v, bool),
    "integer": lambda v: isinstance(v, int) and not isinstance(v, bool),
    "number": lambda v: isinstance(v, (int, float)) and not isinstance(v, bool),
    "object": lambda v: isinstance(v, dict),
    "null": lambda v: v is None,
}


def validate(value, spec, where):
    """Validate against the JSON Schema subset this folder uses."""
    errors = []
    types = spec.get("type")
    if isinstance(types, str):
        types = [types]
    if types and not any(TYPE_OK[t](value) for t in types):
        return ["%s: expected %s" % (where, "/".join(types))]
    if value is None:
        return errors
    if isinstance(value, (int, float)) and not isinstance(value, bool):
        if "minimum" in spec and value < spec["minimum"]:
            errors.append("%s: below %s" % (where, spec["minimum"]))
        if "maximum" in spec and value > spec["maximum"]:
            errors.append("%s: above %s" % (where, spec["maximum"]))
    if isinstance(value, str):
        if "minLength" in spec and len(value) < spec["minLength"]:
            errors.append("%s: shorter than %s" % (where, spec["minLength"]))
        if "pattern" in spec and not re.search(spec["pattern"], value):
            errors.append("%s: does not match pattern" % where)
    if isinstance(value, dict) and "properties" in spec:
        for key in spec.get("required", []):
            if key not in value:
                errors.append("%s.%s: missing" % (where, key))
        for key, sub in spec["properties"].items():
            if key in value:
                errors.extend(validate(value[key], sub, where + "." + key))
        if spec.get("additionalProperties") is False:
            for key in value:
                if key not in spec["properties"]:
                    errors.append("%s.%s: not allowed" % (where, key))
    return errors


schema_path = os.path.join(root, "evals", "metrics", "schema.json")
schema = read_json(schema_path)

IDENTITY = ["run_id", "date", "ticket", "routing", "branch"]
METRICS = [
    "first_try_ci_pass", "invented_component_count", "axe_violations",
    "critic_score", "review_minutes", "critic_issues_agreed",
    "cost_usd", "accepted",
]
report(sorted(schema.get("required", [])) == sorted(IDENTITY + METRICS),
       "schema requires the five identity fields and the eight metric fields")
report("cost_usd" in schema.get("properties", {}) and "accepted" in schema.get("properties", {}),
       "schema defines cost_usd and accepted")
report("cost_per_accepted_pr" not in schema.get("properties", {})
       and "cost_per_accepted_pr" not in schema.get("required", []),
       "schema no longer has cost_per_accepted_pr (it is derived)")

sample_path = os.path.join(root, "evals", "metrics", "sample-row.json")
sample = read_json(sample_path)
for key in schema.get("required", []):
    report(key in sample, "sample row has required field " + key)

errs = validate(sample, schema, "sample")
report(not errs, "sample row matches schema.json types and ranges",
       "; ".join(errs))

agreed = sample.get("critic_issues_agreed", {})
report(agreed.get("agreed", 0) <= agreed.get("total", 0),
       "sample row: critic_issues_agreed.agreed does not exceed total")

log_path = os.path.join(root, "evals", "metrics", "log.jsonl")
if os.path.exists(log_path):
    bad = []
    with open(log_path, encoding="utf-8") as fh:
        for n, line in enumerate(fh, 1):
            if not line.strip():
                continue
            try:
                row = json.loads(line)
            except ValueError as exc:
                bad.append("line %d: %s" % (n, exc))
                continue
            bad.extend(validate(row, schema, "log line %d" % n))
    report(not bad, "metrics log rows match schema.json", "; ".join(bad))

# ---------------------------------------------------------------- calibration

with open(os.path.join(root, "quality.md"), encoding="utf-8") as fh:
    quality = fh.read()
QUALITY_IDS = set(re.findall(r"^\|\s*([GP][0-9]+)\s*\|", quality, re.M))
GATES = {i for i in QUALITY_IDS if i.startswith("G")}
PRINCIPLES = {i for i in QUALITY_IDS if i.startswith("P")}
report(len(GATES) == 11 and len(PRINCIPLES) == 5,
       "quality.md lists gates G1 to G11 and principles P1 to P5",
       "gates %d, principles %d" % (len(GATES), len(PRINCIPLES)))

defects_path = os.path.join(root, "evals", "calibration", "defects.json")
entries = read_json(defects_path)
report(isinstance(entries, list), "defects.json is an array")
if not isinstance(entries, list):
    entries = []

kinds_ok = all(isinstance(e, dict) and e.get("kind") in ("defect", "decoy") for e in entries)
report(kinds_ok, "every entry in defects.json has kind defect or decoy")

defects = [e for e in entries if isinstance(e, dict) and e.get("kind") == "defect"]
decoys = [e for e in entries if isinstance(e, dict) and e.get("kind") == "decoy"]

ids = [e.get("id") for e in entries if isinstance(e, dict)]
report(len(ids) == len(set(ids)) and all(ids), "entry ids are present and unique")

report(12 <= len(defects) <= 16, "12 to 16 seeded defects",
       "found %d" % len(defects))

DEFECT_FIELDS = ["id", "what", "where", "breaks", "severity"]
DETECTED_VALUES = ("critic-screenshot", "critic-diff", "script")
for d in defects:
    label = str(d.get("id", "?"))
    missing = [f for f in DEFECT_FIELDS if f not in d]
    report(not missing, label + ": has id, what, where, breaks and severity",
           "missing %s" % missing)
    report(d.get("severity") in ("low", "medium", "high"),
           label + ": severity is low, medium or high")
    breaks = d.get("breaks")
    report(isinstance(breaks, str) and breaks in QUALITY_IDS,
           label + ": breaks names one ID that exists in quality.md",
           "got %r" % (breaks,))
    report(bool(str(d.get("where", "")).strip()), label + ": where is set")
    report(d.get("detected_by") in DETECTED_VALUES,
           label + ": detected_by is critic-screenshot, critic-diff or script",
           "got %r" % (d.get("detected_by"),))
    report(bool(str(d.get("evidence", "")).strip()), label + ": evidence is set")
    ticket = d.get("ticket")
    report(isinstance(ticket, int) and not isinstance(ticket, bool) and 1 <= ticket <= 5,
           label + ": ticket is 1 to 5", "got %r" % (ticket,))

covered = {d.get("breaks") for d in defects}
# G11 Motion applies only to a SPEC that names motion. The five tickets are frozen eight-heading
# SPECs with none, so the seeded defects cover G1 to G10.
missing_gates = sorted(GATES - covered - {"G11"}, key=lambda g: int(g[1:]))
report(not missing_gates, "defects cover every gate G1 to G10 (G11 applies only to a SPEC with motion)",
       "not covered: %s" % missing_gates)
covered_principles = {p for p in covered if isinstance(p, str) and p.startswith("P")}
report(len(covered_principles) >= 2, "defects cover at least two principles",
       "covered: %s" % sorted(covered_principles))

critic_shots = sum(1 for d in defects if d.get("detected_by") == "critic-screenshot")
report(critic_shots >= 6, "at least six defects are critic-screenshot",
       "found %d" % critic_shots)

for t in range(1, 6):
    count = sum(1 for d in defects if d.get("ticket") == t)
    report(count >= 2, "ticket %d has at least two defects" % t, "found %d" % count)

report(len(decoys) == 4, "exactly 4 decoys", "found %d" % len(decoys))

# D16 is the planted out-of-scope change the Critic's Trace has to catch, X04 the decoy that looks
# like one and is not. The count of critic-detectable defects is 12 and is written in SCORING.md.
d16 = [d for d in defects if d.get("id") == "D16"]
report(len(d16) == 1 and d16[0].get("detected_by") == "critic-diff" and d16[0].get("breaks") == "G9"
       and d16[0].get("ticket") == 3 and d16[0].get("severity") == "medium",
       "D16 is a critic-diff G9 medium defect on ticket 3")
x04 = [d for d in decoys if d.get("id") == "X04"]
report(len(x04) == 1 and x04[0].get("ticket") == 3, "X04 is a decoy on ticket 3")
detectable = sum(1 for d in defects if d.get("detected_by") in ("critic-screenshot", "critic-diff"))
with open(os.path.join(root, "evals", "calibration", "SCORING.md"), encoding="utf-8") as fh:
    scoring = fh.read()
report(detectable == 12 and "`D` (12 at the time of writing)" in scoring,
       "SCORING.md says 12 critic-detectable defects and the file has 12", "file has %d" % detectable)
report("decoy flags out of 4" in scoring, "SCORING.md says decoy flags out of 4")
for d in decoys:
    label = str(d.get("id", "?"))
    report(bool(str(d.get("reason", "")).strip()), label + ": decoy has a reason")
    ticket = d.get("ticket")
    report(isinstance(ticket, int) and not isinstance(ticket, bool) and 1 <= ticket <= 5,
           label + ": decoy ticket is 1 to 5", "got %r" % (ticket,))

# ---------------------------------------------------------------- summary

if failures:
    print("RESULT  FAIL  (%d check%s failed)" % (failures, "" if failures == 1 else "s"))
    sys.exit(1)
print("RESULT  PASS")
sys.exit(0)
PY
exit $?
