## Core tension

The user wants a dense table they can scan fast without it feeling like a spreadsheet. The build is dense and calm, but a rename in the shared table styles ripples into a second file.

## Findings

1. Severity: minor. The build renames the `.row-dense` class to `.row-compact` in `app/orders/table.css` and in `app/orders/table.tsx`, and no criterion asks for it. This is scope creep, a drive-by rename with no visible change.
   Diff: app/orders/table.tsx:31

## Rubric scores

| Gate | Score | Note |
|---|---|---|
| G1 System fidelity | 4 | One logged invention. |
| G2 Types | 5 | Clean. |
| G3 Lint/format | 5 | Clean. |
| G4 Tests | 4 | Empty state untested. |
| G5 Accessibility | 4 | axe clean. |
| G6 Visual | 4 | Matches the baseline. |
| G7 Lane | 5 | Nothing protected touched. |
| G8 Readability | 4 | Clear. |
| G9 PR hygiene | 4 | Under 400 lines. One scope creep change (finding 1), 2 files not traced. |
| G10 Taste | 4 | See principles. |
| G11 Motion | n/a | The SPEC says none, no motion. |

## Principle scores

| Principle | Score | Note |
|---|---|---|
| P1 Feelings are the metric | 4 | Calm. |
| P2 Consistency is care | 4 | Matches the scale. |
| P3 Restraint is confidence | 4 | Quiet. |
| P4 Systems over one-offs | 4 | Uses system parts. |
| P5 Warmth through detail | 4 | Copy is kind. |
| P6 What's possible shapes what's right | 4 | Every control shown works where it shows. |

## Spec drift

None found.

## Trace

| Change | Where | Traces to | Note |
|---|---|---|---|
| Orders table component | app/orders/table.tsx:18 | AC1 | "Orders show in a dense table" |
| Class rename in the table styles | app/orders/table.css:4 | scope creep | serves no criterion, finding 1 |

Criteria with no change: none
Not traced: 2 files (tests, stories, fixtures, render plan, formatting)

## Motion

No motion in the SPEC.

Verdict: pass
