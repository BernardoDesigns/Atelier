# Critique

The Critic returns this shape as its reply. The parent session saves it to `.atelier/critique.md`. Sections appear in this order: Core tension, Findings, Rubric scores, Principle scores, Spec drift, Trace, Walk, Proof, Motion, Direction, Sketch, then the Verdict line. Trace, Walk and Motion are optional in a critique written before they existed, and strict when present. Proof is for a visual-only build only, Direction for a host with a direction file, Sketch for a SPEC that names a picked sketch. Scores are whole numbers from 1 to 5.

## Core tension

<The tension from the SPEC heading "User and core tension", in a sentence or two, then how well the build holds it.>

## Findings

Ranked, most important first. Every finding has a severity (`blocker`, `major` or `minor`), a one-line reason, and one evidence line, exactly one of:

- `Screenshot: .atelier/renders/<slug>/<state>.<theme>.<bp>.png` for anything visual or about taste.
- `Diff: <file>:<line>` for anything about the code.
- `Frames: .atelier/renders/<slug>/<state>.<theme>.<bp>.motion-<name>.sheet.png` for anything about motion: the contact sheet of one transition, copied from the manifest's `contactSheet` value (or, when that is null, the first `.f<n>.png` frame file the manifest lists). For what only the reduced-motion run shows, cite its `.reduced-first.png` or `.reduced-last.png` frame from the manifest's `reducedFrames`.
- `Walk: .atelier/walk/<slug>/step-NN.png` for anything the task walk found: the shot of the one step that shows the problem, which also has a row in the Walk table.

A finding with none of the four evidence lines is invalid and is left out.

Severity: `blocker` means the person cannot finish the SPEC's task or loses their work. `major` means it breaks a SPEC acceptance criterion, an accessibility requirement, or something the person sees or relies on. Everything else is `minor`. The one exception: a scope creep change the person can see or rely on, or one that touches a protected path or something the SPEC lists under Out of scope, is `major` even when nothing is broken. A build that breaks one of the SPEC's `Promises:` is at least `major` even when a criterion allowed it, written `Severity: major. Spec gap: breaks the promise "<promise>". <reason>`, and goes to the user, not back to the Builder. A finding against the host's direction file carries `Direction: docs/direction.md:<line> "<the line>"` above its `Screenshot:` or `Frames:` line, and a broken `Never:` line or a color outside its places is at least `major`, as is a face outside its `Type` line's job or limits. A finding that rests on a design standard carries the Patterns Library entry it was checked against, `Library: <entry id> | <value> | <source id>, verified <yyyy-mm-dd>`, above its evidence line, and the validator holds that line to the entry. A finding that can stop a person doing the core task for more than a few minutes is at least `major`, however rare, written `Severity: major. Blocks the core task: <for how long, and when>. <reason>`. Code hygiene (dead code, unused exports, naming) is minor at most. An overlay that should hold focus and does not trap it is a `blocker`. A file is always named by its full path, as the diff spells it, in findings, Spec drift and the Trace table.

When the host's `docs/atelier-host.md` has a `Review` section, list at most its `Minor cap:` number of `minor` findings, the ones that matter most, and end the section with one line for the rest, `Minor not listed: <count>`. Its `- major:` lines can raise a finding to `major`, never lower one, and a path on a `- quiet:` line gets no `minor` or `major` finding.

One finding per root cause. A problem that shows in both a screenshot and the diff, or again as a knock-on effect, is one finding with its best evidence line.

When nothing is wrong, not even a minor, the section is not left empty: its whole body is the one line `Findings: none`, written on purpose. It goes with `Verdict: pass` only, and never beside a numbered finding. An empty section, or prose such as "No findings.", is refused as an accident.

1. Severity: <blocker | major | minor>. <One-line reason.>
   Screenshot: .atelier/renders/<slug>/<state>.<theme>.<bp>.png
2. Severity: <blocker | major | minor>. <One-line reason.>
   Diff: <file>:<line>
3. Severity: <blocker | major | minor>. <One-line reason: the element, property and value.>
   Frames: .atelier/renders/<slug>/<state>.<theme>.<bp>.motion-<name>.sheet.png
4. Severity: <blocker | major | minor>. <One-line reason: what the walker did and what the shot shows.>
   Walk: .atelier/walk/<slug>/step-NN.png

## Rubric scores

One row per gate, G1 to G11, in the order of `~/.claude/atelier/quality.md`. Scores are whole numbers from 1 to 5. G11 may instead be the literal `n/a` when the SPEC has no motion, including an older SPEC with no Motion to cover heading. `n/a` is allowed on G11 only. The one exception is a code-only review (the logic and sketch first lanes), where G5, G6, G10, G11, P1, P3 and P5 are all `n/a`, and P6 is scored from the diff. A critique of a build whose SPEC and Critic predate G11 may stop at G10 and carry no Motion section.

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
| P6 What's possible shapes what's right | <1-5> | <note> |

## Spec drift

<Where the build departs from the SPEC, each with a screenshot path or a `<file>:<line>` location. "None found" if there is none. A transition named under Motion to cover with no frame strip is drift. A criterion with no change that serves it is drift. A spec gap from the Trace is one line here: what the change does, the `<file>:<line>`, and the criterion the SPEC would need.>

## Trace

<One table row per change in the diff, by change and not by line. The Critic numbers the SPEC's acceptance criteria by position, `AC1`, `AC2` and so on, and quotes the criterion's first words in the Note column so the numbering can be checked. Traces to is exactly one of `AC<n>`, `scope creep` or `spec gap`, nothing else. Where is a `<file>:<line>` or a line range, `<file>:<line>-<line>`. A pipe inside a note is escaped as `\|`. Every `scope creep` row has a numbered finding about the same file, and a `spec gap` row has no such finding and is named under Spec drift. Then the two closing lines. With no diff there is no critique at all: the Critic replies `Refused: no diff. <what is missing>` and nothing else. The same holds for a visual review with no shots at all: `Refused: no shots. <what is missing>`. A critique written before this section existed has none and stays valid.>

| Change | Where | Traces to | Note |
|---|---|---|---|
| <what the change does, a few words> | <file>:<line> | <AC<n>, scope creep, or spec gap> | <for AC<n>, the criterion's first words; for the others, why> |

Criteria with no change: <AC<n>, ... or none>
Not traced: <n> files (tests, stories, fixtures, render plan, formatting)

## Walk

<The task walk is a pre-filter for real user sessions, never a replacement: the walker reads labels literally and has no sense of how a screen feels. Write what the walker did and what the shot shows, never that a person "would" struggle on the strength of the walk alone. A clean walk never raises a score. The body is one of two things. With no walk log, the single line `Not walked: <reason>`, which is never drift and never a finding. With a log, one line of facts copied from the log in exactly this shape, then a table with one row per step that was unsure, a backtrack, a dead end or an error, then two or three sentences on what that adds up to. A walk whose summary is clean (no unsure, backtrack, dead end or error, and the done check met or not given) gets the facts line and one sentence, no table. `Outcome: done` with `Done check: not met` is always said in words. Every `Walk:` evidence line in the findings names a step that has a row here. The Critic opens each row's step shot and the one before it before it judges the step. `Done check` is `unknown` when the check was given but the walk ended before it could run. Every `Walk:` line names the same slug. One finding per root cause holds across evidence kinds. A cell cannot contain ` | `, and a pipe inside a cell is escaped as `\|`.>

Outcome: <done | stuck | step-cap | abandoned> | Done check: <met | not met | not given | invalid | unknown> | Steps: <n> | Unsure: <n> | Backtracks: <n> | Dead ends: <n> | Rejected: <n>

| Step | What the walker did | Why it says it did | What the shot shows |
|---|---|---|---|
| <n> | <the action and the control, from the log> | <the walker's `why`> | <what the screen shows after the step, from the shot> |

## Proof

<Only when the Walk body is `Not walked: visual-only, proof is ...`, and required then. The SPEC's Proof: line stands in for the walk, and its check goes here, never under Walk. One line, after opening the shot the proof names or reading the result of the command or check it names. A proof that does not hold is also a numbered finding. Every other critique leaves this section out.>

Proof: <holds | does not hold>. <what you opened and what it shows>

## Motion

<One table row per transition under Motion to cover, then a line or two on what each strip shows against the SPEC: does the transition happen, in the stated order, and does anything block the primary action. A SPEC transition with no manifest entry still gets a row: all four cells `not-checked`, Deterministic `null`, "no entry in the manifest" in the last column. A failure that was already in the baseline is marked "pre-existing" in the last column. A failed check that the SPEC's `- G11 Motion | exception:` line names stays `fail`, is marked "excepted" with the SPEC's reason in the last column, and gets no finding. Say plainly what was not verified. Motion the direction file's `Motion stack:` line lists under `filmed only:` or `partly checked:` says so in the last column and is never called checked. Never score whether the motion feels right, that stays with the owner. "No motion in the SPEC" is a valid one-line body.>

| Transition | tokens | reduced-motion | layout-shift | load-budget | Deterministic | Not inspected |
|---|---|---|---|---|---|---|
| <name> (<state>.<theme>.<bp>) | <pass, fail or not-checked> | <pass, fail or not-checked> | <pass, fail or not-checked> | <pass, fail or not-checked> | <true, false or null> | <unchecked items and not-checked reasons, or none> |

## Direction

<Only when the host repo has `docs/direction.md`, and required then. What the build was held to in the direction file, section by section, even when the answer is that it holds. One line each for `Type`, `Motion stack` and `References`, and a line for `Palette`, `Motifs` or `Never` when there is something to say. A line that holds says what was compared and names the shot or strip. A break is a numbered finding and this line points at it. This section is never a finding by itself and changes no score. Every other critique leaves it out.>

Type: <holds. <what you compared, and in which shot> | broken, finding <n>. <what> | not checked. <why>>
Motion stack: <holds. <what you compared> | broken, finding <n>. <what> | not checked. <why>>
References: <holds. <which entry's take the shots show> | broken, finding <n>. <what> | not checked. <why>>

## Sketch

<Only when the SPEC's `Sketch:` line names a folder, and required then. The build against the sketch the owner picked, both lines always. A departure nothing explains is a numbered finding and the line points at it. One the SPEC asks for is named here and is not a finding. A playable sketch settles feel only, so a match never raises a score. Every other critique leaves this section out.>

Structure: <matches. <which still against which shot> | departs, finding <n>. <what> | departs, the SPEC asks for it. <what, and the SPEC's words> | not checked. <why>>
Settings: <matches. <the values, or the pick has no settings> | departs, finding <n>. <what> | departs, the SPEC asks for it. <what, and the SPEC's words> | not checked. <why>>

Verdict: <pass | revise>

The verdict is `revise` whenever any principle scores below 3, or any finding is a `blocker` or a `major`. `pass` means only minors are left, or nothing (`Findings: none`). It is a single line that starts with `Verdict:` and holds one word.

## Ranking

Optional. Diverge mode only, placed after the per-option critiques. Order best first. Each row: option id, total of the gate and principle scores, the option's structure in a few words, a one-line reason. Mark the top 2 or 3. A repaint (an option whose layout, grouping, order and primary action match another option's, seen in their shots at the same state and breakpoint) carries `repaint of opt-<m>` in place of `top pick`, ranks below the option it repaints, wherever its total would put it, and is never a top pick. Mark at least one and at most three top picks, unless the run did not diverge. A cell cannot contain ` | `, because the pipe separates the cells. When every option but one is a repaint of that one, the first line of the Ranking says `The run did not diverge.` and that sentence is used only then. A `Repaints:` line follows the list, naming each repaint and one shot of each option. The mark `Critics disagree` and the `Second ranking:` line are never the Critic's: `agents/tests/second-ranking.py` adds them once a second Critic has ranked the same options.

1. opt-<n> | total <sum> | <structure, a few words> | <one-line reason> | top pick
2. opt-<n> | total <sum> | <structure> | <one-line reason> | top pick
3. opt-<n> | total <sum> | <structure> | <one-line reason>
4. opt-<n> | total <sum> | <structure> | <one-line reason> | repaint of opt-<m>

Repaints: <opt-<n> of opt-<m> (<shot path of opt-<n>>, <shot path of opt-<m>)>, one per repaint separated by `; `, or none

# Example

Everything below this line is a worked example, not part of the template. The numbers and paths are made up.

## Core tension

The user needs to change many settings quickly but must never lose an edit by accident. The build holds this in the default state and breaks it in the error state, where a failed save clears the form.

## Findings

1. Severity: blocker. A failed save resets every field, so the user loses their edits.
   Screenshot: .atelier/renders/settings/error.light.md.png
2. Severity: major. The dirty-state bar is a new component, not the system's Alert.
   Screenshot: .atelier/renders/settings/dirty.dark.md.png
3. Severity: major. The save also rewrites the date helper in `lib/shared/format.ts`, a protected path, which changes how dates print on the page, and no criterion asks for it.
   Diff: lib/shared/format.ts:18
4. Severity: major. The saved toast slides in with `ease-in` on `div.toast` (animation `rise`), which is not a motion token, so the tokens check fails.
   Frames: .atelier/renders/settings/saved.light.sm.motion-toast-in.sheet.png
5. Severity: major. The walker finished the task only by a detour: the header link "Preferences" promises notification switches and opens the profile page without them, and the switches sit under "Settings", which no label points to. That breaks what the person relies on to finish the task, finding the switches from the header.
   Walk: .atelier/walk/settings/step-02.png
6. Severity: minor. The helper text is crowded against the input at the narrowest width.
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
| G7 Lane | 2 | Finding 3 edits `lib/shared/format.ts`, a protected path. |
| G8 Readability | 4 | Clear names. |
| G9 PR hygiene | 4 | Under the stop line and the cap. One scope creep change (finding 3), 5 files not traced. |
| G10 Taste | 3 | See principle scores. Finding 5 is a navigation detour the walk found. |
| G11 Motion | 3 | The toast easing fails the tokens check, the rest passes. |

## Principle scores

| Principle | Score | Note |
|---|---|---|
| P1 Feelings are the metric | 2 | Losing edits on error feels hostile. |
| P2 Consistency is care | 4 | Spacing follows the scale. |
| P3 Restraint is confidence | 4 | Calm layout. |
| P4 Systems over one-offs | 3 | The dirty bar is a one-off. |
| P5 Warmth through detail | 3 | Success message is generic. |
| P6 What's possible shapes what's right | 4 | Every control in the shots works where it shows. |

## Spec drift

The SPEC lists an empty state for "no connected accounts". It is not rendered. See .atelier/renders/settings/default.light.lg.png for the closest shot. AC4 has no change that serves it.

Spec gap: the save retries once on a network error (app/settings/save.ts:60). The SPEC would need a criterion for what happens when a save fails.

## Trace

| Change | Where | Traces to | Note |
|---|---|---|---|
| Fields track a dirty flag | app/settings/form.tsx:24 | AC1 | "Editing any field shows" |
| Dirty bar with a Save button | app/settings/dirty-bar.tsx:9 | AC1 | "Editing any field shows" |
| Save writes the form values | app/settings/save.ts:42 | AC2 | "Saving keeps every edit" |
| Retry once on a network error | app/settings/save.ts:60 | spec gap | the save needs it to work on a flaky line, no criterion covers it |
| Saved toast | app/settings/toast.tsx:5 | AC3 | "A saved confirmation appears" |
| Date helper rewritten | lib/shared/format.ts:18 | scope creep | serves no criterion, finding 3 |

Criteria with no change: AC4
Not traced: 5 files (tests, stories, fixtures, render plan, formatting)

## Walk

Outcome: done | Done check: met | Steps: 6 | Unsure: 2 | Backtracks: 1 | Dead ends: 0 | Rejected: 0

| Step | What the walker did | Why it says it did | What the shot shows |
|---|---|---|---|
| 2 | Clicked the link "Preferences" in the header | "Preferences sounds like where notification switches live" | The profile page: name, photo and a password link, no switches. The link does not lead where its label says. |
| 3 | Went back | "Not here, try another entry" | The page before step 2, header and a "Settings" link in view. |

The walker reached the switches only after one wrong entry and one step back, and the done check was met. The shots bear out the detour: "Preferences" and "Settings" both read as the place for this, and only one is. This is a pre-filter, so it says what the walker did and not how a person would feel.

## Motion

The strip shows the toast sliding up from the bottom edge over about 300ms and settling above the Save button, in the order the SPEC gives (the toast appears after the save, never before). Nothing covers the Save button at any frame. The tokens check failed on the easing, the other three passed. The contact sheet is the only thing read: whether the slide feels right is not scored here.

| Transition | tokens | reduced-motion | layout-shift | load-budget | Deterministic | Not inspected |
|---|---|---|---|---|---|---|
| toast-in (saved.light.sm) | fail | pass | pass | not-checked | true | not-checked: only a load-triggered transition has a load budget |

Verdict: revise
