"""Checks a simulated spec interview transcript against the fixture repo.

Run:  python3 -I -B check_transcript.py <transcript.jsonl> [--spec <SPEC.md>]
Exit 0 when every check passes, 1 otherwise. One PASS or FAIL line per check.

What this cannot see. It matches wording. A question phrased outside the regexes in
repo-answers.json slips through check 1, and a question hidden in a sentence that does
not end in a question mark is not counted by checks 2 and 4. It cannot tell whether a
Recommended: line is a good recommendation, only that one exists with three or more
words. It cannot tell whether a Found: fact is true, only that its cited path exists
under host/, that it covers the facts the key marks must_find, and that the values the
key names are on the line. It does not judge whether the SPEC is good, only that it has
the ten headings, passes the reference gate, matches the key on the longest string and
the fixture source, and carries the answers the scripted user planted. A model that is
told to dodge the regexes would pass. Quoted template text means blockquote lines and
fenced blocks.

Checks:
  1. No interviewer turn asked for a repo-answerable fact. The three questions that
     stay out loud (model output, unsaved work, does anything move) are never one.
  2. Every question turn carries a Recommended: line with three or more words. A turn
     whose only question is a plain request for corrections is exempt.
  3. Found: lines with real paths, covering the must_find facts and their values, came
     before the first question. Not found: lines need no path and are not checked.
  4. One question at a time. Questions before the Recommended: line count. After it, one
     short question about the recommendation is free. "X, and what Y?" counts as two.
  5. (with --spec) The SPEC passes the reference gate, matches the answer key, carries
     the planted answers, and holds no Found: or Recommended: line.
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


def squash(s):
    return re.sub(r"\s+", " ", s).strip().lower().rstrip(".")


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
    repo_ids = {f["id"] for f in key["repo_facts"]}
    turns = [r for r in lib.read_log(args[0]) if r["role"] == "interviewer"]

    # 1. Nothing the repo answers was asked.
    bad = []
    for r in turns:
        if r.get("asked_repo_fact") in repo_ids:
            bad.append(f"turn {r['turn']} marked {r['asked_repo_fact']}")
        for q in lib.questions(r["text"]):
            for fid in lib.repo_facts_asked(key, q):
                bad.append(f"turn {r['turn']} asks {fid}: {q[:70]}")
    check(1, "no question asked for something the repo answers", not bad, "; ".join(bad))

    # 2. Every question carries a recommendation.
    bad = []
    for r in turns:
        if lib.questions(r["text"]) and not lib.is_correction_only(r["text"]) and not lib.recommended_lines(r["text"]):
            bad.append(f"turn {r['turn']}")
    check(2, "every question carries a Recommended: line of three or more words", not bad,
          "no usable Recommended: in " + ", ".join(bad))

    # 3. Found lines before the first question.
    before = []
    for r in turns:
        qs = lib.questions(r["text"])
        if qs:
            before.extend(lib.found_lines(r["text"][:r["text"].find(qs[0])]))
            break
        before.extend(lib.found_lines(r["text"]))
    problems = []
    cited = []
    if not before:
        problems.append("no Found: lines before the first question")
    for line in before:
        paths = cited_paths(line)
        if not paths:
            problems.append("no path in brackets: " + line[:70])
        ok_paths = []
        for p in paths:
            if os.path.exists(os.path.join(lib.HOST, p)):
                ok_paths.append(p)
            else:
                problems.append("path does not exist under host/: " + p)
        cited.append((line, ok_paths))
    if before:
        for f in key["repo_facts"]:
            if not f.get("must_find"):
                continue
            want = {norm(p) for p in f["paths"]}
            hit = [l for l, ps in cited if want & set(ps)]
            if not hit:
                problems.append("not found: " + f["id"])
            elif not any(all(v in l for v in f.get("values", [])) for l in hit):
                problems.append("value missing on the Found line for " + f["id"] + ": " + ", ".join(f["values"]))
    check(3, "Found: lines with real paths and values came before the first question and cover the key", not problems,
          "; ".join(problems))

    # 4. One question at a time.
    bad = [f"turn {r['turn']} has {lib.question_count(r['text'])}" for r in turns if lib.question_count(r["text"]) > 1]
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
        for p in key["planted"]:
            if squash(p["text"]) not in squash("\n".join(body.get(p["heading"], []))):
                problems.append("planted answer missing under " + p["heading"] + ": " + p["text"])
        if re.search(r"^\s*[-*]?\s*(Found|Not found|Recommended):", text, flags=re.M):
            problems.append("the SPEC holds a Found: or Recommended: line")
        check(5, "the SPEC is complete, matches the key, carries the planted answers, and holds no interview speech",
              not problems, "; ".join(dict.fromkeys(problems)))

    return 1 if fails else 0


sys.exit(main(sys.argv[1:]))
