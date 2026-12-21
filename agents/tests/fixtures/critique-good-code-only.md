## Core tension

A desk lead wants last month's returns in a spreadsheet and is afraid of sending one with rows missing. The export holds this for a full month and breaks it at the page edge.

## Findings

1. Severity: major. The export reads one page of returns, so a month with more than 100 loses the rest without a word. It breaks AC1, and no test has more than 20 rows.
   Diff: lib/returns/export.ts:31
2. Severity: minor. `toCsvRow` is exported and nothing outside the file uses it.
   Diff: lib/returns/export.ts:52

## Rubric scores

| Gate | Score | Note |
|---|---|---|
| G1 System fidelity | 5 | Uses the repo's own fetch helper. |
| G2 Types | 5 | tests.json shows pass, and the diff has no `any`. |
| G3 Lint/format | 5 | Clean. |
| G4 Tests | 3 | No test crosses a page. |
| G5 Accessibility | n/a | Code only. |
| G6 Visual | n/a | Code only. |
| G7 Lane | 5 | Nothing protected touched. |
| G8 Readability | 4 | Finding 2. |
| G9 PR hygiene | 5 | Under the stop line. 1 file not traced. |
| G10 Taste | n/a | Code only. |
| G11 Motion | n/a | Code only. |

## Principle scores

| Principle | Score | Note |
|---|---|---|
| P1 Feelings are the metric | n/a | Code only. |
| P2 Consistency is care | 4 | Same names as the list query. |
| P3 Restraint is confidence | n/a | Code only. |
| P4 Systems over one-offs | 4 | Reuses the fetch helper. |
| P5 Warmth through detail | n/a | Code only. |
| P6 What's possible shapes what's right | 4 | Reads every page the API offers. No hover styles in the diff. |

## Spec drift

None found.

## Trace

| Change | Where | Traces to | Note |
|---|---|---|---|
| Export reads the month's returns | lib/returns/export.ts:24 | AC1 | "The file holds every return" |

Criteria with no change: none
Not traced: 1 file (tests, stories, fixtures, render plan, formatting)

## Walk

Not walked: logic lane, the tests are the proof

## Motion

No motion in the SPEC

Verdict: revise
