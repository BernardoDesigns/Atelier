<!--
What one branch ran into, kept in docs/atelier-findings/<branch>.md so the next build reads it.
guardrails/findings-file.sh prints the path. Delete this comment first, and a section with nothing in it.
One line per finding, newest last, in this form:
- YYYY-MM-DD, <lane>: <what bit>. Instead: <what to do>.
The words after the lane are the PR body's Finding line, word for word.
/wrap adds "Offered YYYY-MM-DD." to a line once it has been put up as a rule for every project.
Reversals are calls that flipped, one row each, newest last, the same row as in the PR body:
| 2026-12-16 10:48 | Photo layout: built B, the owner picked A, centred | preview, before merge | 2 minutes of CSS |
A test that fails now and then goes under ## Known failures in the shared docs/atelier-findings.md instead.
-->
# Atelier findings: <branch>

## Findings

## Reversals

| When | What flipped | Caught at | Cost |
|---|---|---|---|
