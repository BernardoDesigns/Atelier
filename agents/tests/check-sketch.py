"""Cases for guardrails/sketch-check.py and parse-kill-lines.sh --sketch (N12).

    python3 -I -B agents/tests/check-sketch.py

Each case builds a small host repo in a temp folder from fixtures/sketch/, lets the real parser
write kill-lines.md from the owner's reply, plants one mistake, and reads what the checker prints.
The stills are written here, so no image is committed. Prints PASS or FAIL per case.
"""

import os
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
CHECKER = os.path.join(ROOT, "guardrails", "sketch-check.py")
PARSER = os.path.join(HERE, "parse-kill-lines.sh")
PNG = b"\x89PNG\r\n\x1a\n" + b"fixture"
ROUNDS = {"edit-bar": (["opt-1", "opt-2", "opt-3"], ["pick-draft.png", "pick-failed.png"]),
          "card-hover": (["opt-1", "opt-2"], ["pick.png"]),
          "promoted": (["opt-1"], ["pick-phone.png", "pick-desktop.png"]),
          "front-door": (["opt-1", "opt-2"], ["arrive.png", "first.png", "broken.png"])}
fails = total = 0


def report(name, ok, detail=""):
    global fails, total
    total += 1
    fails += not ok
    print(("PASS " if ok else "FAIL ") + name + ("" if ok else ": " + detail))


def parse(host, surface, ids, *extra):
    env = dict(os.environ, KILL_DATE="2026-12-16")
    folder = f"docs/sketches/{surface}"
    return subprocess.run(["bash", PARSER, "--file", f"{folder}/kill-reply.txt", "--out", f"{folder}/kill-lines.md",
                           *(extra or ("--sketch", surface)), *ids], cwd=host, env=env, capture_output=True, text=True)


def run(surface, edit=None, reply=None, names=()):
    """The checker's exit code and lines for one round, after edit(folder) has planted its mistake."""
    with tempfile.TemporaryDirectory(prefix="atelier-sketch.") as host:
        folder = os.path.join(host, "docs", "sketches", surface)
        shutil.copytree(os.path.join(HERE, "fixtures", "sketch", surface), folder)
        os.makedirs(os.path.join(host, "src", "components"))
        for name in ("PublishBar.tsx", "ExitLink.tsx"):
            open(os.path.join(host, "src", "components", name), "w").close()
        ids, shots = ROUNDS[surface]
        for shot in shots:
            with open(os.path.join(folder, shot), "wb") as f:
                f.write(PNG)
        if reply is not None:
            with open(os.path.join(folder, "kill-reply.txt"), "w", encoding="utf-8") as f:
                f.write(reply)
        made = parse(host, surface, ids, "--sketch", surface, *names)
        if made.returncode:
            return made.returncode, ["parser: " + made.stderr.strip()]
        if edit:
            edit(folder)
        out = subprocess.run([sys.executable, "-I", "-B", CHECKER, f"docs/sketches/{surface}"],
                             cwd=host, capture_output=True, text=True)
        return out.returncode, (out.stdout + out.stderr).strip().splitlines()


def swap(old, new, name="sketch.md"):
    def edit(folder):
        path = os.path.join(folder, name)
        with open(path, encoding="utf-8") as f:
            text = f.read()
        assert old in text, old
        with open(path, "w", encoding="utf-8") as f:
            f.write(text.replace(old, new, 1))
    return edit


def drop(name):
    return lambda folder: os.remove(os.path.join(folder, name))


def not_a_png(folder):
    with open(os.path.join(folder, "pick-failed.png"), "w", encoding="utf-8") as f:
        f.write("a note, not an image")


for surface in ROUNDS:
    code, lines = run(surface)
    report(f"sketch-check: the {surface} round passes", code == 0 and lines == ["sketch: ok"], str(lines))

# One planted mistake each: exactly one line, and it names that mistake.
EDIT, HOVER = "edit-bar", "card-hover"
BAD = [
    ("P47: a real component with no source", EDIT,
     swap("- ExitLink | from: src/components/ExitLink.tsx | states: default, focus\n", ""), "ExitLink is a real component with no line"),
    ("P47: a source that is not in the repo", EDIT, swap("from: src/components/PublishBar.tsx", "from: src/components/Gone.tsx"),
     "PublishBar: nothing at src/components/Gone.tsx"),
    ("P47: existing UI with no states", EDIT, swap(" | states: default, focus", ""), "write existing UI as"),
    ("existing UI the inputs never named", EDIT, swap("PublishBar, ExitLink", "PublishBar"), "ExitLink is under Existing UI but not"),
    ("an option with no assumptions", EDIT, swap(" | assumes: the page menu stays open while editing", ""), "write an option as"),
    ("two options with one structure", HOVER,
     swap("the image shrinks and uncovers the caption under it", "The caption slides up over the image from its bottom edge"),
     "opt-2 has the same structure as opt-1"),
    ("an input is missing", EDIT, swap("- Look: structure only\n", ""), 'Inputs needs exactly one "- Look:" line'),
    ("a finish that is neither", EDIT, swap("Finish: wireframe", "Finish: rough"), "Finish is wireframe or polished"),
    ("a kind that is neither", EDIT, swap("Kind: flat", "Kind: video"), "Kind is flat, interactive or promoted"),
    ("a count the sheet does not match", EDIT, swap("Options: 3", "Options: 4"), "Inputs says 4 options"),
    ("a sheet that is not there", EDIT, swap("https://www.figma.com/design/fixture/edit-bar?node-id=1-2", "sheet.png"), "Sheet is neither"),
    ("no kill lines", EDIT, drop("kill-lines.md"), "no kill-lines.md"),
    ("a kill line the parser did not write", EDIT, swap("exit gets lost inside the menu | 2026-12-16", "meh", "kill-lines.md"),
     "a line the parser did not write"),
    ("a pick the owner killed", EDIT, swap("Pick: opt-1", "Pick: opt-3"), "the one option kill-lines.md keeps"),
    ("a still that was never saved", EDIT, drop("pick-failed.png"), "Shot is not a .png in the folder: pick-failed.png"),
    ("a still that is not an image", EDIT, not_a_png, "Shot is not a .png in the folder: pick-failed.png"),
    ("a still from outside the folder", EDIT, swap("Shot: pick-failed.png", "Shot: ../../../src/pick.png"), "Shot is not a .png"),
    ("an interactive pick with no page", HOVER, swap("Source: sheet.html", "Source: https://example.com/sheet"), "naming its .html page"),
    ("an interactive pick with no settings", HOVER,
     swap("- Setting: duration = 240ms\n- Setting: easing = cubic-bezier(0.2, 0, 0, 1)\n- Setting: image scale = 0.92\n", "- Settings: none\n"),
     "an interactive pick needs its settings"),
    ("a setting with no value", HOVER, swap("duration = 240ms", "duration"), "write a setting as <name> = <value>: duration"),
    ("a placeholder left in", EDIT, swap("structure only", "<the named look>"), "<placeholder>"),
    ("sections out of order", EDIT, swap("## Existing UI", "## Real UI"), "the sections must be"),
    # U49: the round starts from a real person and the way they come in.
    ("U49: no User line", EDIT, swap("- User: The site owner fixing a typo on a live page from a laptop\n", ""), 'Inputs needs exactly one "- User:" line'),
    ("U49: no Arrives from line", EDIT, swap("- Arrives from: the live page, through the edit link in the footer, signed in\n", ""), 'Inputs needs exactly one "- Arrives from:" line'),
    ("U49: User: users", EDIT, swap("User: The site owner fixing a typo on a live page from a laptop", "User: users"), 'never just "users"'),
    ("U49: User: the end users", EDIT, swap("User: The site owner fixing a typo on a live page from a laptop", "User: the end users."), 'never just "users"'),
    ("U49: a User with no situation", EDIT, swap("User: The site owner fixing a typo on a live page from a laptop", "User: the site owner"), "four words or more"),
    ("U49: an arrival that skips sign-in", EDIT, swap("the live page, through the edit link in the footer, signed in", "the live page, through the edit link"), "whether they are signed in"),
    ("U49: an arrival with no place", EDIT, swap("the live page, through the edit link in the footer, signed in", "signed in"), "three words or more"),
]
def alone(code, lines, want):
    """One problem line, then the one line that says what the check accepts."""
    return code == 1 and len(lines) == 2 and want in lines[0] and lines[1].startswith("Accepts: ")


for name, surface, edit, want in BAD:
    code, lines = run(surface, edit)
    report("sketch-check: " + name + " fails for that alone", alone(code, lines, want), str(lines))

# U64: a Sketch the owner validated is promoted as one option; any other kind still needs two.
PROMO = "promoted"
OPT_2 = "- opt-2 | structure: a card that opens like a book | assumes: two pages fit on a phone\n"


def two_options(folder):
    swap("Options: 1", "Options: 2")(folder)
    swap("one fixed path\n", "one fixed path\n" + OPT_2)(folder)


# (name, edit, a line the output must hold, alone: that line is the only problem)
BAD_PROMO = [
    ("one option on an interactive round", swap("Kind: promoted", "Kind: interactive"), "a round needs two options or more", False),
    ("one option on a flat round", swap("Kind: promoted", "Kind: flat"), "a round needs two options or more", True),
    ("a promoted Sketch with two options", two_options, "a promoted Sketch is one option", False),
    ("a promoted Sketch with no Source", swap("- Source: https://merry-christmas-mom-two.vercel.app\n", ""),
     "Pick needs one Source: line", True),
]
for name, edit, want, only in BAD_PROMO:
    code, lines = run(PROMO, edit)
    ok = alone(code, lines, want) if only else code == 1 and any(want in l for l in lines)
    report("sketch-check: U64: " + name + " fails", ok, str(lines))

# From the first real round (2026-12-18): a pick drawn in a story names that file, and a note can cover every option.
FIGMA_SOURCE = "Source: https://www.figma.com/design/fixture/edit-bar?node-id=1-3"
OPT_3 = "- opt-3 | structure: a side rail with exit first, then publish, then the page's settings | assumes: the screen is at least 1024 wide\n"
OUTSIDE = os.path.join(HERE, "check-sketch.py")  # a real file, and not in the host repo the case builds
GOOD = [
    ("a Source that is a file elsewhere in the repo", swap(FIGMA_SOURCE, "Source: src/components/PublishBar.tsx")),
    ("one Shared: line under Options", swap(OPT_3, OPT_3 + "Shared: the page title is the same in all three\n")),
    ("a Shared: line written as a list item", swap(OPT_3, OPT_3 + "- Shared: the page title is the same in all three\n")),
]
for name, edit in GOOD:
    code, lines = run(EDIT, edit)
    report("sketch-check: " + name + " passes", code == 0 and lines == ["sketch: ok"], str(lines))
BAD_2 = [
    ("a Source outside the repo", swap(FIGMA_SOURCE, "Source: " + OUTSIDE), "Source is outside the repo"),
    ("a Source that climbs out of the repo", swap(FIGMA_SOURCE, "Source: src/../../" + os.path.basename(HERE)), "Source is outside the repo"),
    ("a Source in the repo that is not there", swap(FIGMA_SOURCE, "Source: stories/Gone.stories.tsx"), "Source is not an https link, a file in the folder, or a file in the repo"),
    ("no Source at all", swap("- " + FIGMA_SOURCE + "\n", ""), "Pick needs one Source: line"),
    ("P47: a source outside the repo", swap("from: src/components/PublishBar.tsx", "from: " + OUTSIDE), "PublishBar: " + OUTSIDE + " is outside the repo"),
    ("P47: a source that climbs out of the repo", swap("from: src/components/PublishBar.tsx", "from: src/components/../../.."), "is outside the repo"),
    ("two Shared: lines", swap(OPT_3, OPT_3 + "Shared: the title is the same\nShared: so is the footer\n"), 'Options takes one "Shared:" line'),
    ("a free line beside the Shared: line", swap(OPT_3, OPT_3 + "Shared: the title is the same\nHome is the same in both\n"),
     "write an option as"),
]
for name, edit, want in BAD_2:
    code, lines = run(EDIT, edit)
    report("sketch-check: " + name + " fails for that alone", alone(code, lines, want), str(lines))

# The owner's own reply from that round: a pick in a sentence, with other talk in the same message.
PICK = "My choice is opt-1 because the front end additions I just described make opt-2 unecessary\n\nok back to the editor fix.. tangental to...\n"
with tempfile.TemporaryDirectory(prefix="atelier-sketch.") as host:
    folder = os.path.join(host, "docs", "sketches", HOVER)
    shutil.copytree(os.path.join(HERE, "fixtures", "sketch", HOVER), folder)
    with open(os.path.join(folder, "kill-reply.txt"), "w", encoding="utf-8") as f:
        f.write(PICK)
    made = parse(host, HOVER, ROUNDS[HOVER][0])
    with open(os.path.join(folder, "kill-lines.md"), encoding="utf-8") as f:
        text = f.read()
    want = ("Sketch: card-hover\nRun: 2026-12-16\n- opt-1 | kept\n"
            "- opt-2 | killed | the front end additions I just described make opt-2 unecessary | 2026-12-16\n")
    report("sketch round: a pick said in a sentence is recorded in the owner's words, and the talk is named",
           made.returncode == 0 and text == want and "left out as talk: 'ok back to the editor fix.. tangental to...'" in made.stderr,
           text + made.stderr)

code, lines = run(HOVER, reply="keep opt-1\nkeep opt-2\n")
report("sketch-check: two options kept is not a pick", code == 1 and any("keeps 2" in l for l in lines), str(lines))
code, lines = run(HOVER, reply="kill all: none of these feel right\n")
report("sketch-check: kill all is not a pick", code == 1 and any("keeps 0" in l for l in lines), str(lines))
# U126: the owner's own replies. "keep opt 4" took a second ask, and so did the pick by name.
for reply in ("keep opt 2", "keep option 2.", "I pick opt-2", "keep opt 2, kill the rest", "keep opt 2 and kill the others", "Keep opt 2. It's the cleanest"):
    code, lines = run(HOVER, reply=reply + "\n")
    report("sketch-check: '" + reply + "' is the pick", code == 0 and lines == ["sketch: ok"], str(lines))
code, lines = run(HOVER, reply="keep opt 2 print, but make it as wide as my name\n")
report("sketch-check: a keep with the option's name and a reason is the pick", code == 0 and lines == ["sketch: ok"], str(lines))
for reply in ("keep opt-2?", "keep opt-2 if it fits", "keep opt-2, if it fits", "keep opt-2 and opt-1", "keep opt-2, opt-1",
              "keep opt-2\nif it fits on a phone", "If it works on mobile, keep opt 2", "Not sure, keep opt 2", "keep opt 2, actually no",
              "keep opt-2 because it scans faster\nkeep opt-1"):
    code, lines = run(HOVER, reply=reply + "\n")
    report("sketch round: '" + reply + "' is no pick yet".replace("\n", " / "), code == 1 and lines[0].startswith("parser: "), str(lines))
code, lines = run(HOVER, reply="Lift and glow\n", names=("--name", "opt-1=Slide", "--name", "opt-2=Lift and glow"))
report("sketch-check: a tapped card's label is the pick (U129)", code == 0 and lines == ["sketch: ok"], str(lines))
code, lines = run(HOVER, reply="keep opt-2\nkill opt-1: meh\n")
report("sketch round: a one-word reason never reaches the record", code == 1 and lines[0].startswith("parser: "), str(lines))
template = subprocess.run([sys.executable, "-I", "-B", CHECKER, os.path.join(ROOT, "templates")], capture_output=True, text=True)
report("sketch-check: the unfilled template fails", template.returncode == 1 and "template's comment" in template.stdout, template.stdout)

with tempfile.TemporaryDirectory(prefix="atelier-sketch.") as host:
    folder = os.path.join(host, "docs", "sketches", EDIT)
    shutil.copytree(os.path.join(HERE, "fixtures", "sketch", EDIT), folder)
    ids = ROUNDS[EDIT][0]
    both = parse(host, EDIT, ids, "--sketch", EDIT, "--spec", "specs/x/SPEC.md")
    report("kill lines: --sketch and --spec together are refused, nothing written",
           both.returncode == 2 and not os.path.exists(os.path.join(folder, "kill-lines.md")), both.stderr)
    parse(host, EDIT, ids)
    with open(os.path.join(folder, "kill-lines.md"), encoding="utf-8") as f:
        text = f.read()
    report("kill lines: --sketch needs no SPEC and heads the file with the surface",
           text.startswith("Sketch: edit-bar\nRun: 2026-12-16\n- opt-1 | kept\n") and "exit gets lost inside the menu" in text, text)
    again = parse(host, EDIT, ids)
    report("kill lines: a second round never overwrites the first", again.returncode == 2 and "refusing to overwrite" in again.stderr, again.stderr)

# U72: the walk. Life's six stops and Jobs, between Inputs and Options; older records (above) still pass.
DOOR = "front-door"
LIFE_BAD = [
    ("a dead end", swap("next: ask | feels: it worked", "next: nothing | feels: it worked"), "First is a dead end"),
    ("a stop left out", swap("- Empty: same as Arrive\n", ""), "the six stops once each"),
    ("stops out of order", lambda f: (swap("- Empty: same as Arrive\n", "")(f), swap("Hardest:", "- Empty: same as Arrive\nHardest:")(f)),
     "the six stops once each"),
    ("a stop with no feeling", swap(" | feels: in control", ""), "write a stop as"),
    ("Arrive that does not happen", swap("- Arrive: an empty room, one drop zone, one line on what the demo does | next: drop or pick files | feels: invited, not tested",
                                          "- Arrive | does not happen: nobody ever arrives here"), "Arrive always happens"),
    ("a stop skipped with no reason", swap("the demo forgets on purpose", "forgets"), "three words or more"),
    ("no Hardest line", swap("Hardest: Broken, because the honest no-answer is the product\n", ""), 'one "Hardest:'),
    ("a Hardest stop that does not happen", swap("Hardest: Broken", "Hardest: Return"), "Hardest names Return"),
    ("a part with no never", swap(" | never: hide the files already in", ""), "write a part as"),
    ("an empty Jobs", swap("- Drop zone | job: take files in | also on: the files list as add more, designed later | never: hide the files already in\n"
                           "- Ask box | job: take a question | also on: this view only | never: wake before there is something to ask about\n", ""), "Jobs is empty"),
    ("a stop with no still", swap("- Shot: first.png | stop: First\n", ""), "First happens and has no still"),
    ("Life after Options", lambda f: (swap("## Life", "## Later")(f)), "the sections must be"),
]
code, lines = run(DOOR)
report("sketch-check: U72: a walked round passes", code == 0 and lines == ["sketch: ok"], str(lines))
for name, edit, want in LIFE_BAD:
    code, lines = run(DOOR, edit)
    report("sketch-check: U72: " + name + " fails for that alone", alone(code, lines, want), str(lines))
code, lines = run(DOOR, swap("Faked: Crowded |", "Faked: the list |"))
report("sketch-check: U72: a faked stop with no stop name fails", code == 1 and "write a faked stop as" in lines[0], str(lines))
code, lines = run(DOOR, swap("- Drop zone | job: take files in | also on: the files list as add more, designed later | never: hide the files already in\n"
                             "- Ask box | job: take a question | also on: this view only | never: wake before there is something to ask about\n",
                             "none, no new parts\n"))
report("sketch-check: U72: a round with no new parts says so and passes", code == 0, str(lines))


def new_mode(surface, edit=None):
    with tempfile.TemporaryDirectory(prefix="atelier-sketch.") as host:
        folder = os.path.join(host, "docs", "sketches", surface)
        shutil.copytree(os.path.join(HERE, "fixtures", "sketch", surface), folder)
        if edit:
            edit(folder)
        out = subprocess.run([sys.executable, "-I", "-B", CHECKER, "--new", f"docs/sketches/{surface}"],
                             cwd=host, capture_output=True, text=True)
        return out.returncode, (out.stdout + out.stderr).strip().splitlines()


code, lines = new_mode(DOOR)
report("sketch-check --new: a walked sketch passes", code == 0 and lines == ["sketch: ok"], str(lines))
code, lines = new_mode(HOVER)
report("sketch-check --new: a new sketch that never walked is refused", code == 1 and "no ## Life and ## Jobs" in lines[0], str(lines))
code, lines = new_mode(DOOR, swap("next: ask | feels: it worked", "next: none | feels: it worked"))
report("sketch-check --new: a dead end is refused", code == 1 and "First is a dead end" in lines[0], str(lines))

print(f"{total - fails} of {total} passed")
sys.exit(1 if fails else 0)
