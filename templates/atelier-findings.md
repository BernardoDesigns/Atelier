<!--
What builds in this repo ran into, kept in docs/atelier-findings.md so the next build reads it.
Delete this comment first. One line per finding, newest last, in this form:
- YYYY-MM-DD, <lane>: <what bit>. Instead: <what to do>.
The words after the lane are the PR body's Finding line, word for word.
/wrap adds "Offered YYYY-MM-DD." to a line once it has been put up as a rule for every project.
Reversals are calls that flipped, one row each, newest last, the same row as in the PR body:
| 2026-12-16 10:48 | Photo layout: built B, the owner picked A, centred | preview, before merge | 2 minutes of CSS |
Known failures are tests that fail now and then, or that somebody couldn't make pass. One line per test,
with each time it was seen. The second time, fixing it comes before the next feature, and the fix takes
the line out. Only the owner's words let one stand:
- e2e/lock.e2e.ts frees the images | 2026-12-24 #247 | 2026-12-26 #282
- lib/actions.test.ts read-only folder | 2026-12-25 #268 | left: "fine, that one is only the container"
-->
# Atelier findings

## Findings

## Reversals

| When | What flipped | Caught at | Cost |
|---|---|---|---|

## Known failures
