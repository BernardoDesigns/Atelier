<!--
The shared list, docs/atelier-findings.md. Delete this comment first.
Findings and reversals go in a file per branch, docs/atelier-findings/<branch>.md, from
atelier-findings-pr.md, so two open pull requests never clash here. A project older than that keeps
its earlier lines in this file, and they still count.
Known failures are tests that fail now and then, or that somebody couldn't make pass. One line per test,
with each time it was seen. The second time, fixing it comes before the next feature, and the fix takes
the line out. Only the owner's words let one stand:
- e2e/lock.e2e.ts frees the images | 2026-12-24 #247 | 2026-12-26 #282
- lib/actions.test.ts read-only folder | 2026-12-25 #268 | left: "fine, that one is only the container"
-->
# Atelier findings

## Known failures
