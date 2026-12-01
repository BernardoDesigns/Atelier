"""The scripted user for a simulated spec interview.

Run:  python3 -I user.py --log <transcript.jsonl> --say "<the interviewer's whole message>"
      python3 -I user.py --log <transcript.jsonl> --reset

It appends the interviewer's message to the transcript verbatim with a turn number,
prints the user's reply, and appends that too. Replies, in this order:
  1. a question that matches an only_user_knows entry gets the scripted answer;
  2. a question that asks for something the repo answers gets "That is in the repo."
     and the interviewer's turn is marked asked_repo_fact: <id>;
  3. a say-back of found facts or of what will be written gets "yes";
  4. anything else gets "No strong view. Go with your recommendation."
It never volunteers information. Deterministic, no model, standard library only.
There is no planted wrong assumption: a say-back always gets "yes".
"""

import argparse
import os
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import homework_lib as lib  # noqa: E402

DEFAULT = "No strong view. Go with your recommendation."
IN_REPO = "That is in the repo."


def reply_to(text, key):
    """Returns (reply, first repo fact id asked or None)."""
    qs = lib.questions(text)
    repo_ids = []
    for q in qs:
        repo_ids.extend(i for i in lib.repo_facts_asked(key, q) if i not in repo_ids)
    for q in qs:
        fact = lib.user_fact_asked(key, q)
        if fact:
            return fact["answer"], (repo_ids[0] if repo_ids else None)
    if repo_ids:
        return IN_REPO, repo_ids[0]
    if lib.is_sayback(text):
        return "yes", None
    return DEFAULT, None


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--log", required=True)
    ap.add_argument("--say")
    ap.add_argument("--reset", action="store_true")
    args = ap.parse_args()
    if args.reset:
        open(args.log, "w", encoding="utf-8").close()
    if args.say is None:
        if not args.reset:
            ap.error("--say is required unless --reset is given alone")
        return
    key = lib.load_key()
    turn = max([r["turn"] for r in lib.read_log(args.log)] or [0]) + 1
    reply, repo_id = reply_to(args.say, key)
    record = {"turn": turn, "role": "interviewer", "text": args.say}
    if repo_id:
        record["asked_repo_fact"] = repo_id
    lib.append_log(args.log, record)
    lib.append_log(args.log, {"turn": turn, "role": "user", "text": reply})
    print(reply)


if __name__ == "__main__":
    main()
