## Core tension

A new user wants to feel welcomed without waiting to start. The build loses that on load.

## Findings

1. Severity: major. The entrance card rises with `ease-in` on `div.card`, which is not a motion token.
   Frames: .atelier/renders/welcome/default.light.sm.motion-entrance.sheet.png
   Screenshot: .atelier/renders/welcome/default.light.sm.png

## Rubric scores

| Gate | Score | Note |
|---|---|---|
| G1 System fidelity | 4 | Fine. |
| G2 Types | 5 | Clean. |
| G3 Lint/format | 5 | Clean. |
| G4 Tests | 4 | Fine. |
| G5 Accessibility | 4 | axe clean. |
| G6 Visual | 4 | Fine. |
| G7 Lane | 5 | Fine. |
| G8 Readability | 4 | Fine. |
| G9 PR hygiene | 4 | Fine. |
| G10 Taste | 4 | Fine. |
| G11 Motion | 3 | Tokens fail. |

## Principle scores

| Principle | Score | Note |
|---|---|---|
| P1 Feelings are the metric | 4 | Fine. |
| P2 Consistency is care | 4 | Fine. |
| P3 Restraint is confidence | 4 | Fine. |
| P4 Systems over one-offs | 4 | Fine. |
| P5 Warmth through detail | 4 | Fine. |
| P6 What's possible shapes what's right | 4 | Every control shown works where it shows. |

## Spec drift

None found.

## Motion

The strip shows the card rising.

| Transition | tokens | reduced-motion | layout-shift | load-budget | Deterministic | Not inspected |
|---|---|---|---|---|---|---|
| entrance (default.light.sm) | fail | pass | pass | not-checked | true | none |

Verdict: revise
