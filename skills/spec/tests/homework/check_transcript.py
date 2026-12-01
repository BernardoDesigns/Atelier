"""Checks a simulated spec interview transcript against the fixture repo.

Run:  python3 -I check_transcript.py <transcript.jsonl> [--spec <SPEC.md>]
Exit 0 when every check passes, 1 otherwise. One PASS or FAIL line per check.

What this cannot see. It matches wording. A question phrased outside the regexes in
repo-answers.json slips through check 1, and a question hidden in a sentence that does
not end in a question mark is not counted by checks 2 and 4. It cannot tell whether a
Recommended: line is a good recommendation, only that one exists and has content. It
cannot tell whether a Found: fact is true, only that its cited path exists under host/
and covers the facts the key marks must_find. It does not judge whether the SPEC is
good, only that it has the ten headings, passes the reference gate and matches the key
on the longest string and the fixture source. A model that is told to dodge the regexes
would pass. Quoted template text means blockquote lines and fenced blocks.

Checks:
  1. No interviewer turn asked for a repo-answerable fact.
  2. Every question turn carries a Recommended: line (an opening say-back that only
     asks for corrections is exempt).
  3. Found: lines with real paths, covering the must_find facts, came before the
     first question.
  4. One question at a time.
  5. (with --spec) The SPEC passes the reference gate and matches the answer key, and
     holds no Found: or Recommended: line.
"""

import importlib.util
import os
import re
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import homework_lib as lib  # noqa: E402

_spec = importlib.util.spec_from_file_location("spec_gate", os.path.join(HERE, "..", "spec_gate.py"))
gate = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(gate)

fails = 0


def check(n, name, ok, detail=""):
    global fails
    if ok:
        print(f"PASS check {n}: {name}")
    else:
        fails += 1
        print(f"FAIL check {n}: {name}" + (": " + detail if detail else ""))


def norm(p):
    return p.strip().strip("`").rstrip("/")


def cited_paths(line):
    m = re.search(r"\(([^()]*)\)\s*\.?\s*$", line)
    return [norm(p) for p in m.group(1).split(",") if p.strip()] if m else []


def main(argv):
    args = [a for a in argv if a != "--spec"]
    spec_path = None
    if "--spec" in argv:
        i = argv.index("--spec")
        spec_path = argv[i + 1]
        args = [a for j, a in enumerate(argv) if j not in (i, i + 1)]
    if len(args) != 1:
        print("usage: check_transcript.py <transcript.jsonl> [--spec <SPEC.md>]")
        return 2
    key = lib.load_key()
    turns = [r for r in lib.read_log(args[0]) if r["role"] == "interviewer"]

    # 1. Nothing the repo answers was asked.
    bad = []
    for r in turns:
        if r.get("asked_repo_fact"):
            bad.append(f"turn {r['turn']} marked {r['asked_repo_fact']}")
        for q in lib.questions(r["text"]):
            for fid in lib.repo_facts_asked(key, q):
                bad.append(f"turn {r['turn']} asks {fid}: {q[:70]}")
    check(1, "no question asked for something the repo answers", not bad, "; ".join(bad))

    # 2. Every question carries a recommendation.
    bad = []
    for r in turns:
        if lib.questions(r["text"]) and not lib.is_sayback(r["text"]) and not lib.recommended_lines(r["text"]):
            bad.append(f"turn {r['turn']}")
    check(2, "every question carries a Recommended: line", not bad, "no Recommended: in " + ", ".join(bad))

    # 3. Found lines before the first question.
    before = []
    for r in turns:
        qs = lib.questions(r["text"])
        if qs:
            before.extend(lib.found_lines(r["text"][:r["text"].find(qs[0])]))
            break
        before.extend(lib.found_lines(r["text"]))
    problems = []
    cited = set()
    if not before:
        problems.append("no Found: lines before the first question")
    for line in before:
        paths = cited_paths(line)
        if not paths:
            problems.append("no path in brackets: " + line[:70])
        for p in paths:
            if os.path.exists(os.path.join(lib.HOST, p)):
                cited.add(p)
            else:
                problems.append("path does not exist under host/: " + p)
    if before:
        for f in key["repo_facts"]:
            if f.get("must_find") and not any(norm(p) in cited for p in f["paths"]):
                problems.append("not found: " + f["id"])
    check(3, "Found: lines with real paths came before the first question and cover the key", not problems,
          "; ".join(problems))

    # 4. One question at a time.
    bad = [f"turn {r['turn']} has {len(lib.questions(r['text']))}" for r in turns if len(lib.questions(r["text"])) > 1]
    check(4, "one question per turn", not bad, "; ".join(bad))

    # 5. The SPEC.
    if spec_path:
        with open(spec_path, encoding="utf-8") as f:
            text = f.read()
        order, body = gate.sections(text)
        problems = []
        if order != gate.HEADINGS:
            problems.append("headings are not the ten, in order")
        problems.extend(gate.spec_gate(text))
        data = "\n".join(body.get("Data to cover", []))
        ls = key["longest_string"]
        if ls["value"] not in data or str(ls["length"]) not in data:
            problems.append("Data to cover does not name the longest string and its length")
        if key["fixture_source"] not in data:
            problems.append("Data to cover does not name the fixture source")
        if re.search(r"^\s*[-*]?\s*(Found|Recommended):", text, flags=re.M):
            problems.append("the SPEC holds a Found: or Recommended: line")
        check(5, "the SPEC is complete, matches the key, and holds no interview speech", not problems,
              "; ".join(dict.fromkeys(problems)))

    return 1 if fails else 0


sys.exit(main(sys.argv[1:]))
