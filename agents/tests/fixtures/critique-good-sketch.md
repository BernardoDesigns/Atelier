## Core tension

A writer wants to publish quickly and must never leave with unsaved words. The build saves them, and then puts the way out somewhere else than the sketch the owner picked.

## Findings

1. Severity: major. The exit link sits on the right, beside Publish. The picked sketch has it alone on the left (docs/sketches/edit-bar/pick-draft.png), and the SPEC does not ask for the move. The person reaching for Publish now has the way out under the same thumb.
   Screenshot: .atelier/renders/edit-bar/draft.light.sm.png
2. Severity: minor. The failed message wraps to two lines at the narrowest width.
   Screenshot: .atelier/renders/edit-bar/failed.light.sm.png

## Rubric scores

| Gate | Score | Note |
|---|---|---|
| G1 System fidelity | 5 | PublishBar and ExitLink are the host's own. |
| G2 Types | 5 | tests.json shows pass. |
| G3 Lint/format | 5 | Clean. |
| G4 Tests | 4 | Saving and failed are tested. |
| G5 Accessibility | 4 | axe clean. |
| G6 Visual | 3 | The bar is not the picked one (finding 1). |
| G7 Lane | 5 | Nothing protected touched. |
| G8 Readability | 4 | Clear names. |
| G9 PR hygiene | 4 | Under the stop line and the cap. 2 files not traced. |
| G10 Taste | 3 | See finding 1. |
| G11 Motion | n/a | No motion in the SPEC. |

## Principle scores

| Principle | Score | Note |
|---|---|---|
| P1 Feelings are the metric | 3 | Exit next to Publish is a nervous place for it. |
| P2 Consistency is care | 4 | Same bar on every page. |
| P3 Restraint is confidence | 4 | Two controls and a status. |
| P4 Systems over one-offs | 5 | System parts only. |
| P5 Warmth through detail | 3 | The saved message is plain. |
| P6 What's possible shapes what's right | 4 | Every control shown works where it shows. |

## Spec drift

None found.

## Trace

| Change | Where | Traces to | Note |
|---|---|---|---|
| Bar on every page | src/pages/layout.tsx:14 | AC1 | "The edit bar shows on every page" |

Criteria with no change: none
Not traced: 2 files (tests, stories, fixtures, render plan, formatting)

## Walk

Not walked: the parent session gave no walk log

## Motion

No motion in the SPEC

## Sketch

Structure: departs, finding 1. pick-draft.png has exit on the left and publish on the right. draft.light.sm.png has both on the right.
Settings: matches. the pick has no settings

Verdict: revise
