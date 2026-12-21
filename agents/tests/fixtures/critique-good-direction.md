## Core tension

Riders check the next boat in a hurry and must never miss a departure that is about to leave. The build holds it: the next departure reads first at every width. It breaks the project's direction in the hero.

## Findings

1. Severity: major. The timetable hero sits on a blue-to-teal gradient behind the departure list, at every width and in both themes, which the direction file rules out. The person sees it on the first screen.
   Direction: docs/direction.md:35 "- Never: a gradient, in any color, on any surface."
   Screenshot: .atelier/renders/timetable/default.light.lg.png
2. Severity: minor. No shot shows the waterline rule under a section heading, in any state. The other two motifs are there.
   Direction: docs/direction.md:29 "- The waterline rule: one 1px Hull line under each section heading, broken once where the heading ends."
   Screenshot: .atelier/renders/timetable/default.light.sm.png
3. Severity: major. The fare total is set in Atkinson Hyperlegible at 32px, a job the direction gives the mono face and past this face's 20px limit. The person reads the fare in the wrong voice.
   Direction: docs/direction.md:17 "- Atkinson Hyperlegible | job: body text, labels and buttons | limits: 15px to 20px, regular and bold only"
   Screenshot: .atelier/renders/timetable/default.light.md.png

## Rubric scores

| Gate | Score | Note |
|---|---|---|
| G1 System fidelity | 4 | System list and button. |
| G2 Types | 5 | tests.json shows pass. |
| G3 Lint/format | 5 | Clean. |
| G4 Tests | 4 | The next-departure sort is tested. |
| G5 Accessibility | 4 | axe clean. |
| G6 Visual | 3 | The hero gradient breaks the direction (finding 1). |
| G7 Lane | 5 | Nothing protected touched. |
| G8 Readability | 4 | Clear names. |
| G9 PR hygiene | 4 | Under the stop line and the cap. 2 files not traced. |
| G10 Taste | 3 | See finding 1 and 2. |
| G11 Motion | n/a | No motion in the SPEC. |

## Principle scores

| Principle | Score | Note |
|---|---|---|
| P1 Feelings are the metric | 4 | The next boat is plain to see. |
| P2 Consistency is care | 3 | The gradient belongs to no other screen. |
| P3 Restraint is confidence | 3 | The hero decorates. |
| P4 Systems over one-offs | 4 | System parts only. |
| P5 Warmth through detail | 3 | The pier numbers carry it. |
| P6 What's possible shapes what's right | 4 | Every control shown works where it shows. |

## Spec drift

None found.

## Trace

| Change | Where | Traces to | Note |
|---|---|---|---|
| Next departure first | app/timetable/list.tsx:12 | AC1 | "The next departure shows first" |
| Timetable hero | app/timetable/hero.tsx:8 | AC2 | "Each pier has a header" |

Criteria with no change: none
Not traced: 2 files (tests, stories, fixtures, render plan, formatting)

## Walk

Not walked: the parent session gave no walk log

## Motion

No motion in the SPEC

## Direction

Type: broken, finding 3. The fare total is in the body face at 32px. Every timetable numeral is IBM Plex Mono in default.light.lg.png.
Motion stack: holds. The line lists CSS transitions only, the SPEC has no motion, and no shot or strip shows any.
References: holds. Departure times are set as large as the heading in default.light.lg.png, the take of the tide-tables reference. It is seen: still, so this speaks for look only.
Never: broken, finding 1. The hero gradient.
Motifs: broken, finding 2. No shot shows the waterline rule.

Verdict: revise
