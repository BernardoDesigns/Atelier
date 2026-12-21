## Core tension

A new user wants to feel welcomed without waiting to start. The build holds this at rest. One old failure is marked as such, but a second transition fails a check that is new, and no finding grades it.

## Findings

1. Severity: minor. The card rises with `ease-in` on `div.card` (animation `rise`), which is not a motion token. The baseline has the same violation, so this build did not add it.
   Frames: .atelier/renders/welcome/default.light.sm.motion-entrance.sheet.png
2. Severity: major. The dirty-state bar is a new component, not the system's Alert.
   Screenshot: .atelier/renders/welcome/default.light.sm.png

## Rubric scores

| Gate | Score | Note |
|---|---|---|
| G1 System fidelity | 3 | One invented component. |
| G2 Types | 5 | tests.json shows pass. |
| G3 Lint/format | 5 | Clean. |
| G4 Tests | 4 | Fine. |
| G5 Accessibility | 4 | axe clean. |
| G6 Visual | 4 | Matches the baseline at rest. |
| G7 Lane | 5 | No protected paths touched. |
| G8 Readability | 4 | Clear names. |
| G9 PR hygiene | 4 | Under 400 lines. |
| G10 Taste | 4 | See principles. |
| G11 Motion | 3 | One old tokens failure, one reduced-motion failure. |

## Principle scores

| Principle | Score | Note |
|---|---|---|
| P1 Feelings are the metric | 4 | Fine. |
| P2 Consistency is care | 4 | Spacing follows the scale. |
| P3 Restraint is confidence | 4 | One entrance. |
| P4 Systems over one-offs | 3 | The bar is a one-off. |
| P5 Warmth through detail | 4 | Fine. |
| P6 What's possible shapes what's right | 4 | Every control shown works where it shows. |

## Spec drift

None found.

## Motion

The strips show the card rising, then the menu sliding open.

| Transition | tokens | reduced-motion | layout-shift | load-budget | Deterministic | Not inspected |
|---|---|---|---|---|---|---|
| entrance (default.light.sm) | fail | pass | pass | pass | true | pre-existing: tokens failure is also in the baseline |
| open-menu (default.light.sm) | pass | fail | pass | not-checked | true | load-budget: only a load-triggered transition has a load budget |

Verdict: revise
