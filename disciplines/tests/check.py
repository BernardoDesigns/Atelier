"""Checks for disciplines/ and for how commands point at it.

Run through check.sh, which builds the temp HOME this script reads:

    python3 -I check.py <repo> <home>

<home> holds exactly the links setup.sh made at v2.2.0 (see check.sh). Plain
standard library. Prints PASS or FAIL per case and a final count, exits
non-zero on any failure. Writes nothing outside the temp folder it is given.
"""

import glob
import os
import re
import subprocess
import sys

repo, home = sys.argv[1], sys.argv[2]
fails = 0
total = 0
skipped = 0

# What v2.2.0's setup.sh links into ~/.claude/skills and ~/.claude/agents.
# check.sh builds the same list; the checks below read it from here.
LINKED_SKILLS = ("spec", "taste-review")
LINKED_AGENTS = ("builder.md", "critic.md")
# Agents added after v2.2.0 that a command may name without breaking an install that only pulled. The
# list is short and named on purpose. A name on it is allowed to be missing from the v2.2.0 links ONLY
# when the file that names it also holds the degrade wording (degrades, below): the build goes on and
# says "not walked", and the wording tells the person to re-run setup.sh. An agent not on this list
# still fails.
OPTIONAL_AGENTS = ("walker.md",)


def degrades(text):
    """The fallback a file must carry to name an optional agent: it says the step is not walked, that
    the build goes on, and that setup.sh has to be re-run to get the agent."""
    return "not walked:" in text and "setup.sh" in text and "re-run" in text and "go on" in text

# Strings that only exist in Claude Code. The two disciplines that ship to
# claude.ai must contain none of them.
FORBIDDEN = ("~/.claude/", ".atelier/", "quality.md", "$ARGUMENTS")
BUNDLED = ("interview.md", "critique-framing.md")
DISCIPLINES = ("interview.md", "spec-writing.md", "critique-framing.md", "sketch-round.md", "lanes.md", "tracks.md", "gap-test.md",
               "spec-criteria.md", "spec-gestures.md", "spec-edit-mode.md", "spec-leaving.md", "spec-all.md", "spec-ai.md", "spec-ai-cost.md", "spec-data.md", "spec-motion.md", "spec-promises.md", "critic-motion.md", "critic-walk.md")
SEVERITIES = ("blocker", "major", "minor")
TILDE_PATH = re.compile(r"~/\.claude/([A-Za-z0-9_./-]*)")


def check(name, ok, detail=""):
    global fails, total
    total += 1
    if ok:
        print("PASS " + name)
    else:
        fails += 1
        print("FAIL " + name + (": " + detail if detail else ""))


def read(*parts):
    with open(os.path.join(*parts), encoding="utf-8", newline="") as handle:
        return handle.read()


def rel(path):
    return os.path.relpath(path, repo)


def slash_names(root):
    """Every command basename and skills/<dir> name, as the packaging build sees them."""
    names = set(f[:-3] for f in os.listdir(os.path.join(root, "commands")) if f.endswith(".md"))
    skills = os.path.join(root, "skills")
    names.update(d for d in os.listdir(skills) if os.path.isdir(os.path.join(skills, d)))
    return sorted(names)


def mentions(text, names):
    """(line number, '/name', line) for each whole-token slash command, matched as
    packaging/build_skills.py scan_forbidden does, plus more openers: a bracket, a
    quote, `*` or `:`, as in (/spec), "/spec", **/spec** and :/spec. One entry per occurrence."""
    found = []
    for number, line in enumerate(text.split("\n"), 1):
        for name in names:
            for _ in re.finditer(r"(?<![^\s`(\[{\"'*:])" + re.escape("/" + name) + r"(?![\w-])", line):
                found.append((number, "/" + name, line.strip()))
    return found


def load_allow(path):
    entries = []
    for number, line in enumerate(read(path).split("\n"), 1):
        if not line.strip() or line.startswith("#"):
            continue
        parts = line.split("|", 3)
        if len(parts) != 4 or not all(p.strip() for p in parts) or not parts[2].strip().isdigit():
            entries.append((number, None, None, None, None))
        else:
            entries.append((number, parts[0].strip(), parts[1].strip(), int(parts[2]), parts[3].strip()))
    return entries


def tilde_paths(text):
    """Every ~/.claude/<path> in a text, cleaned of trailing sentence punctuation."""
    out = []
    for match in TILDE_PATH.finditer(text):
        raw = match.group(1)
        if text[match.end():match.end() + 1] == "<":
            # A placeholder follows. "disciplines/<name>.md" names the folder, which
            # must exist. "learn-<slug>" names something a command creates, so it is skipped.
            if not raw.endswith("/"):
                continue
        out.append(raw.rstrip(".,:;"))
    return out


def crawl(home_dir, roots):
    """Start from the files Claude Code loads through the v2.2.0 links, follow every
    markdown file under ~/.claude/atelier they name, and report each ~/.claude path
    that does not resolve, or that needs a skill or agent link v2.2.0 never made."""
    problems = []
    seen = set()
    queue = list(roots)
    claude = os.path.join(home_dir, ".claude")
    while queue:
        path = queue.pop(0)
        real = os.path.realpath(path)
        if real in seen:
            continue
        seen.add(real)
        text = read(path)
        for target in tilde_paths(text):
            parts = [p for p in target.split("/") if p]
            if not parts:
                continue
            where = os.path.basename(path)
            if parts[0] == "skills" and len(parts) > 1 and parts[1] not in LINKED_SKILLS:
                problems.append(f"{where}: needs ~/.claude/skills/{parts[1]}, which v2.2.0 setup does not link")
                continue
            if parts[0] == "agents" and len(parts) > 1 and parts[1] not in LINKED_AGENTS:
                if parts[1] in OPTIONAL_AGENTS and degrades(text):
                    continue
                if parts[1] in OPTIONAL_AGENTS:
                    problems.append(f"{where}: names the optional agent ~/.claude/agents/{parts[1]} with no 'not walked' fallback and re-run setup.sh hint")
                else:
                    problems.append(f"{where}: needs ~/.claude/agents/{parts[1]}, which v2.2.0 setup does not link")
                continue
            resolved = os.path.join(claude, *parts)
            if not os.path.exists(resolved):
                problems.append(f"{where}: ~/.claude/{'/'.join(parts)} does not resolve")
                continue
            if os.path.isfile(resolved) and resolved.endswith(".md") and parts[0] in ("atelier", "commands", "skills", "agents"):
                queue.append(resolved)
    return problems, seen


def section(text, heading):
    """The text of a ## section, from its heading to the next ## heading or rule."""
    lines = text.split("\n")
    start = next((i for i, l in enumerate(lines) if l == heading), None)
    if start is None:
        return None
    end = len(lines)
    for i in range(start + 1, len(lines)):
        if lines[i].startswith("## ") or lines[i] == "---":
            end = i
            break
    return "\n".join(lines[start:end]).rstrip("\n")


def severity_lines(text):
    out = []
    for line in text.split("\n"):
        stripped = line.strip()
        if any(stripped.startswith("- `" + s + "`:") for s in SEVERITIES):
            out.append(stripped)
    return out


commands = sorted(glob.glob(os.path.join(repo, "commands", "*.md")))
skills = sorted(glob.glob(os.path.join(repo, "skills", "*", "SKILL.md")))
agents = sorted(glob.glob(os.path.join(repo, "agents", "*.md")))
discs = sorted(glob.glob(os.path.join(repo, "disciplines", "*.md")))
names = slash_names(repo)
allow_path = os.path.join(repo, "disciplines", "tests", "command-mentions.allow")

# 1. Paths resolve.
bad = []
count = 0
for path in commands + skills + agents + discs:
    for target in tilde_paths(read(path)):
        if not (target == "atelier" or target.startswith("atelier/")):
            continue
        inner = target[len("atelier"):].strip("/")
        count += 1
        if inner and not os.path.exists(os.path.join(repo, inner)):
            bad.append(f"{rel(path)}: ~/.claude/atelier/{inner}")
check(f"every ~/.claude/atelier/<path> named in commands, skills, agents and disciplines exists in the repo ({count} mentions)",
      not bad and count > 0, "; ".join(bad))

# 2. The command-mention allowlist. Audited: commands, skills, global/CLAUDE.md and disciplines.
def audit(found, entries, audited):
    """found: {(file, command): [(line number, line text), ...]}. Each allowlist line
    names the exact number of occurrences. A line whose file is outside the audited set
    fails. Returns the problems, with the lines found."""
    expected = {(f, c): n for _, f, c, n, _ in entries if f and f in audited}
    problems = []
    for _, f, c, n, _ in entries:
        if f and f not in audited:
            problems.append(f"allowlist line for {f} {c}: {f} is outside the audited set (commands/*.md, skills/*/SKILL.md, global/CLAUDE.md, disciplines/*.md)")
    for key in sorted(set(found) | set(expected)):
        have = found.get(key, [])
        want = expected.get(key)
        if want is None:
            problems.append(f"{key[0]} {key[1]} is not on the allowlist, found {len(have)}: " + " | ".join(f"{n}: {t[:80]}" for n, t in have))
        elif len(have) != want:
            problems.append(f"{key[0]} {key[1]}: allowlist says {want}, found {len(have)}: " + " | ".join(f"{n}: {t[:80]}" for n, t in have))
    return problems


def own_command(path):
    """A command file's own name, or a skill folder's own name. Naming yourself is not a mention."""
    if os.path.dirname(path) == os.path.join(repo, "commands"):
        return "/" + os.path.basename(path)[:-3]
    if os.path.basename(path) == "SKILL.md":
        return "/" + os.path.basename(os.path.dirname(path))
    return None


def collect(paths):
    found = {}
    for path in paths:
        own = own_command(path)
        for number, command, line in mentions(read(path), names):
            if command == own:
                continue
            found.setdefault((rel(path), command), []).append((number, line))
    return found


entries = load_allow(allow_path)
malformed = [e[0] for e in entries if e[1] is None]
check("allowlist lines are file|/command|count|reason", not malformed, "lines " + ", ".join(map(str, malformed)))
global_md = os.path.join(repo, "global", "CLAUDE.md")
audited_paths = commands + skills + ([global_md] if os.path.isfile(global_md) else []) + discs
audited = {rel(p) for p in audited_paths}
check("global/CLAUDE.md is in the audited set", "global/CLAUDE.md" in audited)
all_found = collect(audited_paths)
problems = audit(all_found, entries, audited)
check("every slash-command mention in another command, a skill, global/CLAUDE.md or a discipline is on the allowlist, with the exact count",
      not problems, "; ".join(problems))
check("every allowlist line matches a mention", not [p for p in problems if "found 0" in p], "; ".join(p for p in problems if "found 0" in p))
check("every allowlist line names a file inside the audited set", not [p for p in problems if "outside the audited set" in p],
      "; ".join(p for p in problems if "outside the audited set" in p))
seen_mentions = {k for k in all_found if k[0].startswith("commands/")}
router_only = sorted({f for f, c in all_found if c in ("/eames", "/rand") and f.startswith("commands/")}
                     - {"commands/design-director.md"})
check("only the Design Director names /eames or /rand", not router_only, ", ".join(router_only))
check("no command file mentions /spec or /taste-review in another command",
      not [m for m in seen_mentions if m[1] in ("/spec", "/taste-review")],
      str([m for m in seen_mentions if m[1] in ("/spec", "/taste-review")]))

# 3. Disciplines exist, and the two bundled ones carry no Claude Code only string.
check("every discipline exists", all(os.path.isfile(os.path.join(repo, "disciplines", d)) for d in DISCIPLINES))

# The matcher itself: a bracket, a quote, `*` or `:` in front of a command still counts.
check("negative: (/spec) in brackets is caught", len(mentions("see (/spec) here", names)) == 1)
check('negative: "/spec" in quotes is caught', len(mentions('type "/spec" now', names)) == 1)
check("negative: **/spec** in bold is caught", len(mentions("then **/spec** next", names)) == 1)
check("negative: :/spec after a colon is caught", len(mentions("Next:/spec", names)) == 1)
check("negative: a path or URL that contains a command name is not caught",
      not mentions("dist/spec and https://x.com/build/log", names))
check("negative: an extra occurrence makes the allowlist count fail",
      audit({("commands/eames.md", "/wrap"): [(1, "a"), (2, "b")]},
            [(1, "commands/eames.md", "/wrap", 1, "r")], {"commands/eames.md"}) != [])
check("negative: an allowlist line for a file outside the audited set fails",
      any("outside the audited set" in p for p in audit({}, [(1, "README.md", "/wrap", 1, "r")], {"commands/eames.md"})))
check("negative: a planted invocation in a skill file is not on the allowlist",
      audit({("skills/spec/SKILL.md", "/build"): [(9, "Then run /build.")]}, entries, audited) != [])
for d in BUNDLED:
    path = os.path.join(repo, "disciplines", d)
    text = read(path) if os.path.isfile(path) else ""
    hits = [s for s in FORBIDDEN if s in text]
    cmds = [c for _, c, _ in mentions(text, names)]
    check(f"{d} names no slash command and none of {', '.join(FORBIDDEN)}", not hits and not cmds and bool(text), str(hits + cmds))

# 4. The Disciplines section is the same in eames and rand.
blocks = [section(read(repo, "commands", n + ".md"), "## Disciplines") for n in ("eames", "rand")]
check("eames.md and rand.md each have a ## Disciplines section", all(b for b in blocks))
check("the ## Disciplines section is byte-identical in eames.md and rand.md",
      all(blocks) and blocks[0] == blocks[1], "the two sections differ")
check("design-director.md has no ## Disciplines section (it is the router)",
      section(read(repo, "commands", "design-director.md"), "## Disciplines") is None)

# 5. The three severity definitions match the Critic.
critic_text = read(repo, "agents", "critic.md")
ANCHOR = "Severity is about the person using the build"
anchor_found = ANCHOR in critic_text
check(f"agents/critic.md still has the '{ANCHOR}' anchor", anchor_found,
      "the anchor moved or was reworded; update disciplines/tests/check.py, do not fall back to the whole file")
critic_block = critic_text.split(ANCHOR)[-1].split("- Code hygiene")[0] if anchor_found else ""
critic = severity_lines(critic_block)
framing_path = os.path.join(repo, "disciplines", "critique-framing.md")
framing = severity_lines(read(framing_path)) if os.path.isfile(framing_path) else []
check("agents/critic.md has the three severity definitions", len(critic) == 3, str(critic))
check("critique-framing.md carries the three severity definitions verbatim from agents/critic.md",
      len(critic) == 3 and critic == framing, f"critic={critic} framing={framing}")

# 6. The spec skill is thin and the literals it depends on are in spec-writing.md.
entry = read(repo, "skills", "spec", "SKILL.md")
specw_path = os.path.join(repo, "disciplines", "spec-writing.md")
specw = read(specw_path) if os.path.isfile(specw_path) else ""
# The parts it sends you to when a SPEC needs them (U65).
specw += "".join(read(repo, "disciplines", d) for d in DISCIPLINES if d.startswith("spec-") and d != "spec-writing.md")
check("skills/spec/SKILL.md names both discipline paths",
      "~/.claude/atelier/disciplines/interview.md" in entry and "~/.claude/atelier/disciplines/spec-writing.md" in entry)
check("skills/spec/SKILL.md is thin (under 20 lines)", len(entry.splitlines()) < 20, str(len(entry.splitlines())))
literals = ("none, not data-driven", "none, no motion", "pending", "failed", "low confidence", "overridden",
            "out of scope", "answers with actions", "Button version:", "longest string", "missing optional fields", "one item", "many items")
missing = [s for s in literals if s not in specw]
check("spec-writing.md holds the literals the interview depends on", not missing, str(missing))

# 7. Upgrade without setup: install 2.2.0, git pull, does everything still resolve?
claude = os.path.join(home, ".claude")
links_ok = (
    os.path.realpath(os.path.join(claude, "commands")) == os.path.realpath(os.path.join(repo, "commands"))
    and os.path.realpath(os.path.join(claude, "atelier")) == os.path.realpath(repo)
    and all(os.path.realpath(os.path.join(claude, "skills", s)) == os.path.realpath(os.path.join(repo, "skills", s)) for s in LINKED_SKILLS)
    and all(os.path.realpath(os.path.join(claude, "agents", a)) == os.path.realpath(os.path.join(repo, "agents", a)) for a in LINKED_AGENTS)
)
check("temp HOME holds the v2.2.0 setup links and nothing else under skills and agents",
      links_ok and sorted(os.listdir(os.path.join(claude, "skills"))) == sorted(LINKED_SKILLS)
      and sorted(os.listdir(os.path.join(claude, "agents"))) == sorted(LINKED_AGENTS)
      and sorted(os.listdir(claude)) == ["agents", "atelier", "commands", "skills"])

tag = subprocess.run(["git", "-C", repo, "show", "v2.2.0:setup.sh"], capture_output=True, text=True)
if tag.returncode == 0:
    s = tag.stdout
    check("the hard-coded link list matches setup.sh at the v2.2.0 tag",
          'ln -s "$REPO_DIR/commands" "$COMMANDS_DIR"' in s
          and 'ln -sfn "$REPO_DIR" "$ATELIER_LINK"' in s
          and "for SKILL in spec taste-review; do" in s
          and "for AGENT in builder critic; do" in s)
else:
    skipped += 1
    print("SKIP setup.sh at v2.2.0 (tag not available here)")

roots = (
    sorted(glob.glob(os.path.join(claude, "commands", "*.md")))
    + [os.path.join(claude, "skills", s, "SKILL.md") for s in LINKED_SKILLS]
    + [os.path.join(claude, "agents", a) for a in LINKED_AGENTS]
)
problems, visited = crawl(home, roots)
check("everything the commands, skills and agents point at resolves through the v2.2.0 links alone",
      not problems and len(roots) >= 5, "; ".join(problems))

# The disciplines must be reached through that crawl, or it proves nothing about them.
want = [os.path.realpath(os.path.join(repo, "disciplines", d)) for d in DISCIPLINES]
not_reached = [os.path.basename(w) for w in want if w not in visited]
check("the upgrade crawl visits every discipline by path", not not_reached, "not visited: " + ", ".join(not_reached))

# Negative controls: the crawl must be able to fail.
fixture_dir = os.path.join(home, "fixture")
os.makedirs(fixture_dir, exist_ok=True)
bad_skill = os.path.join(fixture_dir, "bad-skill.md")
with open(bad_skill, "w", encoding="utf-8") as handle:
    handle.write("Read `~/.claude/skills/not-linked/SKILL.md` first.\n")
bad_disc = os.path.join(fixture_dir, "bad-discipline.md")
with open(bad_disc, "w", encoding="utf-8") as handle:
    handle.write("Read `~/.claude/atelier/disciplines/missing.md` first.\n")
bad_agent = os.path.join(fixture_dir, "bad-agent.md")
with open(bad_agent, "w", encoding="utf-8") as handle:
    handle.write("Hand off to `~/.claude/agents/designer.md`.\n")
bad_chain = os.path.join(fixture_dir, "bad-chain.md")
with open(bad_chain, "w", encoding="utf-8") as handle:
    handle.write("Read `~/.claude/atelier/disciplines/interview.md` first.\n")
check("negative: a command pointing at an unlinked skill is reported",
      any("not-linked" in p and "does not link" in p for p in crawl(home, [bad_skill])[0]))
check("negative: a command pointing at a missing discipline is reported",
      any("missing.md" in p and "does not resolve" in p for p in crawl(home, [bad_disc])[0]))
check("negative: a command pointing at an unlinked agent is reported",
      any("designer.md" in p for p in crawl(home, [bad_agent])[0]))
# Optional agents: the walker may be missing from an install that only pulled, but only where the file
# that names it degrades to "not walked" and says to re-run setup.sh.
build_text = read(repo, "commands", "build.md")
check("build.md names the optional walker agent and carries the degrade wording (not walked, go on, re-run setup.sh)",
      "~/.claude/agents/walker.md" in build_text and degrades(build_text))
check("the optional agent list is exactly the walker, and it is not one of the v2.2.0 links",
      OPTIONAL_AGENTS == ("walker.md",) and not set(OPTIONAL_AGENTS) & set(LINKED_AGENTS)
      and not os.path.exists(os.path.join(claude, "agents", "walker.md")))
opt_ok = os.path.join(fixture_dir, "optional-with-fallback.md")
with open(opt_ok, "w", encoding="utf-8") as handle:
    handle.write("Run the walker (`~/.claude/agents/walker.md`). If it cannot run, record `not walked: <the reason>` and go on, "
                 "and tell the person to re-run `setup.sh`.\n")
opt_bad = os.path.join(fixture_dir, "optional-no-fallback.md")
with open(opt_bad, "w", encoding="utf-8") as handle:
    handle.write("Run the walker (`~/.claude/agents/walker.md`) and stop if it is missing.\n")
other_with_fallback = os.path.join(fixture_dir, "other-agent-with-fallback.md")
with open(other_with_fallback, "w", encoding="utf-8") as handle:
    handle.write("Run `~/.claude/agents/designer.md`. If it cannot run, record `not walked: <the reason>` and go on, "
                 "and tell the person to re-run `setup.sh`.\n")
check("negative: the walker named with the fallback is allowed", crawl(home, [opt_ok])[0] == [])
check("negative: the walker named with no fallback is reported",
      any("walker.md" in p and "no 'not walked' fallback" in p for p in crawl(home, [opt_bad])[0]))
check("negative: an agent not on the optional list is reported even beside the fallback wording",
      any("designer.md" in p and "does not link" in p for p in crawl(home, [other_with_fallback])[0]))
check("negative: the fallback wording is all four parts, so a file missing any one fails",
      all(not degrades(t) for t in (
          "record `not walked:` and re-run setup.sh",
          "go on, re-run setup.sh, nothing walked",
          "record `not walked:` and go on, then re-run it",
          "record `not walked:` and go on, see setup.sh")))
chain_problems, chain_seen = crawl(home, [bad_chain])
check("negative: a real discipline path is not reported, and is visited",
      chain_problems == [] and os.path.realpath(os.path.join(repo, "disciplines", "interview.md")) in chain_seen)

sys.stdout.flush()
if skipped:
    print(f"{total - fails} passed, {fails} failed, {skipped} skipped (no v2.2.0 tag)")
else:
    print(f"{total - fails} of {total} passed")
sys.exit(1 if fails else 0)
