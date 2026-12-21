## Core tension

A site owner editing on a phone wants every tool of the edit bar to hand and needs to get back out of edit mode without thinking about it. The bar keeps every tool, and on a phone that costs the way out.

## Findings

1. Severity: major. At 375 the bar still shows the three device preview buttons, and previewing phone, tablet and desktop can't work on a phone. They push the Page menu, the only way out of edit mode, past the bar's edge, with nothing to say the bar scrolls. The person is stuck in edit mode. The render's manifest lists the Page menu as `unreachable` (cut off) at `sm`, and T51 says these buttons are cut there.
   Screenshot: .atelier/renders/edit-bar/editing.light.sm.png
2. Severity: minor. The preview buttons light up on hover only, so a tap on a touch screen leaves one looking pressed (T46).
   Diff: components/editor/edit-bar.tsx:41

## Rubric scores

| Gate | Score | Note |
|---|---|---|
| G1 System fidelity | 4 | System buttons throughout. |
| G2 Types | 5 | Clean. |
| G3 Lint/format | 5 | Clean. |
| G4 Tests | 3 | No test swipes the bar at phone width. |
| G5 Accessibility | 4 | axe clean. |
| G6 Visual | 3 | Finding 1. |
| G7 Lane | 5 | Nothing protected touched. |
| G8 Readability | 4 | Clear. |
| G9 PR hygiene | 4 | Under 400 lines. |
| G10 Taste | 2 | P6 is below 3. |

## Principle scores

| Principle | Score | Note |
|---|---|---|
| P1 Feelings are the metric | 3 | Being stuck in edit mode feels like a trap. |
| P2 Consistency is care | 4 | Matches the desktop bar. |
| P3 Restraint is confidence | 3 | Three buttons that can't work on a phone. |
| P4 Systems over one-offs | 4 | Uses system parts. |
| P5 Warmth through detail | 4 | Labels are plain. |
| P6 What's possible shapes what's right | 2 | Finding 1: preview buttons that can't work on a phone push the way out of reach. Finding 2: hover-only styles on touch. |

## Spec drift

None found.

Verdict: revise
