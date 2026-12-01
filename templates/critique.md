# Critique

The Critic returns this shape as its reply. The parent session saves it to `.atelier/critique.md`. Sections appear in this order. Scores are whole numbers from 1 to 5.

## Core tension

<The tension from the SPEC heading "User and core tension", in a sentence or two, then how well the build holds it.>

## Findings

Ranked, most important first. Every finding has a severity (`blocker`, `major` or `minor`), a one-line reason, and one evidence line, exactly one of:

- `Screenshot: .atelier/renders/<slug>/<state>.<theme>.<bp>.png` for anything visual or about taste.
- `Diff: <file>:<line>` for anything about the code.
- `Frames: .atelier/renders/<slug>/<state>.<theme>.<bp>.motion-<name>.sheet.png` for anything about motion: the contact sheet of one transition, copied from the manifest's `contactSheet` value (or, when that is null, the first `.f<n>.png` frame file the manifest lists).

A finding with none of the three evidence lines is invalid and is left out.

Severity: `blocker` means the person cannot finish the SPEC's task or loses their work. `major` means it breaks a SPEC acceptance criterion, an accessibility requirement, or something the person sees or relies on. Everything else is `minor`. Code hygiene (dead code, unused exports, naming) is minor at most.

One finding per root cause. A problem that shows in both a screenshot and the diff, or again as a knock-on effect, is one finding with its best evidence line.

1. Severity: <blocker | major | minor>. <One-line reason.>
   Screenshot: .atelier/renders/<slug>/<state>.<theme>.<bp>.png
2. Severity: <blocker | major | minor>. <One-line reason.>
   Diff: <file>:<line>
3. Severity: <blocker | major | minor>. <One-line reason: the element, property and value.>
   Frames: .atelier/renders/<slug>/<state>.<theme>.<bp>.motion-<name>.sheet.png

## Rubric scores

One row per gate, G1 to G11, in the order of `~/.claude/atelier/quality.md`. Scores are whole numbers from 1 to 5. G11 may instead be the literal `n/a` when the SPEC has no motion, including an older SPEC with no Motion to cover heading. `n/a` is allowed on G11 only. A critique of a build whose SPEC and Critic predate G11 may stop at G10 and carry no Motion section.

| Gate | Score | Note |
|---|---|---|
| G1 System fidelity | <1-5> | <note> |
| G2 Types | <1-5> | <note> |
| G3 Lint/format | <1-5> | <note> |
| G4 Tests | <1-5> | <note> |
| G5 Accessibility | <1-5> | <note> |
| G6 Visual | <1-5> | <note> |
| G7 Lane | <1-5> | <note> |
| G8 Readability | <1-5> | <note> |
| G9 PR hygiene | <1-5> | <note> |
| G10 Taste | <1-5> | <note> |
| G11 Motion | <1-5, or n/a> | <note> |

## Principle scores

| Principle | Score | Note |
|---|---|---|
| P1 Feelings are the metric | <1-5> | <note> |
| P2 Consistency is care | <1-5> | <note> |
| P3 Restraint is confidence | <1-5> | <note> |
| P4 Systems over one-offs | <1-5> | <note> |
| P5 Warmth through detail | <1-5> | <note> |

## Spec drift

<Where the build departs from the SPEC, each with a screenshot path or a `<file>:<line>` location. "None found" if there is none. A transition named under Motion to cover with no frame strip is drift.>

## Motion

<One table row per transition under Motion to cover, then a line or two on what each strip shows against the SPEC: does the transition happen, in the stated order, and does anything block the primary action. A SPEC transition with no manifest entry still gets a row: all four cells `not-checked`, Deterministic `null`, "no entry in the manifest" in the last column. A failure that was already in the baseline is marked "pre-existing" in the last column. Say plainly what was not verified. Never score whether the motion feels right, that stays with the owner. "No motion in the SPEC" is a valid one-line body.>

| Transition | tokens | reduced-motion | layout-shift | load-budget | Deterministic | Not inspected |
|---|---|---|---|---|---|---|
| <name> (<state>.<theme>.<bp>) | <pass, fail or not-checked> | <pass, fail or not-checked> | <pass, fail or not-checked> | <pass, fail or not-checked> | <true, false or null> | <unchecked items and not-checked reasons, or none> |

Verdict: <pass | revise>

The verdict is `revise` whenever any principle scores below 3, or any finding is a `blocker` or a `major`. `pass` means only minors are left. It is a single line that starts with `Verdict:` and holds one word.

## Ranking

Optional. Diverge mode only, placed after the per-option critiques. Order best first. Each row: option id, total of the gate and principle scores, a one-line reason. Mark the top 2 or 3.

1. opt-<n> | total <sum> | <one-line reason> | top pick
2. opt-<n> | total <sum> | <one-line reason> | top pick
3. opt-<n> | total <sum> | <one-line reason>

# Example

Everything below this line is a worked example, not part of the template. The numbers and paths are made up.

## Core tension

The user needs to change many settings quickly but must never lose an edit by accident. The build holds this in the default state and breaks it in the error state, where a failed save clears the form.

## Findings

1. Severity: blocker. A failed save resets every field, so the user loses their edits.
   Screenshot: .atelier/renders/settings/error.light.md.png
2. Severity: major. The dirty-state bar is a new component, not the system's Alert.
   Screenshot: .atelier/renders/settings/dirty.dark.md.png
3. Severity: major. The save handler reads from `lib/shared/` state directly, a protected path.
   Diff: app/settings/save.ts:42
4. Severity: major. The saved toast slides in with `ease-in` on `div.toast` (animation `rise`), which is not a motion token, so the tokens check fails.
   Frames: .atelier/renders/settings/saved.light.sm.motion-toast-in.sheet.png
5. Severity: minor. The helper text is crowded against the input at the narrowest width.
   Screenshot: .atelier/renders/settings/default.light.sm.png

## Rubric scores

| Gate | Score | Note |
|---|---|---|
| G1 System fidelity | 3 | One invented component, logged as A2. |
| G2 Types | 5 | tests.json shows pass, and the diff has no `any`. |
| G3 Lint/format | 5 | Clean. |
| G4 Tests | 4 | Error path covered, loading state is not. |
| G5 Accessibility | 4 | axe clean, focus ring faint in dark. |
| G6 Visual | 3 | Matches baseline at lg, drifts at sm. |
| G7 Lane | 5 | No protected paths touched. |
| G8 Readability | 4 | Clear names. |
| G9 PR hygiene | 4 | Under 400 lines. |
| G10 Taste | 3 | See principle scores. |
| G11 Motion | 3 | The toast easing fails the tokens check, the rest passes. |

## Principle scores

| Principle | Score | Note |
|---|---|---|
| P1 Feelings are the metric | 2 | Losing edits on error feels hostile. |
| P2 Consistency is care | 4 | Spacing follows the scale. |
| P3 Restraint is confidence | 4 | Calm layout. |
| P4 Systems over one-offs | 3 | The dirty bar is a one-off. |
| P5 Warmth through detail | 3 | Success message is generic. |

## Spec drift

The SPEC lists an empty state for "no connected accounts". It is not rendered. See .atelier/renders/settings/default.light.lg.png for the closest shot.

## Motion

The strip shows the toast sliding up from the bottom edge over about 300ms and settling above the Save button, in the order the SPEC gives (the toast appears after the save, never before). Nothing covers the Save button at any frame. The tokens check failed on the easing, the other three passed. The contact sheet is the only thing read: whether the slide feels right is not scored here.

| Transition | tokens | reduced-motion | layout-shift | load-budget | Deterministic | Not inspected |
|---|---|---|---|---|---|---|
| toast-in (saved.light.sm) | fail | pass | pass | not-checked | true | not-checked: only a load-triggered transition has a load budget |

Verdict: revise
