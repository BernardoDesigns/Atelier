## Core tension

A rental desk worker wants to switch off one kind of alert and know it took. The build breaks that on the notifications page: the save gives no sign that it did anything.

## Findings

1. Severity: blocker. The walker claimed it was done, but the confirmation never showed and the done check was not met. The shot after Save is the same page with no confirmation.
   Walk: .atelier/walk/gear-desk-flawed/step-04.png

## Rubric scores

| Gate | Score | Note |
|---|---|---|
| G1 System fidelity | 4 | One logged invention. |
| G2 Types | 5 | Clean. |
| G3 Lint/format | 5 | Clean. |
| G4 Tests | 4 | Save path untested. |
| G5 Accessibility | 4 | axe clean. |
| G6 Visual | 3 | Saved state missing. |
| G7 Lane | 5 | Nothing protected touched. |
| G8 Readability | 4 | Clear. |
| G9 PR hygiene | 4 | Under 400 lines. |
| G10 Taste | 3 | See principles. |

## Principle scores

| Principle | Score | Note |
|---|---|---|
| P1 Feelings are the metric | 2 | Saving with no sign is unsettling. |
| P2 Consistency is care | 4 | Matches the scale. |
| P3 Restraint is confidence | 4 | Quiet. |
| P4 Systems over one-offs | 4 | Uses system parts. |
| P5 Warmth through detail | 3 | Copy is flat. |
| P6 What's possible shapes what's right | 4 | Every control shown works where it shows. |

## Spec drift

None found.

## Walk

Outcome: done | Done check: not met | Steps: 4 | Unsure: 1 | Backtracks: 0 | Dead ends: 0 | Rejected: 0

| Step | What the walker did | Why it says it did | What the shot shows |
|---|---|---|---|
| 4 | Clicked the button "Save" | "Saving finishes the task" | The same page as before the click, the text messages switch off, and no confirmation line anywhere. |

The done check was not met: the walker called the task done, and the page never showed the saved line the SPEC names. The shot agrees that nothing on screen says the save happened. This is a pre-filter, so it says what the walker did and what the shot shows.

Verdict: revise
