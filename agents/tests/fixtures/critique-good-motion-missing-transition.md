## Core tension

A new user wants to feel welcomed without waiting to start. The build holds it at rest, but one transition the SPEC names was never filmed, so motion is only partly checked.

## Findings

1. Severity: minor. The headline sits close to the top edge at the narrowest width.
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
| G11 Motion | 2 | One SPEC transition has no strip, so it was not verified. |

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

The SPEC lists the transition `open-menu` under Motion to cover. The manifest has no entry for it and no frame strip, so it was not checked.

## Motion

`open-menu` has no strip, so nothing is said about what it does. Not verified.

| Transition | tokens | reduced-motion | layout-shift | load-budget | Deterministic | Not inspected |
|---|---|---|---|---|---|---|
| open-menu (default.light.sm) | not-checked | not-checked | not-checked | not-checked | null | no entry in the manifest |

Verdict: pass
