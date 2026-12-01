# Spec homework proof kit

This folder answers one question mechanically: when the spec interview runs in a repo, does it look things up before it asks, and does every question it does ask carry a recommendation?

## What is here

- `host/`: a small fixture repo for a gear rental desk. Plain files, not a git repo, nothing to install. It answers most of what the interview would ask, and `host/ticket.md` is the request.
- `repo-answers.json`: the answer key. The facts the host repo answers (with the path and a list of regexes that match a question asking for each), and the things only the user knows (with the scripted answer).
- `user.py`: the scripted user. It logs the interviewer's message, prints a reply, and logs that too.
- `check_transcript.py`: reads a transcript and prints PASS or FAIL for five checks.
- `INTERVIEWER.md`: the instruction text to give a model that plays the interviewer.
- `samples/`: hand-written transcripts and SPECs that test the checker without a model. One good, six bad, each failing one check.

## Run a simulated interview by hand

1. Copy `host/` somewhere outside the checkout, for example into a scratch folder.
2. Fill in the paths in `INTERVIEWER.md` and give it to a model as its instructions, with the copy as its working directory. Do not give it this README or the answer key.
3. The model talks to the user only through `python3 -I user.py --log <transcript.jsonl> --say "..."`. Use `--reset` to start a new transcript.
4. When it has written `SPEC.md` into the copy, run:

```
python3 -I check_transcript.py <transcript.jsonl> --spec <copy>/SPEC.md
```

Exit 0 means all five checks passed. The suite (`bash skills/spec/tests/check.sh`) runs the checker over `samples/` only. It never runs a simulated interview.

## The five checks

1. No question asked for something the repo answers.
2. Every question carries a `Recommended:` line. An opening say-back that only asks for corrections is exempt.
3. `Found:` lines with real paths, covering the facts the key marks `must_find`, came before the first question.
4. One question at a time.
5. With `--spec`: the SPEC has the ten headings in order, passes the same reference gate as the rest of the spec tests (`../spec_gate.py`), names the longest string and the fixture source from the key, and holds no `Found:` or `Recommended:` line.

## What it proves and what it does not

It proves the checker catches the six planted mistakes and passes a clean run, and that a real run, if you do one, can be scored the same way every time.

It does not prove the model interviews well. The checker matches wording. A question phrased outside the key's regexes slips through check 1, and a question with no question mark is not counted. It cannot judge whether a recommendation is a good one, only that it exists. The scripted user never pushes back, so it does not test how the interviewer handles a correction.
