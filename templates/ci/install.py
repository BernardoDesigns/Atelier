"""Write a host repo's CI workflow from its package.json.

  python3 ~/.claude/atelier/templates/ci/install.py [host dir] [--branch main] [--force | --keep-checks | --tests-only]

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
with its script (U60). And, in a repo with Playwright, the job that runs a PR's new browser
tests five times: .github/workflows/new-tests.yml with its script (U89), beside the one that
lends a cloud container's browser to those tests (U88). --keep-checks refreshes all of those
and leaves checks.yml alone. And the
warning before a check runs out of time: .github/workflows/test-times.yml with its script (U81).
--tests-only brings the tests' part alone, without checks, paperwork or the nightly job, to a host
with those of its own. A host whose own PR check would never ask for the gap test and the Critic gets
one that does (U98): .github/workflows/pr-steps.yml with its script. With the kit's paperwork.yml there
already, it is left out, because that one asks.

A host with a CMS names what it publishes in .github/published-content.json. Every way of running this
then brings the check that keeps a build off those files (U112): .github/workflows/published-content.yml
with its script. A host with no such file gets neither.

--stale [ref] writes nothing. It names each file a refresh would change, one per line after a first line
with the way to refresh (--keep-checks or --tests-only), and exits 3 (U115). guardrails/kit-check.sh runs it.
A file the host already has as it should be at <ref>, its main, is left out: this branch is only behind.
"""
import argparse
import json
import os
import re
import subprocess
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
# New browser tests five times (U89), and a cloud container's browser lent to them (U88). The
# workflow is filled in like checks.yml, since it installs the host.
NEW_TESTS = os.path.join(".github", "workflows", "new-tests.yml")
SHAKY_TESTS = os.path.join(".github", "workflows", "shaky-tests.yml")  # the older ones, at night (U92)
BROWSER_SCRIPTS = [(os.path.join(GUARDRAILS, f), os.path.join(".github", "atelier", f))
                   for f in ("new-tests.py", "wait-check.py", "cloud-browsers.sh")]
# A warning before a check runs out of time (U81). GitHub wants the watched workflows by name.
TIMES = os.path.join(".github", "workflows", "test-times.yml")
TIMES_SCRIPT = (os.path.join(GUARDRAILS, "check-times.py"), os.path.join(".github", "atelier", "check-times.py"))
QUICK = ("PR paperwork", "PR steps", "Never ran", "Published content", "Time limits", "Shaky tests")  # the kit's own: seconds, or a cap it keeps itself
# PR paperwork (U40, U70): where each file comes from, and where it lands in the host. The
# scripts are copies, so the host's CI reads a PR body the way Atelier's PR gate does.
PAPERWORK = [
    (os.path.join(HERE, "paperwork.yml"), os.path.join(".github", "workflows", "paperwork.yml")),
    (os.path.join(GUARDRAILS, "pr-paperwork.sh"), os.path.join(".github", "atelier", "pr-paperwork.sh")),
    (os.path.join(GUARDRAILS, "paperwork-lib.sh"), os.path.join(".github", "atelier", "paperwork-lib.sh")),
    (os.path.join(GUARDRAILS, "pr-files.sh"), os.path.join(".github", "atelier", "pr-files.sh")),
    (os.path.join(GUARDRAILS, "read-up-to.py"), os.path.join(".github", "atelier", "read-up-to.py")),
    (os.path.join(GUARDRAILS, "pr-ledgers.py"), os.path.join(".github", "atelier", "pr-ledgers.py")),
    (os.path.join(GUARDRAILS, "pr-check.sh"), os.path.join(".github", "atelier", "pr-check.sh")),
    (os.path.join(GUARDRAILS, "open-pr-check.sh"), os.path.join(".github", "atelier", "open-pr-check.sh")),
    (os.path.join(GUARDRAILS, "release-check.py"), os.path.join(".github", "atelier", "release-check.py")),
    (os.path.join(GUARDRAILS, "lane-lib.sh"), os.path.join(".github", "atelier", "lane-lib.sh")),
    (os.path.join(GUARDRAILS, "sketch-check.py"), os.path.join(".github", "atelier", "sketch-check.py")),
]

# The steps alone (U98), for a host whose PR check is its own and so never asks for them.
STEPS = [
    (os.path.join(HERE, "pr-steps.yml"), os.path.join(".github", "workflows", "pr-steps.yml")),
    (os.path.join(GUARDRAILS, "pr-steps.sh"), os.path.join(".github", "atelier", "pr-steps.sh")),
    (os.path.join(GUARDRAILS, "read-up-to.py"), os.path.join(".github", "atelier", "read-up-to.py")),
    (os.path.join(GUARDRAILS, "paperwork-lib.sh"), os.path.join(".github", "atelier", "paperwork-lib.sh")),
]
# Published content (U112): only in a host that names what its CMS publishes, in this file.
PUBLISHED_LIST = os.path.join(".github", "published-content.json")
PUBLISHED = [
    (os.path.join(HERE, "published-content.yml"), os.path.join(".github", "workflows", "published-content.yml")),
    (os.path.join(GUARDRAILS, "published-content.py"), os.path.join(".github", "atelier", "published-content.py")),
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


def stale(root, ref, copies):
    """The files a refresh would change, on disk and at ref both."""
    def told(text):  # which workflows to watch follows the host's own files, so it says nothing about age
        return re.sub(r"^    workflows: \[.*\]$", "", text, flags=re.M)

    old = []
    for dest, body in copies:
        have = []
        try:
            with open(os.path.join(root, dest), encoding="utf-8", errors="replace") as f:
                have.append(f.read())
        except OSError:
            pass
        if ref:
            p = subprocess.run(["git", "-C", root, "show", "%s:./%s" % (ref, dest.replace(os.sep, "/"))],
                               capture_output=True, text=True, errors="replace")
            if p.returncode == 0:
                have.append(p.stdout)
        if not any(told(h) == told(body) for h in have):
            old.append(dest)
    return old


class Refuse(Exception):
    pass


def suite_workflows(root):
    """The host's own workflows that run a browser suite: what a new check has to copy its setup from (U110)."""
    ours = {os.path.basename(x) for x in (OUT, NEW_TESTS, SHAKY_TESTS, TIMES)} | {os.path.basename(d) for _, d in PAPERWORK + NIGHTLY + STEPS + PUBLISHED}
    folder, found = os.path.join(root, ".github", "workflows"), []
    for name in sorted(os.listdir(folder)) if os.path.isdir(folder) else []:
        if name.endswith((".yml", ".yaml")) and name not in ours:
            with open(os.path.join(folder, name), encoding="utf-8", errors="replace") as f:
                if "playwright" in f.read().lower():
                    found.append(name)
    return found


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


def read_pkg(root):
    with open(os.path.join(root, "package.json")) as f:
        return json.load(f)


def pm_blocks(pm, declared):
    """The #[name] blocks a package manager needs."""
    if pm == "pnpm":
        return {"pnpm"} if declared.startswith("pnpm@") else {"pnpm", "pnpm-version"}
    return {"corepack"} if pm == "yarn-berry" else set()


def fill(name, keep, values):
    """A template from this folder with its blocks pruned and its @@TOKENS@@ filled."""
    try:
        with open(os.path.join(HERE, name)) as f:
            text = prune(f.read(), keep)
    except OSError:
        raise Refuse("%s is missing from the Atelier checkout, so the kit "
                     "can't be installed. Restore it (git checkout) and re-run." % os.path.join(HERE, name))
    for token, value in values:
        text = text.replace("@@%s@@" % token, value)
    return text


def new_tests(root, template="new-tests.yml"):
    """A workflow that runs browser tests again and again, or None with no Playwright test runner."""
    pkg = read_pkg(root)
    if "@playwright/test" not in dict(pkg.get("dependencies") or {}, **(pkg.get("devDependencies") or {})):
        return None
    _, pm, declared = package_manager(root, pkg)
    cache, install, _, run_bin = PMS[pm]
    return fill(template, pm_blocks(pm, declared),
                [("PM", cache), ("NODE", node_line(root, pkg)), ("INSTALL", install), ("EXEC", run_bin)])


def test_times(root, coming):
    """The workflow that watches the host's others: the ones there now, and the ones this run writes."""
    flows = os.path.join(".github", "workflows")
    texts = dict((os.path.basename(p), t) for p, t in coming if os.path.dirname(p) == flows)
    folder = os.path.join(root, flows)
    for f in sorted(os.listdir(folder)) if os.path.isdir(folder) else []:
        if re.search(r"\.ya?ml$", f) and f not in texts:
            with open(os.path.join(folder, f), encoding="utf-8") as fh:
                texts[f] = fh.read()
    names = []
    for f, text in sorted(texts.items()):
        m = re.search(r"^name:[ \t]*(.+?)[ \t]*(?:[ \t]#.*)?$", text, re.M)
        name = m.group(1).strip("\"'") if m else ".github/workflows/" + f
        if name not in QUICK and name not in names:
            names.append(name)
    return fill("test-times.yml", set(), [("WATCH", ", ".join(json.dumps(n) for n in names))])


def render(root, branch):
    pkg = read_pkg(root)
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

    keep = pm_blocks(pm, declared)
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

    text = fill("checks.yml", keep, [
                         ("MATRIX", "\n".join(rows)), ("PM", cache), ("LOCKFILE", lock),
                         ("CHECKS", ", ".join(names) or "none yet, install only"),
                         ("LEFT_OUT", "; ".join(left + skipped) or "nothing"), ("BRANCH", branch),
                         ("NODE", node_line(root, pkg)), ("INSTALL", install), ("EXEC", run_bin)])
    return text, pm, lock, names, left, skipped, hosted is not None


def main(argv):
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("root", nargs="?", default=".")
    ap.add_argument("--branch", default="main")
    ap.add_argument("--force", action="store_true", help="overwrite an existing checks.yml")
    ap.add_argument("--keep-checks", action="store_true",
                    help="refresh the paperwork, nightly and new-tests files only, and leave checks.yml as the host tuned it")
    ap.add_argument("--tests-only", action="store_true",
                    help="write the new-tests, test-times and pr-steps files only, for a host that has its own checks and paperwork")
    ap.add_argument("--stale", nargs="?", const="", metavar="ref",
                    help="write nothing: name the files a refresh would change, and exit 3 if there are any")
    args = ap.parse_args(argv)
    out = os.path.join(args.root, OUT)
    if args.stale is not None:  # the way this host took the kit is the way it is refreshed
        args.keep_checks = os.path.exists(os.path.join(args.root, PAPERWORK[0][1]))
        args.tests_only = not args.keep_checks
    try:
        if not os.path.exists(os.path.join(args.root, "package.json")):
            raise Refuse("no package.json in %s" % os.path.abspath(args.root))
        if args.tests_only and (args.keep_checks or args.force):
            raise Refuse("--tests-only writes nothing but its own files. Leave --keep-checks and --force out.")
        if args.keep_checks and not os.path.exists(out):
            raise Refuse("no %s to keep. Leave --keep-checks out, and the installer writes one." % OUT)
        if os.path.exists(out) and not (args.force or args.keep_checks or args.tests_only):
            raise Refuse("%s already exists. Pass --keep-checks to refresh everything but it, or --force to "
                         "overwrite it too, with any change made to it by hand." % OUT)
        if not (args.keep_checks or args.tests_only):
            text, pm, lock, names, left, skipped, hosted = render(args.root, args.branch)
        fresh = new_tests(args.root)
        if args.tests_only and fresh is None:
            raise Refuse("@playwright/test isn't a dependency here, so there is no browser test to run.")
        copies = [] if fresh is None else [(NEW_TESTS, fresh), (SHAKY_TESTS, new_tests(args.root, "shaky-tests.yml"))]
        steps = STEPS if args.tests_only and not os.path.exists(os.path.join(args.root, PAPERWORK[0][1])) else []
        published = PUBLISHED if os.path.exists(os.path.join(args.root, PUBLISHED_LIST)) else []
        for src, dest in steps + published + ([] if args.tests_only else PAPERWORK + NIGHTLY) + ([] if fresh is None else BROWSER_SCRIPTS):
            try:
                with open(src) as f:
                    copies.append((dest, f.read()))
            except OSError:
                raise Refuse("%s is missing from the Atelier checkout, so the kit "
                             "can't be installed. Restore it (git checkout) and re-run." % os.path.normpath(src))
        copies.append((TIMES, test_times(args.root, copies + ([] if args.keep_checks or args.tests_only else [(OUT, text)]))))
        with open(TIMES_SCRIPT[0]) as f:
            copies.append((TIMES_SCRIPT[1], f.read()))
    except Refuse as e:
        print("install.py: nothing written: %s" % e, file=sys.stderr)
        return 1
    if args.stale is not None:
        old = stale(args.root, args.stale, copies)
        if old:
            print("\n".join(["--tests-only" if args.tests_only else "--keep-checks"] + old))
        return 3 if old else 0
    for dest, body in ([] if args.keep_checks or args.tests_only else [(OUT, text)]) + copies:
        path = os.path.join(args.root, dest)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w") as f:
            f.write(body)
    browser_line = ("New browser tests: wrote %s" % ", ".join([NEW_TESTS, SHAKY_TESTS] + [d for _, d in BROWSER_SCRIPTS]) if fresh
                    else "New browser tests: nothing written, @playwright/test isn't a dependency here")
    if fresh:
        also = suite_workflows(args.root)
        if also:
            browser_line += ("\nSetup: %s already run%s a browser suite here. Read what they do before the tests, and give .github/new-tests.json "
                             "all of it: every step, setting and folder, not only the build (U110)" % (", ".join(also), "s" if len(also) == 1 else ""))
    if published:
        browser_line += "\nPublished content: wrote %s" % ", ".join(d for _, d in published)
    browser_line += "\nTime limits: wrote %s, %s" % (TIMES, TIMES_SCRIPT[1])
    if args.tests_only:
        if steps:
            print("PR steps: wrote %s" % ", ".join(d for _, d in steps))
        print(browser_line)
        return 0
    if args.keep_checks:
        print("Kept %s as it is." % OUT)
        print("PR paperwork: wrote %s" % ", ".join(d for _, d in PAPERWORK))
        print("Nightly: wrote %s" % ", ".join(d for _, d in NIGHTLY))
        print(browser_line)
        return 0
    print("Wrote %s (%s, from %s)." % (OUT, pm, lock))
    print("Commands: from %s" % (HOST_FILE if hosted else "package.json scripts (no Commands section in %s)" % HOST_FILE))
    print("Checks: %s" % (", ".join(names) or "none yet, install only"))
    print("Skipped:%s" % ("\n  ".join([""] + skipped) if skipped else " nothing"))
    print("Left out:%s" % ("\n  ".join([""] + left) if left else " nothing"))
    print("PR paperwork: wrote %s" % ", ".join(d for _, d in PAPERWORK))
    print("Nightly: wrote %s" % ", ".join(d for _, d in NIGHTLY))
    print(browser_line)
    print('Next: commit them on a branch, open a PR, then require "checks ok" and "paperwork" (%s). '
          "Once both have run, ask the owner before %s --branch %s --yes turns them on."
          % (os.path.join(HERE, "README.md"), os.path.join(HERE, "require.py"), args.branch))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
