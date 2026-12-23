"""Tests for check.py: each planted fault has to fail, and what is allowed has to pass."""

import json
import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
fails = total = 0
ITEM = "\n### C1\nKeep the return on the list.\nSource: plan\nCheck: Is it there?\nStatus: approved\n"


def run(root, *args):
    r = subprocess.run([sys.executable, "-I", "-B", os.path.join(HERE, "check.py"), "--root", root, *args], capture_output=True, text=True)
    return r.returncode, r.stdout + r.stderr


def put(root, path, text):
    os.makedirs(os.path.dirname(os.path.join(root, path)) or root, exist_ok=True)
    with open(os.path.join(root, path), "w", encoding="utf-8") as f:
        f.write(text)


def budget(root, change=None):
    with open(os.path.join(root, "tests/agent-files/budget.json"), encoding="utf-8") as f:
        b = json.load(f)
    if change:
        change(b)
        put(root, "tests/agent-files/budget.json", json.dumps(b))
    return b


def git(root, *args):
    subprocess.run(["git", "-C", root, "-c", "user.name=t", "-c", "user.email=t@t", *args], check=True, capture_output=True)


def case(name, code, text, edit=lambda r: None, *args):
    global fails, total
    total += 1
    with tempfile.TemporaryDirectory() as root:
        put(root, "agents/clerk.md", "# Clerk\n\nTake the return.\n")
        put(root, "conventions.md", "# Conventions\n" + ITEM)
        put(root, "failures.md", "# Failures\n\n- `failures/desk.md`: the desk (9)\n\n- F1 Lost return | desk | approved\n")
        put(root, "failures/desk.md", "# Desk\n" + ITEM.replace("C1", "F1"))
        put(root, "tests/agent-files/budget.json", '{"ceilings": {}, "raises": []}')
        run(root, "--write")
        git(root, "init", "-q", "-b", "main")
        git(root, "add", "-A")
        git(root, "commit", "-qm", "base")
        edit(root)
        git(root, "add", "-A")
        git(root, "commit", "-qm", "change", "--allow-empty")
        got, out = run(root, *args)
        ok = got == code and text in out and (code == 0 or "Accepts: " in out)
        print(("PASS " if ok else "FAIL ") + name + ("" if ok else ": exit %d: %s" % (got, out)))
        fails += not ok


def clerk(extra):
    return lambda r: put(r, "agents/clerk.md", "# Clerk\n\nTake the return.\n" + extra)


def cap(n, **row):
    def edit(r):
        clerk("x" * 20)(r)
        budget(r, lambda b: (b["ceilings"].update({"agents/clerk.md": n}), b["raises"].extend([row] if row else [])))
    return edit


case("today's files pass", 0, "4 within budget")
case("a file one byte over its ceiling fails", 1, "agents/clerk.md: 27 bytes, and the ceiling is 26", clerk("x"))
case("--write never raises a ceiling", 1, "the ceiling is 26", clerk("x"), "--write")
case("a raised ceiling with nobody's yes fails", 1, "its ceiling went up from 26 to 46", cap(46))
case("a raise with the owner's words passes", 0, "within budget", cap(46, file="agents/clerk.md", to=46, words="yes, it needs the room", when="2026-12-24 09:10"))
case("a raise with a placeholder for words fails", 1, "went up", cap(46, file="agents/clerk.md", to=46, words="<the owner's words>", when="2026-12-24 09:10"))
case("a yes for another number doesn't count", 1, "went up", cap(60, file="agents/clerk.md", to=46, words="yes", when="2026-12-24 09:10"))
case("a new file with no ceiling fails", 1, "commands/new.md: new, with no ceiling yet", lambda r: put(r, "commands/new.md", "hi\n"))
case("--write gives a new file its own size", 0, "5 within budget", lambda r: put(r, "commands/new.md", "hi\n"), "--write")
case("a ceiling for a file that is gone fails", 1, "is not there", lambda r: os.remove(os.path.join(r, "agents/clerk.md")))
case("a kept lesson of the usual size passes", 0, "within budget",
     lambda r: (put(r, "conventions.md", "# Conventions\n" + ITEM + ITEM.replace("C1", "C2")),
                put(r, "failures.md", "# Failures\n\n- `failures/desk.md`: the desk (10)\n\n- F1 Lost return | desk | approved\n- F2 Late return | desk | approved\n")))
case("a lesson longer than any before fails", 1, "conventions.md: its longest item is", lambda r: put(r, "conventions.md", "# Conventions\n" + ITEM + ITEM.replace("list", "list, " + "and so on " * 9)))
case("a ledger's own text can't grow", 1, "conventions.md: the text around its items is", lambda r: put(r, "conventions.md", "# Conventions, and more\n" + ITEM))


def loud(text):
    return lambda r: put(r, "agents/clerk.md", text)


case("a shouted word fails, with its line", 1, "agents/clerk.md:2: NEVER is shouted", loud("\nNEVER lose it\n"))
case("DO NOT is one shout", 1, "DO NOT is shouted", loud("DO NOT lose it\n"))
case("backticks, quotes and code blocks may shout", 0, "nothing shouted", loud('`MUST` "NOT"\n```\nONLY\n```\n'))
case("a shout after a code block still counts", 1, ":4: ONLY", loud("```\nx\n```\nONLY\n"))
case("an acronym and a word inside another are fine", 0, "nothing shouted", loud("A PR, NOTE, SPEC\n"))

print("%d passed, %d failed" % (total - fails, fails))
sys.exit(1 if fails else 0)
