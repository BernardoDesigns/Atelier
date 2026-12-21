## Core tension

The user wants a dense table they can scan fast without it feeling like a spreadsheet. The build is dense and calm in the default state, and loses that in the loading state.

## Findings

1. Severity: major. The loading state shows a spinner instead of row skeletons, so the layout jumps.
   Screenshot: .atelier/renders/table/loading.light.lg.png
2. Severity: major. The table component is copied inline instead of imported from the system.
   Diff: components/orders/table.tsx:18
3. Severity: minor. Row hover contrast is faint in dark.
   Screenshot: .atelier/renders/table/default.dark.md.png
4. Severity: minor. Small nit number 4 on the table.
   Screenshot: .atelier/renders/table/default.light.lg.png
5. Severity: minor. Small nit number 5 on the table.
   Screenshot: .atelier/renders/table/default.light.lg.png
6. Severity: minor. Small nit number 6 on the table.
   Screenshot: .atelier/renders/table/default.light.lg.png
7. Severity: minor. One more nit than the cap allows.
   Diff: components/orders/table.tsx:40
8. Severity: minor. And another.
   Diff: components/orders/table.tsx:41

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
| G9 PR hygiene | 4 | Under 400 lines. |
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

None found.

Verdict: revise
