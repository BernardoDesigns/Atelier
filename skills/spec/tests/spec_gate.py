"""The reference reducer for a SPEC: the rule disciplines/spec-writing.md states in prose.

check.sh and homework/check_transcript.py both load this one file, so there is a single
copy of the gate. Standard library only, no side effects on import.
"""

import re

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
