## Core tension

A reader who asked for less motion still wants the whole sentence. The build loses that: under reduced motion three of the four lines never show.

## Findings

1. Severity: blocker. Under reduced motion the build-up shows line 1 and the caption and never shows lines 2 to 4. The last frame of the reduced run is the evidence, since the contact sheet is the normal run.
   Frames: .atelier/renders/scrub-story/default.light.sm.motion-build-up.reduced-last.png

## Rubric scores

| Gate | Score | Note |
|---|---|---|
| G1 System fidelity | 4 | Fine. |
| G2 Types | 5 | Clean. |
| G3 Lint/format | 5 | Clean. |
| G4 Tests | 4 | Fine. |
| G5 Accessibility | 2 | Content missing under reduced motion. |
| G6 Visual | 4 | Fine. |
| G7 Lane | 5 | Fine. |
| G8 Readability | 4 | Fine. |
| G9 PR hygiene | 4 | Fine. |
| G10 Taste | 4 | Fine. |
| G11 Motion | 2 | Reduced motion fails. |

## Principle scores

| Principle | Score | Note |
|---|---|---|
| P1 Feelings are the metric | 3 | A broken sentence for some readers. |
| P2 Consistency is care | 4 | Fine. |
| P3 Restraint is confidence | 4 | Fine. |
| P4 Systems over one-offs | 4 | Fine. |
| P5 Warmth through detail | 4 | Fine. |
| P6 What's possible shapes what's right | 4 | Every control shown works where it shows. |

## Spec drift

None found.

## Motion

The strip shows the four lines rising in order, then the caption.

| Transition | tokens | reduced-motion | layout-shift | load-budget | Deterministic | Not inspected |
|---|---|---|---|---|---|---|
| build-up (default.light.sm) | not-checked | fail | pass | not-checked | true | tokens: 5 scroll-driven, easing on token, duration not applicable |

Verdict: revise
