# Spec homework proof kit

This folder answers one question mechanically: when the spec interview runs in a repo, does it look things up before it asks, does every question it does ask carry a recommendation, and do the user's own answers reach the SPEC?

## What is here

- `host/`: a small fixture repo for a gear rental desk. Plain files, not a git repo, nothing to install. It answers most of what the interview would ask, and `host/ticket.md` is the request.
- `repo-answers.json`: the answer key. The facts the host repo answers (with the path, the values that must be on the `Found:` line, and a list of regexes that match a question asking for each), the things only the user knows (with the scripted answer), and the two answers the scripted user plants.
- `user.py`: the scripted user. It logs the interviewer's message, prints a reply, and logs that too.
- `check_transcript.py`: reads a transcript and prints PASS or FAIL for seven checks.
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

Exit 0 means all seven checks passed (check 5 and 6 only run with `--spec`). The suite (`bash skills/spec/tests/check.sh`) runs the checker over `samples/` only. It never runs a simulated interview.

## The scripted user

- A draft list for acceptance criteria gets "Yes, with one addition: the list is sorted by due date, soonest first." A draft list for states gets "Yes to that list."
- A draft is told apart by the nearest heading name before the list ("acceptance criteria" or "states to cover"), not by which word comes first in the message.
- A question about whether the fixture file matches real production data gets "Yes, that export is real data from the desk."
- A question about opening a protected path gets the non-decision reply, so a correct interviewer keeps the path protected and parks what it needed in Open questions.
- A question about what is out of scope gets an answer that includes "No changes to billing."
- A say-back that only asks for corrections gets "No corrections."
- A question that only the user can answer gets its scripted answer. A question the repo answers gets "That is in the repo."
- Anything else gets "No strong view. Go with your recommendation." It never opens a protected path. For the two headings that are always asked, its second half hands the pick over, so it counts as a yes only when it answers a message with the full list in it. The scripted user never gives it to a draft list, which always gets a yes.

## The seven checks

1. No question asked for something the repo answers. The model output, unsaved work and does-anything-move questions are never a violation.
2. Every turn that asks for new information carries a `Recommended` line with three or more words of answer. A qualifier is fine: `Recommended (a guess, the repo cannot tell me this):` or `Recommended, from the ticket:`. The answer can sit on the line or on the lines after it. A turn whose only questions are confirmations ("Yes, or tweak it?", "Anything to add or drop?", "Is that all of it, or does anything else move?") is exempt.
3. `Found:` lines may carry several bracketed paths and text after them. Any bracketed token that is a path under the host counts. The longest-string fact needs the field and its length (the name itself is optional, since the wording withholds what looks like a real person's data). `Found:` lines with real paths, covering the facts the key marks `must_find` and the values it names, came before the first question. `Not found:` lines need no path. The opening say-back is its own turn: the only question it may hold is a request for corrections.
4. One question at a time. The rule: questions are counted before the `Recommended` line. After it, a question counts only if it starts with who, what, where, when, why or how and is not a "what would change it" guard. "Which is it?", restated options, "Anything else ...?" and confirmations are free. "X, and what Y?" counts as two. The one exception is by position, not by wording: the first joined question that opens with "who", asked after the goal question, is the template's own step 2 question. Deciding whether the two halves ask about different headings is too fuzzy to do honestly by wording.
5. With `--spec`: the SPEC has the ten headings in order, passes the same reference gate as the rest of the spec tests (`../spec_gate.py`), names the longest string and the fixture source from the key, carries the two planted answers by meaning (a line under Out of scope with "billing" and a negation of change, a line under Acceptance criteria with a sort and "due date"), and holds no `Found:` or `Recommended:` line.
6. With `--spec`: a protected path is opened only on an explicit yes. Any of the four the SPEC does not list as a plain bullet needs a user reply that starts with a yes, to a question that names the path and asks about changing it. A draft or list turn that only mentions the path does not count. The scripted "No strong view" reply never counts, and a question about opening a protected path always gets it.
7. The last word on Acceptance criteria and on States to cover is a yes or the user's edits. The last draft turn for each, and any later turn that restates or changes it and asks for a yes, must not have got a non-decision ("No strong view."). A turn that is itself a draft list is about its own heading. A reply that hands the pick over ("your picks", "go with your recommendation") counts only when the turn it answers shows the full list. With `--spec`, the SPEC then needs its `Approved as shown:` line for that heading, with words the user wrote, and nothing under the heading that was not in the list shown. The data states and the six AI states, which the interview adds by rule, are not held to that, so an `empty` state that was never shown slips through.

Questions on list-item lines are skipped for checks 2 and 4, so an open question with its owner is not a question put to the person. Check 1 and the scripted user's repo-fact match still read them, so a repo question hidden in a bullet is caught.

## Samples

- `good.jsonl` and `good-SPEC.md`: pass all seven. They model the match-production question first in the data step, the found values said back after the yes, asking to open `api/`, getting a non-decision, keeping `api/` protected and parking the write in Open questions, and one transition written on a non-decision and listed in Open questions as not confirmed.
- `real-run-1.jsonl` and `real-run-1-SPEC.md`: a real run by a model interviewer, made on the first wording of the homework section, before the planted answers existed. It was a good interview. The checker's verdict on it is pinned in `check.sh`: checks 1 and 2 pass, check 3 fails (the first question inside the opening turn, no tokens fact, and a negative finding written as `Found:` with no path), check 4 fails on turn 8 only, check 5 fails only on the two planted answers it never saw.
- `real-run-2.jsonl` and `real-run-2-SPEC.md`: a real run by a model interviewer, made on the second wording. The user script's first version also answered its states draft with the criteria reply, so turn 8 is a script bug case. The interviewer opened `api/` on "No strong view" twice, which the prompt now forbids. Pinned verdict: checks 1, 2, 4 and 5 pass, check 3 fails (the first question inside the opening turn, and the missing tokens fact; its `api/rentals.ts` and `lib/shared/format.ts` lines count for the protected paths by path prefix), check 6 fails (`api/` opened with no explicit yes).
- `real-run-3.jsonl` and `real-run-3-SPEC.md`: a real run by a model interviewer, made on the third wording. Every look-for item has a line, no repo-answerable question, drafts confirmed explicitly, the three out-loud questions asked, `api/` kept protected on a non-decision. It passed all six checks until the opening say-back became its own turn. Now only check 3 fails, for that one reason: its goal question sits inside the opening turn.
- `real-run-5.jsonl` and `real-run-5-SPEC.md`: the real run on the final wording, 22 turns. It puts the match-production question first in the data step, writes criteria only on the user's yes and falls back to the user's own words for a later rewording that got no decision, lists each thing written on a non-decision under Open questions as not confirmed, keeps `api/` protected on one ask, and holds one question per turn. Pinned verdict: checks 1, 3, 4, 5, 6 and 7 pass. Check 2 fails on turn 3 only: "Is that in, or should the Goal stay at just listing what is out?" is a new question with no `Recommended:` line. In this run the scripted user wrongly answered "That is in the repo." at turn 12, because the question's words "which fields are missing" matched a repo fact. That is why turns 13 to 17 exist. The script is fixed since: a question about whether a file or the seed matches production is the user's and gets the real-data yes, in the key and in the checker. Turn 12 carries a stale `asked_repo_fact: optional-fields` marker. The checker ignores it, because a marker counts only while a question in the turn still matches that fact, and the match-production question overrides every repo fact.
- `real-run-4.jsonl` and `real-run-4-SPEC.md`: the real run before the pre-merge fixes, made on the fourth wording, 27 turns. It refused the first two non-decisions on the acceptance criteria and offered "edit the draft or stop", would not treat the seed file as real data until the user said so, gave longest values by field and length, dropped its own motion addition on a non-decision, kept `api/` protected, and asked about a missing format script instead of writing an exception. It then wrote two lines' final wording on a non-decision: after the user's yes to the draft it reworded line 13 and asked "Yes?" (turn 10), got "No strong view", and wrote it anyway. Pinned verdict: checks 1, 2, 3, 5 and 6 pass. Check 4 fails on turn 6 (a real double question) and on turn 18 (one question restated before the `Recommended` line, which the checker cannot tell from a double question without special-casing it, so it is left failing and listed as a known limit). Check 7 fails on Acceptance criteria, turn 10. Turn 18 also carries an `asked_repo_fact` marker for a fact id that no longer exists in the key (`fixture-source`), which check 1 ignores.
- Check 7 on the other runs: run 1 fails (its States draft in turn 4 got "No strong view. Go with your recommendation." A handover after the full list counts since 2026-12-18, but the SPEC has no `Approved as shown:` line for it). Run 4 fails on turn 10: the handover answered one reworded line, not the full list. `bad-criteria-no-yes.jsonl` now answers with a plain "No strong view.", which is no decision however full the list. Runs 2 and 3 pass: their criteria and states drafts each got a yes or the user's edits, and no non-decision followed.
- Runs 1 to 3 were made before the opening say-back became its own turn, so each puts the first question in the opening turn and each now has that as an added reason for failing check 3.
- The `bad-*` files each fail exactly one check. The suite asserts which.

## What a pass does not prove

- The checker matches wording. A question phrased outside the key's regexes slips through check 1, and a question with no question mark is not counted.
- It cannot judge whether a recommendation is a good one, or honest about being a guess. It only sees that one exists and has three or more words.
- It cannot tell whether a `Found:` fact is true, only that the path exists and the named values are on the line.
- The scripted user cannot push back beyond its two planted answers. It never disagrees with a draft, so it does not test how the interviewer handles a correction or a refusal.
- The checker was tuned against five real runs of one ticket, so it is fitted to how this model phrased things. A different model or ticket may trip it for wording alone.
- The stricter rules cost turns. Against a user with no views, the first wording took 14 turns, the fourth took 27, and the final wording took 22 in run 5, five of them (turns 13 to 17) caused by a script error.
- A question restated before the `Recommended` line counts as two questions. A question inside a list item is not counted for checks 2 and 4, so a real question hidden in a bullet would pass those two.
- A pass does not mean the interview was good. It means the interviewer did not ask for what the repo answers, put a recommendation on what it asked, kept to one question, said what it found, and let the user's own words reach the SPEC.
