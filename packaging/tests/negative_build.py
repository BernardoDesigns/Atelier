"""Negative build tests. Run as: python3 -I negative_build.py <repo> <build_skills.py>

Each case builds from a temp copy of the repo's commands folder (with eames.md,
design-director.md or taste.md reworded) and expects the build to exit non-zero with a message
naming the cause. Temp dirs are TemporaryDirectory, so none are left behind.
"""

import os
import subprocess
import sys
import tempfile

repo, helper = sys.argv[1], sys.argv[2]


def read(*parts):
    with open(os.path.join(repo, *parts), encoding="utf-8", newline="") as handle:
        return handle.read()


def build(mutate_eames=lambda t: t, mutate_taste=lambda t: t, mutate_dd=lambda t: t,
          mutate_rand=lambda t: t, mutate_disc=lambda name, t: t):
    """Returns (exit code, output, files left in dist). mutate_disc gets (file name, text)."""
    with tempfile.TemporaryDirectory(prefix="atelier-pack-neg-") as root:
        src = os.path.join(root, "src")
        os.makedirs(os.path.join(src, "commands"))
        os.makedirs(os.path.join(src, "disciplines"))
        # Same command and skill names as the repo, so the slash-command list matches.
        for f in os.listdir(os.path.join(repo, "commands")):
            if f.endswith(".md"):
                text = read("commands", f)
                if f == "eames.md":
                    text = mutate_eames(text)
                elif f == "rand.md":
                    text = mutate_rand(text)
                elif f == "design-director.md":
                    text = mutate_dd(text)
                with open(os.path.join(src, "commands", f), "w", encoding="utf-8", newline="") as handle:
                    handle.write(text)
        for f in os.listdir(os.path.join(repo, "disciplines")):
            if f.endswith(".md"):
                with open(os.path.join(src, "disciplines", f), "w", encoding="utf-8", newline="") as handle:
                    handle.write(mutate_disc(f, read("disciplines", f)))
        for d in os.listdir(os.path.join(repo, "skills")):
            if os.path.isdir(os.path.join(repo, "skills", d)):
                os.makedirs(os.path.join(src, "skills", d))
        for shipped in ("taste.md", "conventions.md"):
            text = read(shipped)
            if shipped == "taste.md":
                text = mutate_taste(text)
            with open(os.path.join(src, shipped), "w", encoding="utf-8", newline="") as handle:
                handle.write(text)
        stage = os.path.join(root, "stage")
        dist = os.path.join(root, "dist")
        os.makedirs(stage)
        os.makedirs(dist)
        proc = subprocess.run([sys.executable, "-I", helper, src, stage, dist], capture_output=True, text=True)
        return proc.returncode, proc.stderr + proc.stdout, os.listdir(dist)


def expect_fail(label, needle, **mutations):
    code, out, left = build(**mutations)
    assert code != 0, f"{label}: build succeeded"
    assert needle in out, f"{label}: message lacks {needle!r}: {out!r}"
    assert not left, f"{label}: dist not empty after failure: {left}"
    print(f"ok   {label}: build exits {code}, message names {needle!r}")


def in_working_style(line):
    return lambda t: t.replace("## Working Style", line + "\n\n## Working Style")


expect_fail(
    "unbundled contract file elsewhere in the body", "failures.md",
    mutate_eames=in_working_style("Also read `~/.claude/atelier/failures.md`."),
)
expect_fail(
    "quality.md named elsewhere in the body", "quality.md",
    mutate_eames=in_working_style("Also read `~/.claude/atelier/quality.md`."),
)
expect_fail(
    "contract sentence reworded", "three-file shape",
    mutate_eames=lambda t: t.replace("(the production bar)", "(the bar)"),
)
expect_fail(
    "contract sentence lost a file", "three-file shape",
    mutate_eames=lambda t: t.replace(" and `~/.claude/atelier/quality.md` (the production bar)", ""),
)
expect_fail(
    "user request section renamed", "User Request",
    mutate_eames=lambda t: t.replace("## User Request", "## Request"),
)
expect_fail(
    "user request section holds more than $ARGUMENTS", "holds more than",
    mutate_eames=lambda t: t.rstrip("\n") + "\n\n## Extra\n\nSome real text.\n",
)
expect_fail(
    "close section renamed", "Closing a Session",
    mutate_eames=lambda t: t.replace("## Closing a Session", "## Wrapping Up"),
)
expect_fail(
    "figma hint reworded", "figma-use",
    mutate_eames=lambda t: t.replace("(load the `figma-use` skill first)", "(see the figma-use skill)"),
)
expect_fail(
    "/build left in body", "/build",
    mutate_eames=in_working_style("Run /build next."),
)
expect_fail(
    "/spec handoff left in body", "/spec",
    mutate_eames=in_working_style("Then hand off to `/spec`."),
)
expect_fail(
    "bundled taste.md without the status sentence", "is not there to remove",
    mutate_taste=lambda t: t.replace("`Status:` says who stands behind an item. `approved`: the owner said yes to it. `checked`: Claude checked it on the owner's word (2026-12-22), and it is in use without waiting for the owner. `draft`: something in it is still unproven, and its `Verify:` line says what.\n\n", ""),
)

# Disciplines section and the bundled discipline files.
expect_fail(
    "disciplines section reworded in eames", "Disciplines section",
    mutate_eames=lambda t: t.replace("Read one when the work calls for it.", "Read them when needed."),
)
expect_fail(
    "rand direction file section renamed", "Direction File",
    mutate_rand=lambda t: t.replace("## Direction File\n", "## The Direction\n"),
)
expect_fail(
    "disciplines section reworded in rand", "Disciplines section",
    mutate_rand=lambda t: t.replace("never invokes another Atelier command", "does not call another command"),
)
expect_fail(
    "disciplines section: the offer-then-yes rule reworded", "Disciplines section",
    mutate_eames=lambda t: t.replace("start it only on a yes. Never start it unasked.", "start it right away."),
)
expect_fail(
    "disciplines section: the old 'direction is chosen starts the interview' wording", "Disciplines section",
    mutate_rand=lambda t: t.replace("offer the spec interview in one line, and start it only on a yes. Never start it unasked.",
                                    "run the spec interview yourself."),
)
expect_fail(
    "disciplines section lost the critique item", "Disciplines section",
    mutate_eames=lambda t: t.replace(
        "- **Critique.** When you critique work, read `~/.claude/atelier/disciplines/critique-framing.md` first.\n", ""),
)
expect_fail(
    "disciplines path named outside the Disciplines section", "outside the Disciplines section",
    mutate_eames=in_working_style("Also read `~/.claude/atelier/disciplines/interview.md`."),
)
expect_fail(
    "bundled discipline names a slash command", "/spec",
    mutate_disc=lambda name, t: t + "\nThen run /spec.\n" if name == "interview.md" else t,
)
expect_fail(
    "bundled discipline names a slash command in backticks", "/wrap",
    mutate_disc=lambda name, t: t + "\nClose with `/wrap`.\n" if name == "critique-framing.md" else t,
)
expect_fail(
    "bundled discipline names a ~/.claude path", "~/.claude/",
    mutate_disc=lambda name, t: t + "\nSee ~/.claude/atelier/taste.md.\n" if name == "interview.md" else t,
)
expect_fail(
    "bundled discipline names .atelier/", ".atelier/",
    mutate_disc=lambda name, t: t + "\nRead .atelier/session.json.\n" if name == "critique-framing.md" else t,
)
expect_fail(
    "bundled discipline names quality.md", "quality.md",
    mutate_disc=lambda name, t: t + "\nCheck quality.md.\n" if name == "interview.md" else t,
)
expect_fail(
    "bundled discipline names $ARGUMENTS", "$ARGUMENTS",
    mutate_disc=lambda name, t: t + "\n$ARGUMENTS\n" if name == "critique-framing.md" else t,
)

DD_ARCH = "The routing layer is one router and two specialists, and it reads three contract files at `~/.claude/atelier/`:"
expect_fail(
    "dd architecture intro reworded", "System Architecture intro",
    mutate_dd=lambda t: t.replace(DD_ARCH, "The routing layer is one router and two specialists."),
)
expect_fail(
    "dd '(this command)' reworded", "(this command)",
    mutate_dd=lambda t: t.replace("(this command)", "(this one)"),
)
expect_fail(
    "dd specialists item reworded", "specialists item",
    mutate_dd=lambda t: t.replace("`/eames` (product UI)", "`/eames` (product)"),
)
expect_fail(
    "dd contract item end reworded", "Contract files item",
    mutate_dd=lambda t: t.replace("Read the relevant one when a brief turns into build work.", "Read them when needed."),
)
expect_fail(
    "dd contract item middle reworded", "Contract files item",
    mutate_dd=lambda t: t.replace("`quality.md` holds what production grade means", "`failures.md` holds traps. `quality.md` holds what production grade means"),
)
expect_fail(
    "dd contract item lost quality.md", "Contract files item",
    mutate_dd=lambda t: t.replace("`quality.md` holds what production grade means, with a pass bar for each gate. ", ""),
)
expect_fail(
    "dd contract item renumbered", "Contract files",
    mutate_dd=lambda t: t.replace("3. **Contract files**", "4. **Contract files**"),
)
expect_fail(
    "dd step 4 handoff reworded", "step 4 handoff",
    mutate_dd=lambda t: t.replace("invoke the chosen slash command (`/eames` or `/rand`)", "hand off to the chosen specialist"),
)
expect_fail(
    "dd step 4 handoff tail reworded", "step 4 handoff",
    mutate_dd=lambda t: t.replace("proceed using its methodology entirely.", "proceed."),
)
expect_fail(
    "dd close section renamed", "Closing a Session",
    mutate_dd=lambda t: t.replace("## Closing a Session", "## Wrapping Up"),
)
expect_fail(
    "dd user request section renamed", "User Request",
    mutate_dd=lambda t: t.replace("## User Request", "## Request"),
)
expect_fail(
    "dd contract path elsewhere in the body", "taste.md",
    mutate_dd=lambda t: t.replace("## How This Works", "Also read `~/.claude/atelier/taste.md`.\n\n## How This Works"),
)
expect_fail(
    "dd bare quality.md elsewhere", "quality.md",
    mutate_dd=lambda t: t.replace("## Triage Principles", "Check `quality.md`.\n\n## Triage Principles"),
)
expect_fail(
    "dd /wrap left in body", "/wrap",
    mutate_dd=lambda t: t.replace("## How This Works", "Close with /wrap.\n\n## How This Works"),
)

# Whole-token matching: a path or URL that contains a command name is fine.
code, out, _ = build(mutate_eames=in_working_style("See dist/build and https://example.com/build/log."))
assert code == 0, f"path containing build was flagged: {out}"
print("ok   'dist/build' and a URL with /build/ are not flagged")
code, out, _ = build()
assert code == 0, out
print("ok   unmodified sources still build")
