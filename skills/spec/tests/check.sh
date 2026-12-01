#!/usr/bin/env bash
# skills/spec/tests/check.sh
#
# What this proves: the skill's instructions are complete. SKILL.md is a thin entry
# point (frontmatter, the two discipline paths); disciplines/spec-writing.md carries
# the refusal rule, the ten headings and the Atelier-home paths, and
# disciplines/interview.md carries the interview conduct,
# and a reference reducer (the same rule the skill states in prose) accepts the
# fixture SPECs and rejects incomplete ones: a missing or empty Data to cover,
# a data-driven block with no fixture source, a listed case with no state, a
# missing or empty Motion to cover, a transition with a bad name, an unknown
# state, no trigger, or a page load with no primary action.
# It also proves backward compatibility: a SPEC with eight headings (written
# before Data to cover) or nine (before Motion to cover) is still accepted by
# the lenient reducer that stands in for /build, and the five evals tickets
# pass it unchanged.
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
NINE="$HERE/fixture-nine-SPEC.md"
TICKETS="$HERE/../../../evals/tickets"
# The SPEC contract and the interview conduct live in the disciplines. SKILL.md is
# a thin entry point that points at them, so the wording checks read these files.
SPECW="$HERE/../../../disciplines/spec-writing.md"
INTERVIEW="$HERE/../../../disciplines/interview.md"

exec python3 -I - "$SKILL" "$FIX" "$BAD" "$TRANSCRIPT" "$TEMPLATE" "$AI" "$LEGACY" "$TICKETS" "$NINE" "$SPECW" "$INTERVIEW" <<'PY'
import glob, os, re, sys

skill_p, fix_p, bad_p, tr_p, tpl_p, ai_p, legacy_p, tickets_p, nine_p, specw_p, interview_p = sys.argv[1:12]
HEADINGS = ["Goal", "User and core tension", "Acceptance criteria", "States to cover",
            "Data to cover", "Motion to cover", "Visual baseline", "Out of scope and protected paths",
            "Definition of done", "Open questions"]
NINE_HEADINGS = [h for h in HEADINGS if h != "Motion to cover"]
LEGACY_HEADINGS = [h for h in NINE_HEADINGS if h != "Data to cover"]
NONE_LITERAL = "none, not data-driven"
NONE_MOTION = "none, no motion"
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

def motion_gate(body):
    """Motion to cover rule from SKILL.md: returns what is wrong with the block.
    One bullet per transition: - <name> | state: <state> | starts: <trigger> [| primary: <action>]
    A trigger is "page load", "click on <control>" or "hover on <control>". A page load names its
    primary action. A click or hover has no primary field."""
    lines = meaningful(body.get("Motion to cover", []))
    if not lines:
        return ["Motion to cover"]
    if lines == [NONE_MOTION]:
        return []
    problems, names, states = [], set(), state_names(body)
    for line in lines:
        if not line.startswith("- "):
            problems.append("Motion to cover: not a bullet: " + line)
            continue
        item = line[2:]
        parts = [p.strip() for p in item.split(" | ")]
        if len(parts) not in (3, 4):
            problems.append("Motion to cover: bullet needs name, state, starts: " + item)
            continue
        name, st, starts = parts[0], parts[1], parts[2]
        if not re.fullmatch(r"[A-Za-z0-9_-]+", name):
            problems.append("Motion to cover: bad name: " + name)
        elif name.lower() in names:
            problems.append("Motion to cover: duplicate name: " + name)
        names.add(name.lower())
        if not st.startswith("state: ") or st[len("state: "):].strip() not in states:
            problems.append("Motion to cover: unknown state in: " + item)
        trig = starts[len("starts: "):].strip() if starts.startswith("starts: ") else ""
        is_load = trig == "page load"
        named = [p for p in ("click on ", "hover on ") if trig.startswith(p) and trig[len(p):].strip()]
        if not is_load and not named:
            problems.append("Motion to cover: no trigger in: " + item)
        has_primary = len(parts) == 4
        if has_primary and not (parts[3].startswith("primary: ") and parts[3][len("primary: "):].strip()):
            problems.append("Motion to cover: bad primary in: " + item)
        elif is_load and not has_primary:
            problems.append("Motion to cover: page load needs a primary action: " + item)
        elif has_primary and not is_load:
            problems.append("Motion to cover: primary only belongs on a page load: " + item)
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
    if "Motion to cover" in body:
        missing.extend(motion_gate(body))
    return missing

def build_gate(text):
    """What /build, the render plan and the PR gate need: an old SPEC passes too."""
    order, body = sections(text)
    missing = []
    if order not in (HEADINGS, NINE_HEADINGS, LEGACY_HEADINGS):
        missing.append("headings")
    for h in ("Acceptance criteria", "States to cover"):
        if not meaningful(body.get(h, [])):
            missing.append(h)
    return missing

def without_block(text, replacement):
    """Copy of a SPEC with the Data to cover body swapped for replacement."""
    return re.sub(r"(## Data to cover\n\n).*?(\n## Motion to cover)",
                  lambda m: m.group(1) + replacement + m.group(2), text, flags=re.S)

entry = read(skill_p)
interview = read(interview_p)
# `skill` is the SPEC contract text the old assertions read: it now lives in spec-writing.md.
skill = read(specw_p)
fm = re.match(r"^---\n(.*?)\n---\n", entry, flags=re.S)
check("thin SKILL.md has frontmatter", bool(fm))
fmt = fm.group(1) if fm else ""
check("frontmatter name is spec", re.search(r"^name: spec$", fmt, flags=re.M) is not None)
check("frontmatter has a description", re.search(r"^description: \S", fmt, flags=re.M) is not None)
desc = (re.search(r"^description: (.*)$", fmt, flags=re.M) or [None, ""])[1]
check("description limits the trigger to explicit requests",
      "Do not use it on your own initiative" in desc and "/spec" in desc)
check("description has no handoff clause (Eames and Rand run the interview themselves)",
      "hands off" not in desc and "hand off" not in desc)
check("thin SKILL.md tells a running persona to use its voice and the session, continue a running interview and not start over",
      "If Eames or Rand is running this session, run the interview in its voice and carry over what the session already knows."
      in entry
      and "If a spec interview is already under way, continue it. Do not start over." in entry
      and "second interview" not in entry)
check("thin SKILL.md makes both reads blocking: both before the first question, never a SPEC without spec-writing.md",
      "Read both of these files before your first question" in entry
      and "Never write a SPEC without having read `spec-writing.md`." in entry
      and "If you have read only one of the two, read the other before going on." in entry)
check("thin SKILL.md names both discipline paths",
      "~/.claude/atelier/disciplines/interview.md" in entry and "~/.claude/atelier/disciplines/spec-writing.md" in entry)
check("thin SKILL.md stops and does not rebuild from memory when a discipline is missing",
      "If either file is missing, stop" in entry and "Do not rebuild them from memory" in entry)
check("thin SKILL.md no longer holds the contract text (it moved to spec-writing.md)",
      "The refusal rule" not in entry and "ten `##` headings" not in entry and len(entry.splitlines()) < 20)
check("interview.md carries the generic conduct that left SKILL.md",
      all(s in interview for s in ("One question at a time.", "say back in a line or two what you will write down",
                                   "wait for a yes or a correction", "say what is vague and ask again instead of guessing",
                                   "pre-fill your understanding, and confirm it instead of asking again",
                                   "confirm it and move on", "Keep the whole thing short",
                                   "senior peer: casual and direct, no filler")))
check("spec-writing.md points at the interview discipline", "~/.claude/atelier/disciplines/interview.md" in skill)
check("description has no vague-idea trigger", "vague idea that needs pinning down" not in desc)
check("spec-writing.md states the refusal rule",
      "No SPEC.md is written while `Acceptance criteria` or `States to cover` is empty" in skill)
check("spec-writing.md names all ten headings", all(("**" + h + ".**") in skill for h in HEADINGS))
check("spec-writing.md says ten headings, never nine or eight",
      "ten `##` headings" in skill and "nine `##` headings" not in skill and "eight `##` headings" not in skill)
check("spec-writing.md asks the motion question out loud",
      "Does anything on this screen move?" in skill)
check("spec-writing.md refuses a SPEC with an empty Motion to cover and names the literal",
      "No SPEC.md is written while it is empty, or while a bullet is missing its name" in skill
      and "`none, no motion`" in skill)
check("spec-writing.md says a nine-heading and an eight-heading SPEC are still valid for /build",
      "eight headings (no `Data to cover`) or nine (no `Motion to cover`) is still a valid input to `/build`" in skill)
check("spec-writing.md keeps motion taste out of the SPEC",
      "Do not ask whether the motion feels right" in skill)
check("spec-writing.md keeps the gates G1 to G11", "gates G1 to G11" in skill and "G1 to G10" not in skill)
check("spec-writing.md refuses a SPEC with an empty Data to cover",
      "No SPEC.md is written while it is empty" in skill and "`none, not data-driven`" in skill)
check("spec-writing.md says an eight-heading SPEC is still valid for /build",
      "still a valid input to `/build`" in skill)
check("spec-writing.md names the ugly-data states",
      all(("`" + s + "`") in skill for s in ("longest string", "missing optional fields", "one item", "many items")))
check("spec-writing.md keeps empty for count 0 and does not add a second name",
      "Count 0 is the standard `empty` state" in skill)
check("spec-writing.md asks the model-output question out loud and names the four states",
      "Does this feature show model output?" in skill
      and all(("`" + s + "`") in skill for s in AI_STATES))
check("spec-writing.md requires real fixtures, never invented", "Never invent the data" in skill)
check("spec-writing.md reads the template under the Atelier home",
      "~/.claude/atelier/templates/SPEC.md" in skill)
check("spec-writing.md reads quality.md under the Atelier home", "~/.claude/atelier/quality.md" in skill)
check("spec-writing.md has no bare repo-relative template path",
      re.search(r"(?<![/\w])templates/SPEC\.md", skill.replace("~/.claude/atelier/templates/SPEC.md", "")) is None)
check("spec-writing.md writes into the host repo, never the Atelier checkout",
      "current working directory" in skill and "Never write it into the Atelier checkout" in skill)
check("spec-writing.md asks before overwriting", "ask before overwriting" in skill)
# Was: "Eames" in skill and "on its own" in skill. The second half only ever matched the
# phrase "on its own line" in the States step, so it is retargeted to what it meant: the
# skill runs standalone, when the user types it or asks for a spec.
check("thin SKILL.md works standalone", "/spec" in desc and "explicitly asks" in desc)

check("fixture transcript exists and has questions", read(tr_p).count("\nQ:") >= 6)

fix = read(fix_p)
order, body = sections(fix)
check("fixture SPEC has the ten headings in order", order == HEADINGS, str(order))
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
check("AI fixture SPEC has the ten headings in order", ai_order == HEADINGS, str(ai_order))
check("reference gate accepts the data-driven AI fixture SPEC", spec_gate(ai) == [], str(spec_gate(ai)))
check("AI fixture carries the four AI states", all(s in ai_states for s in AI_STATES), str(ai_states))
check("AI fixture carries the ugly-data states and the standard empty",
      all(s in ai_states for s in ("longest string", "missing optional fields", "one item", "many items", "empty")),
      str(ai_states))
check("AI fixture states are bare names, unique after slugging",
      all(re.fullmatch(r"[a-z][a-z ]*", s) for s in ai_states)
      and len({s.replace(" ", "-") for s in ai_states}) == len(ai_states), str(ai_states))
check("AI fixture names a fixture source", any(l.strip().startswith("- Fixture source:") for l in ai_body["Data to cover"]))

no_block = re.sub(r"## Data to cover\n\n.*?(?=## Motion to cover)", "", ai, flags=re.S)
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

# Motion to cover: filled, the literal, and the ways to get it wrong.
def with_motion(text, replacement):
    """Copy of a SPEC with the Motion to cover body swapped for replacement."""
    return re.sub(r"(## Motion to cover\n\n).*?(\n## Visual baseline)",
                  lambda m: m.group(1) + replacement + m.group(2), text, flags=re.S)

check("fixture SPEC says the literal 'none, no motion' and the gate accepts it",
      meaningful(body["Motion to cover"]) == [NONE_MOTION] and motion_gate(body) == [])
check("AI fixture lists transitions and the gate accepts them",
      len(meaningful(ai_body["Motion to cover"])) == 2 and motion_gate(ai_body) == [], str(motion_gate(ai_body)))
check("AI fixture motion states are in States to cover",
      all(s in ai_states for s in ("default", "overridden")))
no_motion_heading = re.sub(r"## Motion to cover\n\n.*?(?=## Visual baseline)", "", ai, flags=re.S)
check("reducer rejects a new SPEC with no Motion to cover heading",
      "headings" in spec_gate(no_motion_heading), str(spec_gate(no_motion_heading)))
check("reducer rejects an empty Motion to cover",
      spec_gate(with_motion(ai, "- \n")) == ["Motion to cover"], str(spec_gate(with_motion(ai, "- \n"))))
check("reducer rejects a blank Motion to cover",
      spec_gate(with_motion(ai, "")) == ["Motion to cover"], str(spec_gate(with_motion(ai, ""))))
check("reducer accepts the literal 'none, no motion' in place of a filled block",
      spec_gate(with_motion(ai, NONE_MOTION + "\n")) == [], str(spec_gate(with_motion(ai, NONE_MOTION + "\n"))))
check("reducer rejects near-misses of the motion literal",
      all(spec_gate(with_motion(ai, w + "\n")) != [] for w in ("none", "n/a", "no motion", "none, not data-driven")))
check("reducer accepts a filled block",
      spec_gate(with_motion(ai, "- entrance | state: default | starts: page load | primary: the Save button\n"
                                "- open-menu | state: default | starts: hover on the account menu\n")) == [])
for label, block, want in [
    ("a transition name with a dot", "- a.b | state: default | starts: page load | primary: Save\n", "bad name"),
    ("a transition name with a space", "- a b | state: default | starts: page load | primary: Save\n", "bad name"),
    ("a duplicate name", "- a | state: default | starts: page load | primary: Save\n- A | state: default | starts: click on the menu\n", "duplicate"),
    ("a state that is not in States to cover", "- a | state: nowhere | starts: click on the menu\n", "unknown state"),
    ("a missing state field", "- a | starts: click on the menu | primary: Save\n", "unknown state"),
    ("a trigger that names no control", "- a | state: default | starts: click on\n", "no trigger"),
    ("an unknown trigger", "- a | state: default | starts: scroll\n", "no trigger"),
    ("a page load with no primary action", "- a | state: default | starts: page load\n", "needs a primary"),
    ("a page load with an empty primary", "- a | state: default | starts: page load | primary: \n", "bad primary"),
    ("a click with a primary field", "- a | state: default | starts: click on the menu | primary: Save\n", "primary only"),
    ("a bullet with only a name", "- entrance\n", "needs name"),
    ("prose in place of bullets", "The page fades in.\n", "not a bullet"),
]:
    got = spec_gate(with_motion(ai, block))
    check("reducer rejects " + label, any(want in g for g in got), str(got))

# Backward compatibility: eight headings (no Data to cover), nine (no Motion to cover).
nine = read(nine_p)
check("nine-heading fixture SPEC has the nine old headings", sections(nine)[0] == NINE_HEADINGS, str(sections(nine)[0]))
check("build reducer accepts a SPEC with no Motion to cover", build_gate(nine) == [], str(build_gate(nine)))
check("new-SPEC reducer still refuses the nine-heading SPEC (only /spec enforces the block)",
      "headings" in spec_gate(nine))
legacy = read(legacy_p)
check("legacy fixture SPEC has the eight old headings", sections(legacy)[0] == LEGACY_HEADINGS, str(sections(legacy)[0]))
check("build reducer accepts a SPEC with no Data to cover", build_gate(legacy) == [], str(build_gate(legacy)))
check("new-SPEC reducer still refuses the same SPEC (only /spec enforces the block)",
      "headings" in spec_gate(legacy))
check("build reducer accepts the ten-heading fixtures", build_gate(fix) == [] and build_gate(ai) == [])
check("build reducer still refuses a SPEC with an empty Acceptance criteria",
      build_gate(read(bad_p)) == ["Acceptance criteria"], str(build_gate(read(bad_p))))
tickets = sorted(glob.glob(os.path.join(tickets_p, "*", "SPEC.md")))
check("the five evals tickets are untouched eight-heading SPECs the build reducer accepts",
      len(tickets) == 5 and all(sections(read(t))[0] == LEGACY_HEADINGS and build_gate(read(t)) == [] for t in tickets),
      str(len(tickets)))

tpl = read(tpl_p)
check("template has the ten headings in order", sections(tpl)[0] == HEADINGS)
check("template puts Data to cover right after States to cover",
      sections(tpl)[0].index("Data to cover") == sections(tpl)[0].index("States to cover") + 1)
check("template puts Motion to cover right after Data to cover",
      sections(tpl)[0].index("Motion to cover") == sections(tpl)[0].index("Data to cover") + 1)
check("template Motion to cover guidance has the none literal, the bullet shape and the example",
      NONE_MOTION in tpl and "| state: " in tpl and "| starts: " in tpl and "| primary: " in tpl
      and "Example:" in tpl.split("## Motion to cover")[1].split("## Visual baseline")[0])
check("template Definition of done lists G11 Motion and the frame strip artefact",
      "- G11 Motion" in tpl and "- A frame strip for every transition under Motion to cover" in tpl)
check("fixtures list G11 and the frame strip artefact",
      all("- G11 Motion" in t and "A frame strip for every transition under Motion to cover" in t for t in (fix, ai)))
check("template Data to cover guidance has the none literal and the fixture rule",
      NONE_LITERAL in tpl and "never invented" in tpl and "Fixture source:" in tpl)
check("template States to cover guidance names the four AI states",
      all(('"' + s + '"') in tpl for s in AI_STATES))
check("template States to cover is bullets only",
      all(re.fullmatch(r"- [a-z]+", l.strip()) for l in sections(tpl)[1]["States to cover"] if l.strip()))
check("no em dashes in skill files, fixtures or template",
      all(chr(0x2014) not in t for t in (entry, skill, interview, fix, ai, legacy, nine, tpl)))

sys.exit(1 if fails else 0)
PY
