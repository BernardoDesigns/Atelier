"""Pick the suites a CI run needs, from the paths a pull request changed.

  python3 -I .github/ci/plan.py <event_name>

On a pull_request it diffs the checked-out merge commit against its first
parent (the base). Any other event runs every suite. Writes `suites` (the
matrix for the shell suites, as JSON) and `render` (true or false) to
$GITHUB_OUTPUT, and the reasoning to the job summary.

Generous on purpose: a suite runs when a changed path starts with any prefix
it lists, and a changed path no suite claims runs everything. When unsure,
add the prefix.
"""
import json
import os
import subprocess
import sys

CONTRACTS = ["quality.md", "taste.md", "conventions.md", "failures.md", "failures/"]

# name: (command, npm folder or None, path prefixes it reads)
SUITES = {
    "agents": ("bash agents/tests/check.sh", None, [
        "agents/", "commands/", "templates/", "disciplines/", "skills/", "guardrails/",
        "packaging/", "render/", "docs/", "taste-review/", "global/", "setup.sh",
        "README.md", "patterns-library/"] + CONTRACTS),
    "disciplines": ("bash disciplines/tests/check.sh", None, [
        "disciplines/", "agents/", "commands/", "skills/", "global/", "packaging/",
        "taste-review/", "templates/", "extras/", "setup.sh", "README.md"] + CONTRACTS),
    "evals": ("bash evals/tests/check.sh", None, [
        "evals/", "global/", "agents/", "templates/", "skills/spec/"] + CONTRACTS),
    "extras": ("bash extras/tests/check.sh", None, [
        "extras/", "aurora-usage/", "skills/", "guardrails/", "setup.sh"]),
    "guardrails": ("bash guardrails/tests/run.sh", "guardrails/tests", [
        "guardrails/", "commands/", "templates/", "agents/", "skills/", "render/",
        "aurora-usage/", "setup.sh", "dev-aliases.sh", "README.md"] + CONTRACTS),
    "host-ci": ("bash templates/ci/tests/check.sh", None, [
        "templates/ci/", "guardrails/pr-paperwork.sh", "guardrails/paperwork-lib.sh",
        "guardrails/pr-steps.sh", "guardrails/published-content.py", "guardrails/read-up-to.py", "guardrails/pr-files.sh", "guardrails/pr-ledgers.py", "guardrails/pr-check.sh", "guardrails/lane-lib.sh", "guardrails/sketch-check.py",
        "guardrails/never-ran.sh", "guardrails/new-tests.py", "guardrails/cloud-browsers.sh",
        "guardrails/wait-check.py", "guardrails/check-times.py", "guardrails/open-pr-check.sh", "guardrails/release-check.py",
        "guardrails/tests/fixtures/pr-paperwork/"]),
    "render-shards": ("python3 -I .github/ci/tests/test_render_shards.py", None, [
        ".github/ci/", "render/"]),
    "guardrails-backups":("bash guardrails/tests/check.sh", None, [
        "guardrails/", "setup.sh", "extras/", "aurora-usage/"]),
    "mcp": ("bash mcp/tests/check.sh", None, ["mcp/", "skills/", "setup.sh"]),
    "packaging": ("bash packaging/tests/check.sh", None, [
        "packaging/", "commands/", "disciplines/", "skills/", "agents/", "templates/",
        "global/"] + CONTRACTS),
    "skills-spec": ("bash skills/spec/tests/check.sh", None, [
        "skills/", "disciplines/", "agents/", "commands/", "templates/", "evals/",
        "render/", "global/", "README.md", "patterns-library/"] + CONTRACTS),
    "skills-taste-review": ("bash skills/taste-review/tests/check.sh", None, [
        "skills/", "taste-review/", "extras/", "guardrails/", "global/"] + CONTRACTS),
    "skills-figma-seam": ("bash skills/figma-seam/tests/check.sh", None, [
        "skills/figma-seam/", "commands/", "setup.sh", "README.md"]),
    "skills-host-setup": ("bash skills/host-setup/tests/check.sh", None, [
        "skills/host-setup/", "templates/atelier-host.md", "agents/builder.md", "agents/critic.md",
        "disciplines/", "setup.sh", "README.md"]),
    "patterns-library": ("python3 -I patterns-library/tests/check.py", None, [
        "patterns-library/", "commands/", "agents/critic.md", "disciplines/"]),
    "aurora-profiles": ("bash tests/aurora-profiles/check.sh", None, [
        "aurora-usage/", "tests/aurora-profiles/"]),
    "agent-files": ("bash tests/agent-files/check.sh", None, [
        "agents/", "disciplines/", "commands/", "skills/", "global/", "tests/agent-files/"] + CONTRACTS),
    "release-notes": ("bash tests/release-notes/check.sh", None, [
        "README.md", "CHANGELOG.md", "tests/release-notes/"]),
}
RENDER = ["render/", "docs/", "skills/spec/", "global/", "failures.md", "failures/"]

# Changes that run everything, and changes no suite tests.
EVERYTHING = [".github/"]
NO_TESTS = ["LICENSE", ".gitignore", "RELEASING.md", "tests/dev-aliases/"]


def hits(path, prefixes):
    return any(path == p or path.startswith(p) for p in prefixes)


def changed_paths():
    out = subprocess.run(["git", "diff", "--name-only", "HEAD^1", "HEAD"],
                         check=True, capture_output=True, text=True).stdout
    return [line for line in out.splitlines() if line]


def main():
    event = sys.argv[1] if len(sys.argv) > 1 else ""
    notes = []
    if event != "pull_request":
        picked, render = set(SUITES), True
        notes.append("%s: every suite runs." % (event or "no event"))
    else:
        paths = changed_paths()
        picked, render = set(), False
        for path in paths:
            if hits(path, EVERYTHING):
                picked, render = set(SUITES), True
                notes.append("`%s` changed: every suite runs." % path)
                break
            claimed = [n for n, (_, _, pre) in SUITES.items() if hits(path, pre)]
            to_render = hits(path, RENDER)
            if not claimed and not to_render and not hits(path, NO_TESTS):
                picked, render = set(SUITES), True
                notes.append("`%s` is claimed by no suite: every suite runs." % path)
                break
            picked.update(claimed)
            render = render or to_render
            notes.append("`%s`: %s" % (path, ", ".join(claimed + ["render"] * to_render) or "no suite"))

    matrix = [{"suite": n, "run": SUITES[n][0], "npm": SUITES[n][1] or ""}
              for n in SUITES if n in picked]
    with open(os.environ.get("GITHUB_OUTPUT", os.devnull), "a") as out:
        out.write("suites=%s\n" % json.dumps(matrix))
        out.write("render=%s\n" % ("true" if render else "false"))
    skipped = [n for n in SUITES if n not in picked] + ([] if render else ["render"])
    summary = ["### Suites", "", "Runs: %s" % (", ".join(sorted(picked) + ["render"] * render) or "none"),
               "Skipped, nothing they read changed: %s" % (", ".join(skipped) or "none"), ""]
    summary += ["- " + n for n in notes]
    text = "\n".join(summary) + "\n"
    print(text)
    with open(os.environ.get("GITHUB_STEP_SUMMARY", os.devnull), "a") as out:
        out.write(text)


main()
