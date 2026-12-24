"""Assemble the claude.ai skill zips for eames, rand and design-director.

Run as: python3 -I build_skills.py <repo> <stage_dir> <dist_dir>

Each skill is a folder named after the skill, zipped to <dist_dir>/<name>.zip.
Eames and rand hold SKILL.md, taste.md, conventions.md, interview.md and
critique-framing.md (the last two come from disciplines/; spec-writing.md and
sketch-round.md are Claude Code only and are not bundled). Design Director is a router and holds
SKILL.md only. Which files a skill bundles, and which
translations it gets, are set per skill in SKILL_CONFIG.

commands/*.md are written for Claude Code. This build owns the translation to
claude.ai skills: see the translate_* functions below. A translation that finds
nothing to change in a command that should have it fails the build, so a
reworded command cannot silently ship untranslated text.
Zip entries share one fixed timestamp, fixed permissions, sorted order and
no extra fields, so two runs give identical bytes.

Every skill is staged before any zip is written. Each zip is first written
to <dest>.tmp and then moved into place with os.replace, so a failure never
leaves a truncated or mismatched pair in dist_dir.
"""

import json
import os
import re
import sys
import zipfile

SKILLS = ("eames", "rand", "design-director")
SHIPPED = ("conventions.md", "taste.md")
ZIP_TIME = (2026, 11, 18, 0, 0, 0)
FILE_ATTR = 0o100644 << 16

# Nothing below may survive into a built SKILL.md: none of it exists on claude.ai.
# Slash commands are added by forbidden_slash_commands(): every command and
# skill name in the repo, matched as a whole token.
FORBIDDEN_SKILL = (
    "~/.claude/",
    "figma-use",
    "Closing a Session",
    ".atelier/session.json",
    "$ARGUMENTS",
    "quality.md",
)
# The bundled files get the same scan, with .atelier/ as a whole.
FORBIDDEN_BUNDLED = ("~/.claude/", ".atelier/")

# taste.md and conventions.md say this on line 5. It is true in Claude Code and
# not on claude.ai, where /taste-review does not exist. Sources keep it; the
# bundled copies lose exactly this sentence.
STATUS_SENTENCE = ("`Status:` says who stands behind an item. `approved`: the owner said yes to it. `checked`: C"
                   "laude checked it on the owner's word (2026-12-22), and it is in use without waiting for "
                   "the owner. `draft`: something in it is still unproven, and its `Verify:` line says what.")

# The Contract files sentence as the command sources word it today. quality.md
# is the production bar for the Claude Code build loop (gates on .atelier files,
# /wrap, the render harness) and is not bundled, so its mention is stripped.
CONTRACT_SOURCE = (
    "**Contract files.** Before design work, read `~/.claude/atelier/taste.md` (judgment calls), "
    "`~/.claude/atelier/conventions.md` (literal standards) and `~/.claude/atelier/quality.md` "
    "(the production bar)."
)
CONTRACT_BUILT = (
    "**Contract files.** Before design work, read `taste.md` (judgment calls) "
    "and `conventions.md` (literal standards)."
)
# The Atelier ref paragraph every command opens with (motion-lab finding 2). It
# runs a script in the installed checkout, which claude.ai has no copy of, so the
# paragraph goes whole, with the blank line after it.
ATELIER_REF_SOURCE = (
    "**Atelier ref.** Once, at the start, run `bash ~/.claude/atelier/guardrails/live-check.sh --ref` "
    "as the only command on the line and show the user what it prints, warning included. It names the "
    "Atelier this session reads; don't run it again in this command.\n\n"
)
USER_REQUEST_HEADING = "## User Request"
USER_REQUEST_BODY = "$ARGUMENTS"

# Disciplines. interview.md and critique-framing.md are plain files under
# <repo>/disciplines/ and are bundled flat next to SKILL.md. spec-writing.md and
# sketch-round.md are Claude Code only (a SPEC needs a repo and the build loop, a
# sketch round leaves its record in a repo) and are not bundled. tracks.md is
# Claude Code only too: it hosts Sketches and hands winners to /build. So is
# walk-the-house.md, whose blocks go into a sketch round's record in a repo.
# They get the same forbidden scan as the contract files, plus the strings that
# only exist in Claude Code.
BUNDLED_DISCIPLINES = ("interview.md", "critique-framing.md")
FORBIDDEN_DISCIPLINE = ("~/.claude/", ".atelier/", "quality.md", "$ARGUMENTS")

# The "## Disciplines" section as eames.md and rand.md word it today. The whole
# section is matched as one exact string. On claude.ai the SPEC handoff is gone
# (no repo, no build loop) and the "never invokes another command" line goes with
# it, because it would have to name Claude Code commands. The Patterns Library line
# goes too: the library lives in the Atelier repo and is not bundled. The two bundled
# disciplines are pointed at by bare file name.
DISCIPLINES_SOURCE = (
    "## Disciplines\n"
    "\n"
    "Disciplines are shared working methods, kept in `~/.claude/atelier/disciplines/`. "
    "Read one when the work calls for it.\n"
    "\n"
    "- **A track before anything else.** Before any work starts, name the track you would take, Sketch or Build for real, "
    "and why, in one line, and wait, unless the message names it. Read `~/.claude/atelier/disciplines/tracks.md` first. "
    "A Sketch you run yourself: it only has to work, and it is hosted when the owner wants to share it.\n"
    "- **Walk the house first.** Before any sketch, or a Sketch's code, walk the whole view or page: "
    "`~/.claude/atelier/disciplines/walk-the-house.md`.\n"
    "- **A sketch round before a SPEC.** When the work is something new that a person will look at, offer a sketch round "
    "in one line before any SPEC, and start it only on a yes, or straight away when the user asks for sketches. "
    "Read `~/.claude/atelier/disciplines/sketch-round.md` first and run it yourself, in your own voice. "
    "UI that already exists is never redrawn by hand in a sketch.\n"
    "- **A SPEC when asked.** When the user asks for a SPEC, read `~/.claude/atelier/disciplines/interview.md` and "
    "`~/.claude/atelier/disciplines/spec-writing.md`, then run the spec interview yourself, in this session, "
    "in your own voice, carrying over what the session already knows.\n"
    "- **A SPEC after a direction is chosen.** When a direction is chosen and the next step is a UI build, "
    "offer the spec interview in one line, and start it only on a yes. Never start it unasked.\n"
    "- **Standards from the library.** When the work turns on a design standard (a touch target size, say), "
    "look it up in the Patterns Library, `~/.claude/atelier/patterns-library/`, and never answer from memory. "
    "Read its `README.md` for how to answer, give the one value for the context with its source, dates and any "
    "disagreement, and cite it as `Library: <entry id> | <value> | <source id>, verified <yyyy-mm-dd>`. "
    "The host's own design system wins over the library. When no entry covers it, say so and mark the answer "
    "`not from the library`.\n"
    "- **Critique.** When you critique work, read `~/.claude/atelier/disciplines/critique-framing.md` first.\n"
    "- **Other commands.** An Atelier command reads disciplines. It never invokes another Atelier command.\n"
)
DISCIPLINES_BUILT = (
    "## Disciplines\n"
    "\n"
    "Disciplines are shared working methods. Read one when the work calls for it.\n"
    "\n"
    "- **Interviews.** When you interview the user to pin down a brief or a direction, read `interview.md` first.\n"
    "- **Critique.** When you critique work, read `critique-framing.md` first.\n"
)

# Design Director translations. Each source string must be present exactly as
# written, or the build fails. The router bundles nothing, so every mention of
# the contract files is rewritten rather than pointed at.
DD_ARCH_SOURCE = (
    "The routing layer is one router and two specialists, and it reads three contract files "
    "at `~/.claude/atelier/`:"
)
DD_ARCH_BUILT = "The routing layer is one router and two specialists:"
# The library is not bundled, so on claude.ai the router only keeps values off the card.
DD_LIBRARY_SOURCE = (
    "Say the specialist will look it up in the Patterns Library, `~/.claude/atelier/patterns-library/`, and cite the entry."
)
DD_LIBRARY_BUILT = "The specialist answers it, with its source."
DD_THIS_COMMAND = "(this command)"
DD_THIS_SKILL = "(this skill)"
DD_SPECIALISTS_SOURCE = "`/eames` (product UI) and `/rand` (brand and marketing)"
DD_SPECIALISTS_BUILT = "the Eames skill (product UI) and the Rand skill (brand and marketing)"
DD_CONTRACT_SOURCE = (
    "3. **Contract files** \u2014 `taste.md` holds judgment calls, to be interpreted rather than followed word for word. "
    "`conventions.md` holds literal standards, one rule with an exact value and a yes/no check. "
    "`quality.md` holds what production grade means, with a pass bar for each gate. "
    "Read the relevant one when a brief turns into build work."
)
DD_CONTRACT_BUILT = (
    "3. **Contract files** \u2014 each specialist skill carries its own `taste.md` (judgment calls, "
    "to be interpreted rather than followed word for word) and `conventions.md` (literal standards, "
    "one rule with an exact value and a yes/no check). The router does not read them."
)
DD_INVOKE_SOURCE = (
    "Once the user picks, invoke the chosen slash command (`/eames` or `/rand`) "
    "and proceed using its methodology entirely."
)
DD_INVOKE_BUILT = (
    "Once the user picks, load the chosen skill (`eames` or `rand`) "
    "and proceed using its methodology entirely. If that skill isn't installed, say so and stop."
)

CONTRACT_PATH = re.compile(r"~/\.claude/atelier/([A-Za-z0-9_.-]+)")
FIGMA_SKILL_HINT = " (load the `figma-use` skill first)"
FIGMA_REPLACEMENT = " when the tool is available"
CLOSE_HEADING = "## Closing a Session"
DIRECTION_HEADING = "## Direction File"


def read_text(path):
    with open(path, encoding="utf-8", newline="") as handle:
        return handle.read()


def read_bytes(path):
    with open(path, "rb") as handle:
        return handle.read()


def unquote(value):
    """Return the string a frontmatter value means. Quoted values are JSON strings."""
    if len(value) >= 2 and value.startswith('"') and value.endswith('"'):
        return json.loads(value)
    return value


def split_frontmatter(text, path):
    lines = text.splitlines(keepends=True)
    if not lines or lines[0].rstrip("\r\n") != "---":
        sys.exit(f"{path}: missing opening frontmatter fence")
    close = None
    for index in range(1, len(lines)):
        if lines[index].rstrip("\r\n") == "---":
            close = index
            break
    if close is None:
        sys.exit(f"{path}: missing closing frontmatter fence")
    fields = {}
    for line in lines[1:close]:
        key, sep, value = line.rstrip("\r\n").partition(":")
        if not sep:
            sys.exit(f"{path}: unparsable frontmatter line: {line!r}")
        fields[key.strip()] = value.strip()
    return fields, "".join(lines[close + 1:])


def translate_contract_sentence(body, label):
    """Targets: the "**Contract files.** Before design work, read ..." sentence.

    The source names three files under ~/.claude/atelier/. Two are bundled and
    get bare names. The third, quality.md, is dropped from the sentence. The
    exact three-file shape is required, so a reworded sentence fails the build
    instead of shipping untranslated.
    """
    if CONTRACT_SOURCE not in body:
        sys.exit(f"{label}: the Contract files sentence no longer has the expected three-file shape (taste.md, conventions.md, quality.md under ~/.claude/atelier/); update build_skills.py")
    return body.replace(CONTRACT_SOURCE, CONTRACT_BUILT)


def replace_exact(body, source, built, label, what):
    """Swap one exact source string for its built wording, or fail the build."""
    if source not in body:
        sys.exit(f"{label}: the {what} wording is not there ({source[:70]!r}); the command was reworded, update build_skills.py")
    return body.replace(source, built)


def check_contract_paths(body, label, shipped=SHIPPED):
    """Targets: any other ~/.claude/atelier/<file> mention left in the body.

    A bundled file is rewritten to its bare name. Anything else, quality.md
    included, fails the build rather than shipping a dangling pointer.
    """
    for filename in CONTRACT_PATH.findall(body):
        if filename == "disciplines":
            # Not a contract file. The only disciplines text that may reach this
            # point is the Disciplines section, which translate_disciplines has
            # already rewritten, so a path left here sits outside it.
            sys.exit(f"{label}: names a ~/.claude/atelier/disciplines/ path outside the Disciplines section; only that section is translated, move the mention there or drop it")
        if filename not in shipped:
            sys.exit(f"{label}: names ~/.claude/atelier/{filename}, which is not bundled (shipped: {', '.join(shipped) or 'none'}). Bundle it or drop the mention.")
    return CONTRACT_PATH.sub(lambda m: m.group(1), body)


def translate_disciplines(body, label):
    """Targets: the "## Disciplines" section of eames.md and rand.md.

    Matched as one exact string. A reworded section fails the build rather than
    shipping a SPEC handoff or a ~/.claude path to claude.ai.
    """
    return replace_exact(body, DISCIPLINES_SOURCE, DISCIPLINES_BUILT, label, "Disciplines section")


def translate_session_close(body, label, heading=CLOSE_HEADING):
    """Targets: the "## Closing a Session" section ("Close the session with `/wrap`..."),
    or the section named by heading.

    /wrap is a Claude Code command. The whole section goes, from its heading up
    to the next "## " heading. That span includes the rule that closes the
    section, so the rule before the heading stays as the only separator.
    """
    lines = body.splitlines(keepends=True)
    start = next((i for i, l in enumerate(lines) if l.rstrip("\r\n") == heading), None)
    if start is None:
        sys.exit(f"{label}: no '{heading}' section to drop; the command was reworded, update build_skills.py")
    end = next((i for i in range(start + 1, len(lines)) if lines[i].startswith("## ")), None)
    if end is None:
        # Last section: drop to the end, and the rule that opened it.
        kept = lines[:start]
        while kept and kept[-1].strip() in ("", "---"):
            kept.pop()
        return "".join(kept) + "\n"
    return "".join(lines[:start] + lines[end:])


def translate_figma_skill_hint(body, label):
    """Targets: "Use `use_figma` ... (load the `figma-use` skill first)".

    figma-use is a Claude Code plugin skill. Keep the instruction to use the
    Figma tools, tied to their being available, and drop the skill pointer.
    """
    if FIGMA_SKILL_HINT not in body:
        sys.exit(f"{label}: no '{FIGMA_SKILL_HINT.strip()}' text to translate; the command was reworded, update build_skills.py")
    return body.replace(FIGMA_SKILL_HINT, FIGMA_REPLACEMENT)


def translate_user_request(body, label):
    """Targets: the trailing "## User Request" section whose body is `$ARGUMENTS`.

    $ARGUMENTS is a Claude Code substitution; on claude.ai it would ship as a
    literal. The section goes to the end of the file, along with the rule that
    sat before it, so the file does not end on a dangling rule.
    """
    lines = body.splitlines(keepends=True)
    start = next((i for i, l in enumerate(lines) if l.rstrip("\r\n") == USER_REQUEST_HEADING), None)
    if start is None:
        sys.exit(f"{label}: no '{USER_REQUEST_HEADING}' section to drop; the command was reworded, update build_skills.py")
    section = "".join(lines[start + 1:]).strip()
    if section != USER_REQUEST_BODY:
        sys.exit(f"{label}: '{USER_REQUEST_HEADING}' holds more than {USER_REQUEST_BODY}: {section[:60]!r}; refusing to drop it, update build_skills.py")
    kept = lines[:start]
    while kept and kept[-1].strip() in ("", "---"):
        kept.pop()
    return "".join(kept).rstrip("\n") + "\n"


def translate_status_sentence(text, label):
    """Targets: the "`Status:` says who stands behind an item" sentence in taste.md and conventions.md.

    Removes that sentence only. It sits as its own paragraph, so the paragraph
    break after it goes too, leaving one blank line between neighbours.
    """
    if STATUS_SENTENCE not in text:
        sys.exit(f"{label}: the sentence {STATUS_SENTENCE!r} is not there to remove; the file was reworded, update build_skills.py")
    if STATUS_SENTENCE + "\n\n" in text:
        return text.replace(STATUS_SENTENCE + "\n\n", "", 1)
    if " " + STATUS_SENTENCE in text:
        return text.replace(" " + STATUS_SENTENCE, "", 1)
    return text.replace(STATUS_SENTENCE, "", 1)


def forbidden_slash_commands(repo):
    """Every slash command that does not exist on claude.ai: each commands/*.md
    basename and each skills/<dir> name, as '/<name>'."""
    names = set()
    commands = os.path.join(repo, "commands")
    if os.path.isdir(commands):
        names.update(f[:-3] for f in os.listdir(commands) if f.endswith(".md"))
    skills = os.path.join(repo, "skills")
    if os.path.isdir(skills):
        names.update(d for d in os.listdir(skills) if os.path.isdir(os.path.join(skills, d)))
    return sorted("/" + n for n in names)


def scan_forbidden(text, literals, slash_names, label):
    """Fail on any literal, or any slash command as a whole token: a backtick,
    whitespace or line start before the slash, and a non-word, non-hyphen
    character or line end after the name."""
    for needle in literals:
        if needle in text:
            sys.exit(f"{label}: contains {needle!r}, which does not exist on claude.ai")
    for command in slash_names:
        pattern = r"(?<![^\s`])" + re.escape(command) + r"(?![\w-])"
        if re.search(pattern, text):
            sys.exit(f"{label}: contains the slash command {command}, which does not exist on claude.ai")


def translate_design_director(body, label):
    """Design Director is a router: it bundles no contract files, so its
    Architecture section stops naming them and the specialists become skills."""
    body = replace_exact(body, ATELIER_REF_SOURCE, "", label, "Atelier ref paragraph")
    body = replace_exact(body, DD_ARCH_SOURCE, DD_ARCH_BUILT, label, "System Architecture intro")
    body = replace_exact(body, DD_THIS_COMMAND, DD_THIS_SKILL, label, "'(this command)'")
    body = replace_exact(body, DD_SPECIALISTS_SOURCE, DD_SPECIALISTS_BUILT, label, "specialists item")
    body = replace_exact(body, DD_CONTRACT_SOURCE, DD_CONTRACT_BUILT, label, "Contract files item (item 3)")
    body = replace_exact(body, DD_INVOKE_SOURCE, DD_INVOKE_BUILT, label, "step 4 handoff")
    body = replace_exact(body, DD_LIBRARY_SOURCE, DD_LIBRARY_BUILT, label, "standards line")
    body = check_contract_paths(body, label, shipped=())
    body = translate_session_close(body, label)
    body = translate_user_request(body, label)
    return body


def translate_specialist(body, label):
    body = replace_exact(body, ATELIER_REF_SOURCE, "", label, "Atelier ref paragraph")
    body = translate_disciplines(body, label)
    body = translate_contract_sentence(body, label)
    body = check_contract_paths(body, label)
    body = translate_session_close(body, label)
    body = translate_user_request(body, label)
    body = translate_figma_skill_hint(body, label)
    return body


def translate_rand(body, label):
    """Targets: rand.md's "## Direction File" section, then the specialist translation.

    The direction file lives in a host repo, gets its shape from a script and its
    ambiguity pass from spec-writing.md, and is read by the spec homework and the
    Critic. None of that exists on claude.ai, so the section goes whole and the
    template is not bundled.
    """
    return translate_specialist(translate_session_close(body, label, DIRECTION_HEADING), label)


# Per skill: the translation its body gets, the contract files it bundles and
# the disciplines it bundles.
SKILL_CONFIG = {
    "eames": (translate_specialist, SHIPPED, BUNDLED_DISCIPLINES),
    "rand": (translate_rand, SHIPPED, BUNDLED_DISCIPLINES),
    "design-director": (translate_design_director, (), ()),
}


def skill_md(repo, name):
    path = os.path.join(repo, "commands", name + ".md")
    fields, body = split_frontmatter(read_text(path), path)
    description = unquote(fields.get("description", ""))
    if not description:
        sys.exit(f"{path}: frontmatter has no description")
    body = SKILL_CONFIG[name][0](body, path)
    if body and not body.endswith("\n"):
        body += "\n"
    # json.dumps output is a valid YAML double-quoted scalar, so colons,
    # hashes and quotes in the description survive.
    text = (
        "---\n"
        f"name: {name}\n"
        f"description: {json.dumps(description, ensure_ascii=False)}\n"
        "---\n"
        + body
    )
    scan_forbidden(text, FORBIDDEN_SKILL, forbidden_slash_commands(repo), f"{path} (built SKILL.md)")
    return text.encode("utf-8")


def stage_skill(repo, name, folder):
    os.makedirs(folder, exist_ok=False)
    with open(os.path.join(folder, "SKILL.md"), "wb") as handle:
        handle.write(skill_md(repo, name))
    for shipped in SKILL_CONFIG[name][1]:
        source = os.path.join(repo, shipped)
        text = translate_status_sentence(read_text(source), source)
        scan_forbidden(text, FORBIDDEN_BUNDLED, forbidden_slash_commands(repo), f"{source} (bundled copy)")
        with open(os.path.join(folder, shipped), "wb") as handle:
            handle.write(text.encode("utf-8"))
    for discipline in SKILL_CONFIG[name][2]:
        source = os.path.join(repo, "disciplines", discipline)
        if not os.path.isfile(source):
            sys.exit(f"{source}: bundled discipline is missing")
        text = read_text(source)
        scan_forbidden(text, FORBIDDEN_DISCIPLINE, forbidden_slash_commands(repo), f"{source} (bundled copy)")
        with open(os.path.join(folder, discipline), "wb") as handle:
            handle.write(text.encode("utf-8"))


def write_zip(name, folder, dest_path):
    with open(dest_path, "wb") as raw:
        with zipfile.ZipFile(raw, "w", compression=zipfile.ZIP_DEFLATED) as archive:
            for filename in sorted(os.listdir(folder)):
                info = zipfile.ZipInfo(f"{name}/{filename}", date_time=ZIP_TIME)
                info.compress_type = zipfile.ZIP_DEFLATED
                info.create_system = 3
                info.external_attr = FILE_ATTR
                with open(os.path.join(folder, filename), "rb") as handle:
                    archive.writestr(info, handle.read())
    return dest_path


def main(argv):
    if len(argv) != 4:
        sys.exit("usage: build_skills.py <repo> <stage_dir> <dist_dir>")
    _, repo, stage_root, dist_dir = argv
    os.makedirs(dist_dir, exist_ok=True)

    # Stage every skill before touching dist/.
    folders = {}
    for name in SKILLS:
        folders[name] = os.path.join(stage_root, name)
        stage_skill(repo, name, folders[name])

    # Write every zip to a .tmp file, then move them all into place.
    pairs = [
        (os.path.join(dist_dir, name + ".zip") + ".tmp", os.path.join(dist_dir, name + ".zip"), name)
        for name in SKILLS
    ]
    try:
        for tmp, _, name in pairs:
            write_zip(name, folders[name], tmp)
    except BaseException:
        for tmp, _, _ in pairs:
            if os.path.exists(tmp):
                os.remove(tmp)
        raise
    for tmp, dest, _ in pairs:
        os.replace(tmp, dest)
        print(dest)


if __name__ == "__main__":
    main(sys.argv)
