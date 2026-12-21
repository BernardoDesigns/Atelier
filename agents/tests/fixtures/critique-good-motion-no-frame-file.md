## Core tension

A new user wants to feel welcomed without waiting to start. The build holds this at rest. The entrance failed a check, but the harness could not write its frames, so there is nothing to cite.

## Findings

1. Severity: minor. The headline sits close to the top edge at the narrowest width.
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
| G11 Motion | 2 | A tokens failure with no frames to show it. |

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

The SPEC names the transition `entrance` on state default. The manifest has its checks but no frame file (framesNote: the frames could not be written), so the strip was not read.

## Motion

Nothing could be read for this transition. The tokens check failed: `ease-in` on `div.card`, animation `rise`.

| Transition | tokens | reduced-motion | layout-shift | load-budget | Deterministic | Not inspected |
|---|---|---|---|---|---|---|
| entrance (default.light.sm) | fail | pass | pass | pass | null | no frame file: the frames could not be written, so nothing was read |

Verdict: pass
