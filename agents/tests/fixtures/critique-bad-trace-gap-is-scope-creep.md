## Core tension

The user wants a dense table they can scan fast without it feeling like a spreadsheet. The build is dense and calm in the default state, and loses that in the loading state. It also changes the page size, which nobody asked for.

## Findings

1. Severity: major. The loading state shows a spinner instead of row skeletons, so the layout jumps.
   Screenshot: .atelier/renders/table/loading.light.lg.png
2. Severity: major. The build also changes the default page size from 25 to 50 in the orders config, which the person sees on the table, and no criterion asks for it. This is scope creep.
   Diff: app/orders/config.ts:9
3. Severity: major. The export button and its CSV helper are scope creep, the person sees a new button and no criterion asks for it.
   Diff: app/orders/export.ts:14
4. Severity: minor. Row hover contrast is faint in dark.
   Screenshot: .atelier/renders/table/default.dark.md.png

## Rubric scores

| Gate | Score | Note |
|---|---|---|
| G1 System fidelity | 4 | One logged invention. |
| G2 Types | 5 | Clean. |
| G3 Lint/format | 5 | Clean. |
| G4 Tests | 4 | Empty state untested. |
| G5 Accessibility | 4 | axe clean. |
| G6 Visual | 3 | Loading drifts from baseline. |
| G7 Lane | 5 | Nothing protected touched. |
| G8 Readability | 4 | Clear. |
| G9 PR hygiene | 3 | Under 400 lines. Two scope creep changes, 4 files not traced. |
| G10 Taste | 4 | See principles. |

## Principle scores

| Principle | Score | Note |
|---|---|---|
| P1 Feelings are the metric | 3 | Layout jump feels jittery. |
| P2 Consistency is care | 4 | Matches the scale. |
| P3 Restraint is confidence | 4 | Quiet. |
| P4 Systems over one-offs | 4 | Uses system parts. |
| P5 Warmth through detail | 3 | Empty copy is flat. |
| P6 What's possible shapes what's right | 4 | Every control shown works where it shows. |

## Spec drift

AC3 has no change that serves it, so the sortable header is not built.

Spec gap: the export button calls a CSV helper (app/orders/export.ts:14). The SPEC would need a criterion for exporting the rows.

## Trace

| Change | Where | Traces to | Note |
|---|---|---|---|
| Orders table component | app/orders/table.tsx:18 | AC1 | "Orders show in a dense table" |
| Row skeletons | app/orders/skeleton.tsx:6 | AC2 | "Loading shows row skeletons" |
| Row type with status | app/orders/types.ts:3 | AC1 | "Orders show in a dense table" |
| Export button and CSV helper | app/orders/export.ts:14 | spec gap | the page needs a way to take the rows out, no criterion covers it |
| Default page size 25 to 50 | app/orders/config.ts:9 | scope creep | serves no criterion, finding 2 |

Criteria with no change: AC3
Not traced: 4 files (tests, stories, fixtures, render plan, formatting)

Verdict: revise
