#!/usr/bin/env python3
"""Checks a host repo's Atelier setup file, and writes what it implies (v2.8.0 host setup).

    python3 -I -B host-check.py docs/atelier-host.md            check it
    python3 -I -B host-check.py docs/atelier-host.md --json     check it, print what it says as JSON
    python3 -I -B host-check.py docs/atelier-host.md --write    check it, then write the AGENTS.md
                                                                block and the lane rules
Run from the host repo's root. The shape is templates/atelier-host.md. It checks:
  - the eleven sections, in order, with no placeholder or template comment left;
  - the design system's kind, its package (name@range), its wrappers folder and where parts are
    looked up (storybook, an https link or a path in the repo);
  - U52, optional: "- Source of truth: figma <file key>" with "- Frames: <list>.json" for a host that
    started in Figma. The list names each frame, its node, its exported still, its size, theme and
    breakpoint, and the drift the owner allows; each still is a PNG beside it;
  - U9: at least one approved part with a reason, legacy parts each with what to use instead, a part
    with a / in it is a path that exists; the token layer to use (semantic or primitive), its file,
    and what is never used directly;
  - three breakpoints sm, md and lg in pixels, widest last, each with the host's own name or none;
  - a spacing scale in px or rem with at least three steps, smallest first, and the file it comes from;
  - protected paths with a reason each, kept inside the repo, or "None.";
  - the five commands, with Build never none; a glossary, or "None.";
  - U28: contradictions, each with what was found and a ruling or "pending", or "None found.";
    pending ones are counted in a note, never refused;
  - U16: review lines, each "- major: <what>", "- quiet: <path> | why: <reason>" inside the repo,
    and one "- Minor cap: <n>" from 1 to 20;
  - team constraints, or "None.";
  - U84, optional and last: "## Saved data", with where the live site saves and where previews do. Sharing
    the live store, or not knowing, is named as a gap and never refused.
--write puts a block between "<!-- atelier:host start" and "<!-- atelier:host end -->" in AGENTS.md
(made when missing, the rest of the file kept) and adds the protected paths to the "protected" list
of .claude/lane-rules.json (other keys and rules kept, a .bak copy beside it when it changes).
It can't see whether the scale is the one the code really uses, or whether a command passes.
Prints "host: ok", or one "host: <problem>" line each, an "Accepts:" line, and exits 1.
Tests: bash guardrails/tests/host-check.sh.
"""

import json
import os
import re
import shutil
import sys
import time

# U84, optional and last, so a file written before it still passes.
SAVED = "Saved data"
SAVES = ["Live site", "Previews"]
PREVIEWS = {"own store": None, "can't save": None, "nothing saved": None,
            "shared": "previews save where the live site reads", "unknown": "nobody has said where previews save"}
SECTIONS = ["Design system", "Approved and legacy", "Tokens", "Breakpoints", "Spacing scale",
            "Protected paths", "Commands", "Glossary", "Contradictions", "Review", "Team constraints"]
DESIGN = ["Kind", "Package", "Wrappers", "Look up parts"]
FIGMA = ["Source of truth", "Frames"]
FIGMA_KEY = re.compile(r"figma ([A-Za-z0-9]{10,})")
FRAME = {"name": str, "node": str, "still": str, "width": int, "height": int, "theme": str, "bp": str}
KINDS = ["package", "in-repo", "none"]
SPACING = ["Unit", "Scale", "Source"]
PARTS = re.compile(r"[A-Za-z][\w-]*")
TOKENS = ["Use", "Source", "Never"]
APPROVED = re.compile(r"- approved: (\S.*?) \| why: (\S.*)")
LEGACY = re.compile(r"- legacy: (\S.*?) \| instead: (\S.*)")
TERM = re.compile(r"- (\S.*?) \| means: (\S.*)")
MAJOR = re.compile(r"- major: (\S.*)")
QUIET = re.compile(r"- quiet: (\S.*?) \| why: (\S.*)")
CAP = re.compile(r"- Minor cap: (\d+)")
CONTRA = re.compile(r"- (\S.*?) \| found: (\S.*?) \| ruling: (\S.*)")
COMMANDS = ["Lint", "Typecheck", "Test", "E2E", "Build"]
NAMES = ["sm", "md", "lg"]
BREAKPOINT = re.compile(r"- (sm|md|lg) = (\d+)px \| host: (\S.*)")
PROTECTED = re.compile(r"- (\S.*?) \| why: (\S.*)")
PACKAGE = re.compile(r"(@[\w.-]+/)?[\w.-]+@\S+")
START, END = "<!-- atelier:host start", "<!-- atelier:host end -->"
ACCEPTS = ("Accepts: a file shaped like templates/atelier-host.md: eleven sections in order, every "
           "field filled, an approved part, a token layer, three breakpoints in px widest last, a scale of three or more steps, and "
           "paths that exist inside this repo.")


def in_repo(path, want_file=False):
    """True for something that exists inside the repo, read from its root (where this runs)."""
    root, full = os.path.realpath("."), os.path.realpath(path)
    if full != root and not full.startswith(root + os.sep):
        return False
    return os.path.isfile(full) if want_file else os.path.exists(full)


def inside(path):
    """A protected path stays inside the repo: relative, no .. segment."""
    return not path.startswith(("/", "~")) and ".." not in path.split("/")


def bare(value):
    return value.strip().strip("`").strip()


def paths_named(part):
    """The repo paths an approved or legacy part names: each `backticked` span, else the whole part
    when it is one word. Only words with a / count, and an npm scope (@carbon/react) is a package,
    not a path, so "@carbon/react components" or "icon/pictogram packages" name none."""
    spans = re.findall(r"`([^`]+)`", part)
    words = [w.strip() for w in spans] if spans else ([bare(part)] if len(bare(part).split()) == 1 else [])
    return [w for w in words if "/" in w and not w.startswith("@") and " " not in w]


def sections(text):
    """[(heading, [lines])] for the ## sections, and the problems with the frame around them."""
    problems, out = [], []
    if "<!--" in text:
        problems.append("the template comment is still in it; delete it once the file is filled")
    if re.search(r"<[^>\n]+>", text.replace("<!--", "").replace("-->", "")):
        problems.append("a <placeholder> is still in it; replace each with this repo's value")
    if not re.search(r"^# Atelier host: \S", text, re.M):
        problems.append('the title has to be "# Atelier host: <project name>"')
    for line in text.splitlines():
        if line.startswith("## "):
            out.append((line[3:].strip(), []))
        elif out and line.strip():
            out[-1][1].append(line.rstrip())
    if [h for h, _ in out] not in (SECTIONS, SECTIONS + [SAVED]):
        problems.append("the sections have to be, in this order: " + ", ".join(SECTIONS)
                        + " (found: " + (", ".join(h for h, _ in out) or "none") + ")")
    return dict(out), problems


def fields(lines, names, where, problems, optional=()):
    got = {}
    for line in lines:
        m = re.fullmatch(r"- ([^:]+): (\S.*)", line)
        if m and m.group(1) in list(names) + list(optional) and m.group(1) not in got:
            got[m.group(1)] = bare(m.group(2))
        else:
            problems.append("%s: a line it doesn't know: %s" % (where, line))
    for name in names:
        if name not in got:
            problems.append("%s: no \"- %s:\" line" % (where, name))
    return got


def none_or_list(lines, pattern, where, problems):
    if lines == ["- None."]:
        return []
    found = []
    for line in lines:
        m = pattern.fullmatch(line)
        if m:
            found.append(m)
        else:
            problems.append("%s: a line it doesn't know: %s" % (where, line))
    if not lines:
        problems.append('%s: empty; write the lines, or the one line "- None."' % where)
    return found


def figma(truth, path, problems):
    """U52: the frames a host that started in Figma is held to, or None after noting what is wrong."""
    where = "Design system: "
    key = FIGMA_KEY.fullmatch(truth or "")
    if not key:
        problems.append(where + 'Source of truth is "figma <file key>", the key from the file\'s link; '
                        "leave the line out when the code is the truth")
        return None
    if path is None:
        problems.append(where + 'a Figma source of truth needs a "- Frames: <path to frames.json>" line')
        return None
    if not in_repo(path, want_file=True):
        problems.append(where + "Frames %s is not a file in this repo" % path)
        return None
    try:
        with open(path, encoding="utf-8") as f:
            got = json.load(f)
    except (OSError, ValueError):
        got = None
    if not isinstance(got, dict) or not isinstance(got.get("frames"), list) or not got["frames"]:
        problems.append(where + '%s is not JSON shaped {"limit": 1, "frames": [...]} with one frame or more' % path)
        return None
    before = len(problems)
    limit = got.get("limit", 1)
    if isinstance(limit, bool) or not isinstance(limit, (int, float)) or not 0 <= limit <= 50:
        problems.append(where + "%s: limit is a percent from 0 to 50" % path)
    seen = set()
    for i, fr in enumerate(got["frames"]):
        at = "%s%s: frame %d" % (where, path, i + 1)
        if not isinstance(fr, dict) or set(fr) != set(FRAME) or any(
                type(fr[k]) is not t or not fr[k] for k, t in FRAME.items()):
            problems.append(at + " needs exactly name, node, still, width, height, theme and bp, sizes in whole px")
            continue
        if not re.fullmatch(r"[A-Za-z0-9_-]+", fr["name"]) or fr["name"] in seen:
            problems.append(at + ' needs a name of its own, letters, digits, "-" and "_" only: ' + fr["name"])
        seen.add(fr["name"])
        if not re.fullmatch(r"I?\d+:\d+(;\d+:\d+)*", fr["node"]):
            problems.append(at + " has node %s; write it as 12:34" % fr["node"])
        if fr["theme"] not in ("light", "dark") or fr["bp"] not in NAMES:
            problems.append(at + " has a theme of light or dark, and a bp of sm, md or lg")
        if not (0 < fr["width"] <= 4000 and 0 < fr["height"] <= 8000):
            problems.append(at + " is at most 4000 by 8000 px, at 1x")
        still = os.path.join(os.path.dirname(path), fr["still"])
        png = False
        if in_repo(still, want_file=True):
            with open(still, "rb") as f:
                png = f.read(8) == b"\x89PNG\r\n\x1a\n"
        if not png:
            problems.append(at + ": still %s is not a PNG in this repo" % still)
    if len(problems) > before:
        return None
    return {"file": key.group(1), "list": path, "limit": limit, "frames": got["frames"]}


def check(path):
    try:
        with open(path, encoding="utf-8") as f:
            text = f.read()
    except (OSError, UnicodeDecodeError):
        return None, ["can't read %s; run from the host repo's root" % path]
    secs, problems = sections(text)
    if problems and not secs:
        return None, problems
    data = {}

    d = fields(secs.get("Design system", []), DESIGN, "Design system", problems, optional=FIGMA)
    kind = d.get("Kind")
    if kind is not None and kind not in KINDS:
        problems.append("Design system: Kind is one of %s, not %s" % (", ".join(KINDS), kind))
    pkg = d.get("Package")
    if pkg is not None:
        if kind == "package" and not PACKAGE.fullmatch(pkg):
            problems.append("Design system: Package is name@range, for example @mantine/core@^7, not " + pkg)
        if kind in ("in-repo", "none") and pkg != "none":
            problems.append("Design system: Package is none unless Kind is package")
    wrap = d.get("Wrappers")
    if wrap is not None:
        if wrap == "none" and kind == "in-repo":
            problems.append("Design system: an in-repo system names its folder under Wrappers")
        elif wrap != "none" and not in_repo(wrap):
            problems.append("Design system: Wrappers %s is not a folder in this repo" % wrap)
    look = d.get("Look up parts")
    if look is not None and look != "storybook" and not re.fullmatch(r"https://\S+", look) \
            and not in_repo(look):
        problems.append("Design system: Look up parts is storybook, an https link or a path in "
                        "this repo, not " + look)
    data["designSystem"] = {"kind": kind, "package": pkg, "wrappers": wrap, "lookUp": look}
    if any(k in d for k in FIGMA):
        data["figma"] = figma(d.get("Source of truth"), d.get("Frames"), problems)

    approved, legacy = [], []
    for line in secs.get("Approved and legacy", []):
        m, n = APPROVED.fullmatch(line), LEGACY.fullmatch(line)
        if m:
            approved.append({"part": m.group(1), "why": m.group(2)})
        elif n:
            legacy.append({"part": n.group(1), "instead": n.group(2)})
        else:
            problems.append("Approved and legacy: a line it doesn't know: " + line)
    if not approved:
        problems.append('Approved and legacy: at least one "- approved: <part> | why: <reason>" line')
    for item in approved + legacy:
        for path in paths_named(item["part"]):
            if not in_repo(path):
                problems.append("Approved and legacy: %s is not a path in this repo" % path)
    data["approved"], data["legacy"] = approved, legacy

    t = fields(secs.get("Tokens", []), TOKENS, "Tokens", problems)
    if t.get("Use") is not None and t["Use"] not in ("semantic", "primitive"):
        problems.append("Tokens: Use is semantic or primitive, not " + t["Use"])
    if t.get("Source") is not None and not in_repo(t["Source"], want_file=True):
        problems.append("Tokens: Source %s is not a file in this repo" % t["Source"])
    data["tokens"] = {"use": t.get("Use"), "source": t.get("Source"),
                      "never": None if t.get("Never") == "none" else t.get("Never")}

    bps, notes = [], []
    for line in secs.get("Breakpoints", []):
        m = BREAKPOINT.fullmatch(line)
        if not m:
            problems.append("Breakpoints: a line it doesn't know: " + line)
            continue
        bps.append({"name": m.group(1), "px": int(m.group(2)), "host": bare(m.group(3))})
    if [b["name"] for b in bps] != NAMES:
        problems.append("Breakpoints: one line each for sm, md and lg, in that order")
    widths = [b["px"] for b in bps]
    if any(w < 240 or w > 3840 for w in widths):
        problems.append("Breakpoints: a width is between 240px and 3840px")
    if widths != sorted(set(widths)):
        problems.append("Breakpoints: each width is wider than the one before it")
    for b in bps:
        if b["host"] in NAMES and b["host"] != b["name"]:
            notes.append("host: note: Atelier's %s (%dpx) is this repo's %s; the AGENTS.md block "
                         "says so" % (b["name"], b["px"], b["host"]))
    data["breakpoints"] = bps

    s = fields(secs.get("Spacing scale", []), SPACING, "Spacing scale", problems, optional=["Parts prefix"])
    if s.get("Unit") is not None and s["Unit"] not in ("px", "rem"):
        problems.append("Spacing scale: Unit is px or rem, not " + s["Unit"])
    steps = []
    if s.get("Scale") is not None:
        try:
            steps = [float(v) for v in s["Scale"].split(",")]
        except ValueError:
            problems.append("Spacing scale: Scale is numbers with commas between, not " + s["Scale"])
        if steps and (len(steps) < 3 or steps != sorted(set(steps)) or steps[0] < 0):
            problems.append("Spacing scale: three steps or more, smallest first, none repeated or below 0")
    if s.get("Source") is not None and not in_repo(s["Source"], want_file=True):
        problems.append("Spacing scale: Source %s is not a file in this repo" % s["Source"])
    data["spacing"] = {"unit": s.get("Unit"), "scale": [int(v) if v.is_integer() else v for v in steps],
                       "source": s.get("Source")}
    parts = s.get("Parts prefix")
    if parts is not None and parts != "none":
        if not PARTS.fullmatch(parts):
            problems.append("Spacing scale: Parts prefix is the class prefix the design system's own parts "
                            "carry, one word with no dot, such as cds-- or mantine-, or none; not " + parts)
        elif d.get("Kind") != "package":
            problems.append("Spacing scale: Parts prefix is only for a package design system; "
                            "an in-repo system's parts are this repo's own and stay checked")
        else:
            data["spacing"]["partsPrefix"] = parts

    prot = none_or_list(secs.get("Protected paths", []), PROTECTED, "Protected paths", problems)
    for m in prot:
        if not inside(m.group(1)):
            problems.append("Protected paths: %s leads out of the repo; write it from the repo's root"
                            % m.group(1))
    data["protected"] = [{"path": m.group(1), "why": m.group(2)} for m in prot]

    c = fields(secs.get("Commands", []), COMMANDS, "Commands", problems)
    if c.get("Build") == "none":
        problems.append("Commands: Build is never none; the floor runs a production build")
    data["commands"] = {k.lower(): (None if v == "none" else v) for k, v in c.items()}

    terms = none_or_list(secs.get("Glossary", []), TERM, "Glossary", problems)
    data["glossary"] = [{"term": m.group(1), "means": m.group(2)} for m in terms]

    lines = secs.get("Contradictions", [])
    found = [] if lines == ["- None found."] else none_or_list(lines, CONTRA, "Contradictions", problems)
    data["contradictions"] = [{"topic": m.group(1), "found": m.group(2), "ruling": m.group(3)}
                              for m in found]
    pending = [c["topic"] for c in data["contradictions"] if c["ruling"] == "pending"]
    if pending:
        notes.append("host: note: %d contradiction%s waiting on the owner's ruling: %s"
                     % (len(pending), "" if len(pending) == 1 else "s", "; ".join(pending)))

    review = {"major": [], "quiet": [], "minorCap": None}
    for line in secs.get("Review", []):
        m, q, c = MAJOR.fullmatch(line), QUIET.fullmatch(line), CAP.fullmatch(line)
        if m:
            review["major"].append(m.group(1))
        elif q:
            if not inside(q.group(1)):
                problems.append("Review: quiet path %s leads out of the repo" % q.group(1))
            review["quiet"].append({"path": q.group(1), "why": q.group(2)})
        elif c and review["minorCap"] is None:
            review["minorCap"] = int(c.group(1))
        else:
            problems.append("Review: a line it doesn't know: " + line)
    if review["minorCap"] is None:
        problems.append('Review: one "- Minor cap: <n>" line, 5 unless the owner says otherwise')
    elif not 1 <= review["minorCap"] <= 20:
        problems.append("Review: Minor cap is from 1 to 20, not %d" % review["minorCap"])
    data["review"] = review

    team = none_or_list(secs.get("Team constraints", []), re.compile(r"- (\S.*)"),
                        "Team constraints", problems)
    data["team"] = [m.group(1) for m in team]

    if SAVED not in secs:
        notes.append('host: note: no "## %s" section, so nothing says where previews save (U84)' % SAVED)
    else:
        v = fields(secs[SAVED], SAVES, SAVED, problems)
        how, _, where = v.get("Previews", "").partition(" | ")
        if v.get("Previews") is not None and how not in PREVIEWS:
            problems.append("%s: Previews starts with one of: %s; not %s" % (SAVED, ", ".join(PREVIEWS), how))
        elif PREVIEWS.get(how):
            notes.append("host: gap: %s. Give them a store of their own, or make them unable to save (U84)" % PREVIEWS[how])
        data["saved"] = {"live": v.get("Live site"), "previews": how, "where": where or None}
    return (None if problems else data), problems or notes


def addendum(data, path):
    d, sp = data["designSystem"], data["spacing"]
    if d["kind"] == "package":
        ds = ("package %s, this repo's wrappers in %s. A part the package has is not missing because "
              "the component manifest doesn't list it." % (d["package"], d["wrappers"]))
    elif d["kind"] == "in-repo":
        ds = "in this repo, in %s." % d["wrappers"]
    else:
        ds = "none yet."
    ap = "; ".join("%s (%s)" % (x["part"], x["why"]) for x in data["approved"])
    lg = "; ".join("%s, use %s instead" % (x["part"], x["instead"]) for x in data["legacy"])
    tk = data["tokens"]
    lines = [
        "%s (written from %s by Atelier's host-check.py --write; change that file, not this block) -->"
        % (START, path),
        "## Atelier",
        "",
        "- Design system: %s Look parts up in %s." % (ds, d["lookUp"]),
        "- Copy these: %s." % ap,
    ]
    if data.get("figma"):
        fg = data["figma"]
        lines.append("- Source of truth: the Figma file %s. Build a part from its frame in %s, and say why when "
                     "the build departs from it." % (fg["file"], fg["list"]))
    if lg:
        lines.append("- Never copy these, even though they exist: %s." % lg)
    lines += [
        "- Tokens: use the %s layer, from %s.%s" % (tk["use"], tk["source"],
                                                   " Never use %s directly." % tk["never"] if tk["never"] else ""),
        "- Breakpoints: " + ", ".join(
            "Atelier %s = %dpx%s" % (b["name"], b["px"], "" if b["host"] in ("none", b["name"])
                                     else " (here: %s)" % b["host"]) for b in data["breakpoints"]) + ".",
        "- Spacing: %s %s, from %s. A gap off this scale needs a reason in the SPEC."
        % (", ".join(str(v) for v in sp["scale"]), sp["unit"], sp["source"]),
    ]
    if data["protected"]:
        lines.append("- Protected, never edited by a build: " + "; ".join(
            "%s (%s)" % (p["path"], p["why"]) for p in data["protected"]) + ".")
    lines.append("- Commands: " + ", ".join(
        "%s `%s`" % (k, v) for k, v in data["commands"].items() if v) + ".")
    if data["glossary"]:
        lines.append("- Words: " + "; ".join("%s means %s" % (g["term"], g["means"]) for g in data["glossary"]) + ".")
    for c in data["contradictions"]:
        lines.append("- %s: %s" % (c["topic"], "pending, ask the owner before a build touches it (found: %s)."
                                   % c["found"] if c["ruling"] == "pending" else c["ruling"]))
    rv = data["review"]
    lines.append("- Review: list at most %d minor findings, the rest as a count.%s%s" % (
        rv["minorCap"],
        " Major here also means: %s." % "; ".join(rv["major"]) if rv["major"] else "",
        " No minor or major findings on: %s." % "; ".join(
            "%s (%s)" % (q["path"], q["why"]) for q in rv["quiet"]) if rv["quiet"] else ""))
    saved = data.get("saved")
    if saved and PREVIEWS[saved["previews"]]:
        lines.append("- Saved data: the live site saves in %s, and %s. Never save, publish or delete from a preview "
                     "until that is fixed." % (saved["live"], PREVIEWS[saved["previews"]]))
    elif saved and saved["previews"] != "nothing saved":
        lines.append("- Saved data: the live site saves in %s. Previews: %s%s. A build that adds a store keeps it that way."
                     % (saved["live"], saved["previews"], ", " + saved["where"] if saved["where"] else ""))
    if os.path.isfile(os.path.join(".github", "atelier", "open-pr-check.sh")):
        lines.append("- One open pull request per shared file. Before a build starts, name the files it will change: `bash "
                     ".github/atelier/open-pr-check.sh <path>...`. The earlier pull request holds the file.")
    if os.path.isfile(os.path.join(".github", "atelier", "release-check.py")):
        lines.append("- Before a release tag: `python3 -I -B .github/atelier/release-check.py <commit>` has to say ok about "
                     "the commit the tag will point to.")
    if os.path.isfile(os.path.join(".github", "atelier", "pr-check.sh")):
        lines.append("- Before a pull request opens: commit, fetch main, and run `bash .github/atelier/pr-check.sh <file with "
                     "the description>` until it prints two ok lines.")
    if os.path.isfile(os.path.join(".github", "atelier", "cloud-browsers.sh")):
        lines.append('- In a cloud container, run the browser tests before the push: `PLAYWRIGHT_BROWSERS_PATH="$(bash '
                     '.github/atelier/cloud-browsers.sh)"` in front of the command.')
    lines += ["- Team: " + t for t in data["team"]]
    return "\n".join(lines + [END])


def write(data, path):
    block = addendum(data, path)
    text = open("AGENTS.md", encoding="utf-8").read() if os.path.isfile("AGENTS.md") else ""
    if START in text and END in text:
        head, rest = text.split(START, 1)
        new = head + block + rest.split(END, 1)[1]
    else:
        new = text.rstrip("\n") + ("\n\n" if text.strip() else "") + block + "\n"
    if new != text:
        with open("AGENTS.md", "w", encoding="utf-8") as f:
            f.write(new)
    print("host: AGENTS.md " + ("updated" if new != text else "already up to date"))

    rules_path = os.path.join(".claude", "lane-rules.json")
    rules = {}
    if os.path.isfile(rules_path):
        try:
            rules = json.load(open(rules_path, encoding="utf-8"))
        except ValueError:
            rules = None
        if not isinstance(rules, dict) or not isinstance(rules.get("protected", []), list):
            print("host: %s is not a JSON object with a protected list; left it alone" % rules_path)
            print("Accepts: a lane-rules.json shaped like {\"protected\": [\"payments/\"]}, or none.")
            return 1
    have = list(rules.get("protected", []))
    add = [p["path"] for p in data["protected"] if p["path"] not in have]
    if add:
        if os.path.isfile(rules_path):
            shutil.copy2(rules_path, "%s.bak.%s-host-setup" % (rules_path, time.strftime("%Y%m%d-%H%M%S")))
        os.makedirs(".claude", exist_ok=True)
        rules["protected"] = have + add
        with open(rules_path, "w", encoding="utf-8") as f:
            json.dump(rules, f, indent=2)
            f.write("\n")
    print("host: %s %s" % (rules_path, "gained " + ", ".join(add) if add else "already has every path"))
    return 0


def main(argv):
    args = [a for a in argv if not a.startswith("--")]
    flags = [a for a in argv if a.startswith("--")]
    if len(args) != 1 or any(f not in ("--json", "--write") for f in flags):
        print("host: usage: host-check.py docs/atelier-host.md [--json | --write]")
        print(ACCEPTS)
        return 1
    data, lines = check(args[0])
    if data is None:
        for line in lines:
            print("host: " + line)
        print(ACCEPTS)
        return 1
    if "--json" in flags:
        print(json.dumps(data, indent=2))
        return 0
    print("host: ok")
    for line in lines:
        print(line)
    return write(data, args[0]) if "--write" in flags else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
