## Core tension

A rental desk worker wants to switch off one kind of alert without wading through settings they do not use. The build keeps the switches calm and clear, and hides them behind an entry that does not name them.

## Findings

1. Severity: major. The walker finished the task only by a detour: "Notifications" promises switches and opens an inbox with none, and the switches sit under "Desk rules", which no label points to. That breaks what the person relies on to finish the task.
   Walk: .atelier/walk/gear-desk-flawed/step-02.png
2. Severity: minor. The walker scrolled a page that cannot scroll.
   Walk: .atelier/walk/gear-desk-clean/step-03.png

## Rubric scores

| Gate | Score | Note |
|---|---|---|
| G1 System fidelity | 4 | One logged invention. |
| G2 Types | 5 | Clean. |
| G3 Lint/format | 5 | Clean. |
| G4 Tests | 4 | Empty state untested. |
| G5 Accessibility | 4 | axe clean. |
| G6 Visual | 4 | Matches the baseline. |
| G7 Lane | 5 | Nothing protected touched. |
| G8 Readability | 4 | Clear. |
| G9 PR hygiene | 4 | Under 400 lines. |
| G10 Taste | 3 | Finding 1 is a navigation detour the walk found. |

## Principle scores

| Principle | Score | Note |
|---|---|---|
| P1 Feelings are the metric | 3 | The detour is a small stall. |
| P2 Consistency is care | 4 | Matches the scale. |
| P3 Restraint is confidence | 4 | Quiet. |
| P4 Systems over one-offs | 4 | Uses system parts. |
| P5 Warmth through detail | 3 | Copy is flat. |
| P6 What's possible shapes what's right | 4 | Every control shown works where it shows. |

## Spec drift

None found.

## Walk

Outcome: done | Done check: met | Steps: 6 | Unsure: 3 | Backtracks: 1 | Dead ends: 1 | Rejected: 0

| Step | What the walker did | Why it says it did | What the shot shows |
|---|---|---|---|
| 2 | Clicked the link "Notifications" | "Alerts are notifications" | An inbox page that says there are no new notifications, with no controls. |
| 3 | Scrolled down | "Looking for switches below" | The same page, nothing moved. |

The walker reached the switches only after one wrong entry, and the done check was met. This is a pre-filter, so it says what the walker did and what the shot shows.

Verdict: revise
