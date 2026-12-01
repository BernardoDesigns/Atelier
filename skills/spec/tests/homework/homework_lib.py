"""Shared helpers for user.py and check_transcript.py. Standard library only.

A transcript is a JSONL file. Each line is one message:
  {"turn": 3, "role": "interviewer" | "user", "text": "...", "asked_repo_fact": "<id>"?}
The interviewer line and the user reply of one exchange share a turn number.
"""

import json
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
KEY_PATH = os.path.join(HERE, "repo-answers.json")
HOST = os.path.join(HERE, "host")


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


def speech(text):
    """The part of a message that can hold a question: drop Recommended: and Found:
    lines, blockquote lines (quoted template text) and fenced code blocks."""
    keep, fenced = [], False
    for line in text.split("\n"):
        s = line.strip()
        if s.startswith("```"):
            fenced = not fenced
            continue
        if fenced or s.startswith(">"):
            continue
        s = re.sub(r"^[-*]\s+", "", s)
        if re.match(r"(Recommended|Found):", s):
            continue
        keep.append(line)
    return "\n".join(keep)


def questions(text):
    """Each question sentence in a message, in order."""
    out = []
    for chunk in re.split(r"\n+", speech(text)):
        for sent in re.split(r"(?<=[.!?])\s+", chunk.strip()):
            if sent.endswith("?"):
                out.append(sent)
    return out


def found_lines(text):
    return [re.sub(r"^[-*]\s+", "", l.strip()) for l in text.split("\n")
            if re.match(r"\s*[-*]?\s*Found:\s*\S", l)]


def recommended_lines(text):
    return [l for l in text.split("\n") if re.match(r"\s*[-*]?\s*Recommended:\s*\S", l)]


def matches(patterns, question):
    return any(re.search(p, question, flags=re.I) for p in patterns)


def repo_facts_asked(key, question):
    return [f["id"] for f in key["repo_facts"] if matches(f["asks"], question)]


def user_fact_asked(key, question):
    for f in key["only_user_knows"]:
        if matches(f["asks"], question):
            return f
    return None


def is_correction_ask(question):
    return re.search(r"\b(correct\w*|wrong|off|miss\w*|change\w*)\b", question, flags=re.I) is not None


def is_sayback(text):
    """A say-back states found facts or what will be written, and its only question
    (if any) asks for corrections."""
    qs = questions(text)
    has_content = bool(found_lines(text)) or re.search(r"\b(I will write|will write|I will put|I will list)\b", text) is not None
    return has_content and all(is_correction_ask(q) for q in qs) and len(qs) <= 1
