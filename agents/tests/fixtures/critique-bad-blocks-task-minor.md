## Core tension

Desk staff need speed at the counter, but a return can never be lost. The build is quick on the happy path and breaks the promise on a failed save: the row drops off the list with nothing kept.

## Findings

1. Severity: minor. Blocks the core task: up to a day, for anyone who hits the daily limit just before midnight UTC with a clock that runs fast. Rare, so it ranks first only because nothing else is major. The client works out when the limit lifts from its own clock, so the Return button stays disabled until the clock catches up.
   Diff: app/rentals/limit.ts:14
2. Severity: minor. The Return button label sits a little low against its icon at the narrowest width.
   Screenshot: .atelier/renders/rentals/default.light.sm.png

## Rubric scores

| Gate | Score | Note |
|---|---|---|
| G1 System fidelity | 4 | System button and toast. |
| G2 Types | 5 | tests.json shows pass. |
| G3 Lint/format | 5 | Clean. |
| G4 Tests | 4 | The drop-after-5-seconds path is tested, as AC3 asks. |
| G5 Accessibility | 4 | axe clean. |
| G6 Visual | 4 | First build, no baseline. |
| G7 Lane | 5 | Nothing protected touched. |
| G8 Readability | 4 | Clear names. |
| G9 PR hygiene | 4 | Under the stop line and the cap. 3 files not traced. |
| G10 Taste | 3 | See principles. |
| G11 Motion | n/a | No motion in the SPEC. |

## Principle scores

| Principle | Score | Note |
|---|---|---|
| P1 Feelings are the metric | 2 | A return that silently vanishes is the one thing staff were told could not happen. |
| P2 Consistency is care | 4 | Matches the list screen. |
| P3 Restraint is confidence | 4 | Calm. |
| P4 Systems over one-offs | 4 | System parts only. |
| P5 Warmth through detail | 3 | The error copy is generic. |
| P6 What's possible shapes what's right | 4 | Every control shown works where it shows. |

## Spec drift

None found. The build does what AC3 says; AC3 itself breaks the promise (finding 1).

## Trace

| Change | Where | Traces to | Note |
|---|---|---|---|
| Return button on each row | app/rentals/row.tsx:14 | AC1 | "Each row has a Return" |
| Returned confirmation | app/rentals/toast.tsx:6 | AC2 | "A saved return shows" |
| Drop a failed return after 5 seconds | app/rentals/return.ts:22 | AC3 | "A return whose save fails" |

Criteria with no change: none
Not traced: 3 files (tests, stories, fixtures, render plan, formatting)

## Walk

Not walked: the parent session gave no walk log

## Motion

No motion in the SPEC

Verdict: revise
