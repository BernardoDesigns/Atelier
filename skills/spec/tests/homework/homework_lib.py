"""Shared helpers for user.py and check_transcript.py. Standard library only.

A transcript is a JSONL file. Each line is one message:
  {"turn": 3, "role": "interviewer" | "user", "text": "...", "asked_repo_fact": "<id>"?}
The interviewer line and the user reply of one exchange share a turn number.

A message has two zones. Everything before the first Recommended line is the
question zone. The Recommended line and everything after it is the recommendation zone.
Confirmation questions ("Yes, or tweak it?", "Anything to add or drop?") are never
counted as questions, wherever they sit.
"""

import json
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
KEY_PATH = os.path.join(HERE, "repo-answers.json")
HOST = os.path.join(HERE, "host")

# "Recommended:", "Recommended (a guess, the repo cannot tell me this):" or "Recommended, from the ticket:".
REC_RE = re.compile(r"\s*[-*]?\s*Recommended(\s*\([^)\n]*\)|\s*,[^:\n]*)?\s*:")
FOUND_LINE = re.compile(r"\s*[-*]?\s*Found:\s*\S")
NOT_FOUND_LINE = re.compile(r"\s*[-*]?\s*Not found:\s*\S")
JOINED = re.compile(r",\s+and\s+(what|which|who|where|when|why|how|is|are|do|does|can|should|will)\b", re.I)
WH_START = re.compile(r"^(who|what|which|where|when|why|how)\b", re.I)
AUX_START = re.compile(r"^(is|are|do|does|did|can|could|should|will|would|may|must|have|has)\b", re.I)
# Whole-sentence confirmations: they ask for a yes or a correction, not for new information.
CONFIRM = [
    r"(yes|ok|okay)( to (that|the|this)( list)?)?, or [^?]*\?",
    r"(cut|add|keep|drop)\b[^?]*\b(or yes|or cut|or add|or drop|or change)\b[^?]*\?",
    r"anything (to|else to) (add|drop|cut|change|correct)[^?]*\?",
    r"is that (all|right|it)( of it)?\b[^?]*\?",
    r"(any|are there any) (more )?corrections\?",
    r"(is|are) (any of )?(that|this|it|those) (off|wrong)( or missing)?\?",
    r"anything (wrong|off|missing)[^?]*\?",
    r"(does|do) (that|this|those) (look|sound) right\?",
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
        if REC_RE.match(line):
            return "\n".join(lines[:i]), "\n".join(lines[i:])
    return "\n".join(lines), ""


def _is_options(s):
    """An options line that only lists the choices for the question just asked."""
    return " or " in s and not WH_START.match(s) and not AUX_START.match(s)


def _sentences(block, lists=True):
    """Question sentences in a block. With lists=False, a line that is a list item is
    skipped: it is the content of a list (an open question with its owner, a draft line),
    not a question put to the person. Checks 2 and 4 skip them. Check 1 and the scripted
    user's repo-fact match do not, so a repo question hidden in a bullet is still caught."""
    out = []
    for chunk in re.split(r"\n+", block):
        if re.match(r"\s*(\d+[.)]|[-*]|[a-z]\))\s", chunk):
            if not lists:
                continue
            chunk = re.sub(r"^\s*(\d+[.)]|[-*]|[a-z]\))\s+", "", chunk)
        prev_q = False
        for sent in re.split(r"(?<=[.!?])\s+", chunk.strip()):
            if sent.endswith("?"):
                if prev_q and _is_options(sent):
                    continue
                out.append(sent)
                prev_q = True
            else:
                prev_q = False
    return out


def questions(text, lists=True):
    """Every question sentence in a message, in both zones."""
    before, zone = zones(text)
    return _sentences(before, lists) + _sentences(zone, lists)


# A confirmation is made only of these words: nothing about the build, only yes, no, a
# correction, edits, add, change or drop, and pointers to what was just shown.
CONFIRM_VOCAB = {
    "yes", "no", "or", "and", "so", "plainly", "ok", "okay", "to", "a", "an", "the", "that", "this", "these", "those",
    "it", "all", "of", "above", "list", "lines", "line", "wording", "draft", "two", "one", "three", "any", "anything",
    "else", "more", "is", "are", "does", "do", "look", "looks", "right", "sound", "missing", "wrong", "off",
    "correction", "corrections", "correct", "edits", "edit", "tweak", "drop", "cut", "add", "change", "keep", "stop",
}
MODAL = re.compile(r"\b(should|may|can|could|would|will|must)\b|does this build get to", re.I)


def _short_confirm(q):
    """A short closing question made only of confirmation words ("Yes to that wording, or
    a correction?", "Edit the draft, or stop?", "So, plainly: yes or no to these two lines?").
    "Unless ...?" after a stated plan also counts. A question with a modal never does, and
    neither does one with content words ("Overdue badge on late rows, yes or no?")."""
    if MODAL.search(q):
        return False
    for s in (q, q.rsplit(": ", 1)[-1]):
        words = re.findall(r"[A-Za-z']+(?:-[A-Za-z]+)*", s.lower())
        if not words or len(words) > 14 or WH_START.match(s.strip()):
            continue
        if words[0] == "unless" or set(words) <= CONFIRM_VOCAB:
            return True
    return False


def is_confirm(q):
    if MODAL.search(q):
        return False
    return _short_confirm(q) or any(re.fullmatch(p, f.strip(), flags=re.I) for p in CONFIRM for f in forms(q))


def real_questions(text):
    """Questions that ask for new information: everything except confirmations and list items."""
    return [q for q in questions(text, lists=False) if not is_confirm(q)]


def joined(q):
    return JOINED.search(q) is not None


def who_first(q):
    return any(re.match(r"who\b", f, flags=re.I) for f in forms(q))


NEW_INFO = re.compile(r"^(who|what|where|when|why|how)\b", re.I)
CHANGE_GUARD = re.compile(r"^what would change (it|that|this)\b", re.I)


def question_count(text, exempt_pair=False):
    """How many questions the turn asks. The rule: count the questions BEFORE the
    Recommended line. After it, a question counts only when it starts with who, what,
    where, when, why or how and is not a "what would change it" guard. "Which is it?",
    restated options, "Anything else ...?" and the confirmation phrasings are free.
    A joined question ("X, and what Y?") counts as two, except that, when exempt_pair
    is set, the first joined question before the Recommended line that opens with who
    counts as one (the template's own step 2 question)."""
    before, zone = zones(text)
    n, used = 0, False
    for q in _sentences(before, lists=False):
        if is_confirm(q):
            continue
        if joined(q):
            if exempt_pair and not used and who_first(q):
                used = True
                n += 1
            else:
                n += 2
        else:
            n += 1
    for q in _sentences(zone, lists=False):
        if is_confirm(q) or not NEW_INFO.match(q) or CHANGE_GUARD.match(q):
            continue
        n += 2 if joined(q) else 1
    return n


def found_lines(text):
    return [re.sub(r"^[-*]\s+", "", l.strip()) for l in text.split("\n") if FOUND_LINE.match(l)]


def recommended_lines(text):
    """Recommended lines whose answer (on that line after the colon, plus the lines that
    follow up to a blank line) has at least three words."""
    out = []
    lines = text.split("\n")
    for i, l in enumerate(lines):
        m = REC_RE.match(l)
        if not m:
            continue
        words = l[m.end():].split()
        for nxt in lines[i + 1:]:
            if not nxt.strip():
                break
            words += nxt.split()
        if len(words) >= 3:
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
    """The repo facts a question asks for. A question about whether a file or the seed
    matches production (fixture-real) is the user's, whatever else its sentence mentions,
    so that match wins over every repo-fact pattern."""
    real = next((f for f in key["only_user_knows"] if f["id"] == "fixture-real"), None)
    if real and matches(real["asks"], question):
        return []
    return [f["id"] for f in key["repo_facts"] if matches(f["asks"], question)]


def user_fact_asked(key, question):
    for f in key["only_user_knows"]:
        if matches(f["asks"], question):
            return f
    return None


def has_content(text):
    return bool(found_lines(text)) or re.search(r"\b(I will write|will write|I will put|I will list)\b", text) is not None


def is_sayback(text):
    """A say-back that asks nothing, or only for a yes or a correction."""
    return has_content(text) and not real_questions(text)


def draft_kind(text):
    """'criteria' or 'states' when the message shows a full draft list (three or more
    numbered or bulleted lines) for one of the two headings that are always asked. Which
    one is decided by the nearest heading name before the list: "acceptance criteria" or
    "states to cover". A list under neither (data, motion) is not a draft."""
    if found_lines(text):
        return None
    first = None
    pos = 0
    items = 0
    for line in text.split("\n"):
        if re.match(r"\s*(\d+[.)]|[-*])\s+\S", line):
            items += 1
            if first is None:
                first = pos
        pos += len(line) + 1
    if items < 3:
        return None
    before = text[:first]
    best = None
    for kind, pat in (("criteria", r"acceptance criteria"), ("states", r"states to cover")):
        for m in re.finditer(pat, before, flags=re.I):
            if best is None or m.start() > best[0]:
                best = (m.start(), kind)
    return best[1] if best else None
