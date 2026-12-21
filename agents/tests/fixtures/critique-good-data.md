## Core tension

A support agent wants to skim fast but cannot afford to act on a wrong summary. The build holds this when the data is tidy and loses it on the longest customer name.

## Findings

1. Severity: major. The longest realistic name (64 characters) does not wrap, so at 375 the card and the summary run off the right edge and the summary is cut mid-sentence.
   Screenshot: .atelier/renders/thread-summaries/longest-string.light.sm.png
2. Severity: major. The overridden state shows the person's text but gives no way back to the AI version, so the third AI question (how to override it) is only half answered.
   Screenshot: .atelier/renders/thread-summaries/overridden.light.md.png
3. Severity: minor. The low confidence warning is words and a tint, which is fine, but it sits below the tags and is easy to miss.
   Screenshot: .atelier/renders/thread-summaries/low-confidence.dark.sm.png

## Rubric scores

| Gate | Score | Note |
|---|---|---|
| G1 System fidelity | 4 | Uses system tags. |
| G2 Types | 5 | tests.json shows pass. |
| G3 Lint/format | 5 | Clean. |
| G4 Tests | 4 | Every state has a test. |
| G5 Accessibility | 4 | axe clean. |
| G6 Visual | 2 | Overflow at the narrowest width. |
| G7 Lane | 5 | No protected paths touched. |
| G8 Readability | 4 | Clear names. |
| G9 PR hygiene | 4 | Under 400 lines. |
| G10 Taste | 3 | See principle scores. |

## Principle scores

| Principle | Score | Note |
|---|---|---|
| P1 Feelings are the metric | 3 | A cut-off summary feels careless. |
| P2 Consistency is care | 4 | Spacing follows the scale. |
| P3 Restraint is confidence | 4 | Calm layout. |
| P4 Systems over one-offs | 4 | Reuses the tag. |
| P5 Warmth through detail | 3 | Copy is plain. |
| P6 What's possible shapes what's right | 4 | Every control shown works where it shows. |

## Spec drift

None found.

Verdict: revise
