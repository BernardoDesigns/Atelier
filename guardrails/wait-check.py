#!/usr/bin/env python3
"""Do the tests a PR changes wait for the wrong thing? (U87, U90)

    python3 -I -B wait-check.py [<base>]          the test files the PR adds or changes
    python3 -I -B wait-check.py --files <file>... these ones

Two waits made Canon's checks slow or shaky, and this warns about both:

1. "networkidle" inside a loop (U87). It waits for half a second of silence every time round, so one
   test over every story took 882 of the 1,545 test seconds in its half of the suite. Outside a loop it is left alone.
   Silence misses what comes late, too: of 33 stories that called out half a second after drawing, it caught none,
   and winding the page's clock forward five seconds caught all 33 (Canon PR 153).
2. A unit test that waits in real time (U90): a promise around setTimeout, or a sleep. All four of Canon's
   shaky unit runs were about how long something takes. A file that uses a fake clock is left alone.

A warning only: exit 0 whatever it finds. Exit 2: usage, or it can't tell what the PR changes.
<base> can be left out on a merge commit, where it is HEAD^1.
What it can't see: a wait inside a helper that the loop calls, and a clock faked in a setup file.
Tests: bash guardrails/tests/wait-check.sh.
"""
import re
import subprocess
import sys

TEST = re.compile(r"\.(?:spec|test|e2e)\.[cm]?[jt]sx?$")
LOOP = re.compile(r"(?:\b(?:for|while)\s*(?:await\s*)?\(.*\)|\bdo|\.(?:forEach|map|each)\s*\(.*=>|\.(?:forEach|map|each)\s*\(.*function.*\))\s*$", re.S)
FAKE = re.compile(r"\buseFakeTimers\b|\bmock\.timers\b|\bfakeTimers\b|\binstall\(\s*\{[^}]*now|mock\(\s*[\"'](?:node:)?timers/promises")
IDLE = "never waits for silence: wait for the thing itself, such as the story being drawn and its own steps being done. If the test looks for something late, then wind the page's clock forward: page.clock.install() before any other script, page.clock.runFor(5000) after"


def blank(code, only=""):
    """The code with comments and strings spaced out, so a brace or a word in one counts for nothing.
    only="/" spaces out the comments alone."""
    out = re.compile(r"//[^\n]*|/\*.*?\*/|\"(?:\\.|[^\"\\\n])*\"|'(?:\\.|[^'\\\n])*'|`(?:\\.|[^`\\])*`", re.S)
    return out.sub(lambda m: re.sub(r"[^\n]", " ", m.group(0)) if m.group(0).startswith(only) else m.group(0), code)


def in_loop(bare, at):
    """Is this spot inside the body of a loop?"""
    depth, i = 0, at
    while i > 0:
        i -= 1
        if bare[i] == "}":
            depth += 1
        elif bare[i] == "{":
            if depth:
                depth -= 1
            else:
                start = max(bare.rfind(c, 0, i) for c in ";}")
                head = bare[start + 1:i]
                # A classic for loop has ";" inside its brackets: take the whole bracket.
                if head.count(")") > head.count("("):
                    level, j = 0, i
                    while j > 0:
                        j -= 1
                        level += (bare[j] == ")") - (bare[j] == "(")
                        if level == 0 and bare[j] == "(":
                            break
                    head = bare[max(0, j - 12):i]
                if LOOP.search(head):
                    return True
    return False


def line_of(code, at):
    return code.count("\n", 0, at) + 1


def waits(code):
    """[(line, what is wrong)] in one test file."""
    bare, code, found = blank(code), blank(code, "/"), []
    for m in re.finditer(r"[\"'`]networkidle[\"'`]", code):
        if bare[m.start()] == " " and code[:m.start()].rstrip().endswith(("(", ":", ",")) and in_loop(bare, m.start()):
            found.append((line_of(code, m.start()), "waits for a quiet network inside a loop. A loop " + IDLE))
    if "@playwright/test" in code or "playwright" in code.split("\n\n")[0] or FAKE.search(code):
        return found
    promise = re.compile(r"new Promise\b[^;]{0,200}?\bsetTimeout\(", re.S)
    for m in promise.finditer(bare):
        level, i, last = 1, m.end(), m.end()
        while i < len(bare) and level:
            level += (bare[i] in "([{") - (bare[i] in ")]}")
            if bare[i] == "," and level == 1:
                last = i + 1
            i += 1
        delay = bare[last:i - 1].strip() if last != m.end() else "0"
        if not re.fullmatch(r"0*", delay):
            found.append((line_of(code, m.start()), "waits %s in real time. Use a fake clock and move it by hand, or wait for the thing itself"
                          % (delay + " ms" if delay.isdigit() else "`%s`" % delay)))
    for m in re.finditer(r"\bawait\s+(?:sleep|delay|setTimeout)\(\s*(?!0\s*\))[^)\s]", bare):
        found.append((line_of(code, m.start()), "sleeps in real time. Use a fake clock and move it by hand, or wait for the thing itself"))
    return sorted(found)


def main(argv):
    if argv[:1] == ["--files"] and len(argv) > 1:
        files = argv[1:]
    elif len(argv) <= 1 and not (argv and argv[0].startswith("-")):
        spec = [argv[0] + "...HEAD"] if argv else ["HEAD^1", "HEAD"]
        merge = argv or subprocess.run(["git", "rev-parse", "-q", "--verify", "HEAD^2"], capture_output=True).returncode == 0
        p = subprocess.run(["git", "diff", "--name-only", "-z", "--diff-filter=AMR", *spec], capture_output=True, text=True)
        if p.returncode or not merge:
            print("wait-check: it can't tell what this PR changes.\nAccepts: a merge commit, or wait-check.py <base>, such as origin/main, after fetching it.", file=sys.stderr)
            return 2
        files = [f for f in p.stdout.split("\0") if TEST.search(f)]
    else:
        print("wait-check: it takes one base, or --files and the files.\nAccepts: wait-check.py [<base>], or wait-check.py --files <file>...", file=sys.stderr)
        return 2
    n = 0
    for f in files:
        try:
            with open(f, encoding="utf-8") as fh:
                code = fh.read()
        except (OSError, UnicodeDecodeError):
            print("wait-check: couldn't read %s" % f)
            continue
        for line, what in waits(code):
            n += 1
            print("::warning file=%s,line=%d::wait-check: %s:%d %s." % (f, line, f, line, what))
    print("wait-check: %d warning%s in %d test file%s" % (n, "" if n == 1 else "s", len(files), "" if len(files) == 1 else "s"))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
