#!/usr/bin/env bash
# skills/spec/tests/check.sh
#
# What this proves: the skill's instructions are complete. SKILL.md carries the
# frontmatter, the refusal rule, the nine headings and the Atelier-home paths,
# and a reference reducer (the same rule the skill states in prose) accepts the
# fixture SPECs and rejects incomplete ones: a missing or empty Data to cover,
# a data-driven block with no fixture source, a listed case with no state.
# It also proves backward compatibility: a SPEC with eight headings (written
# before Data to cover) is still accepted by the lenient reducer that stands in
# for /build, and the five evals tickets pass it unchanged.
# What it does not prove: that the model follows the instructions, that it asks
# the model-output question, or that it picks the right cases. The loop dry-run
# before switch-on covers that. Nor does it prove the fixtures are real data.
#
# Run: bash skills/spec/tests/check.sh   (python3 standard library only)

set -u
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
SKILL="$HERE/../SKILL.md"
FIX="$HERE/fixture-SPEC.md"
BAD="$HERE/fixture-incomplete-SPEC.md"
TRANSCRIPT="$HERE/fixture-transcript.md"
TEMPLATE="$HERE/../../../templates/SPEC.md"
AI="$HERE/fixture-ai-SPEC.md"
LEGACY="$HERE/fixture-legacy-SPEC.md"
TICKETS="$HERE/../../../evals/tickets"

exec python3 -I - "$SKILL" "$FIX" "$BAD" "$TRANSCRIPT" "$TEMPLATE" "$AI" "$LEGACY" "$TICKETS" <<'PY'
import glob, os, re, sys

skill_p, fix_p, bad_p, tr_p, tpl_p, ai_p, legacy_p, tickets_p = sys.argv[1:9]
HEADINGS = ["Goal", "User and core tension", "Acceptance criteria", "States to cover",
            "Data to cover", "Visual baseline", "Out of scope and protected paths",
            "Definition of done", "Open questions"]
LEGACY_HEADINGS = [h for h in HEADINGS if h != "Data to cover"]
NONE_LITERAL = "none, not data-driven"
AI_STATES = ["pending", "failed", "low confidence", "overridden"]
# label on a Data to cover line -> the states the skill must add for it
CASE_STATES = {
    "Longest realistic string": ["longest string"],
    "Missing optional fields": ["missing optional fields"],
    "Counts": ["empty", "one item", "many items"],
}
PROTECTED = ["auth/", "api/", "payments/", "lib/shared/"]
fails = 0

def check(name, ok, detail=""):
    global fails
    if ok:
        print("PASS " + name)
    else:
        fails += 1
        print("FAIL " + name + (": " + detail if detail else ""))

def read(p):
    with open(p, encoding="utf-8") as f:
        return f.read()

def sections(text):
    """Reference reducer: map each ## heading to its body, comments removed."""
    text = re.sub(r"<!--.*?-->", "", text, flags=re.S)
    out, order, cur = {}, [], None
    for line in text.splitlines():
        m = re.match(r"^## (.+?)\s*$", line)
        if m:
            cur = m.group(1)
            order.append(cur)
            out[cur] = []
        elif cur is not None:
            out[cur].append(line)
    return order, out

def meaningful(lines):
    keep = []
    for l in lines:
        s = l.strip()
        if not s or re.fullmatch(r"-( \[ \])?", s):
            continue
        keep.append(s)
    return keep

def state_names(body):
    return [re.sub(r"^- ", "", l.strip()) for l in body.get("States to cover", []) if l.strip()]

def data_gate(body):
    """Data to cover rule from SKILL.md: returns what is wrong with the block."""
    lines = meaningful(body.get("Data to cover", []))
    if not lines:
        return ["Data to cover"]
    if lines == [NONE_LITERAL]:
        return []
    problems = []
    items = [re.sub(r"^- ", "", l) for l in lines]
    source = [i for i in items if i.startswith("Fixture source:") and i[len("Fixture source:"):].strip()]
    if not source:
        problems.append("Data to cover: fixture source")
    cases = {}
    for i in items:
        label, _, rest = i.partition(":")
        if label in CASE_STATES and rest.strip():
            cases[label] = rest
    if not cases:
        problems.append("Data to cover: no cases")
    states = state_names(body)
    for label in cases:
        for st in CASE_STATES[label]:
            if st not in states:
                problems.append("States to cover: " + st)
    return problems

def spec_gate(text):
    """The refusal rule from SKILL.md, for writing a new SPEC: returns what is missing."""
    order, body = sections(text)
    missing = []
    if order != HEADINGS:
        missing.append("headings")
    for h in ("Acceptance criteria", "States to cover"):
        if not meaningful(body.get(h, [])):
            missing.append(h)
    missing.extend(data_gate(body))
    return missing

def build_gate(text):
    """What /build, the render plan and the PR gate need: an old SPEC passes too."""
    order, body = sections(text)
    missing = []
    if order not in (HEADINGS, LEGACY_HEADINGS):
        missing.append("headings")
    for h in ("Acceptance criteria", "States to cover"):
        if not meaningful(body.get(h, [])):
            missing.append(h)
    return missing

def without_block(text, replacement):
    """Copy of a SPEC with the Data to cover body swapped for replacement."""
    return re.sub(r"(## Data to cover\n\n).*?(\n## Visual baseline)",
                  lambda m: m.group(1) + replacement + m.group(2), text, flags=re.S)

skill = read(skill_p)
fm = re.match(r"^---\n(.*?)\n---\n", skill, flags=re.S)
check("SKILL.md has frontmatter", bool(fm))
fmt = fm.group(1) if fm else ""
check("frontmatter name is spec", re.search(r"^name: spec$", fmt, flags=re.M) is not None)
check("frontmatter has a description", re.search(r"^description: \S", fmt, flags=re.M) is not None)
desc = (re.search(r"^description: (.*)$", fmt, flags=re.M) or [None, ""])[1]
check("description limits the trigger to explicit requests",
      "Do not use it on your own initiative" in desc and "/spec" in desc)
check("description has no vague-idea trigger", "vague idea that needs pinning down" not in desc)
check("SKILL.md states the refusal rule",
      "No SPEC.md is written while `Acceptance criteria` or `States to cover` is empty" in skill)
check("SKILL.md names all nine headings", all(("**" + h + ".**") in skill for h in HEADINGS))
check("SKILL.md says nine headings, never eight",
      "nine `##` headings" in skill and "eight `##` headings" not in skill)
check("SKILL.md refuses a SPEC with an empty Data to cover",
      "No SPEC.md is written while it is empty" in skill and "`none, not data-driven`" in skill)
check("SKILL.md says an eight-heading SPEC is still valid for /build",
      "still a valid input to `/build`" in skill)
check("SKILL.md names the ugly-data states",
      all(("`" + s + "`") in skill for s in ("longest string", "missing optional fields", "one item", "many items")))
check("SKILL.md keeps empty for count 0 and does not add a second name",
      "Count 0 is the standard `empty` state" in skill)
check("SKILL.md asks the model-output question out loud and names the four states",
      "Does this feature show model output?" in skill
      and all(("`" + s + "`") in skill for s in AI_STATES))
check("SKILL.md requires real fixtures, never invented", "Never invent the data" in skill)
check("SKILL.md reads the template under the Atelier home",
      "~/.claude/atelier/templates/SPEC.md" in skill)
check("SKILL.md reads quality.md under the Atelier home", "~/.claude/atelier/quality.md" in skill)
check("SKILL.md has no bare repo-relative template path",
      re.search(r"(?<![/\w])templates/SPEC\.md", skill.replace("~/.claude/atelier/templates/SPEC.md", "")) is None)
check("SKILL.md writes into the host repo, never the Atelier checkout",
      "current working directory" in skill and "Never write it into the Atelier checkout" in skill)
check("SKILL.md asks before overwriting", "ask before overwriting" in skill)
check("SKILL.md works standalone and from Eames", "Eames" in skill and "on its own" in skill)

check("fixture transcript exists and has questions", read(tr_p).count("\nQ:") >= 6)

fix = read(fix_p)
order, body = sections(fix)
check("fixture SPEC has the nine headings in order", order == HEADINGS, str(order))
states = [l.strip() for l in body.get("States to cover", []) if l.strip()]
check("fixture SPEC states are a plain bullet list", all(re.fullmatch(r"- [a-z][a-z ]*", s) for s in states), str(states))
check("fixture SPEC has at least three states", len(states) >= 3, str(len(states)))
check("fixture SPEC lists all four protected paths",
      all(("`" + p + "`") in "\n".join(body["Out of scope and protected paths"]) for p in PROTECTED))
check("fixture SPEC acceptance lines are checkboxes",
      all(re.match(r"- \[ \] ", s) for s in meaningful(body["Acceptance criteria"])))
check("reference gate accepts the fixture SPEC", spec_gate(fix) == [], str(spec_gate(fix)))

bad_missing = spec_gate(read(bad_p))
check("reference gate refuses the incomplete SPEC and names what is missing",
      bad_missing == ["Acceptance criteria"], str(bad_missing))

check("reference gate accepts the literal 'none, not data-driven'",
      body["Data to cover"] and data_gate(body) == [] and meaningful(body["Data to cover"]) == [NONE_LITERAL])

# Data to cover: a data-driven SPEC with the block filled, and the ways to get it wrong.
ai = read(ai_p)
ai_order, ai_body = sections(ai)
ai_states = state_names(ai_body)
check("AI fixture SPEC has the nine headings in order", ai_order == HEADINGS, str(ai_order))
check("reference gate accepts the data-driven AI fixture SPEC", spec_gate(ai) == [], str(spec_gate(ai)))
check("AI fixture carries the four AI states", all(s in ai_states for s in AI_STATES), str(ai_states))
check("AI fixture carries the ugly-data states and the standard empty",
      all(s in ai_states for s in ("longest string", "missing optional fields", "one item", "many items", "empty")),
      str(ai_states))
check("AI fixture states are bare names, unique after slugging",
      all(re.fullmatch(r"[a-z][a-z ]*", s) for s in ai_states)
      and len({s.replace(" ", "-") for s in ai_states}) == len(ai_states), str(ai_states))
check("AI fixture names a fixture source", any(l.strip().startswith("- Fixture source:") for l in ai_body["Data to cover"]))

no_block = re.sub(r"## Data to cover\n\n.*?(?=## Visual baseline)", "", ai, flags=re.S)
check("reducer rejects a data-driven SPEC with no Data to cover heading",
      "headings" in spec_gate(no_block), str(spec_gate(no_block)))
empty_block = without_block(ai, "- \n")
check("reducer rejects an empty Data to cover",
      spec_gate(empty_block) == ["Data to cover"], str(spec_gate(empty_block)))
blank_block = without_block(ai, "")
check("reducer rejects a blank Data to cover",
      spec_gate(blank_block) == ["Data to cover"], str(spec_gate(blank_block)))
no_source = re.sub(r"- Fixture source:.*\n", "", ai)
check("reducer rejects a data-driven block with no fixture source",
      spec_gate(no_source) == ["Data to cover: fixture source"], str(spec_gate(no_source)))
no_state = ai.replace("- longest string\n", "")
check("reducer rejects a listed case whose state is missing from States to cover",
      spec_gate(no_state) == ["States to cover: longest string"], str(spec_gate(no_state)))
honest_none = without_block(ai, NONE_LITERAL + "\n")
check("reducer accepts the literal 'none, not data-driven' in place of a filled block",
      spec_gate(honest_none) == [], str(spec_gate(honest_none)))
check("reducer rejects a near-miss of the literal",
      spec_gate(without_block(ai, "none\n")) != [] and spec_gate(without_block(ai, "n/a\n")) != [])

# Backward compatibility: eight headings, no Data to cover.
legacy = read(legacy_p)
check("legacy fixture SPEC has the eight old headings", sections(legacy)[0] == LEGACY_HEADINGS, str(sections(legacy)[0]))
check("build reducer accepts a SPEC with no Data to cover", build_gate(legacy) == [], str(build_gate(legacy)))
check("new-SPEC reducer still refuses the same SPEC (only /spec enforces the block)",
      "headings" in spec_gate(legacy))
check("build reducer accepts the nine-heading fixtures", build_gate(fix) == [] and build_gate(ai) == [])
check("build reducer still refuses a SPEC with an empty Acceptance criteria",
      build_gate(read(bad_p)) == ["Acceptance criteria"], str(build_gate(read(bad_p))))
tickets = sorted(glob.glob(os.path.join(tickets_p, "*", "SPEC.md")))
check("the five evals tickets are untouched eight-heading SPECs the build reducer accepts",
      len(tickets) == 5 and all(sections(read(t))[0] == LEGACY_HEADINGS and build_gate(read(t)) == [] for t in tickets),
      str(len(tickets)))

tpl = read(tpl_p)
check("template has the nine headings in order", sections(tpl)[0] == HEADINGS)
check("template puts Data to cover right after States to cover",
      sections(tpl)[0].index("Data to cover") == sections(tpl)[0].index("States to cover") + 1)
check("template Data to cover guidance has the none literal and the fixture rule",
      NONE_LITERAL in tpl and "never invented" in tpl and "Fixture source:" in tpl)
check("template States to cover guidance names the four AI states",
      all(('"' + s + '"') in tpl for s in AI_STATES))
check("template States to cover is bullets only",
      all(re.fullmatch(r"- [a-z]+", l.strip()) for l in sections(tpl)[1]["States to cover"] if l.strip()))
check("no em dashes in skill files, fixtures or template",
      all(chr(0x2014) not in t for t in (skill, fix, ai, legacy, tpl)))

sys.exit(1 if fails else 0)
PY
