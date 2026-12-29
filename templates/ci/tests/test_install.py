"""Tests for the host CI kit installer.

  python3 -I templates/ci/tests/test_install.py           # check
  UPDATE=1 python3 -I templates/ci/tests/test_install.py  # rewrite expected/ after a deliberate change

Each fixtures/<name>/ is a host repo; expected/<name>.yml is the workflow the
installer must write for it, byte for byte.
"""
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
INSTALL = os.path.join(HERE, "..", "install.py")
FIXTURES = os.path.join(HERE, "fixtures")
EXPECTED = os.path.join(HERE, "expected")
OUT = os.path.join(".github", "workflows", "checks.yml")
UPDATE = os.environ.get("UPDATE") == "1"

failures = 0
passes = 0


def check(name, ok, detail=""):
    global failures, passes
    if ok:
        passes += 1
        print("ok    %s" % name)
    else:
        failures += 1
        print("FAIL  %s%s" % (name, ("\n      " + detail) if detail else ""))


def host(fixture, edit=None):
    d = tempfile.mkdtemp(prefix="host-ci-")
    shutil.copytree(os.path.join(FIXTURES, fixture), d, dirs_exist_ok=True)
    if edit:
        edit(d)
    return d


def install(root, *args):
    p = subprocess.run([sys.executable, "-I", INSTALL, root] + list(args),
                       capture_output=True, text=True)
    return p.returncode, p.stdout + p.stderr


def written(root):
    path = os.path.join(root, OUT)
    return open(path).read() if os.path.exists(path) else None


def edit_pkg(change):
    def edit(d):
        path = os.path.join(d, "package.json")
        pkg = json.load(open(path))
        change(pkg)
        json.dump(pkg, open(path, "w"))
    return edit


def jobs(text):
    return re.findall(r"^  ([\w-]+):$", text.split("\njobs:\n", 1)[1], re.M)


def needs_of_checks_ok(text):
    m = re.search(r"^  checks-ok:\n(?:    .*\n)*?    needs: \[(.*)\]", text, re.M)
    return [n.strip() for n in m.group(1).split(",")] if m else []


# 1. Every fixture writes exactly its expected workflow.
for name in sorted(os.listdir(FIXTURES)):
    root = host(name)
    code, out = install(root)
    text = written(root)
    want_path = os.path.join(EXPECTED, name + ".yml")
    if UPDATE and text is not None:
        os.makedirs(EXPECTED, exist_ok=True)
        open(want_path, "w").write(text)
    want = open(want_path).read() if os.path.exists(want_path) else None
    check("%s: installs" % name, code == 0, out)
    check("%s: matches expected/%s.yml" % (name, name), text == want and text is not None,
          "run with UPDATE=1 to see the diff in git")
    if text is None:
        continue
    p = subprocess.run(["ruby", os.path.join(HERE, "parse.rb"), os.path.join(root, OUT)],
                       capture_output=True, text=True)
    shape = json.loads(p.stdout) if p.returncode == 0 else {}
    check("%s: parses as YAML, matrix rows each have a name and a run" % name,
          bool(shape) and all(set(r) <= {"name", "run", "browser", "install"} and r.get("run")
                              for r in shape["matrix"])
          and shape["runs_on"] == ["ubuntu-latest"] * len(shape["jobs"])
          and shape["push"] == ["main"], p.stderr or json.dumps(shape))
    check("%s: no template tokens or block markers left" % name,
          "@@" not in text and not re.search(r"^#\[", text, re.M))
    check("%s: 'checks ok' needs every other job" % name,
          sorted(needs_of_checks_ok(text)) == sorted(j for j in jobs(text) if j != "checks-ok"),
          "jobs %s, needs %s" % (jobs(text), needs_of_checks_ok(text)))
    check("%s: ubuntu only, no macOS runner" % name,
          "macos" not in text and text.count("runs-on: ubuntu-latest") == len(jobs(text)))
    check("%s: no sleeps, no skipped tests" % name,
          not re.search(r"\bsleep\b|--skip|\.skip\b|continue-on-error", text))
    check("%s: frozen walks run inside the check job, never a job of their own" % name,
          "Frozen walks (N5)" in text and "walks:" not in text and jobs(text) == ["check", "checks-ok"])

# 2. What each fixture keeps and leaves out.
_, out = install(host("all-scripts"))
check("all-scripts: every check, nothing left out",
      "Checks: typecheck, lint, test, build, storybook" in out and "Left out: nothing" in out, out)
readme = re.search(r'require "checks ok" and "paperwork" \((.+)\)\.', out)
check("output: the Next line names the kit README by an absolute path that exists",
      bool(readme) and os.path.isabs(readme.group(1)) and os.path.isfile(readme.group(1)), out)
check("output: no trailing space after Left out:",
      not re.search(r"Left out: $", out, re.M), out)
text = open(os.path.join(EXPECTED, "all-scripts.yml")).read()
check("header: names the installer by its ~/.claude/atelier path, not a repo-relative one",
      "(~/.claude/atelier/templates/ci/install.py)" in text and "\n# (templates/ci/" not in text)
check("all-scripts: Playwright browser cached, chromium only, no --with-deps",
      "~/.cache/ms-playwright" in text and "npx playwright install ${{ matrix.install || 'chromium' }}" in text
      and "            install:" not in text and "--with-deps" not in text.replace("needs no --with-deps", ""))
check("all-scripts: browser steps only for the test job",
      text.count("browser: true") == 1 and "if: matrix.browser" in text)
check("all-scripts: .nvmrc picks the Node version", "node-version-file: .nvmrc" in text)
check("all-scripts: Next build cache for next hosts", ".next/cache" in text)

# 2a. The host file's Commands section wins over package.json (U54).
_, out = install(host("host-commands"))
shape = json.loads(subprocess.run(["ruby", os.path.join(HERE, "parse.rb"), os.path.join(EXPECTED, "host-commands.yml")],
                                  capture_output=True, text=True).stdout or "{}")
rows = {r["name"]: r for r in shape.get("matrix", [])}
check("host-commands: every listed command runs, as written",
      [r["name"] for r in shape.get("matrix", [])] == ["typecheck", "test", "build", "e2e"]
      and rows["typecheck"]["run"] == "npm run typecheck" and rows["test"]["run"] == "npm test"
      and rows["build"]["run"] == "npm run build" and rows["e2e"]["run"] == "npm run test:storybook -- --project=webkit",
      json.dumps(shape.get("matrix")))
check("host-commands: a none is named as skipped, in the output and the file header",
      "Skipped:\n  lint (docs/atelier-host.md says none)" in out
      and "lint (docs/atelier-host.md says none)" in open(os.path.join(EXPECTED, "host-commands.yml")).read(), out)
check("host-commands: a package.json check the host file doesn't list is named as left out",
      "storybook (not in docs/atelier-host.md's Commands)" in out and "Commands: from docs/atelier-host.md" in out, out)
check("host-commands: the E2E row installs the browsers its command names, with their libraries",
      rows["e2e"].get("browser") is True and rows["e2e"].get("install") == "chromium webkit --with-deps"
      and "browser" not in rows["test"], json.dumps(rows.get("e2e")))
_, out = install(host("all-scripts"))
check("no host file: package.json scripts, and the output says so",
      "Commands: from package.json scripts (no Commands section in docs/atelier-host.md)" in out and "Skipped: nothing" in out, out)


def host_file(body):
    def edit(d):
        open(os.path.join(d, "docs", "atelier-host.md"), "w").write("# Atelier host\n\n## Commands\n\n" + body)
    return edit


root = host("host-commands", host_file("- Lint: none, x\n- Typecheck: none, x\n- Test: none, x\n- E2E: npm run test:storybook\n- Build: npm run build\n"))
install(root)
check("host-commands: an E2E command alone still gets the Playwright steps",
      "Install browsers" in (written(root) or "") and "install: chromium webkit --with-deps" in (written(root) or ""))

for why, body, want in [
        ("a missing line", "- Lint: none, no linter\n- Typecheck: none, plain JS\n- Test: npm test\n- Build: npm run build\n",
         "no '- E2E:' line"),
        ("a placeholder", "- Lint: <command, or none>\n- Typecheck: none, x\n- Test: npm test\n- E2E: none, x\n- Build: npm run build\n",
         "the Lint line is still empty or a placeholder"),
        ("an expression", "- Lint: none, x\n- Typecheck: none, x\n- Test: npm test ${{ github.token }}\n- E2E: none, x\n- Build: npm run build\n",
         "holds '${{'")]:
    root = host("host-commands", host_file(body))
    code, out = install(root)
    check("host-commands: %s in the Commands section is refused, nothing written" % why,
          code == 1 and want in out and written(root) is None, out)

_, out = install(host("no-scripts"))
text = open(os.path.join(EXPECTED, "no-scripts.yml")).read()
check("no-scripts: every check listed as left out",
      all("%s (no " % c in out for c in ("typecheck", "lint", "test", "build", "storybook")), out)
check("no-scripts: runs the frozen install only, named install",
      "- name: install" in text and "npm ci" in text and "npm run" not in text)
check("no-scripts: no browser or Next steps", "playwright" not in text and ".next" not in text)
check("no-scripts: default Node 24", "node-version: '24'" in text)

text = open(os.path.join(EXPECTED, "pnpm.yml")).read()
check("pnpm: frozen pnpm install and pnpm cache",
      "pnpm install --frozen-lockfile" in text and "cache: pnpm" in text)
check("pnpm: pnpm set up before setup-node",
      0 < text.find("pnpm/action-setup") < text.find("actions/setup-node"))
check("pnpm: packageManager pins pnpm, so no version line", "version: 10" not in text)
check("pnpm: test:unit beats test", "pnpm run test:unit" in text and "pnpm run test\n" not in text)
check("pnpm: engines.node picks the Node version", "node-version-file: package.json" in text)
check("pnpm: no Next cache without next", ".next" not in text)

_, out = install(host("yarn"))
text = open(os.path.join(EXPECTED, "yarn.yml")).read()
check("yarn: berry installs immutable, corepack first",
      "yarn install --immutable" in text and 0 < text.find("corepack enable") < text.find("actions/setup-node"))
check("yarn: npm's placeholder test is left out and says why",
      "test (the test script is npm's placeholder)" in out and "yarn run test" not in text, out)
check("yarn: type-check and build-storybook kept",
      "yarn run type-check" in text and "yarn run build-storybook" in text)

text = open(os.path.join(EXPECTED, "yarn-classic.yml")).read()
check("yarn-classic: frozen-lockfile, no corepack",
      "yarn install --frozen-lockfile" in text and "corepack" not in text)

_, out = install(host("frozen-static"))
text = open(os.path.join(EXPECTED, "frozen-static.yml")).read()
check("frozen-static: an e2e row builds, then runs the frozen replays, with the browser cached",
      "- name: e2e\n            run: npm run build && npx playwright test --config e2e/frozen/playwright.config.ts\n            browser: true" in text
      and "~/.cache/ms-playwright" in text and "Checks: lint, build, e2e" in out, out)
text = open(os.path.join(EXPECTED, "frozen-server.yml")).read()
check("frozen-server: server mode leaves the build to Playwright's webServer",
      "- name: e2e\n            run: pnpm exec playwright test --config e2e/frozen/playwright.config.ts\n" in text)
check("no e2e/frozen/: no e2e row, even with Playwright installed",
      all("name: e2e" not in open(os.path.join(EXPECTED, f + ".yml")).read() for f in ("all-scripts", "pnpm", "yarn")))

root = host("frozen-static", lambda d: os.remove(os.path.join(d, "e2e", "frozen", "gear-desk.replay.ts")))
install(root)
check("e2e/frozen/ with no replays in it: no e2e row", "name: e2e" not in (written(root) or "x name: e2e"))

root = host("frozen-static", edit_pkg(lambda p: p.pop("devDependencies")))
code, out = install(root)
check("frozen replays without @playwright/test: refused, nothing written",
      code == 1 and "@playwright/test isn't a dependency" in out and written(root) is None, out)

root = host("frozen-static", lambda d: os.remove(os.path.join(d, "e2e", "frozen", "playwright.config.ts")))
code, out = install(root)
check("frozen replays without their config: refused, nothing written",
      code == 1 and "no playwright.config.ts" in out and written(root) is None, out)

# 3. Edge cases.
root = host("pnpm", edit_pkg(lambda p: p.pop("packageManager")))
install(root)
check("pnpm without packageManager pins pnpm 10", "version: 10" in (written(root) or ""))

root = host("no-scripts", lambda d: os.remove(os.path.join(d, "package-lock.json")))
code, out = install(root)
check("no lockfile: refused, nothing written",
      code == 1 and "no lockfile" in out and written(root) is None, out)

root = host("pnpm", lambda d: open(os.path.join(d, "package-lock.json"), "w").write("{}"))
code, out = install(root)
check("two lockfiles: refused, nothing written",
      code == 1 and "more than one lockfile" in out and written(root) is None, out)

root = host("all-scripts")
install(root)
open(os.path.join(root, OUT), "w").write("mine\n")
code, out = install(root)
check("existing checks.yml: kept without --force",
      code == 1 and written(root) == "mine\n" and "--force" in out, out)
code, _ = install(root, "--force")
check("existing checks.yml: replaced with --force", code == 0 and "name: Checks" in written(root))

root = host("all-scripts")
install(root, "--branch", "trunk")
check("--branch sets the push branch", "branches: [trunk]" in written(root))

code, out = install(tempfile.mkdtemp(prefix="host-ci-"))
check("no package.json: refused", code == 1 and "no package.json" in out, out)

# 4. PR paperwork (U40): the installer copies the check into the host, and the host's copy
# reads a PR body the way the PR gate does, with nothing from the Atelier checkout beside it.
os.environ.pop("CLAUDE_CODE_REMOTE", None)  # a cloud container sets it, and the paperwork asks for one line more there
GUARDRAILS = os.path.join(HERE, "..", "..", "..", "guardrails")
BODIES = os.path.join(GUARDRAILS, "tests", "fixtures", "pr-paperwork")
root = host("all-scripts")
code, out = install(root)
flow = os.path.join(root, ".github", "workflows", "paperwork.yml")
script = os.path.join(root, ".github", "atelier", "pr-paperwork.sh")
lib = os.path.join(root, ".github", "atelier", "paperwork-lib.sh")
more = [os.path.join(root, ".github", "atelier", f) for f in ("pr-files.sh", "pr-ledgers.py", "pr-check.sh", "open-pr-check.sh", "release-check.py", "lane-lib.sh", "sketch-check.py")]
check("paperwork: the workflow and its scripts land in the host, and the output says so",
      all(os.path.isfile(p) for p in [flow, script, lib] + more) and "PR paperwork: wrote" in out, out)
check("paperwork: the host's scripts are the guardrails' own, byte for byte",
      all(open(p).read() == open(os.path.join(GUARDRAILS, os.path.basename(p))).read() for p in [script, lib] + more))
# The nightly job (U60) comes with it: what GitHub had no machine for is asked again.
night = os.path.join(root, ".github", "workflows", "nightly.yml")
ran = os.path.join(root, ".github", "atelier", "never-ran.sh")
check("nightly: the workflow and its script land in the host, and the output says so",
      os.path.isfile(night) and os.path.isfile(ran) and "Nightly: wrote" in out
      and open(ran).read() == open(os.path.join(GUARDRAILS, "never-ran.sh")).read(), out)
p = subprocess.run(["ruby", "-ryaml", "-rjson", "-e",
                    "y = YAML.load_file(ARGV[0]); on = y['on'] || y[true]; "
                    "puts JSON.dump({on: on.keys.sort, crons: on['schedule'].length, perms: y['permissions'], "
                    "jobs: y['jobs'].values.map { |j| j['name'] }})", night], capture_output=True, text=True)
shape = json.loads(p.stdout) if p.returncode == 0 else {}
check("nightly: once a night or by hand, never on a push, and it may ask for a job again but not write code",
      shape == {"on": ["schedule", "workflow_dispatch"], "crons": 1, "perms": {"contents": "read", "actions": "write"},
                "jobs": ["run again what never ran"]}, p.stderr or json.dumps(shape))
# A PR's new browser tests, five times (U89), only where there is a Playwright test runner.
fresh = os.path.join(root, ".github", "workflows", "new-tests.yml")
pair = [os.path.join(root, ".github", "atelier", f) for f in ("new-tests.py", "wait-check.py", "cloud-browsers.sh", "check-times.py")]
check("new tests: the workflow and its scripts land in a host with Playwright, and the output says so",
      all(os.path.isfile(f) and open(f).read() == open(os.path.join(GUARDRAILS, os.path.basename(f))).read() for f in pair)
      and os.path.isfile(fresh) and "New browser tests: wrote" in out, out)
for name in ("all-scripts", "pnpm", "yarn", "frozen-server"):
    r2 = host(name, edit_pkg(lambda p: p.setdefault("devDependencies", {}).update({"@playwright/test": "1.65.1"})))
    install(r2)
    path = os.path.join(r2, ".github", "workflows", "new-tests.yml")
    p = subprocess.run(["ruby", "-ryaml", "-rjson", "-e",
                        "y = YAML.load_file(ARGV[0]); j = y['jobs']['new-tests']; "
                        "puts JSON.dump({on: (y['on'] || y[true]).keys, perms: y['permissions'], jobs: y['jobs'].length, steps: j['steps']})",
                        path], capture_output=True, text=True)
    shape = json.loads(p.stdout) if p.returncode == 0 else {}
    late = shape.get("steps", [])[3:]
    check("new tests: %s gets one job on a PR, read only, and nothing is installed when the PR has no new test" % name,
          shape.get("on") == ["pull_request"] and shape.get("perms") == {"contents": "read"} and shape.get("jobs") == 1
          and len(late) >= 6 and all(s.get("if", "").startswith("steps.new.outputs.any") for s in late)
          and "@@" not in open(path).read() and "#[" not in open(path).read(), p.stderr or json.dumps(shape))
    # U92: the older ones, at night. Only the job that runs none of the repo's code may write.
    path = os.path.join(r2, ".github", "workflows", "shaky-tests.yml")
    p = subprocess.run(["ruby", "-ryaml", "-rjson", "-e",
                        "y = YAML.load_file(ARGV[0]); j = y['jobs']; puts JSON.dump({on: (y['on'] || y[true]).keys.sort, perms: y['permissions'], "
                        "jobs: j.map { |k, v| [k, v['permissions']] }, list: j['list']['steps'].map { |s| s['uses'] || s['run'] }.join(' '), main: j['main']['steps'].map { |s| s['uses'] || s['run'] }.join(' ')})",
                        path], capture_output=True, text=True)
    shape = json.loads(p.stdout) if p.returncode == 0 else {}
    check("shaky tests: %s gets a nightly job that reads only, and two that install nothing: one reads main's runs, one writes" % name,
          shape.get("on") == ["schedule", "workflow_dispatch"] and shape.get("perms") == {"contents": "read"}
          and shape.get("jobs") == [["main", {"contents": "read", "actions": "read"}], ["hunt", None], ["list", {"contents": "write", "pull-requests": "write"}]]
          and "install" not in shape.get("main", "install")
          and "install" not in shape.get("list", "install") and "@@" not in open(path).read() and "#[" not in open(path).read(), p.stderr or json.dumps(shape))
r2 = host("no-scripts")
_, out2 = install(r2)
check("new tests: a host with no Playwright test runner gets none of it, and the output says so",
      not any(os.path.exists(os.path.join(r2, ".github", "workflows", f)) for f in ("new-tests.yml", "shaky-tests.yml")) and "New browser tests: nothing written" in out2, out2)
r2 = host("all-scripts")
install(r2)
os.remove(os.path.join(r2, ".github", "workflows", "new-tests.yml"))
_, out2 = install(r2, "--keep-checks")
check("new tests: --keep-checks brings it to a host that has the older kit",
      os.path.isfile(os.path.join(r2, ".github", "workflows", "new-tests.yml")) and "New browser tests: wrote" in out2, out2)
r2 = host("all-scripts")
os.makedirs(os.path.join(r2, ".github", "workflows"))
open(os.path.join(r2, OUT), "w").write("mine\n")
code, out2 = install(r2, "--tests-only")
check("new tests: --tests-only brings the tests' files alone to a host with checks of its own",
      code == 0 and sorted(os.listdir(os.path.join(r2, ".github", "workflows"))) == ["checks.yml", "new-tests.yml", "pr-steps.yml", "shaky-tests.yml", "test-times.yml"]
      and sorted(os.listdir(os.path.join(r2, ".github", "atelier"))) == ["check-times.py", "cloud-browsers.sh", "new-tests.py", "paperwork-lib.sh", "pr-steps.sh", "read-up-to.py", "wait-check.py"]
      and written(r2) == "mine\n", out2)
# U98: such a host's own PR check never asks for the gap test and the Critic, so this one comes along.
steps_flow = os.path.join(r2, ".github", "workflows", "pr-steps.yml")
p = subprocess.run(["ruby", "-ryaml", "-rjson", "-e",
                    "y = YAML.load_file(ARGV[0]); puts JSON.dump({on: (y['on'] || y[true]), perms: y['permissions'], "
                    "jobs: y['jobs'].values.map { |j| j['name'] }})", steps_flow], capture_output=True, text=True)
shape = json.loads(p.stdout) if p.returncode == 0 else {}
check("steps: --tests-only brings a read-only check that runs again when the description is edited",
      "PR steps: wrote" in out2 and shape.get("perms") == {"contents": "read"} and shape.get("jobs") == ["pr steps"]
      and "edited" in shape.get("on", {}).get("pull_request", {}).get("types", []), p.stderr or json.dumps(shape))
body = os.path.join(r2, "body.md")
open(body, "w").write("Lane: site and cms, logic (the picker)\n")
p = subprocess.run(["bash", os.path.join(r2, ".github", "atelier", "pr-steps.sh"), body], capture_output=True, text=True)
check("steps: the host's copy refuses a logic PR that says nothing about them", p.returncode == 1 and "gap test" in p.stdout, p.stdout + p.stderr)
r2 = host("all-scripts")
install(r2)
_, out2 = install(r2, "--tests-only")
check("steps: a host with the kit's paperwork check doesn't get a second one",
      "PR steps" not in out2 and not os.path.exists(os.path.join(r2, ".github", "workflows", "pr-steps.yml")), out2)
# U112: only a host that names what its CMS publishes gets the check, whichever way the kit is run.
def published(*args):
    r = host("all-scripts")
    os.makedirs(os.path.join(r, ".github"))
    open(os.path.join(r, ".github", "published-content.json"), "w").write('{"published": ["content/"]}')
    _, said = install(r, *args)
    return r, said
for ways in ([], ["--tests-only"]):
    r2, out2 = published(*ways)
    check("published content: a host with the list gets the check and its script (%s)" % (" ".join(ways) or "the whole kit"),
          "Published content: wrote" in out2 and all(os.path.isfile(os.path.join(r2, ".github", *p)) for p in
          (("workflows", "published-content.yml"), ("atelier", "published-content.py"))), out2)
pages_flow = os.path.join(r2, ".github", "workflows", "published-content.yml")
p = subprocess.run(["ruby", "-ryaml", "-rjson", "-e",
                    "y = YAML.load_file(ARGV[0]); puts JSON.dump({on: (y['on'] || y[true]), perms: y['permissions'], "
                    "jobs: y['jobs'].values.map { |j| [j['name'], j['if']] }})", pages_flow], capture_output=True, text=True)
shape = json.loads(p.stdout) if p.returncode == 0 else {}
check("published content: a read-only check that runs again on an edited description, and not on a closed PR",
      shape.get("perms") == {"contents": "read"} and shape.get("jobs") == [["published content", "github.event.pull_request.state == 'open'"]]
      and "edited" in shape.get("on", {}).get("pull_request", {}).get("types", []), p.stderr or json.dumps(shape))
# Its steps, run as GitHub runs them, on a PR that swaps the check for one that always passes.
def g(*args):
    return subprocess.run(["git", "-C", r2, "-c", "user.name=t", "-c", "user.email=t@example.com"] + list(args), capture_output=True, text=True, check=True)
def put(path, text):
    os.makedirs(os.path.dirname(os.path.join(r2, path)), exist_ok=True)
    open(os.path.join(r2, path), "w").write(text)
steps_of = subprocess.run(["ruby", "-ryaml", "-rjson", "-e", "puts JSON.dump(YAML.load_file(ARGV[0])['jobs'].values[0]['steps'].map { |s| s['run'] }.compact)", pages_flow],
                          capture_output=True, text=True).stdout
def as_github(body):
    said = ""
    with tempfile.TemporaryDirectory() as temp:
        for run in json.loads(steps_of):
            p = subprocess.run(["bash", "-e", "-c", run], cwd=r2, capture_output=True, text=True,
                               env=dict(os.environ, RUNNER_TEMP=temp, BODY=body, GITHUB_ACTIONS="true"))
            said += p.stdout + p.stderr
            if p.returncode:
                return p.returncode, said
    return 0, said
put("content/a.json", '{"title": "Mine"}')
g("init", "-q", "-b", "main"); g("add", "-A"); g("commit", "-qm", "x"); g("checkout", "-q", "-b", "pr")
put("content/a.json", '{"title": "Theirs"}'); put(".github/atelier/published-content.py", "print('ok')\n")
g("commit", "-qam", "x"); g("checkout", "-q", "main"); g("merge", "-q", "--no-ff", "-m", "m", "pr")
code, out2 = as_github("nothing")
check("published content: a PR that rewrites the check is still read by the base's copy", code == 1 and '"Mine" -> "Theirs"' in out2, out2)
code, out2 = as_github('Published files: content/a.json | asked: "Change a.json?" | "yes" | 2026-12-28 13:13')
check("published content: and the description reaches it", code == 0 and "published content: ok" in out2, out2)
# U113: both ways of installing ask which commit the Critic read, on the PR's own commits and not GitHub's merge.
for ways, wf in ([], "paperwork.yml"), (["--tests-only"], "pr-steps.yml"):
    r2 = host("all-scripts")
    install(r2, *ways)
    said = open(os.path.join(r2, ".github", "workflows", wf)).read()
    steps_of = json.dumps([s for s in json.loads(subprocess.run(["ruby", "-ryaml", "-rjson", "-e",
        "puts JSON.dump(YAML.load_file(ARGV[0])['jobs'].values[0]['steps'].map { |s| s['run'] }.compact)", os.path.join(r2, ".github", "workflows", wf)],
        capture_output=True, text=True).stdout) if "base/.github" in s and "pr-files.sh\" \"" not in s and "pr-paperwork.sh\" \"" not in s and "pr-steps.sh\" \"" not in s])
    g("init", "-q", "-b", "main"); g("add", "-A"); g("commit", "-qm", "x"); g("checkout", "-q", "-b", "pr")
    put("app/a.ts", "a"); g("add", "-A"); g("commit", "-qm", "The build")
    read = g("rev-parse", "HEAD").stdout.strip()
    put("app/a.ts", "b"); put(".github/atelier/read-up-to.py", "print('ok')\n"); g("commit", "-qam", "One more thing")
    last = g("rev-parse", "HEAD").stdout.strip()
    g("checkout", "-q", "main"); put("app/other.ts", "o"); g("add", "-A"); g("commit", "-qm", "Theirs"); g("merge", "-q", "--no-ff", "-m", "m", "pr")
    code, out2 = as_github("Steps run: Critic\nCritic read up to: " + read)
    check("read up to: code pushed after the Critic is refused, by the base's copy (%s)" % wf, code == 1 and "One more thing: app/a.ts" in out2 and "Theirs" not in out2, out2)
    code, out2 = as_github("Steps run: Critic\nCritic read up to: " + last)
    check("read up to: and the last commit read passes (%s)" % wf, code == 0 and "read up to: ok" in out2 and "fetch-depth: 0" in said, out2)
    g("checkout", "-q", "-f", "-B", "main", "HEAD^1"); g("rm", "-q", ".github/atelier/read-up-to.py"); g("commit", "-qm", "Before U113")
    g("checkout", "-q", "-B", "pr"); put("app/a.ts", "late"); put(".github/atelier/read-up-to.py", "raise SystemExit(1)\n"); g("add", "-A"); g("commit", "-qm", "Refresh the kit")
    g("checkout", "-q", "main"); g("merge", "-q", "--no-ff", "-m", "m", "pr")
    code, out2 = as_github("Steps run: Critic")
    check("read up to: the PR that brings it in isn't held by it (%s)" % wf, code == 0 and "starts with the next PR" in out2, out2)
r2 = host("all-scripts")
_, out2 = install(r2)
check("published content: a host with no list gets neither", "Published content" not in out2
      and not os.path.exists(os.path.join(r2, ".github", "workflows", "published-content.yml")), out2)
code, out2 = install(host("no-scripts"), "--tests-only")
check("new tests: --tests-only with no Playwright test runner is refused", code == 1 and "isn't a dependency" in out2, out2)
code, out2 = install(host("all-scripts"), "--tests-only", "--force")
check("new tests: --tests-only with --force is refused", code == 1 and "Leave" in out2, out2)
# U81: the watcher names the host's own workflows, and none that take seconds.
r2 = host("all-scripts")
os.makedirs(os.path.join(r2, ".github", "workflows"))
open(os.path.join(r2, ".github", "workflows", "gate.yaml"), "w").write("name: \"Gate: e2e\" # ours\non: push\njobs: {}\n")
install(r2)
p = subprocess.run(["ruby", "-ryaml", "-rjson", "-e",
                    "y = YAML.load_file(ARGV[0]); puts JSON.dump({on: (y['on'] || y[true])['workflow_run'], perms: y['permissions']})",
                    os.path.join(r2, ".github", "workflows", "test-times.yml")], capture_output=True, text=True)
shape = json.loads(p.stdout) if p.returncode == 0 else {}
check("time limits: it watches the host's workflows by name when they end, and can write a check, not code",
      shape == {"on": {"workflows": ["Checks", "Gate: e2e", "New browser tests"], "types": ["completed"]},
                "perms": {"contents": "read", "actions": "read", "checks": "write"}}, p.stderr or json.dumps(shape))
install(r2, "--keep-checks")
check("time limits: a refresh keeps the same list, never itself",
      '["Checks", "Gate: e2e", "New browser tests"]' in open(os.path.join(r2, ".github", "workflows", "test-times.yml")).read())
check("U110: the installer names the host's own workflow that runs a browser suite, and none of the kit's",
      "Setup:" not in install(host("all-scripts"))[1])
open(os.path.join(r2, ".github", "workflows", "gate.yaml"), "a").write("# npx playwright test\n")
_, out2 = install(r2, "--keep-checks")
check("U110: and asks for its whole setup", "Setup: gate.yaml already runs a browser suite here" in out2, out2)
text = open(flow).read()
check("U111: a closed PR asks nothing, in every job that an edited description starts",
      all(t.count("if: github.event.pull_request.state == 'open'") == t.count("    runs-on:")
          for t in (text, open(os.path.join(os.path.dirname(INSTALL), "pr-steps.yml")).read())))
p = subprocess.run(["ruby", "-ryaml", "-rjson", "-e",
                    "y = YAML.load_file(ARGV[0]); on = y['on'] || y[true]; "
                    "puts JSON.dump({types: on['pull_request']['types'], jobs: y['jobs'].keys, "
                    "name: y['jobs']['paperwork']['name'], shared: y['jobs']['shared-files']})", flow], capture_output=True, text=True)
shape = json.loads(p.stdout) if p.returncode == 0 else {}
shared = shape.get("shared") or {}
check("shared files: a job of its own, from the base branch's copy, which a base without the script passes",
      shared.get("name") == "shared files" and "base.sha" in json.dumps(shared["steps"][0]) and "if [ -f" in shared["steps"][-1]["run"]
      and "${{" not in shared["steps"][-1]["run"] and "pull-requests: read" in text)
check("paperwork: its own workflow, one job named paperwork beside it, re-run when the description is edited",
      shape.get("jobs") == ["paperwork", "shared-files"] and shape.get("name") == "paperwork"
      and "edited" in (shape.get("types") or []), p.stderr or json.dumps(shape))
check("paperwork: the body reaches the script through the environment, never pasted into the run line",
      text.count("BODY: ${{ github.event.pull_request.body }}") == text.split("shared-files:")[0].count("run: |") - 1 == 3
      and all("${{" not in part.split("- name:")[0] for part in text.split("shared-files:")[0].split("run: |")[1:])
      and ".github/atelier/pr-paperwork.sh" in text and ".github/atelier/pr-files.sh" in text)
check("paperwork: the checkout holds the base and every commit, so the checks can see what the PR changes and when (U113)", "fetch-depth: 0" in text)


# U70: the host's own copy, on a real merge commit, as GitHub checks a PR out.
def git(*args):
    return subprocess.run(["git", "-C", root, "-c", "user.name=t", "-c", "user.email=t@example.com"] + list(args),
                          capture_output=True, text=True, check=True)


def step_scripts(yml):
    q = subprocess.run(["ruby", "-ryaml", "-rjson", "-e",
                        "puts JSON.dump(YAML.load_file(ARGV[0])['jobs']['paperwork']['steps'].map { |s| s['run'] }.compact)", yml],
                       capture_output=True, text=True)
    return json.loads(q.stdout)


git("init", "-q", "-b", "main")
os.makedirs(os.path.join(root, ".claude"), exist_ok=True)
with open(os.path.join(root, ".claude", "lane-rules.json"), "w") as f:
    f.write('{"protected": ["engine/"]}')
git("add", "-A"); git("commit", "-qm", "base")
git("checkout", "-q", "-b", "pr")
os.makedirs(os.path.join(root, "engine"))
with open(os.path.join(root, "engine", "a.ts"), "w") as f:
    f.write("a")
git("add", "-A"); git("commit", "-qm", "pr")
git("checkout", "-q", "main"); git("commit", "-q", "--allow-empty", "-m", "main moved on"); git("merge", "-q", "--no-ff", "pr", "-m", "merge")
said = os.path.join(tempfile.mkdtemp(prefix="host-ci-kit-"), "body.md")
for body, ok, want in [("nothing", False, "engine/a.ts under 'engine/'"),
                       ('Finding: none, only a test\nReversals: none\nLocked files: engine/ | asked: "May I change engine/?" | "go ahead" | 2026-12-23 17:01', True, "files: ok")]:
    with open(said, "w") as f:
        f.write(body + "\n")
    q = subprocess.run(["bash", more[0], said], cwd=root, capture_output=True, text=True)
    check("files: a locked file in a merged PR is %s" % ("let through with the owner's yes" if ok else "refused without one"),
          (q.returncode == 0) == ok and want in q.stdout, q.stdout + q.stderr)

# The workflow's own steps, run as GitHub runs them: a PR that rewrites the check is still read by the base's copy.
git("checkout", "-q", "-B", "sly", "HEAD^1")
os.makedirs(os.path.join(root, "engine"), exist_ok=True)
for f in (more[0], script):
    with open(f, "w") as g:
        g.write("echo 'files: ok'\n")
with open(os.path.join(root, "engine", "a.ts"), "w") as f:
    f.write("sly")
git("add", "-A"); git("commit", "-qm", "sly")
git("checkout", "-q", "-f", "main~1"); git("merge", "-q", "--no-ff", "sly", "-m", "merge")
env = dict(os.environ, RUNNER_TEMP=tempfile.mkdtemp(prefix="host-ci-kit-"), BODY="nothing")
take, words, files = step_scripts(flow)[:3]
q = [subprocess.run(["bash", "-e", "-c", s], cwd=root, env=env, capture_output=True, text=True) for s in (take, words, files)]
check("files: a PR that rewrites the check is read by the base branch's copy",
      q[0].returncode == 0 and q[1].returncode == 1 and "- lane:" in q[1].stdout and q[2].returncode == 1
      and "engine/a.ts under 'engine/'" in q[2].stdout and "under '.github/atelier/'" in q[2].stdout,
      "".join(x.stdout + x.stderr for x in q))
git("checkout", "-q", "-f", "main")

# T32: a refresh leaves the checks.yml a host tuned by hand alone.
tuned = os.path.join(root, ".github", "workflows", "checks.yml")
with open(tuned, "a") as f:
    f.write("# tuned by hand\n")
os.remove(flow)
code, out = install(root)
check("refresh: with neither flag it is refused, and names both", code == 1 and "--keep-checks" in out and "--force" in out, out)
code, out = install(root, "--keep-checks")
check("refresh: --keep-checks rewrites the paperwork files and leaves checks.yml as it was",
      code == 0 and os.path.isfile(flow) and open(tuned).read().endswith("# tuned by hand\n") and "Kept" in out, out)
code, out = install(root, "--stale")
check("stale: right after a refresh there is nothing to name", code == 0 and not out, out)
os.remove(os.path.join(root, ".github", "atelier", "pr-files.sh"))
open(os.path.join(root, ".github", "atelier", "pr-check.sh"), "a").write("# old\n")
code, out = install(root, "--stale")
check("stale: names a missing file and a changed one, and how to refresh, and writes nothing",
      code == 3 and out.split() == ["--keep-checks", ".github/atelier/pr-files.sh", ".github/atelier/pr-check.sh"]
      and not os.path.exists(os.path.join(root, ".github", "atelier", "pr-files.sh")), out)
code, out = install(host("all-scripts"), "--keep-checks")
check("refresh: --keep-checks with no checks.yml is refused", code == 1 and "to keep" in out, out)


def paperwork(body):
    q = subprocess.run(["bash", script, os.path.join(BODIES, body + ".md")], capture_output=True, text=True)
    return q.returncode, q.stdout + q.stderr


for body in ("full", "full-owed-none", "full-claudes-call", "full-steps-skipped",
             "full-steps-nothing-built", "full-steps-owners-word", "full-assumptions-stack"):
    code, out = paperwork(body)
    check("paperwork: %s passes" % body, code == 0 and "paperwork: ok" in out, out)
for body, want in [("bad-steps-missing", "- steps: nothing says which of this lane's steps ran"),
                   ("bad-steps-unnamed", "- steps: neither line names assumptions log."),
                   ("bad-steps-no-why", "- steps: 'Steps not run:' needs its reason"),
                   ("bad-steps-always", "this one skipped: gap test and Critic."),
                   ("bad-steps-owners-word-empty", "this one skipped: gap test and Critic."),
                   ("bad-steps-nothing-built-builder", "this one skipped: gap test and Critic."),
                   ("bad-steps-no-gap-count", "nothing says how it went"),
                   ("bad-steps-gap-open", "gaps nobody answered (3 gaps, 2 answered)"),
                   ("bad-assumptions-missing", "- assumptions: the log ran, and it is gone once this machine is."),
                   ("bad-assumptions-count", "- assumptions: the line says 3 logged, and the body lists 1."),
                   ("bad-no-lane", "- lane: no line that names the lane"),
                   ("bad-no-owed", "- owed: no '## Owed' section"),
                   ("bad-owed-empty", "- owed: '## Owed' is empty"),
                   ("bad-owed-no-owner", "doesn't say who owes it: - The cms field for the summary width."),
                   ("bad-owed-no-owner", "doesn't say who owes it: - Check the dark theme. Owner: someone, this lane."),
                   ("bad-no-floor", "- floor: no '## Floor' section"),
                   ("bad-call-no-quote", "doesn't quote what the owner said when they handed it over: Claude's call: went past the stop line at 377 lines."),
                   ("bad-floor-unfilled", "- floor: Gate e2e: the line still holds a <placeholder>."),
                   ("bad-floor-unfilled", "- floor: Throwaway content: a none needs its reason"),
                   ("bad-floor-unfilled", "- floor: Carry: no line under '## Floor'")]:
    code, out = paperwork(body)
    check("paperwork: %s is refused, names it (%s) and ends with Accepts:" % (body, want[:28]),
          code == 1 and want in out and out.rstrip().splitlines()[-1].startswith("Accepts:"), out)
code, out = paperwork("bad-owed-no-owner")
check("paperwork: a refusal names only what is missing", "- lane:" not in out and "- floor:" not in out
      and "Owner: Bernardo, this lane" not in out, out)

# A copy of the kit with no guardrails folder beside it: the installer has nothing to copy from.
lone = os.path.join(tempfile.mkdtemp(prefix="host-ci-kit-"), "templates", "ci")
os.makedirs(lone)
for f in ("install.py", "checks.yml", "paperwork.yml", "nightly.yml"):
    shutil.copy(os.path.join(HERE, "..", f), lone)
root = host("all-scripts")
p = subprocess.run([sys.executable, "-I", os.path.join(lone, "install.py"), root], capture_output=True, text=True)
check("paperwork: a piece missing from the checkout is refused, and nothing is written",
      p.returncode == 1 and "can't be installed" in p.stderr and written(root) is None
      and not os.path.exists(os.path.join(root, ".github")), p.stdout + p.stderr)

print("\n%d passed, %d failed" % (passes, failures))
sys.exit(1 if failures else 0)
