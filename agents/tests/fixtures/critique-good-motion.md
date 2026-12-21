## Core tension

A new user wants to feel welcomed without waiting to start. The build holds this at rest and loses it on load, where the entrance animation sits over the Get started button.

## Findings

1. Severity: blocker. The Get started button is covered by the entrance overlay until 900ms, so the person cannot press it for the first second. The load-budget check failed: `#cta` was first usable at 900ms, budget 600ms, last blocker `div.splash`.
   Frames: .atelier/renders/welcome/default.light.sm.motion-entrance.sheet.png
2. Severity: major. The card rises with `ease-in` (animation `rise` on `div.card`), which is not a motion token, so the tokens check failed.
   Frames: .atelier/renders/welcome/default.light.lg.motion-entrance.sheet.png
3. Severity: major. The entrance keyframes are written inline in the component, not taken from the motion tokens.
   Diff: app/welcome/entrance.css:12
4. Severity: minor. The headline sits close to the top edge at the narrowest width.
   Screenshot: .atelier/renders/welcome/default.light.sm.png

## Rubric scores

| Gate | Score | Note |
|---|---|---|
| G1 System fidelity | 4 | Uses the system card. |
| G2 Types | 5 | tests.json shows pass. |
| G3 Lint/format | 5 | Clean. |
| G4 Tests | 4 | Entrance has no test. |
| G5 Accessibility | 4 | axe clean. |
| G6 Visual | 4 | Matches the baseline at rest. |
| G7 Lane | 5 | No protected paths touched. |
| G8 Readability | 4 | Clear names. |
| G9 PR hygiene | 4 | Under 400 lines. |
| G10 Taste | 3 | See principle scores. |
| G11 Motion | 2 | The entrance blocks the primary action and fails the tokens check. |

## Principle scores

| Principle | Score | Note |
|---|---|---|
| P1 Feelings are the metric | 3 | Waiting a second on a welcome feels slow. |
| P2 Consistency is care | 4 | Spacing follows the scale. |
| P3 Restraint is confidence | 4 | One entrance, nothing else moves. |
| P4 Systems over one-offs | 3 | The easing is a one-off. |
| P5 Warmth through detail | 4 | Copy is friendly. |
| P6 What's possible shapes what's right | 4 | Every control shown works where it shows. |

## Spec drift

The SPEC lists a transition `exit-menu` under Motion to cover. The manifest has no entry for it and no frame strip, so it was not checked.

## Motion

The entrance strip shows the card rising from 24px below over 600ms, in the order the SPEC gives (card first, then the button label). A full-screen splash sits above `#cta` until about 900ms. The reduced-motion and layout-shift checks passed. Not verified: one element changed with no animation to explain it (`div.badge`, script-driven), so its timing was not checked, and the load-budget result could not be confirmed on the lg strip. Whether the rise feels right is not scored here.

| Transition | tokens | reduced-motion | layout-shift | load-budget | Deterministic | Not inspected |
|---|---|---|---|---|---|---|
| entrance (default.light.sm) | fail | pass | pass | fail | true | unchecked: jsDriven 1 element (div.badge) |
| entrance (default.light.lg) | fail | pass | pass | not-checked | false | not-checked: the moment the primary became usable depends on real time |

Verdict: revise
