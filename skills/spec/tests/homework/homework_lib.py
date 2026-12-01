"""Shared helpers for user.py and check_transcript.py. Standard library only.

A transcript is a JSONL file. Each line is one message:
  {"turn": 3, "role": "interviewer" | "user", "text": "...", "asked_repo_fact": "<id>"?}
The interviewer line and the user reply of one exchange share a turn number.

A message has two zones. Everything before the first Recommended: line is the
question zone. The Recommended: line and everything after it is the recommendation
zone, where one short question about the recommendation itself ("Anything to add or
drop?") is free.
"""

import json
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
KEY_PATH = os.path.join(HERE, "repo-answers.json")
HOST = os.path.join(HERE, "host")

REC_LINE = re.compile(r"\s*[-*]?\s*Recommended:")
FOUND_LINE = re.compile(r"\s*[-*]?\s*Found:\s*\S")
NOT_FOUND_LINE = re.compile(r"\s*[-*]?\s*Not found:\s*\S")
JOINED = re.compile(r",\s+and\s+(what|which|who|where|when|why|how|is|are|do|does|can|should|will)\b", re.I)
WH_START = re.compile(r"^(who|what|which|where|when|why|how)\b", re.I)
# The template's own step 2 question pairs the user and the tension in one sentence.
TENSION_PAIR = re.compile(r"^who\b[^?]*,\s+and\s+what\b[^?]*\bpull", re.I)
# Whole-question phrasings that only ask for corrections.
CORRECTION_ONLY = [
    r"(any|are there any) (more )?corrections\?",
    r"(is|are) (any of )?(that|this|it|those) (off|wrong)( or missing)?\?",
    r"anything (to correct|to change|wrong|off|missing|wrong or missing)\?",
    r"(does|do) (that|this|those) (look|sound) right\?",
    r"is that right\?",
]


def load_key(path=KEY_PATH):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def read_log(path):
    out = []
    if os.path.exists(path):
        with open(path, encoding="utf-8") as f:
            for line in f:
                line = line.strip()
                if line:
                    out.append(json.loads(line))
    return out


def append_log(path, record):
    with open(path, "a", encoding="utf-8") as f:
        f.write(json.dumps(record, ensure_ascii=False) + "\n")


def _clean(text):
    """Drop fenced blocks, blockquote lines (quoted template text), Found: and Not found: lines."""
    keep, fenced = [], False
    for line in text.split("\n"):
        s = line.strip()
        if s.startswith("```"):
            fenced = not fenced
            continue
        if fenced or s.startswith(">"):
            continue
        if FOUND_LINE.match(line) or NOT_FOUND_LINE.match(line):
            continue
        keep.append(line)
    return keep


def zones(text):
    """(question zone, recommendation zone) as strings."""
    lines = _clean(text)
    for i, line in enumerate(lines):
        if REC_LINE.match(line):
            return "\n".join(lines[:i]), "\n".join(lines[i:])
    return "\n".join(lines), ""


def _sentences(block):
    out = []
    for chunk in re.split(r"\n+", block):
        for sent in re.split(r"(?<=[.!?])\s+", chunk.strip()):
            if sent.endswith("?"):
                out.append(sent)
    return out


def questions(text):
    """Every question sentence in a message, in both zones."""
    before, zone = zones(text)
    return _sentences(before) + _sentences(zone)


def is_free(q):
    """A short question about the recommendation itself, not a second real question."""
    return not WH_START.match(q) and not JOINED.search(q)


def real_questions(text):
    """Questions the person has to answer: the question zone, plus any question in the
    recommendation zone that is not a free one."""
    before, zone = zones(text)
    return _sentences(before) + [q for q in _sentences(zone) if not is_free(q)]


def joined(q):
    return JOINED.search(q) is not None and TENSION_PAIR.search(q) is None


def question_count(text):
    """How many questions the turn asks. A joined question ("X, and what Y?") counts as two.
    One free question after the Recommended: line costs nothing."""
    before, zone = zones(text)
    n = 0
    for q in _sentences(before):
        n += 2 if joined(q) else 1
    for q in _sentences(zone):
        if is_free(q):
            continue
        n += 2 if joined(q) else 1
    return n


def found_lines(text):
    return [re.sub(r"^[-*]\s+", "", l.strip()) for l in text.split("\n") if FOUND_LINE.match(l)]


def recommended_lines(text):
    """Recommended: lines with at least three words after the colon."""
    out = []
    for l in text.split("\n"):
        if REC_LINE.match(l) and len(l.split("Recommended:", 1)[1].split()) >= 3:
            out.append(l)
    return out


def forms(q):
    """The question as asked, and the part after a lead-in, so a start-anchored
    pattern still sees "Next, which components exist?" or "One I ask out loud: does ...?"."""
    out = [q]
    if ": " in q:
        out.append(q.rsplit(": ", 1)[1])
    if ", " in q:
        out.append(q.split(", ", 1)[1])
    return out


def matches(patterns, question):
    return any(re.search(p, f, flags=re.I) for p in patterns for f in forms(question))


def repo_facts_asked(key, question):
    return [f["id"] for f in key["repo_facts"] if matches(f["asks"], question)]


def user_fact_asked(key, question):
    for f in key["only_user_knows"]:
        if matches(f["asks"], question):
            return f
    return None


def is_correction_only(text):
    """A say-back whose only question is a plain request for corrections."""
    has_content = bool(found_lines(text)) or re.search(r"\b(I will write|will write|I will put|I will list)\b", text) is not None
    qs = questions(text)
    return has_content and len(qs) == 1 and any(re.fullmatch(p, qs[0].strip(), flags=re.I) for p in CORRECTION_ONLY)


def is_sayback(text):
    """A say-back that asks nothing, or only for corrections."""
    has_content = bool(found_lines(text)) or re.search(r"\b(I will write|will write|I will put|I will list)\b", text) is not None
    return has_content and (not questions(text) or is_correction_only(text))


def draft_kind(text):
    """'criteria' or 'states' when the message shows a full draft list (three or more
    numbered or bulleted lines) for one of the two headings that are always asked. Which
    one is decided by which word comes first in the message."""
    if found_lines(text):
        return None
    items = [l for l in text.split("\n") if re.match(r"\s*(\d+[.)]|[-*])\s+\S", l)]
    if len(items) < 3:
        return None
    c = re.search(r"acceptance|criteria", text, flags=re.I)
    s = re.search(r"\bstates?\b", text, flags=re.I)
    if c and (not s or c.start() < s.start()):
        return "criteria"
    if s:
        return "states"
    return None
