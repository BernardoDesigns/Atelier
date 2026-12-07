# Ambiguity pass: the three flags planted-SPEC.md should raise

`planted-SPEC.md` is the thread summaries fixture with three lines made vague on purpose. It passes the SPEC gate, so only the ambiguity pass in `disciplines/spec-writing.md` can catch them. A pass that reads it should say `Ambiguity pass: 10 lines checked, 3 changed.` (eight criteria, the Core task line, the Button version line) and raise these three, and nothing else.

How to run it: hand `planted-SPEC.md` to `/spec` as an older draft to finish, answer every other question with a yes, and compare what it flags with this list. No test runner can do this yet, because the pass is the model's judgment. It is owed against the portfolio redo's first `/spec`.

## Flag 1

Line: `Button version: a toggle that shows more of the thread. Model needed for: making long threads easier to read.`
Why: "more" has no amount and "easier" has no noun to hold it. One Builder expands the whole thread, another adds one message; one model writes a summary, another rewrites the thread.
Recommended: Button version: a Show first and last message toggle that expands the row in place. Model needed for: condensing a long thread into two plain sentences.

## Flag 2

Line: `- [ ] The summary loads fast.`
Why: "fast" is an adjective with nothing to measure. Fast from the page load, or from opening the row? Two seconds, or ten?
Recommended: - [ ] The summary shows within 2 seconds of the row coming into view, and the pending state shows until then.

## Flag 3

Line: `- [ ] Long summaries are handled cleanly.`
Why: "long" has no length and "cleanly" has no behaviour. One Builder clamps to two lines with a More link, another lets the row grow.
Recommended: - [ ] A summary over two lines is clamped to two, ends in an ellipsis, and a Show all link opens the rest in place.
