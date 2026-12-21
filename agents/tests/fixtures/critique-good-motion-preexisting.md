## Core tension

A new user wants to feel welcomed without waiting to start. The build holds this: the entrance does not cover the Get started button, and the one failing check was already there before this build.

## Findings

1. Severity: minor. The card rises with `ease-in` on `div.card` (animation `rise`), which is not a motion token. The baseline has the same violation, so this build did not add it. The manifest has no contact sheet for this transition, so the first frame is cited.
   Frames: .atelier/renders/welcome/default.light.sm.motion-entrance.f0.png
2. Severity: minor. The headline sits close to the top edge at the narrowest width.
   Screenshot: .atelier/renders/welcome/default.light.sm.png

## Rubric scores

| Gate | Score | Note |
|---|---|---|
| G1 System fidelity | 4 | Uses the system card. |
| G2 Types | 5 | tests.json shows pass. |
| G3 Lint/format | 5 | Clean. |
| G4 Tests | 4 | Fine. |
| G5 Accessibility | 4 | axe clean. |
| G6 Visual | 4 | Matches the baseline at rest. |
| G7 Lane | 5 | No protected paths touched. |
| G8 Readability | 4 | Clear names. |
| G9 PR hygiene | 4 | Under 400 lines. |
| G10 Taste | 4 | See principles. |
| G11 Motion | 4 | One old tokens failure, nothing new. |

## Principle scores

| Principle | Score | Note |
|---|---|---|
| P1 Feelings are the metric | 4 | Fine. |
| P2 Consistency is care | 4 | Spacing follows the scale. |
| P3 Restraint is confidence | 4 | One entrance. |
| P4 Systems over one-offs | 4 | Fine. |
| P5 Warmth through detail | 4 | Fine. |
| P6 What's possible shapes what's right | 4 | Every control shown works where it shows. |

## Spec drift

None found.

## Motion

The strip shows the card rising from 24px below, then the button label, in the order the SPEC gives. Nothing covers `#cta` at any frame. Whether the rise feels right is not scored here.

| Transition | tokens | reduced-motion | layout-shift | load-budget | Deterministic | Not inspected |
|---|---|---|---|---|---|---|
| entrance (default.light.sm) | fail | pass | pass | pass | true | pre-existing: tokens failure is also in the baseline |

Verdict: pass
