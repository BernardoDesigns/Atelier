"""Assertions on built skill zips. Run as: python3 -I assert_zips.py <repo> <dist_dir>

Kept apart from check.sh so the same checks can be pointed at any dist folder.
Every failure is collected and printed before the script exits non-zero, so one
early failure never hides the others. Nothing here imports build_skills.py: the
expectations are computed independently.
"""

import json
import os
import re
import sys
import zipfile

repo, dist = sys.argv[1], sys.argv[2]
BUNDLED = ("taste.md", "conventions.md")
# Bundled from disciplines/, flat beside SKILL.md. spec-writing.md is Claude Code only.
DISCIPLINES = ("interview.md", "critique-framing.md")
# The bundled disciplines also may not name quality.md or $ARGUMENTS.
LITERAL_DISCIPLINE = ("~/.claude/", ".atelier/", "quality.md", "$ARGUMENTS")
# The Disciplines section as it must read on claude.ai.
DISCIPLINES_BUILT = (
    "## Disciplines\n"
    "\n"
    "Disciplines are shared working methods. Read one when the work calls for it.\n"
    "\n"
    "- **Interviews.** When you interview the user to pin down a brief or a direction, read `interview.md` first.\n"
    "- **Critique.** When you critique work, read `critique-framing.md` first.\n"
)
# None of this exists on claude.ai, so none of it may appear in a built SKILL.md.
LITERAL_SKILL = ("~/.claude/", "figma-use", "Closing a Session", ".atelier/session.json", "$ARGUMENTS")
# Bundled files get the same scan, with .atelier/ as a whole.
LITERAL_BUNDLED = ("~/.claude/", ".atelier/")
CONTRACT = (
    "**Contract files.** Before design work, read `taste.md` (judgment calls) "
    "and `conventions.md` (literal standards)."
)
# The one sentence the build removes from the bundled copies of taste.md and conventions.md.
STATUS_SENTENCE = ("`Status:` says who stands behind an item. `approved`: the owner said yes to it. `checked`: C"
                   "laude checked it on the owner's word (2026-12-22), and it is in use without waiting for "
                   "the owner. `draft`: something in it is still unproven, and its `Verify:` line says what.")
failures = []


def slash_commands():
    """/<name> for every commands/*.md basename and every skills/<dir>."""
    names = set()
    commands = os.path.join(repo, "commands")
    names.update(f[:-3] for f in os.listdir(commands) if f.endswith(".md"))
    skills = os.path.join(repo, "skills")
    if os.path.isdir(skills):
        names.update(d for d in os.listdir(skills) if os.path.isdir(os.path.join(skills, d)))
    return sorted("/" + n for n in names)


SLASH = slash_commands()


def check(condition, message):
    if not condition:
        failures.append(message)


def unquote(value):
    if len(value) >= 2 and value.startswith('"') and value.endswith('"'):
        return json.loads(value)
    return value


def split(text):
    lines = text.splitlines(keepends=True)
    close = lines.index("---\n", 1)
    fields = {}
    for line in lines[1:close]:
        key, _, value = line.rstrip("\n").partition(":")
        fields[key.strip()] = value.strip()
    return fields, "".join(lines[close + 1:])


def scan(label, text, literals):
    for number, line in enumerate(text.split("\n"), 1):
        for needle in literals:
            if needle in line:
                failures.append(f"{label}:{number} contains {needle!r}: {line.strip()[:100]}")
        for command in SLASH:
            # Whole token: backtick, whitespace or line start before; not a word or hyphen char after.
            if re.search(r"(?<![^\s`])" + re.escape(command) + r"(?![\w-])", line):
                failures.append(f"{label}:{number} contains slash command {command}: {line.strip()[:100]}")


def expected_bundled(source):
    """The source with the one documented removal: the status sentence and its paragraph break."""
    assert STATUS_SENTENCE + "\n\n" in source, "source has no status sentence paragraph"
    return source.replace(STATUS_SENTENCE + "\n\n", "", 1)


print(f"slash commands scanned for: {', '.join(SLASH)}")
DD_PHRASES = (
    "The routing layer is one router and two specialists:\n",
    "(this skill)",
    "the Eames skill (product UI) and the Rand skill (brand and marketing)",
    "Once the user picks, load the chosen skill (`eames` or `rand`) and proceed using its methodology entirely. If that skill isn't installed, say so and stop.",
    "The router does not read them.",
)
DD_ABSENT = ("(this command)", "slash command", "three contract files", "(product-design)", "(brand-design)", "invoke the chosen", "Decision Log", "debrief", "/wrap")

for name in ("eames", "rand", "design-director"):
    router = name == "design-director"
    bundled_files = () if router else BUNDLED
    path = os.path.join(dist, name + ".zip")
    with zipfile.ZipFile(path) as archive:
        names = archive.namelist()
        expected = [f"{name}/SKILL.md"] if router else [
            f"{name}/{f}" for f in ("SKILL.md", "conventions.md", "critique-framing.md", "interview.md", "taste.md")
        ]
        check(names == expected, f"{path}: entries {names}, expected {expected}")
        check(all(not i.is_dir() for i in archive.infolist()), f"{name}.zip: directory entry")
        check(all(i.extra == b"" for i in archive.infolist()), f"{name}.zip: extra field")
        check(archive.comment == b"", f"{name}.zip: zip comment")

        skill = archive.read(f"{name}/SKILL.md").decode("utf-8")
        scan(f"{name}/SKILL.md", skill, LITERAL_SKILL)
        for bundled in bundled_files:
            member = f"{name}/{bundled}"
            check(f"`{bundled}`" in skill, f"{name}/SKILL.md does not name {bundled}")
            check(member in names, f"{member} not in zip")
            if member in names:
                data = archive.read(member).decode("utf-8")
                with open(os.path.join(repo, bundled), encoding="utf-8", newline="") as handle:
                    want = expected_bundled(handle.read())
                check(data == want, f"{member} is not the source minus the status sentence")
                check(STATUS_SENTENCE not in data, f"{member} still has the status sentence")
                check("\n\n\n" not in data, f"{member}: blank-line pileup")
                scan(member, data, LITERAL_BUNDLED)
        if not router:
            for discipline in DISCIPLINES:
                member = f"{name}/{discipline}"
                check(f"`{discipline}`" in skill, f"{name}/SKILL.md does not name {discipline}")
                check(member in names, f"{member} not in zip")
                if member in names:
                    data = archive.read(member).decode("utf-8")
                    with open(os.path.join(repo, "disciplines", discipline), encoding="utf-8", newline="") as handle:
                        check(data == handle.read(), f"{member} is not the source file byte for byte")
                    scan(member, data, LITERAL_DISCIPLINE)
            check(DISCIPLINES_BUILT in skill, f"{name}/SKILL.md lacks the exact built Disciplines section")
            for phrase in ("spec-writing", "disciplines/", "another command", "Atelier command", "SPEC when asked", "SPEC after a direction", "offer the spec interview", "unasked", "spec interview", "sketch-round", "sketch round"):
                check(phrase not in skill, f"{name}/SKILL.md still has {phrase!r}")
            check(not any(n.endswith("/spec-writing.md") for n in names), f"{name}.zip bundles spec-writing.md")
            check(not any(n.endswith("/sketch-round.md") for n in names), f"{name}.zip bundles sketch-round.md")
            for phrase in ("Direction File", "direction.md", "direction-check", "Moodboard pass") if name == "rand" else ():
                check(phrase not in skill, f"{name}/SKILL.md still has {phrase!r}: writing the direction file is Claude Code only")
        else:
            check("Disciplines" not in skill and "interview.md" not in skill, f"{name}/SKILL.md has discipline text")
        check(not any(n.endswith("/quality.md") for n in names), f"{name}.zip bundles quality.md")
        check("quality.md" not in skill, f"{name}/SKILL.md mentions quality.md")
        if router:
            check(len(names) == 1, f"{name}.zip holds more than SKILL.md: {names}")
            check(not any(n.endswith(("/taste.md", "/conventions.md")) for n in names), f"{name}.zip bundles a contract file")
            check("**Figma" not in skill and "use_figma" not in skill, f"{name}/SKILL.md has figma text")
            for phrase in DD_PHRASES:
                check(phrase in skill, f"{name}/SKILL.md lacks {phrase!r}")
            for phrase in DD_ABSENT:
                check(phrase not in skill, f"{name}/SKILL.md still has {phrase!r}")
        else:
            check(CONTRACT in skill, f"{name}/SKILL.md lacks the exact Contract files sentence")

        try:
            fields, body = split(skill)
        except ValueError:
            failures.append(f"{name}/SKILL.md: frontmatter not parsable")
        else:
            check(set(fields) == {"name", "description"}, f"{name}: frontmatter keys {sorted(fields)}")
            check(fields.get("name") == name, f"{name}: frontmatter name {fields.get('name')!r}")
            command = open(os.path.join(repo, "commands", name + ".md"), encoding="utf-8").read()
            cmd_fields, _ = split(command)
            check(unquote(fields.get("description", "")) == unquote(cmd_fields["description"]), f"{name}: description drift")
            last = next((l for l in reversed(body.split("\n")) if l.strip()), "")
            check(last.strip() != "---", f"{name}/SKILL.md ends with a horizontal rule")
            check(body.endswith("\n") and not body.endswith("\n\n"), f"{name}/SKILL.md: bad file ending")
        check("---\n\n---" not in skill, f"{name}/SKILL.md: doubled rule")
        check("\n\n\n" not in skill, f"{name}/SKILL.md: blank-line pileup")

if failures:
    for message in failures:
        print(f"FAIL {message}")
    print(f"{len(failures)} assertion failure(s)")
    sys.exit(1)
print(f"ok   eames.zip, rand.zip: {', '.join(BUNDLED + DISCIPLINES)} plus SKILL.md; design-director.zip: SKILL.md only; translation clean")
