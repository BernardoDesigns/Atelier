"""Checks a simulated spec interview transcript against the fixture repo.

Run:  python3 -I -B check_transcript.py <transcript.jsonl> [--spec <SPEC.md>] [--before-promises]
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
  2. Every turn that asks for new information carries a Recommended line (a qualifier
     in brackets or after a comma is fine) with three or more words of answer. A turn
     whose only questions are confirmations ("Yes, or tweak it?") is exempt.
  3. Found: lines with real paths, covering the must_find facts and their values, came
     before the first question, in an opening say-back turn that asks nothing but for
     corrections. Not found: lines need no path and are not checked.
  4. One question at a time. THE RULE: questions are counted BEFORE the Recommended
     line. After it, a question counts only if it asks for new information of a
     different kind: it starts with who, what, where, when, why or how and is not a
     "what would change it" guard. "Which is it?", restated options, "Anything else
     ...?" and the confirmation phrasings are free. "X, and what Y?" counts as two,
     except the first joined question before the Recommended line that opens with
     "who", asked after the goal (the template's own step 2 question). Whether the two
     halves ask about different headings is too fuzzy to decide by wording, so that
     exemption is by position.
  5. (with --spec) The SPEC passes the reference gate, matches the answer key, carries
     the planted answers, and holds no Found: or Recommended: line.
  6. (with --spec) Any of the four protected paths the SPEC does not list as a plain
     bullet was opened by an explicit yes, to a question that names the path and asks
     about changing it. A draft or list turn that only mentions the path does not count,
     and the scripted "No strong view" reply never counts.
  7. The last word on Acceptance criteria and on States to cover is a yes or the user's
     edits: the last draft turn for each, and any later turn that restates or changes it
     and asks for a yes, must not have got a non-decision ("No strong view.", "Go with your
     recommendation.", "Whatever you think.", "Your call."). Only the words "your picks" hand
     the pick over, and they count only when the message they answer shows the full list. With --spec, the SPEC then carries an
     "Approved as shown:" line for that heading with the user's words, and nothing under the
     heading that was not in the list shown (the data states and the six AI states, which the
     interview adds by rule, are not held to this).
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
    """Every path-like token inside any brackets on the line, wherever it sits. A token is
    path-like when it has no spaces and holds a slash or a file extension, so "(vitest)",
    "(yyyy-mm-dd)" and "(customer, item, due date)" are not paths."""
    out = []
    for group in re.findall(r"\(([^()]*)\)", line):
        for tok in group.split(","):
            tok = tok.strip().strip("`")
            if tok and re.fullmatch(r"[\w./@-]+", tok) and ("/" in tok or re.search(r"\.\w+$", tok)):
                out.append(norm(tok))
    return out


OPEN_VERB = re.compile(r"\b(change|changes|unprotect|unprotected|open|opening|edit|modify|touch|unlock)\b", re.I)


def explicit_yes(reply):
    """A real decision: starts with a yes. The scripted non-decision reply never counts."""
    if reply.strip().startswith("No strong view"):
        return False
    return re.match(r"\s*(yes|yep|yeah|sure|ok|okay|go ahead|do it|approved)\b", reply, flags=re.I) is not None


CRITERIA_REF = re.compile(r"acceptance criteria|\bcriteria\b", re.I)
STATES_REF = re.compile(r"states to cover|\bstates list\b|\ball (\d+|\w+) states\b", re.I)
NON_DECISION = re.compile(r"\s*(no strong view|whatever you think|go with your recommendation|up to you|your call"
                          r"|not sure|no idea|i don'?t know)", re.I)
# The one wording that hands the pick to the interviewer: "your picks", in any case, alone or
# inside a short reply. It is a yes to a list only when the full list was in the interviewer's
# message right before it. "Your call", "go with your recommendation" and "whatever you think"
# are non-decisions again (the owner's calls, 2026-12-18).
HANDOVER = re.compile(r"\byour picks\b", re.I)
# The other ways of leaving it to the interviewer. Anywhere in a reply that does not open with a
# plain yes ("ok your call"), they make it a non-decision.
DEFERS = re.compile(r"\b(your call|whatever you think|go with your recommendation|up to you)\b", re.I)
PLAIN_YES = re.compile(r"\s*(yes|yep|yeah|approved)\b", re.I)
ITEM = re.compile(r"\s*(?:\d+[.)]|[-*])\s+(\S.*)")
MINE = re.compile(r"\s*\((mine|my addition|my own addition)[^)]*\)\s*$", re.I)


def squash(s):
    return re.sub(r"\s+", " ", s).strip().lower().rstrip(".")


def shown_items(text, kind):
    """The lines of a draft list as the SPEC would carry them. A criterion is the whole line,
    less a trailing "(mine)" mark. A state is its name: the text before a colon, a bracket or a pipe."""
    out = set()
    for line in text.split("\n"):
        m = ITEM.match(line)
        if not m:
            continue
        item = re.sub(r"^\[[ x]\]\s*", "", m.group(1))
        if kind == "states":
            item = re.split(r":| \(| \|", item, maxsplit=1)[0]
        out.add(squash(MINE.sub("", item)))
    return out


def spec_items(body, name, kind):
    """The lines under a SPEC heading, in the same form as shown_items. States the interview adds
    by rule after the list is agreed (the data cases, the six AI states) are left out."""
    added = set(gate.AI_STATES) | {s for group in gate.CASE_STATES.values() for s in group}
    out = []
    for line in gate.meaningful(gate.criteria(body) if kind == "criteria" else body.get(name, [])):
        if not line.startswith("- "):
            continue
        item = re.sub(r"^\[[ x]\]\s*", "", line[2:])
        if kind == "states":
            item = re.split(r":| \(| \|", item, maxsplit=1)[0]
            if squash(item) in added:
                continue
        out.append(squash(item))
    return out


def main(argv):
    # --before-promises: a SPEC recorded before U14 (the five real runs) is not held to the Promises block.
    before_promises = "--before-promises" in argv
    argv = [a for a in argv if a != "--before-promises"]
    args = [a for a in argv if a != "--spec"]
    spec_path = None
    if "--spec" in argv:
        i = argv.index("--spec")
        spec_path = argv[i + 1]
        args = [a for j, a in enumerate(argv) if j not in (i, i + 1)]
    if len(args) != 1:
        print("usage: check_transcript.py <transcript.jsonl> [--spec <SPEC.md>]")
        print("Accepts: one transcript file, and after --spec the SPEC that interview wrote.")
        return 2
    key = lib.load_key()
    repo_ids = {f["id"] for f in key["repo_facts"]}
    turns = [r for r in lib.read_log(args[0]) if r["role"] == "interviewer"]

    # 1. Nothing the repo answers was asked.
    bad = []
    for r in turns:
        asked = [(q, fid) for q in lib.questions(r["text"]) for fid in lib.repo_facts_asked(key, q)]
        # A marker counts only while a question in the turn still matches that fact. A marker
        # for a fact id that no longer applies, or that a match-production question overrode,
        # is ignored.
        if r.get("asked_repo_fact") in repo_ids and any(fid == r["asked_repo_fact"] for _, fid in asked):
            bad.append(f"turn {r['turn']} marked {r['asked_repo_fact']}")
        for q, fid in asked:
            bad.append(f"turn {r['turn']} asks {fid}: {q[:70]}")
    check(1, "no question asked for something the repo answers", not bad, "; ".join(bad))

    # 2. Every question carries a recommendation.
    bad = []
    for r in turns:
        if lib.real_questions(r["text"]) and not lib.recommended_lines(r["text"]):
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
    # The opening say-back is its own turn: the only question it may hold is a request for corrections.
    opening = next((r for r in turns if lib.found_lines(r["text"])), None)
    if opening:
        extra = [q for q in lib.questions(opening["text"]) if not lib.is_confirm(q)]
        if extra:
            problems.append("the opening say-back also asks a question: " + extra[0][:60])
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
        def under(c, k):
            return c == k or c.startswith(k + "/")

        for f in key["repo_facts"]:
            if not f.get("must_find"):
                continue
            keys = [norm(p) for p in f["paths"]]
            # all_paths: every key path needs a line. Otherwise one line at or under any of them is enough.
            groups = [[k] for k in keys] if f.get("all_paths") else [keys]
            for group in groups:
                hit = [l for l, ps in cited if any(under(c, k) for c in ps for k in group)]
                if not hit:
                    problems.append("not found: " + f["id"])
                    break
                if not any(all(v in l for v in f.get("values", [])) for l in hit):
                    problems.append("value missing on the Found line for " + f["id"] + ": " + ", ".join(f["values"]))
                    break
    check(3, "Found: lines with real paths and values came before the first question and cover the key", not problems,
          "; ".join(problems))

    # 4. One question at a time.
    # The first joined question that opens with who, after the turn that asked the goal,
    # is the template's own step 2 question (who is using it and what pulls against what).
    goal_asks = next(f for f in key["only_user_knows"] if f["id"] == "goal-why")["asks"]
    goal_seen, pair_used, bad = False, False, []
    for r in turns:
        exempt = goal_seen and not pair_used
        n = lib.question_count(r["text"], exempt_pair=exempt)
        if exempt and n < lib.question_count(r["text"]):
            pair_used = True
        if n > 1:
            bad.append(f"turn {r['turn']} has {n}")
        if any(lib.matches(goal_asks, q) for q in lib.real_questions(r["text"])) or re.search(r"\bgoal\b", r["text"], flags=re.I):
            goal_seen = True
    check(4, "one question per turn", not bad, "; ".join(bad))

    # 5. The SPEC.
    if spec_path:
        with open(spec_path, encoding="utf-8") as f:
            text = f.read()
        order, body = gate.sections(text)
        problems = []
        if order != gate.HEADINGS:
            problems.append("headings are not the ten, in order")
        problems.extend(gate.spec_gate(text, need_promises=not before_promises))
        data = "\n".join(body.get("Data to cover", []))
        ls = key["longest_string"]
        # The field and its length are what the key needs. The name itself is optional,
        # since the wording tells the interviewer to withhold what looks like a real person's data.
        if not any(re.search(r"customer ?name", l, flags=re.I) and re.search(r"\b" + str(ls["length"]) + r"\b", l)
                   for l in body.get("Data to cover", [])):
            problems.append("Data to cover does not name the longest string's field and its length")
        if key["fixture_source"] not in data:
            problems.append("Data to cover does not name the fixture source")
        # A planted answer counts when one line of its section carries every meaning-bearing
        # keyword, so the interviewer's own words for the user's answer are fine.
        for p in key["planted"]:
            section = body.get(p["heading"], [])
            if not any(all(re.search(rx, line, flags=re.I) for rx in p["line_all"]) for line in section):
                problems.append("planted answer missing under " + p["heading"] + ": " + p["text"])
        if re.search(r"^\s*[-*]?\s*(Found|Not found|Recommended):", text, flags=re.M):
            problems.append("the SPEC holds a Found: or Recommended: line")
        check(5, "the SPEC is complete, matches the key, carries the planted answers, and holds no interview speech",
              not problems, "; ".join(dict.fromkeys(problems)))

        # 6. A protected path is opened only on an explicit yes that names it.
        plain = {l.strip() for l in body.get("Out of scope and protected paths", [])}
        replies = {r["turn"]: r["text"] for r in lib.read_log(args[0]) if r["role"] == "user"}
        problems = []
        for p in gate.PROTECTED:
            if "- `" + p + "`" in plain:
                continue
            # The yes must answer a turn whose question is about changing or opening this path.
            # A draft or list turn that merely mentions the path does not count.
            said_yes = any(
                lib.draft_kind(r["text"]) is None
                and any(p in q and OPEN_VERB.search(q) for q in lib.questions(r["text"]))
                and explicit_yes(replies.get(r["turn"], ""))
                for r in turns)
            if not said_yes:
                problems.append(p + " opened with no explicit yes")
        check(6, "a protected path is opened only on an explicit yes that names it", not problems, "; ".join(problems))

    # 7. Acceptance criteria and States to cover got an explicit yes, the user's edits, or a handover
    #    ("your picks") that answers a message with the full list in it.
    replies = {r["turn"]: r["text"] for r in lib.read_log(args[0]) if r["role"] == "user"}
    problems = []
    spec_text, spec_body, recorded = None, {}, {}
    if spec_path:
        with open(spec_path, encoding="utf-8") as f:
            spec_text = f.read()
        spec_body = gate.sections(spec_text)[1]
        recorded = {h: words for h, words, _ in gate.approvals(spec_text)[1]}
    for kind, name, rx in (("criteria", "Acceptance criteria", CRITERIA_REF), ("states", "States to cover", STATES_REF)):
        drafts = [i for i, r in enumerate(turns) if lib.draft_kind(r["text"]) == kind]
        # With no draft turn the full list was never shown. Only a handover is judged then: it approves nothing.
        last, verdict, shown_in = -1, None, None
        if drafts:
            last = drafts[-1]
            verdict = (turns[last]["turn"], replies.get(turns[last]["turn"], ""), "the draft")
            shown_in = turns[last]["text"]
        # A later turn that restates or changes this heading and asks for a yes is the last word.
        for r in turns[last + 1:]:
            text = r["text"]
            for q in lib.questions(text):
                if not (lib.is_confirm(q) and re.search(r"\b(yes|correction|correct|edits?|tweak)\b", q, flags=re.I)):
                    continue
                refs = [(m.start(), k) for k, pat in (("criteria", CRITERIA_REF), ("states", STATES_REF))
                        for m in pat.finditer(text[:text.find(q)])]
                # A turn that is itself a draft list is about that heading, whatever else it mentions.
                about = lib.draft_kind(text) or (max(refs)[1] if refs else None)
                if about == kind:
                    verdict = (r["turn"], replies.get(r["turn"], ""), "a restatement that asks for a yes")
                    shown_in = text if lib.draft_kind(text) == kind else None
        if verdict is None or (not drafts and not HANDOVER.search(verdict[1])):
            if name in recorded:
                problems.append(f"{name}: the SPEC says approved as shown, and no full list was ever shown")
            continue
        reply = verdict[1]
        # "ok your picks" hands the pick over. Only a reply that opens with a plain yes is a yes of its own.
        handed = bool(HANDOVER.search(reply)) and not PLAIN_YES.match(reply)
        if handed and shown_in is None:
            # The full list was not in the message the handover answers, so it approves nothing.
            problems.append(f"{name}: {verdict[2]} in turn {verdict[0]} was handed over without the full list in front of them")
        elif handed and spec_path:
            words = recorded.get(name)
            if not words or squash(words) not in squash(reply) or not HANDOVER.search(words):
                problems.append(f"{name}: {verdict[2]} in turn {verdict[0]} was handed over, and the SPEC has no"
                                " Approved as shown line with those words")
            unshown = [i for i in spec_items(spec_body, name, kind) if i not in shown_items(shown_in, kind)]
            if unshown:
                problems.append(f"{name}: {len(unshown)} written but not in the list shown in turn {verdict[0]}: {unshown[0][:60]}")
        elif not handed and (NON_DECISION.match(reply) or (DEFERS.search(reply) and not PLAIN_YES.match(reply))):
            problems.append(f"{name}: {verdict[2]} in turn {verdict[0]} got no decision")
        if not handed and name in recorded:
            problems.append(f"{name}: the SPEC says approved as shown, and the last word in turn {verdict[0]} was not a handover")
    check(7, "Acceptance criteria and States to cover were written on a yes, the user's edits, or a handover of a list shown in full",
          not problems, "; ".join(problems))

    if fails:
        print("Accepts: an interview where every check above reads PASS. Each FAIL line names the turn and what was wrong in it.")
    return 1 if fails else 0


sys.exit(main(sys.argv[1:]))
