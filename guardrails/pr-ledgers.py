#!/usr/bin/env python3
"""Does a PR leave what it owes in the repo's own lists? (U82, U83, U85, U95, U100, U105)

    python3 -I -B pr-ledgers.py <file with the PR body> <base commit>     run from the host repo's root
    python3 -I -B pr-ledgers.py --twice <findings file>    the tests written down twice and not left, a line each

Wrap-up notes kept by habit went quiet: no Canon PR from 121 to 152 left a finding. So they are files in
the host's repo, and this reads them on every PR, whoever opened it:

  docs/atelier-findings/     a file per pull request, with ## Findings and ## Reversals (U116)
  docs/atelier-findings.md   the older findings and reversals, which still count, and ## Known failures
  docs/atelier-try-it.md     what a person has to try by hand (docs/eyeball-list.md counts too)
  docs/atelier-status*.md    ## Owed, what Claude still has to do

1. "Finding:" is in the body. It says "none, <reason>", or its words are in a findings file.
2. "Reversals: none" is in the body, or a ## Reversals table whose rows are in a findings file.
3. An Owed line that hands a person a check (a real phone, by ear, Safari, by hand) comes with a new
   line in the try-it list.
4. A failing test explained away ("fails only in this container") is written down once, under
   ## Known failures. From the second PR on it is fixed first, or the owner's words say to leave it:
     - <test file> <its name> | <yyyy-mm-dd> <run or PR> | <yyyy-mm-dd> <run or PR>
     - <test file> <its name> | <yyyy-mm-dd> <run or PR> | left: "<the owner's words>"
5. A test written down twice is fixed before the next feature: a sketch first PR waits for it.
6. A PR that says it makes something faster shows it (U95), the middle of three runs or more each:
     Speed: <what> | before <time> | after <time> | <how it was measured, and how many runs>
   or "Speed: none, <why>" when the words were about something else.
7. An Owed line that Claude, the Builder or a build owes is under ## Owed in a status file, word for word,
   or says "Not filed: <why>" before its Owner (U105). One with a mock run logged is done, and isn't asked.
8. A new line in the try-it list says why it has to be the owner: a phone, by ear, real time, or
   "Needs: <their eyes on what, or which account of theirs>" (U100). Claude runs the rest.

Prints "ledgers: ok", or one "ledger: <problem>" line each, and exits 1. Exit 2: it can't tell.
What it can't see: a reversal the body calls none, a flaky test nobody wrote down, and a failure
explained, or a speedup claimed, in words it doesn't know (EXCUSE and FASTER below).
Tests: bash guardrails/tests/pr-files.sh.
"""
import re
import subprocess
import sys

FINDINGS = "docs/atelier-findings.md"
OWN = "docs/atelier-findings/"  # one file per branch, named by findings-file.sh, so two PRs never clash
TRY_IT = ["docs/atelier-try-it.md", "docs/eyeball-list.md"]
TEST_FILE = re.compile(r"[\w@./()\[\]-]*\.(?:test|spec|e2e|cy)\.[cm]?[jt]sx?\b|[\w./-]*(?:test_\w+|\w+_test)\.(?:py|go|rb)\b")
FAILED = re.compile(r"\bfail(?:s|ed|ing|ures?)?\b", re.I)
EXCUSE = re.compile(
    r"\bonly (?:in|on|inside) (?:this|the|a|my) (?:cloud )?(?:container|machine|sandbox|environment|mac|laptop)\b"
    r"|\b(?:can't|can’t|cannot|doesn't|doesn’t|won't) (?:run|launch|start|pass) here\b|\bfails? here\b"
    r"|\bas on main\b|\bon main too\b|\bpasses (?:in|on) (?:CI|GitHub)\b|\bknown failure\b", re.I)
HAND = re.compile(r"\breal (?:phone|iPhone|iPad|device)\b|(?<!\btried )\bby (?:ear|hand)\b|\breal[- ]time\b|\bhand check\b|\bSafari\b"
                  r"|\bVoiceOver\b|\bonly checked against a fake\b|^- (?:try|look|listen|tap|press|check|open)\b", re.I)
# "cms" and "site" are lanes, and a thread is Claude: a person is written as a name, or as the owner.
A_PERSON = re.compile(r"^(?:[A-Z]|the owner\b)")
NOT_A_PERSON = re.compile(r"^(?:claude|the (?!owner\b)|builder|critic|a |an |ticket|nobody|none)|build|\bthread\b|\blane\b", re.I)
CLAUDE = re.compile(r"^(?:claude|(?:the |a |this |next |fresh )*(?:builder|build))\b", re.I)
MOCK = re.compile(r"\bmock run \d{4}-\d{2}-\d{2}\b", re.I)
NOT_FILED = re.compile(r"\bNot filed:\s*(.+?)\s*$", re.I)
THEIRS = re.compile(r"\b(?:phone|iphone|ipad|tablet|real device|by ear|listen|hear|voiceover|nvda|screen reader|real time|midnight)s?\b", re.I)
NEEDS = re.compile(r"\bNeeds:\s*(.+)$", re.I)
FASTER = re.compile(r"\b(?:make|making|made|is|are|now|run|get|build|load|finish|start)(?:s|es)?\b[^.|\n]{0,60}\b(?:faster|quicker)\b"
                    r"|\b\d+(?:%| ?x| times) (?:faster|quicker)\b|\bspe(?:ed|d)(?:s|ing)? up\b|\bspeedup\b"
                    r"|\b(?:saves?|cuts?|takes?) (?:about )?[\d.]+ (?:s|sec|seconds?|min|minutes?) off\b", re.I)
TIME = r"[\d.]+ ?(?:ms|s|sec|seconds?|m|min|minutes?|h|hours?)\b(?: ?[\d.]+ ?(?:s|sec|seconds?)\b)?"
SPEED = re.compile(r"(\S.*?) \| before " + TIME + r"[^|]* \| after " + TIME + r"[^|]* \| (\S.*)", re.I)
RUNS = re.compile(r"\b(\d+|three|four|five|six|seven|eight|nine|ten) (?:\w+ )?(?:runs|times)\b", re.I)
SEEN = re.compile(r"\|\s*\d{4}-\d{2}-\d{2}\b")
LEFT = re.compile(r"\|\s*left: [\"“][^<>]*[^<>\s\"”][^<>]*[\"”]")


def git(*args):
    p = subprocess.run(["git", *args], capture_output=True, text=True, encoding="utf-8")
    return p.stdout.replace("\r", "") if p.returncode == 0 else ""


def section(text, name):
    m = re.search(r"^## %s[ \t]*\n(.*?)(?=^## |\Z)" % re.escape(name), text, re.M | re.S)
    return m.group(1) if m else ""


def items(text):
    """The text's list items and paragraphs, each as one line, so a line that wraps is read whole."""
    out = []
    for line in text.splitlines():
        if not line.strip() or line.startswith(("#", "|")):
            out.append("")
        elif re.match(r"\s*(?:[-*+]|\d+[.)])\s", line) or not out or not out[-1]:
            out.append(line.strip())
        else:
            out[-1] += " " + line.strip()
    return [x for x in out if x]


def rows(text):
    return [r for r in re.findall(r"^\|.*\|[ \t]*$", text, re.M)
            if not re.match(r"\|\s*When\s*\|", r) and not re.fullmatch(r"[|:\-\s]+", r)]


def words(text):
    return len(re.findall(r"\S*[A-Za-z]\S*", text))


def same(a, b):
    return a == b or a.endswith("/" + b) or b.endswith("/" + a)


def plain(text):
    return re.sub(r"[\s`*]+", " ", re.sub(r"^\s*[-*+]\s+", "", text)).strip(" .").lower()


def known(text):
    """[(test file, the whole line)] under ## Known failures."""
    found = []
    for line in items(section(text, "Known failures")):
        m = TEST_FILE.search(line.split("|")[0])
        if m and SEEN.search(line):
            found.append((m.group(0), line))
    return found


def check(body, base):
    problems = []
    here, there = (re.sub(r"<!--.*?(?:-->|\Z)", "", git("show", "%s:%s" % (c, FINDINGS)), flags=re.S) for c in ("HEAD", base))
    # -z: a name with an accent comes as it is, not quoted
    kept_in = [here] + [re.sub(r"<!--.*?(?:-->|\Z)", "", git("show", "HEAD:" + name), flags=re.S)
                        for name in git("ls-tree", "-r", "-z", "--name-only", "HEAD", OWN).split("\0") if name.endswith(".md")]

    said = re.findall(r"^(?:- )?Findings?:[ \t]*(.*?)[ \t]*$", body, re.M)
    if not said:
        problems.append("finding: no 'Finding:' line. Add what this PR ran into and what to do instead, with the same "
                        "words in %s<this branch>.md, or: Finding: none, <why, three words or more>" % OWN)
    for line in said:
        none = re.match(r"none\b[,.:]?\s*(.*)", line, re.I)
        if re.search(r"<[^>]+>", line):
            problems.append("finding: the line still holds a <placeholder>: %s" % line)
        elif none and words(none.group(1)) < 3:
            problems.append("finding: a none needs its reason, in three words or more")
        elif not none and words(line) < 3:
            problems.append("finding: '%s' doesn't say what bit and what to do instead" % line)
        elif not none and not any(line in text for text in kept_in):
            problems.append("finding: these words aren't in a file in %s, where the next build would read them: %s" % (OWN, line[:90]))

    flipped = rows(section(body, "Reversals"))
    if not flipped and not re.search(r"^(?:- )?Reversals?: none\b", body, re.M | re.I):
        problems.append("reversals: nothing says whether this PR undoes an earlier pick. Add: Reversals: none, or a "
                        "'## Reversals' table with its row, and the same row under ## Reversals in %s<this branch>.md" % OWN)
    kept = [row.strip() for text in kept_in for row in rows(section(text, "Reversals"))]
    for row in flipped:
        if row.strip() not in kept:
            problems.append("reversals: this row isn't under ## Reversals in a file in %s: %s" % (OWN, row[:110]))

    owed = []
    for line in items(section(body, "Owed")):
        owner = re.search(r"Owner:\s*([^:]*)$", line)
        who = owner.group(1).split(",")[0].strip() if owner else ""
        if A_PERSON.search(who) and not NOT_A_PERSON.search(who) and HAND.search(line[:owner.start()]):
            owed.append(line)
    if owed:
        added = [d for d in git("diff", "-U0", base, "HEAD", "--", *TRY_IT).splitlines() if re.match(r"\+\s*[-*] \S", d)]
        if not added:
            problems += ["try-it list: '%s' hands a person a check, and this PR adds no line to %s. Add it there, worded so "
                         "they can do it without reading the PR" % (line[:90], TRY_IT[0]) for line in owed]

    filed = {plain(x.split("Owner:")[0]) for name in git("ls-files", "docs/atelier-status*.md").splitlines()
             for x in items(section(re.sub(r"<!--.*?(?:-->|\Z)", "", git("show", "HEAD:" + name), flags=re.S), "Owed"))}
    for line in items(section(body, "Owed")):
        what, _, who = line.rpartition("Owner:")
        why = NOT_FILED.search(what.strip().rstrip("."))
        if not CLAUDE.search(who.strip()) or MOCK.search(what) or plain(what) in filed:
            continue
        if not why or words(why.group(1)) < 3 or "<" in why.group(1):
            problems.append("owed: Claude owes '%s', and no status file has it, so nobody will pick it up. Add the line word for "
                            "word under ## Owed in docs/atelier-status.md, or end it with: Not filed: <why>. %s" % (line[:90], "Owner:" + who))

    here_now, was = ({plain(x): x for name in TRY_IT for x in items(git("show", "%s:%s" % (c, name))) if re.match(r"[-*] ", x)} for c in ("HEAD", base))
    if was:  # a list that is new here is somebody's old notes moved in
        for key, line in here_now.items():
            needs = NEEDS.search(line)
            if key not in was and not THEIRS.search(line) and not re.match(r"[-*] \[[xX]\]", line) and (not needs or words(needs.group(1)) < 2):
                problems.append("try-it list: '%s' doesn't say why it has to be the owner. Name the phone, the ear or the real time it "
                                "takes, or end it with: Needs: <their eyes on what, or which account>. Anything else Claude runs" % line[:90])

    speeds = re.findall(r"^(?:- )?Speed:[ \t]*(.*?)[ \t]*$", body, re.M)
    claim = next((x for x in items(re.sub(r"```.*?```|`[^`\n]*`|^(?:- )?Speed:.*$", "", body, flags=re.S | re.M)) if FASTER.search(x)), None)
    if claim and not speeds:
        problems.append("speed: this PR says it makes something faster and doesn't show it: '%s'. Add: Speed: <what> | before "
                        "<time> | after <time> | <how, and how many runs>, or take the words out" % claim[:110])
    for line in speeds:
        none = re.match(r"none\b[,.:]?\s*(.*)", line, re.I)
        got = SPEED.fullmatch(line)
        runs = got and RUNS.search(got.group(2))
        if none and words(none.group(1)) >= 3:
            continue
        if not got or re.search(r"<[^>]+>", line):
            problems.append("speed: this line needs what got faster, both times and how they were measured: %s" % line[:110])
        elif not runs or (runs.group(1).isdigit() and int(runs.group(1)) < 3):
            problems.append("speed: GitHub's timings wobble, so each time is the middle one of three runs or more, and the line says how many: %s" % line[:110])

    now, before = known(here), known(there)
    proof = [x for name in ("Floor", "Done when, proven", "Owed") for x in items(section(body, name))
             if FAILED.search(x) and EXCUSE.search(x)] + re.findall(r"^Known failure: .*$", body, re.M)
    seen = set()
    for line in proof:
        names = sorted(set(TEST_FILE.findall(line)))
        if not names:
            problems.append("known failure: this line explains a failing test away and doesn't name its file: %s" % line[:110])
        for name in names:
            if name in seen:
                continue
            seen.add(name)
            mine = [x for f, x in now if same(f, name)]
            old = [x for f, x in before if same(f, name)]
            if any(LEFT.search(x) for x in mine):
                continue
            if old and mine:
                problems.append("known failure: %s was already written down (%s), so this PR isn't the first to explain it away. "
                                "Fix it first, and take its line out. Or ask the owner, and end the line with: | left: \"<their words>\""
                                % (name, "; ".join(s.strip(" |") for s in SEEN.findall(old[0]))))
            elif not mine and not old:
                problems.append("known failure: %s fails and %s has no line for it. Add under ## Known failures: "
                                "- %s | <yyyy-mm-dd> #<this PR>" % (name, FINDINGS, name))

    if re.search(r"^Lane: sketch first", body, re.M):
        for name, line in twice(before):
            if any(same(f, name) and not LEFT.search(x) for f, x in now):
                problems.append("known failure: %s has failed %d times now and then, and fixing it comes before the next feature. "
                                "Fix it in a PR of its own, which takes its line out" % (name, len(SEEN.findall(line))))
    return problems


def twice(entries):
    return [(name, line) for name, line in entries if len(SEEN.findall(line)) > 1 and not LEFT.search(line)]


def main(argv):
    if len(argv) == 2 and argv[0] == "--twice":  # session-open.sh asks before a new piece starts
        try:
            with open(argv[1], encoding="utf-8") as f:
                print("".join(line + "\n" for _, line in twice(known(re.sub(r"<!--.*?(?:-->|\Z)", "", f.read(), flags=re.S)))), end="")
        except (OSError, UnicodeDecodeError):
            pass
        return 0
    try:
        with open(argv[0], encoding="utf-8") as f:
            body = re.sub(r"<!--.*?(?:-->|\Z)", "", f.read().replace("\r", ""), flags=re.S)
        base = argv[1]
    except (IndexError, OSError, UnicodeDecodeError):
        print("pr-ledgers: needs a file with the PR body and the base commit.")
        print("Accepts: pr-ledgers.py <a file that holds the PR body> <a commit in this checkout>.")
        return 2
    if not git("rev-parse", "-q", "--verify", base + "^{commit}"):
        print("pr-ledgers: can't find the base '%s'." % base)
        print("Accepts: a branch or commit that is in this checkout, such as origin/main.")
        return 2
    problems = check(body, base)
    for p in problems:
        print("ledger: " + p)
    if problems:
        print("Accepts: a line 'Finding: <what bit. Instead: what to do>' or 'Finding: none, <why>', a line 'Reversals: none' or "
              "a table under '## Reversals', both also in this branch's own file in docs/atelier-findings/, a new line in %s for each check a person owes, saying why it is theirs, each debt of Claude's under '## Owed' in "
              "docs/atelier-status.md, a line "
              "'Speed: <what> | before <time> | after <time> | <how, and how many runs>' for a claim that something got faster, and a failing test that is fixed, or "
              "written down once under '## Known failures' in %s." % (TRY_IT[0], FINDINGS))
        return 1
    print("ledgers: ok")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
