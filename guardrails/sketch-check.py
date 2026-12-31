#!/usr/bin/env python3
"""Checks the record a sketch round leaves in a host repo (N12).

    python3 -I -B sketch-check.py docs/sketches/<surface>      run from the host repo's root
    python3 -I -B sketch-check.py --components docs/sketches/<surface>   only P47
    python3 -I -B sketch-check.py --new docs/sketches/<surface>          P47 and the walk (U72), for a host's CI (pr-files.sh)

The shape is templates/sketch.md, beside kill-lines.md from parse-kill-lines.sh --sketch. It checks:
  - U49: who it is for and where they come from, "User:" (a real person and their situation, never
    just "users") and "Arrives from:" (the link, page or state, and whether they are signed in);
  - the five inputs, the kind and the sheet; two options or more, as many as the Options input says,
    or exactly one when the kind is "promoted": a Sketch from the Sketch track that the owner
    validated and wants built for real (U64, disciplines/tracks.md);
  - every option has a structure no other option repeats word for word, and at least one assumption;
    one "Shared: <text>" line may say what every option has in common;
  - P47: every real component named has a line saying where it came from and which states are shown,
    and that place is an https link or a path inside the repo;
  - kill-lines.md has one line per option, exactly one kept, and the pick is that one;
  - the pick's stills are in the folder, an interactive pick has its .html page and its settings;
    a flat pick's Source is an https link, a file in the folder, or a file elsewhere in the repo;
  - U72, the walk (disciplines/walk-the-house.md): "## Life" and "## Jobs" between Inputs and Options.
    Life has the six stops in order, each with "next:" (never nothing) and "feels:", or a reason it
    does not happen; one "Hardest:" line names a stop that happens. Jobs has one line per new part with
    job, also on and never. With a Life section, every stop that happens has a still tagged
    " | stop: <stop>" or a "- Faked: <stop> | <what>" line. A record with neither section is older
    and still passes; --new (a host's CI, for new folders) refuses one without them.
It can't see whether a component was redrawn by hand, whether two options are a repaint, or whether
each option's first frame really shows the arrival.
Prints "sketch: ok", or one "sketch: <problem>" line each and exits 1.
Tests: bash agents/tests/check.sh (the sketch-check cases).
"""

import os
import re
import sys

SECTIONS = ["Inputs", "Options", "Existing UI", "Pick"]
WALKED = ["Inputs", "Life", "Jobs", "Options", "Existing UI", "Pick"]  # U72
STOPS = ["Arrive", "Empty", "First", "Crowded", "Broken", "Return"]
STOP_LINE = re.compile(r"- (\w+): (\S.*?) \| next: (\S.*?) \| feels: (\S.*)")
STOP_SKIP = re.compile(r"- (\w+) \| does not happen: (\S.*)")
SAME = re.compile(r"- Empty: same as Arrive\.?", re.I)
HARDEST = re.compile(r"Hardest: (\w+), because (\S.*)")
JOB = re.compile(r"- (\S.*?) \| job: (\S.*?) \| also on: (\S.*?) \| never: (\S.*)")
NO_PARTS = "none, no new parts"
DEAD_END = {"nothing", "none", "-", "n/a", "no next step"}
INPUTS = ["User", "Arrives from", "Options", "Finish", "Surface", "Real components", "Look", "Kind", "Sheet"]
# U49: a User line that names nobody in particular. Leading words such as "the" or "our" are ignored.
GENERIC_USERS = {"user", "users", "people", "person", "everyone", "everybody", "anyone", "anybody", "someone",
                 "customer", "customers", "visitor", "visitors", "member", "members", "the public", "end users",
                 "end user", "all users"}
SIGNED = re.compile(r"\bsigned[ -](?:in|out)\b|\bnot signed\b|\bno sign[ -]in\b|\bno account\b", re.I)
ALL_NEW = "none, everything is new"
OPTION = re.compile(r"- (opt-\d+) \| structure: (\S.*?) \| assumes: (\S.*)")
SHARED = re.compile(r"(?:- )?Shared: \S.*")
EXISTING = re.compile(r"- (\S.*?) \| from: (\S.*?) \| states: (\S.*)")
KILL = re.compile(r"- (opt-\d+) \| (?:(kept)|killed(?: \(all\) \| [^|]+| \|(?: [^|]+)?) \| \d{4}-\d\d-\d\d|undecided)")
PNG = b"\x89PNG\r\n\x1a\n"


def read(path):
    try:
        with open(path, encoding="utf-8") as f:
            return f.read()
    except (OSError, UnicodeDecodeError):
        return None


def is_link(value):
    return re.fullmatch(r"https://\S+", value) is not None


def local(folder, name, ext=""):
    """A real file inside the folder. A path that leads out of it is not left behind by the round."""
    root, path = os.path.realpath(folder), os.path.realpath(os.path.join(folder, name))
    return path.startswith(root + os.sep) and os.path.isfile(path) and path.lower().endswith(ext)


def in_repo(path, want_file=False):
    """"ok" for something that exists inside the host repo, read from its root (where this runs).
    "outside" for a path that leads out of the repo, "missing" for one with nothing at it."""
    root, full = os.path.realpath("."), os.path.realpath(path)
    if full != root and not full.startswith(root + os.sep):
        return "outside"
    return "ok" if (os.path.isfile(full) if want_file else os.path.exists(full)) else "missing"


def is_png(path):
    with open(path, "rb") as f:
        return f.read(8) == PNG


def fields(lines, names):
    """{name: [values]} from "- Name: value" lines, and the lines that are none of them."""
    got, other = {n: [] for n in names}, []
    for line in lines:
        m = re.fullmatch(r"- ([^:]+): (\S.*)", line)
        if m and m.group(1) in got:
            got[m.group(1)].append(m.group(2).strip())
        else:
            other.append(line)
    return got, other


def user_problems(user, arrives):
    """U49: the round starts from a real person and the way they come in."""
    bad = []
    words = re.sub(r"[^\w\s-]", " ", user.lower()).split()
    while words and words[0] in ("the", "a", "an", "our", "any", "all", "some"):
        words = words[1:]
    if " ".join(words) in GENERIC_USERS or not words:
        bad.append('User names a real person and their situation, never just "users": ' + user)
    elif len(user.split()) < 4:
        bad.append("User says who and in what situation, four words or more: " + user)
    if len(arrives.split()) < 3:
        bad.append("Arrives from names the link, page or state they come from, three words or more: " + arrives)
    elif not SIGNED.search(arrives):
        bad.append('Arrives from says whether they are signed in ("signed in", "signed out" or "no sign-in"): ' + arrives)
    return bad


def component_problems(names, lines):
    """P47: what already exists comes from the real thing, state by state. The problems, and whether
    a line could not be read at all, so nothing after it is worth saying."""
    bad = []
    named = [] if names == ALL_NEW else [c.strip() for c in names.split(",")]
    shown = []
    for line in lines:
        if line.lstrip("- ") == ALL_NEW:
            continue
        m = EXISTING.fullmatch(line)
        if not m:
            return ['write existing UI as "- <name> | from: <path or link> | states: <..>": ' + line], True
        shown.append(m.group(1))
        where = "ok" if is_link(m.group(2)) else in_repo(m.group(2))
        if where == "outside":
            bad.append(f"{m.group(1)}: {m.group(2)} is outside the repo; name the component's path inside it, or an https link")
        elif where == "missing":
            bad.append(f"{m.group(1)}: nothing at {m.group(2)} (paths are read from the repo's root)")
    bad += [f"{c} is a real component with no line under Existing UI: say where it came from (P47)"
            for c in named if c not in shown]
    bad += [f"{c} is under Existing UI but not in the Real components input" for c in shown if c not in named]
    if not named and not lines:
        bad.append('Existing UI is empty: write "' + ALL_NEW + '"')
    return bad, False


def walk_problems(life, jobs):
    """U72: the view from its first visit to its worst day, and what each new part is for.
    The problems, and the stops that happen (each needs a still or a Faked: line)."""
    bad, happens, seen = [], [], []
    hardest = [l for l in life if l.startswith("Hardest:")]
    for line in (l for l in life if not l.startswith("Hardest:")):
        m, skip = STOP_LINE.fullmatch(line), STOP_SKIP.fullmatch(line)
        if SAME.fullmatch(line):
            seen.append("Empty")
        elif m and m.group(1) in STOPS:
            seen.append(m.group(1))
            happens.append(m.group(1))
            if m.group(3).strip().lower().rstrip(".") in DEAD_END:
                bad.append(f"{m.group(1)} is a dead end: next says what they can do there, and the way out counts")
        elif skip and skip.group(1) in STOPS:
            seen.append(skip.group(1))
            if skip.group(1) == "Arrive":
                bad.append("Arrive always happens: say what is there before they do anything")
            elif len(skip.group(2).split()) < 3:
                bad.append(f"{skip.group(1)}: say why it does not happen, three words or more")
        else:
            bad.append('write a stop as "- <stop>: <what they see> | next: <..> | feels: <..>", '
                       '"- <stop> | does not happen: <reason>", or "- Empty: same as Arrive": ' + line)
    if bad and len(seen) < len([l for l in life if not l.startswith("Hardest:")]):
        return bad, happens
    if seen != STOPS:
        bad.append("Life has the six stops once each, in this order: " + ", ".join(STOPS))
    if len(hardest) != 1:
        bad.append('Life needs one "Hardest: <stop>, because <reason>" line')
    else:
        h = HARDEST.fullmatch(hardest[0])
        if not h:
            bad.append('write the hardest stop as "Hardest: <stop>, because <reason>": ' + hardest[0])
        elif h.group(1) not in happens:
            bad.append(f"Hardest names {h.group(1)}, which is not a stop that happens here")
    if jobs != [NO_PARTS] and jobs != ["- " + NO_PARTS]:
        if not jobs:
            bad.append('Jobs is empty: one line per new part, or "' + NO_PARTS + '"')
        for line in jobs:
            if not JOB.fullmatch(line):
                bad.append('write a part as "- <part> | job: <..> | also on: <..> | never: <..>": ' + line)
    return bad, happens


def walk_only(folder):
    """U72: a new sketch folder in a host's CI walks the house, whatever else its record holds."""
    text = read(os.path.join(folder, "sketch.md"))
    if text is None:
        return ["cannot read " + os.path.join(folder, "sketch.md")]
    parts = {}
    for name in ("Life", "Jobs"):
        m = re.search(r"^## " + name + r" *\n(.*?)(?=^## |\Z)", text, re.M | re.S)
        if m is None:
            return ["no ## Life and ## Jobs sections: walk the house before the sketch (disciplines/walk-the-house.md)"]
        parts[name] = [l.strip() for l in m.group(1).splitlines() if l.strip()]
    return walk_problems(parts["Life"], parts["Jobs"])[0]


def components_only(folder):
    """T45: the part a host's CI holds every new sketch to, whatever shape the rest of its record has."""
    text = read(os.path.join(folder, "sketch.md"))
    if text is None:
        return ["cannot read " + os.path.join(folder, "sketch.md")]
    names = re.findall(r"^- Real components: *(\S.*?) *$", text, re.M)
    if len(names) != 1:
        return ['no "- Real components:" line that names the real parts it is drawn from, or says "' + ALL_NEW + '"']
    part = re.search(r"^## Existing UI *\n(.*?)(?=^## |\Z)", text, re.M | re.S)
    if part is None:
        return ["no ## Existing UI section that says where each real component came from"]
    return component_problems(names[0], [l.strip() for l in part.group(1).splitlines() if l.strip()])[0]


def check(folder):
    text = read(os.path.join(folder, "sketch.md"))
    if text is None:
        return ["cannot read " + os.path.join(folder, "sketch.md")]
    if "<!--" in text or re.search(r"<[a-z][^>]*>", text):
        return ["sketch.md still holds the template's comment or a <placeholder>"]
    bad, order, body = [], [], {}
    for line in (l.strip() for l in text.splitlines()):
        if line.startswith("## "):
            order.append(line[3:])
            body[line[3:]] = []
        elif line and order:
            body[order[-1]].append(line)
    if not re.match(r"# Sketch: \S", text):
        bad.append('the first line must be "# Sketch: <surface>"')
    if order not in (SECTIONS, WALKED):
        return bad + ["the sections must be ## " + ", ## ".join(WALKED) + ", in that order "
                      "(an older record without ## Life and ## Jobs still passes)"]
    happens = []
    if order == WALKED:
        more, happens = walk_problems(body["Life"], body["Jobs"])
        bad += more

    got, other = fields(body["Inputs"], INPUTS)
    bad += ["Inputs: not one of its lines: " + l for l in other]
    bad += [f'Inputs needs exactly one "- {n}:" line' for n in INPUTS if len(got[n]) != 1]
    if bad:
        return bad
    inputs = {n: v[0] for n, v in got.items()}
    bad += user_problems(inputs["User"], inputs["Arrives from"])
    if inputs["Finish"] not in ("wireframe", "polished"):
        bad.append("Finish is wireframe or polished: " + inputs["Finish"])
    if inputs["Kind"] not in ("flat", "interactive", "promoted"):
        bad.append("Kind is flat, interactive or promoted: " + inputs["Kind"])
    promoted = inputs["Kind"] == "promoted"
    if not (is_link(inputs["Sheet"]) or local(folder, inputs["Sheet"])):
        bad.append("Sheet is neither an https link nor a file in the folder: " + inputs["Sheet"])

    # One optional line for what every option shares. Any other free line is still refused.
    shared = [l for l in body["Options"] if SHARED.fullmatch(l)]
    if len(shared) > 1:
        bad.append('Options takes one "Shared:" line, not ' + str(len(shared)))
    option_lines = [l for l in body["Options"] if not SHARED.fullmatch(l)]
    options, structures = [], {}
    for line in option_lines:
        m = OPTION.fullmatch(line)
        if not m:
            bad.append('write an option as "- opt-<n> | structure: <..> | assumes: <..>", '
                       'or a note for every option as "Shared: <..>": ' + line)
            continue
        options.append(m.group(1))
        same = structures.setdefault(m.group(2).lower().rstrip("."), m.group(1))
        if same != m.group(1):
            bad.append(f"{m.group(1)} has the same structure as {same}: they are one option")
    if len(options) != len(option_lines):
        return bad  # a line it can't read would only repeat itself in the counts below
    if len(set(options)) != len(options):
        bad.append("an option id is used twice")
    if promoted and len(options) != 1:
        bad.append("a promoted Sketch is one option, the one the owner validated; a round of several is flat or interactive")
    elif not promoted and len(options) < 2:
        bad.append("a round needs two options or more on one sheet; one picture is nothing to choose between")
    if inputs["Options"] != str(len(options)):
        bad.append(f"Inputs says {inputs['Options']} options, the Options section has {len(options)}")

    more, stop = component_problems(inputs["Real components"], body["Existing UI"])
    bad += more
    if stop:
        return bad

    kills = read(os.path.join(folder, "kill-lines.md"))
    kept = []
    if kills is None:
        bad.append("no kill-lines.md: parse-kill-lines.sh writes it from the owner's reply")
    else:
        rows = [KILL.fullmatch(l) for l in kills.splitlines() if l.startswith("- ")]
        if not all(rows):
            return bad + ["kill-lines.md has a line the parser did not write"]
        if sorted(m.group(1) for m in rows) != sorted(options):
            bad.append("kill-lines.md must have one line for every option")
        kept = [m.group(1) for m in rows if m.group(2)]
        if len(kept) != 1:
            bad.append(f"a round ends with one option kept; kill-lines.md keeps {len(kept)}")

    pick, other = fields(body["Pick"], ["Pick", "Shot", "Source", "Setting", "Settings", "Faked"])
    bad += ["Pick: not one of its lines: " + l for l in other]
    if len(pick["Pick"]) != 1 or (len(kept) == 1 and pick["Pick"] != kept):
        bad.append("Pick must name the one option kill-lines.md keeps")
    if not pick["Shot"]:
        bad.append("Pick has no Shot: line; the build and the Critic need a still of it")
    stops_shown = set()
    for i, shot in enumerate(pick["Shot"]):
        m = re.fullmatch(r"(\S.*?) \| stop: (\w+)", shot)
        if m:
            shot, pick["Shot"][i] = m.group(1), m.group(1)
            stops_shown.add(m.group(2))
    for fake in pick["Faked"]:
        m = re.fullmatch(r"(\w+) \| (\S.*)", fake)
        if m and m.group(1) in STOPS:
            stops_shown.add(m.group(1))
        else:
            bad.append('write a faked stop as "- Faked: <stop> | <what the sketch fakes>": ' + fake)
    bad += [f'{stop} happens and has no still: add "- Shot: <file> | stop: {stop}", or "- Faked: {stop} | <what>"'
            for stop in happens if stop not in stops_shown]
    for shot in pick["Shot"]:
        if not local(folder, shot, ".png") or not is_png(os.path.join(folder, shot)):
            bad.append("Shot is not a .png in the folder: " + shot)
    source = pick["Source"][0] if len(pick["Source"]) == 1 else ""
    if inputs["Kind"] == "interactive":
        if not local(folder, source, ".html"):
            bad.append("an interactive pick needs one Source: line naming its .html page in the folder")
        if not pick["Setting"]:
            bad.append('an interactive pick needs its settings, one "- Setting: <name> = <value>" line each')
    elif not source:
        bad.append("Pick needs one Source: line: an https link, a file in the folder, or a file's path in the repo")
    elif not (is_link(source) or local(folder, source)):
        # Not in the sketch folder: a file somewhere else in the repo, such as the story the pick was drawn in.
        where = in_repo(source, want_file=True)
        if where == "outside":
            bad.append("Source is outside the repo: " + source)
        elif where == "missing":
            bad.append("Source is not an https link, a file in the folder, or a file in the repo "
                       "(paths are read from the repo's root): " + source)
    if pick["Settings"] not in ([], ["none"]) or bool(pick["Setting"]) == bool(pick["Settings"]):
        bad.append('write the settings as "- Setting: <name> = <value>" lines, or the one line "- Settings: none"')
    bad += ["write a setting as <name> = <value>: " + s for s in pick["Setting"] if not re.fullmatch(r"\S.* = \S.*", s)]
    return bad


def main(argv):
    if len(argv) == 3 and argv[1] in ("--components", "--new"):
        problems = components_only(argv[2])
        if argv[1] == "--new":
            problems += walk_only(argv[2])
        for p in problems:
            print("sketch: " + p)
        print('Accepts: a "- Real components:" line under ## Inputs, and one line for each under ## Existing UI: '
              '"- <name> | from: <path or link> | states: <..>". With nothing real in it, both say: ' + ALL_NEW + "."
              + (" And ## Life and ## Jobs from templates/sketch.md: six stops, each with next and feels, one Hardest: line, "
                 "and a line per new part." if argv[1] == "--new" else "")
              if problems else "sketch: ok")
        return 1 if problems else 0
    if len(argv) != 2:
        print("usage: sketch-check.py docs/sketches/<surface> | --components docs/sketches/<surface> | --new docs/sketches/<surface>")
        print("Accepts: one folder, the sketch round's record, such as docs/sketches/edit-bar.")
        return 2
    problems = check(argv[1])
    for p in problems:
        print("sketch: " + p)
    if problems:
        print("Accepts: the shape of templates/sketch.md beside kill-lines.md: the inputs, two options or more "
              "that each differ in structure (one for a promoted Sketch), a line for every real component, one kept option, "
              "and the pick's stills in the folder. With ## Life and ## Jobs: six stops in order, each with next and feels, "
              "one Hardest: line, a line per new part, and a still or a Faked: line for every stop that happens.")
    else:
        print("sketch: ok")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
