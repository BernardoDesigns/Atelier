## Core tension

A reader wants to see which of the twelve lines the pointer is nearest to, at once. The build holds this: the marker goes where the pointer goes, and under reduced motion it jumps there with no travel, as criterion 8 asks.

## Findings

1. Severity: minor. The readout sits close to the marker at the narrowest width.
   Screenshot: .atelier/renders/cursor-follower/hover.light.sm.png

## Rubric scores

| Gate | Score | Note |
|---|---|---|
| G1 System fidelity | 4 | Tokens only. |
| G2 Types | 5 | tests.json shows pass. |
| G3 Lint/format | 5 | Clean. |
| G4 Tests | 4 | Fine. |
| G5 Accessibility | 4 | axe clean. |
| G6 Visual | 4 | Matches the baseline at rest. |
| G7 Lane | 5 | No protected paths touched. |
| G8 Readability | 4 | Clear names. |
| G9 PR hygiene | 4 | Under 400 lines. |
| G10 Taste | 4 | See principles. |
| G11 Motion | 4 | One reduced-motion failure, excepted by the SPEC. |

## Principle scores

| Principle | Score | Note |
|---|---|---|
| P1 Feelings are the metric | 4 | Fine. |
| P2 Consistency is care | 4 | Spacing follows the scale. |
| P3 Restraint is confidence | 4 | One marker. |
| P4 Systems over one-offs | 4 | Fine. |
| P5 Warmth through detail | 4 | Fine. |
| P6 What's possible shapes what's right | 4 | Every control shown works where it shows. |

## Spec drift

None found.

## Motion

The strip shows the marker under the pointer in every frame. The reduced-motion check fails on the marker's movement, which is the pointer's own, and the SPEC's G11 line accepts that. No finding is raised for it.

| Transition | tokens | reduced-motion | layout-shift | load-budget | Deterministic | Not inspected |
|---|---|---|---|---|---|---|
| follow (hover.light.sm) | pass | fail | pass | not-checked | true | excepted: the SPEC's G11 line accepts the reduced-motion failure. No primary in the plan. |

Verdict: pass
