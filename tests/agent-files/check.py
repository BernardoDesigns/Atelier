"""Size ceilings and a shouting lint for every file an agent or command loads (U65).

    python3 -I -B tests/agent-files/check.py [--root <repo>]           check
    python3 -I -B tests/agent-files/check.py [--root <repo>] --write   lower ceilings to today's size, add new files

budget.json holds one ceiling per file, in bytes. A file over its ceiling fails. A trim lowers the
ceiling in the same change, so it only goes down, and --write never raises one. Raising needs the
owner's yes, named in the PR and kept in budget.json under "raises":
    {"file": "agents/critic.md", "to": 31000, "words": "<the owner's words>", "when": "<yyyy-mm-dd hh:mm>"}

The rule and trap ledgers grow by one item with every lesson the owner keeps, and that yes was already
given. So they have two ceilings: "around", everything that is not an item, and "item", the longest one.

The lint names a shouted word outside backticks, code blocks and quotes. Saying why works better
than saying it louder. Acronyms are not on the list.

Exit 0: all within budget and nothing shouted. Exit 1: one line per problem, with an "Accepts:" line.
"""

import glob
import json
import os
import re
import subprocess
import sys

LOADED = ["agents/*.md", "disciplines/*.md", "commands/*.md", "skills/*/SKILL.md", "global/CLAUDE.md",
          "conventions.md", "failures.md", "failures/*.md"]
LEDGER = re.compile(r"(conventions|failures|failures/[^/]+)\.md")
BUDGET = "tests/agent-files/budget.json"
SHOUT = re.compile(r"\b(DO NOT|MUST|NEVER|ALWAYS|CRITICAL|IMPORTANT|REQUIRED|ONLY|INSTEAD|BEFORE|NOT)\b")
QUOTED = re.compile(r"(`+).+?\1|\"[^\"]*\"|“[^”]*”")


def loaded(root):
    return sorted({os.path.relpath(p, root) for g in LOADED for p in glob.glob(os.path.join(root, g))})


def size(path, text):
    """A number of bytes, or for a ledger {"around": n, "item": n}."""
    if not LEDGER.fullmatch(path):
        return len(text.encode())
    if path == "failures.md":
        items = re.findall(r"^- F\d+ .*\n?", text, flags=re.M)
    else:
        items = re.findall(r"^### [A-Z]+\d+\n(?:(?!#{2,3} ).*\n?)*", text, flags=re.M)
    around = text
    for item in items:
        around = around.replace(item, "", 1)
    # A count such as "(9)" may gain a digit.
    return {"around": len(re.sub(r"\d+", "0", around).encode()),
            "item": max([len(i.strip().encode()) for i in items] or [0])}


def over(now, cap):
    """What is over the ceiling, in words, or nothing."""
    if isinstance(now, dict) != isinstance(cap, dict):
        return "its ceiling is written for another kind of file"
    if isinstance(now, dict):
        named = {"around": "the text around its items", "item": "its longest item"}
        return ", ".join("%s is %d bytes and the ceiling is %d" % (named[k], now[k], cap[k]) for k in now if now[k] > cap[k])
    return "%d bytes, and the ceiling is %d" % (now, cap) if now > cap else ""


def shouted(text):
    """[(line number, word)] outside backticks, code blocks and quotes."""
    found, fence = [], None
    for n, line in enumerate(text.splitlines(), 1):
        mark = re.match(r"\s*(```+|~~~+)", line)
        if mark and (fence is None or line.strip().startswith(fence)):
            fence = mark.group(1) if fence is None else None
            continue
        if fence is None and not line.lstrip().startswith(">"):
            found += [(n, m.group(1)) for m in SHOUT.finditer(QUOTED.sub("", line))]
    return found


def base_budget(root):
    """budget.json where this branch left main, or None when there was none or git can't say."""
    def git(*a):
        r = subprocess.run(["git", "-C", root, *a], capture_output=True, text=True)
        return r.stdout.strip() if r.returncode == 0 else None
    head = git("rev-parse", "HEAD")
    base = git("merge-base", "origin/main", "HEAD")
    if base in (None, head):  # on main itself, or CI's shallow merge commit: its first parent is the base
        base = git("rev-parse", "HEAD^1")
    text = git("show", "%s:%s" % (base, BUDGET)) if base else None
    return json.loads(text) if text else None


def raised(budget, was):
    """Ceilings that went up, or went away, with no owner's yes for that number."""
    problems = []
    yes = {(r.get("file"), json.dumps(r.get("to"), sort_keys=True)) for r in budget.get("raises", [])
           if re.search(r"[^\W\d_]", re.sub(r"<[^>]*>", "", str(r.get("words", "")))) and re.fullmatch(r"\d{4}-\d\d-\d\d \d\d:\d\d", str(r.get("when")))}
    for path, cap in was["ceilings"].items():
        now = budget["ceilings"].get(path)
        if now is not None and over(now, cap) and (path, json.dumps(now, sort_keys=True)) not in yes:
            problems.append("%s: its ceiling went up from %s to %s, and nobody said yes to it" % (path, json.dumps(cap), json.dumps(now)))
    return problems


def check(root):
    with open(os.path.join(root, BUDGET), encoding="utf-8") as f:
        budget = json.load(f)
    problems, files = [], loaded(root)
    for path in files:
        with open(os.path.join(root, path), encoding="utf-8") as f:
            text = f.read()
        cap, now = budget["ceilings"].get(path), size(path, text)
        if cap is None:
            problems.append("%s: new, with no ceiling yet" % path)
        elif over(now, cap):
            problems.append("%s: %s" % (path, over(now, cap)))
        problems += ["%s:%d: %s is shouted" % (path, n, word) for n, word in shouted(text)]
    problems += ["%s: has a ceiling and is not there" % p for p in budget["ceilings"] if p not in files]
    was = base_budget(root)
    return problems + (raised(budget, was) if was else []), files


def write(root):
    path = os.path.join(root, BUDGET)
    budget = {"ceilings": {}, "raises": []}
    if os.path.exists(path):
        with open(path, encoding="utf-8") as f:
            budget = json.load(f)
    old, new = budget["ceilings"], {}
    for p in loaded(root):
        with open(os.path.join(root, p), encoding="utf-8") as f:
            now = size(p, f.read())
        cap = old.get(p, now)
        new[p] = {k: min(now[k], cap[k]) for k in now} if isinstance(now, dict) else min(now, cap)
    budget["ceilings"] = new
    with open(path, "w", encoding="utf-8") as f:
        f.write(json.dumps(budget, indent=2, ensure_ascii=False) + "\n")


def main(argv):
    root = os.path.abspath(argv[argv.index("--root") + 1]) if "--root" in argv else os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
    if "--write" in argv:
        write(root)
    problems, files = check(root)
    for p in problems:
        print("FAIL " + p)
    if problems:
        print("Accepts: each file at or under its ceiling in %s, with no shouted word. Cut the file, or move what only "
              "some builds need into a file those builds read. A trim, a new file and a removed one: run check.sh --write. A "
              "raise needs the owner's yes, as a row under \"raises\" and a line in the PR. A shouted word: say it plainly, and "
              "say why." % BUDGET)
        return 1
    print("PASS agent files: %d within budget, nothing shouted" % len(files))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
