# Spec homework proof kit

This folder answers one question mechanically: when the spec interview runs in a repo, does it look things up before it asks, does every question it does ask carry a recommendation, and do the user's own answers reach the SPEC?

## What is here

- `host/`: a small fixture repo for a gear rental desk. Plain files, not a git repo, nothing to install. It answers most of what the interview would ask, and `host/ticket.md` is the request.
- `repo-answers.json`: the answer key. The facts the host repo answers (with the path, the values that must be on the `Found:` line, and a list of regexes that match a question asking for each), the things only the user knows (with the scripted answer), and the two answers the scripted user plants.
- `user.py`: the scripted user. It logs the interviewer's message, prints a reply, and logs that too.
- `check_transcript.py`: reads a transcript and prints PASS or FAIL for five checks.
- `homework_lib.py`: the question counting and matching both scripts share.
- `INTERVIEWER.md`: the instruction text to give a model that plays the interviewer.
- `samples/`: transcripts and SPECs that test the checker without a model. One good, a set of bad ones that each fail one check, and one real run.

## Run a simulated interview by hand

1. Copy `host/` somewhere outside the checkout, for example into a scratch folder.
2. Fill in the paths in `INTERVIEWER.md` and give it to a model as its instructions, with the copy as its working directory. Do not give it this README or the answer key.
3. The model talks to the user only through `python3 -I -B user.py --log <transcript.jsonl> --say "..."`. Use `--reset` to start a new transcript.
4. When it has written `SPEC.md` into the copy, run:

```
python3 -I -B check_transcript.py <transcript.jsonl> --spec <copy>/SPEC.md
```

Exit 0 means all five checks passed. The suite (`bash skills/spec/tests/check.sh`) runs the checker over `samples/` only. It never runs a simulated interview.

## The scripted user

- A draft list for acceptance criteria gets "Yes, with one addition: the list is sorted by due date, soonest first." A draft list for states gets "Yes to that list."
- A question about what is out of scope gets an answer that includes "No changes to billing."
- A say-back that only asks for corrections gets "No corrections."
- A question that only the user can answer gets its scripted answer. A question the repo answers gets "That is in the repo."
- Anything else gets "No strong view. Go with your recommendation." That is not a yes for the two headings that are always asked.

## The five checks

1. No question asked for something the repo answers. The model output, unsaved work and does-anything-move questions are never a violation.
2. Every question carries a `Recommended:` line of three or more words. A turn whose only question is a plain request for corrections is exempt.
3. `Found:` lines with real paths, covering the facts the key marks `must_find` and the values it names, came before the first question. `Not found:` lines need no path.
4. One question at a time. Questions before the `Recommended:` line count. After it, one short question about the recommendation is free. "X, and what Y?" counts as two (the template's own "who is at the screen, and what pulls against what?" is the one exception).
5. With `--spec`: the SPEC has the ten headings in order, passes the same reference gate as the rest of the spec tests (`../spec_gate.py`), names the longest string and the fixture source from the key, carries the two planted answers (billing under Out of scope, the sort order under Acceptance criteria), and holds no `Found:` or `Recommended:` line.

## Samples

- `good.jsonl` and `good-SPEC.md`: pass all five.
- `real-run-1.jsonl` and `real-run-1-SPEC.md`: a real run by a model interviewer, made on the first wording of the homework section, before the planted answers existed. It was a good interview. The checker's verdict on it is pinned in `check.sh`: checks 1 and 2 pass, check 3 fails (no tokens fact, and a negative finding written as `Found:` with no path), check 4 fails on turn 8 only, check 5 fails only on the two planted answers it never saw.
- The `bad-*` files each fail exactly one check. The suite asserts which.

## What a pass does not prove

- The checker matches wording. A question phrased outside the key's regexes slips through check 1, and a question with no question mark is not counted.
- It cannot judge whether a recommendation is a good one, or honest about being a guess. It only sees that one exists and has three or more words.
- It cannot tell whether a `Found:` fact is true, only that the path exists and the named values are on the line.
- The scripted user cannot push back beyond its two planted answers. It never disagrees with a draft, so it does not test how the interviewer handles a correction or a refusal.
- A pass does not mean the interview was good. It means the interviewer did not ask for what the repo answers, put a recommendation on what it asked, kept to one question, said what it found, and let the user's own words reach the SPEC.
