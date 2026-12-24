"""Write a host repo's CI workflow from its package.json.

  python3 ~/.claude/atelier/templates/ci/install.py [host dir] [--branch main] [--force | --keep-checks]

Reads package.json and the lockfile, keeps only the checks the host has a
script for, and writes .github/workflows/checks.yml from checks.yml next to
this file. A check with no script is left out and listed, never faked.

When the host file (docs/atelier-host.md) has a Commands section, its commands
are the checks instead (U54): each one runs as written, and a "none" is named as
skipped. Checks package.json has that the host file doesn't list are named as
left out.

It also writes the PR paperwork check: .github/workflows/paperwork.yml and the
scripts it runs, copied from Atelier's guardrails into .github/atelier/. And the
nightly job that runs again what never got a machine: .github/workflows/nightly.yml
with its script (U60). --keep-checks refreshes those and leaves checks.yml alone.
"""
import argparse
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(".github", "workflows", "checks.yml")
FROZEN = "e2e/frozen"
GUARDRAILS = os.path.join(HERE, "..", "..", "guardrails")
# The nightly pair (U60) lands the same way: a check GitHub had no machine for is asked again.
NIGHTLY = [
    (os.path.join(HERE, "nightly.yml"), os.path.join(".github", "workflows", "nightly.yml")),
    (os.path.join(GUARDRAILS, "never-ran.sh"), os.path.join(".github", "atelier", "never-ran.sh")),
]
# PR paperwork (U40, U70): where each file comes from, and where it lands in the host. The
# scripts are copies, so the host's CI reads a PR body the way Atelier's PR gate does.
PAPERWORK = [
    (os.path.join(HERE, "paperwork.yml"), os.path.join(".github", "workflows", "paperwork.yml")),
    (os.path.join(GUARDRAILS, "pr-paperwork.sh"), os.path.join(".github", "atelier", "pr-paperwork.sh")),
    (os.path.join(GUARDRAILS, "paperwork-lib.sh"), os.path.join(".github", "atelier", "paperwork-lib.sh")),
    (os.path.join(GUARDRAILS, "pr-files.sh"), os.path.join(".github", "atelier", "pr-files.sh")),
    (os.path.join(GUARDRAILS, "lane-lib.sh"), os.path.join(".github", "atelier", "lane-lib.sh")),
    (os.path.join(GUARDRAILS, "sketch-check.py"), os.path.join(".github", "atelier", "sketch-check.py")),
]

# check: the scripts that count for it, first match wins
CHECKS = [
    ("typecheck", ["typecheck", "type-check", "check-types", "tsc"]),
    ("lint", ["lint"]),
    ("test", ["test:unit", "test"]),
    ("build", ["build"]),
    ("storybook", ["build-storybook", "build:storybook", "storybook:build"]),
]
# The host file's Commands lines (templates/atelier-host.md), in the order the matrix runs them.
HOST_FILE = os.path.join("docs", "atelier-host.md")
HOST_COMMANDS = [("Typecheck", "typecheck"), ("Lint", "lint"), ("Test", "test"), ("Build", "build"), ("E2E", "e2e")]
BROWSERS = ("chromium", "firefox", "webkit")
NPM_PLACEHOLDER = "no test specified"  # what `npm init` writes; it always fails

LOCKFILES = {"package-lock.json": "npm", "pnpm-lock.yaml": "pnpm", "yarn.lock": "yarn"}
# setup-node cache, install, run a script, run a binary
PMS = {
    "npm": ("npm", "npm ci", "npm run", "npx"),
    "pnpm": ("pnpm", "pnpm install --frozen-lockfile", "pnpm run", "pnpm exec"),
    "yarn": ("yarn", "yarn install --frozen-lockfile", "yarn run", "yarn"),
    "yarn-berry": ("yarn", "yarn install --immutable", "yarn run", "yarn"),
}


class Refuse(Exception):
    pass


def package_manager(root, pkg):
    found = [f for f in LOCKFILES if os.path.exists(os.path.join(root, f))]
    if not found:
        raise Refuse("no lockfile (package-lock.json, pnpm-lock.yaml or yarn.lock). "
                     "Install once and commit it, so CI installs what you tested.")
    if len(found) > 1:
        raise Refuse("more than one lockfile (%s). Delete the ones you don't use." % ", ".join(found))
    lock = found[0]
    pm = LOCKFILES[lock]
    declared = pkg.get("packageManager", "")
    if pm == "yarn" and (os.path.exists(os.path.join(root, ".yarnrc.yml"))
                         or re.match(r"yarn@([2-9]|\d\d)", declared)):
        pm = "yarn-berry"
    return lock, pm, declared


def pick(scripts):
    picked, left = [], []
    for check, names in CHECKS:
        real = [n for n in names if n in scripts and NPM_PLACEHOLDER not in scripts[n]]
        if real:
            picked.append((check, real[0]))
        elif any(n in scripts for n in names):
            fake = [n for n in names if n in scripts][0]
            left.append("%s (the %s script is npm's placeholder)" % (check, fake))
        else:
            left.append("%s (no %s script)" % (check, " or ".join(names)))
    return picked, left


def host_commands(root):
    """The host file's Commands section as [(check, command or None)], or None with no such section."""
    try:
        with open(os.path.join(root, HOST_FILE)) as f:
            text = f.read()
    except OSError:
        return None
    m = re.search(r"^## Commands[ \t]*\n(.*?)(?=^## |\Z)", text, re.M | re.S)
    if not m:
        return None
    lines = {}
    for line in m.group(1).splitlines():
        hit = re.match(r"-\s*(\w+):\s*(.*?)\s*$", line)
        if hit:
            lines[hit.group(1).lower()] = hit.group(2)
    out = []
    for label, check in HOST_COMMANDS:
        cmd = lines.get(label.lower())
        if cmd is None:
            raise Refuse("%s has a Commands section with no '- %s:' line. Add it, with the command or none."
                         % (HOST_FILE, label))
        if not cmd or cmd.startswith("<"):
            raise Refuse("%s: the %s line is still empty or a placeholder. Fill it with the command, or none."
                         % (HOST_FILE, label))
        if "${{" in cmd:
            raise Refuse("%s: the %s command holds '${{', which a workflow would read as an expression. "
                         "Move it into a package.json script and name that." % (HOST_FILE, label))
        out.append((check, None if re.match(r"none\b", cmd, re.I) else cmd))
    return out


def expanded(cmd, scripts):
    """A host command with the package.json scripts it runs written beside it, two levels deep."""
    for _ in range(2):
        for name, body in scripts.items():
            hit = re.search(r"\brun %s(\s|$)" % re.escape(name), cmd) or (name == "test" and re.search(r"\b(npm|pnpm|yarn) test\b", cmd))
            if hit and body not in cmd:
                cmd += " " + body
    return cmd


def browsers_of(cmd):
    """What the browser step installs for a command: the browsers it names, chromium if none."""
    named = [b for b in BROWSERS if re.search(r"\b%s\b" % b, cmd, re.I)]
    if named in ([], ["chromium"]):
        return None  # the default step: chromium, no system libraries needed
    return " ".join(named) + " --with-deps"


def node_line(root, pkg):
    for f in (".nvmrc", ".node-version"):
        if os.path.exists(os.path.join(root, f)):
            return "node-version-file: " + f
    if (pkg.get("engines") or {}).get("node") or (pkg.get("volta") or {}).get("node"):
        return "node-version-file: package.json"
    return "node-version: '24'"


def prune(text, keep):
    """Drop #[name] ... #[/name] blocks whose name isn't in keep, and the markers."""
    out, dropping = [], []
    for line in text.splitlines(keepends=True):
        m = re.match(r"#\[(/?)([\w-]+)\]\s*$", line)
        if m and m.group(1):
            dropping.pop()
        elif m:
            dropping.append(m.group(2) not in keep)
        elif not any(dropping):
            out.append(line)
    return "".join(out)


def frozen_row(root, deps, names, run, run_bin):
    """The e2e matrix row for frozen walk replays (render/freeze.mjs), or None when e2e/frozen/ has none."""
    d = os.path.join(root, FROZEN)
    if not (os.path.isdir(d) and any(f.endswith(".replay.ts") for f in os.listdir(d))):
        return None
    if "@playwright/test" not in deps:
        raise Refuse("%s has frozen replays but @playwright/test isn't a dependency. Add it as a devDependency." % FROZEN)
    try:
        with open(os.path.join(d, "playwright.config.ts")) as f:
            config = f.read()
    except OSError:
        raise Refuse("%s has frozen replays but no playwright.config.ts. Freeze again to write it." % FROZEN)
    cmd = "%s playwright test --config %s/playwright.config.ts" % (run_bin, FROZEN)
    # Server mode builds inside Playwright's webServer; a static replay serves the built folder, so build first.
    if "webServer" not in config and "build" in names:
        cmd = "%s build && %s" % (run, cmd)
    return "          - name: e2e\n            run: %s\n            browser: true" % cmd


def render(root, branch):
    with open(os.path.join(root, "package.json")) as f:
        pkg = json.load(f)
    lock, pm, declared = package_manager(root, pkg)
    cache, install, run, run_bin = PMS[pm]
    picked, left = pick(pkg.get("scripts") or {})
    deps = dict(pkg.get("dependencies") or {}, **(pkg.get("devDependencies") or {}))
    hosted = host_commands(root)
    skipped = []
    if hosted is not None:  # the host file's commands win (U54)
        listed = [c for c, _ in hosted]
        left = ["%s (not in %s's Commands)" % (c, HOST_FILE) for c, _ in picked if c not in listed]
        skipped = ["%s (%s says none)" % (c, HOST_FILE) for c, cmd in hosted if cmd is None]
        picked = [(c, cmd) for c, cmd in hosted if cmd is not None]
    names = [c for c, _ in picked]
    pw = "playwright" in deps or "@playwright/test" in deps
    browser = "test" in names and pw
    e2e = frozen_row(root, deps, names, run, run_bin)
    if hosted is not None:  # a host command needs a browser when it, or a script it runs, calls Playwright
        browser = any("playwright" in expanded(cmd, pkg.get("scripts") or {}) for _, cmd in picked)
    if hosted is not None and "e2e" in names:
        e2e = None  # the host's own E2E command is the e2e row; frozen replays ride in it or not at all

    keep = set()
    if pm == "pnpm":
        keep.add("pnpm")
        if not declared.startswith("pnpm@"):
            keep.add("pnpm-version")
    if pm == "yarn-berry":
        keep.add("corepack")
    if browser or e2e:
        keep.add("playwright")
    if "build" in names and "next" in deps:
        keep.add("next")

    rows = []
    for check, script in picked:
        if hosted is None:
            rows.append("          - name: %s\n            run: %s %s" % (check, run, script))
        else:  # as the host file wrote it, quoted so YAML takes it whole
            rows.append("          - name: %s\n            run: %s" % (check, json.dumps(script)))
        full = expanded(script, pkg.get("scripts") or {}) if hosted is not None else script
        if (hosted is None and check == "test" and browser) or (hosted is not None and "playwright" in full):
            rows.append("            browser: true")
            extra = browsers_of(full) if hosted is not None else None
            if extra:
                rows.append("            install: %s" % extra)
    if e2e:
        rows.append(e2e)
        names.append("e2e")
    if not rows:  # nothing to run yet: the frozen install is still a real check
        rows.append("          - name: install\n            run: echo 'Installed from the lockfile. "
                    "No check scripts yet, so add some and re-run the installer.'")

    with open(os.path.join(HERE, "checks.yml")) as f:
        text = prune(f.read(), keep)
    for token, value in [("MATRIX", "\n".join(rows)), ("PM", cache), ("LOCKFILE", lock),
                         ("CHECKS", ", ".join(names) or "none yet, install only"),
                         ("LEFT_OUT", "; ".join(left + skipped) or "nothing"), ("BRANCH", branch),
                         ("NODE", node_line(root, pkg)), ("INSTALL", install), ("EXEC", run_bin)]:
        text = text.replace("@@%s@@" % token, value)
    return text, pm, lock, names, left, skipped, hosted is not None


def main(argv):
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("root", nargs="?", default=".")
    ap.add_argument("--branch", default="main")
    ap.add_argument("--force", action="store_true", help="overwrite an existing checks.yml")
    ap.add_argument("--keep-checks", action="store_true",
                    help="refresh the paperwork and nightly files only, and leave checks.yml as the host tuned it")
    args = ap.parse_args(argv)
    out = os.path.join(args.root, OUT)
    try:
        if not os.path.exists(os.path.join(args.root, "package.json")):
            raise Refuse("no package.json in %s" % os.path.abspath(args.root))
        if args.keep_checks and not os.path.exists(out):
            raise Refuse("no %s to keep. Leave --keep-checks out, and the installer writes one." % OUT)
        if os.path.exists(out) and not (args.force or args.keep_checks):
            raise Refuse("%s already exists. Pass --keep-checks to refresh everything but it, or --force to "
                         "overwrite it too, with any change made to it by hand." % OUT)
        if not args.keep_checks:
            text, pm, lock, names, left, skipped, hosted = render(args.root, args.branch)
        copies = []
        for src, dest in PAPERWORK + NIGHTLY:
            try:
                with open(src) as f:
                    copies.append((dest, f.read()))
            except OSError:
                raise Refuse("%s is missing from the Atelier checkout, so the kit "
                             "can't be installed. Restore it (git checkout) and re-run." % os.path.normpath(src))
    except Refuse as e:
        print("install.py: nothing written: %s" % e, file=sys.stderr)
        return 1
    for dest, body in ([] if args.keep_checks else [(OUT, text)]) + copies:
        path = os.path.join(args.root, dest)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w") as f:
            f.write(body)
    if args.keep_checks:
        print("Kept %s as it is." % OUT)
        print("PR paperwork: wrote %s" % ", ".join(d for _, d in PAPERWORK))
        print("Nightly: wrote %s" % ", ".join(d for _, d in NIGHTLY))
        return 0
    print("Wrote %s (%s, from %s)." % (OUT, pm, lock))
    print("Commands: from %s" % (HOST_FILE if hosted else "package.json scripts (no Commands section in %s)" % HOST_FILE))
    print("Checks: %s" % (", ".join(names) or "none yet, install only"))
    print("Skipped:%s" % ("\n  ".join([""] + skipped) if skipped else " nothing"))
    print("Left out:%s" % ("\n  ".join([""] + left) if left else " nothing"))
    print("PR paperwork: wrote %s" % ", ".join(d for _, d in PAPERWORK))
    print("Nightly: wrote %s" % ", ".join(d for _, d in NIGHTLY))
    print('Next: commit them on a branch, open a PR, then require "checks ok" and "paperwork" (%s). '
          "Once both have run, ask the owner before %s --branch %s --yes turns them on."
          % (os.path.join(HERE, "README.md"), os.path.join(HERE, "require.py"), args.branch))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
