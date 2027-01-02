# SPEC: <feature name>

<!-- Only when this SPEC changes a surface an earlier one built, one line here per SPEC it replaces, on the user's yes: "Replaces: docs/specs/edit-bar.md". When the user handed the pick of the acceptance criteria or the states to you ("your picks") right after the full list was shown to them, one line here per heading records it, with their exact words and the time of their message: 'Approved as shown: Acceptance criteria | "your picks" | 2026-12-18 13:28'. Before the build opens, /build runs the gap test and writes what it found here, one line per question the SPEC, the frames and the design system left open, with the owner's answer (U65). "Gaps: 0" when there was none:
Gaps: 2, 2 answered
- Gap 1: What does the empty list say? | answer: "Nothing here yet" | Bernardo, 2026-12-24 09:10
- Gap 2: Which icon for archived? | answer: your picks, shown the full list: the outlined box | Bernardo, 2026-12-24 09:11
The wrap adds a "Status:" line here when the build's PR opens. From the merge on this file is history, and the code and its checks are the truth. -->

## Goal

<!-- One or two sentences: what this build makes possible, and for whom. Example: "People can change their notification preferences without leaving the settings page."
Every new SPEC then states its core task under the goal sentences, in up to two lines. `Core task: <one sentence, said the way you would say it to a person, naming no control and no screen>`, and optionally `Core task done when: <text a person sees on the screen once it is done>`. Example:
Core task: Turn off text messages for overdue alerts, then save.
Core task done when: Saved. Overdue alerts: email only.
When more than one thing must be on the screen, quote each one and join them with " + ", for example: Core task done when: "Quoted from source" + "Answering as of January 10, 2026". Every quoted string has to be on the page at once. When the task can end on more than one fair route, quote one text per route and join them with " or " instead, and any one counts. On the page means in view and not cut off: text further down the page, or waiting behind a clip edge, counts only once the walk has scrolled it into sight, so a done-when can name text that a scroll reveals.
The gate refuses a new SPEC with no Core task line. An older SPEC without one still builds, and is simply not walked.
For anything a person sees, two more lines under the core task (U44), each a real answer or "none, <why, three words or more>":
Form after an edit: <for anything that replaces an editable form, whose words it shows when the person edited between two tries>
Focus when gone: <for each control that comes and goes with a state, where keyboard focus lands when it goes>
Example: Focus when gone: Retry goes once the answer arrives, focus lands on the answer's heading. The Builder writes a test for each.
A visual-only build nobody can try says `Core task: none, visual-only`, then a line "Proof: <three words or more>" that names a .png path, a command in backticks or a check name in backticks. The Critic reads the proof in place of a walk.
If the feature shows model output, one more line under the goal sentences says which part truly needs the model: `Button version: <what a plain control would do>. Model needed for: <the part only a model can do>`. When nothing does, it ends "Model needed for: nothing, build the button" and States to cover gets no AI state.
When the model is needed, the next line says who can spend money on it: `Public and paid: no, <why>`, or `Public and paid: yes` with a line each for Cap a day, Cap a visitor, At the limit, Logged and Off switch (disciplines/spec-ai-cost.md).
If the model also does something on its own (files, sends, changes, deletes), an AI actions block follows that line, one line per action, then the never list and the unsure rule:
AI actions:
- tags the thread with its topic | narrow, reversible | runs, then reports
- closes every thread the summary calls resolved | broad, reversible | shows the plan, then waits
- emails the customer a recap | irreversible | the person starts it
Never: touches a thread under legal hold
Unsure: asks with options
Autonomy matches reversibility: a looser step than the one shown for that reach and undo is refused, a stricter one is fine. States to cover then gets "action log", and "undo window" when any action can be undone. -->

## User and core tension

<!-- Who uses this, and the one tension the design has to resolve. The Critic leads with this. Example: "A busy account owner wants fewer emails but is afraid of missing a billing notice."
A SPEC built from a sketch round (its Sketch: line names a folder) first carries the round's two lines over, word for word: "User:" (the real person and their situation) and "Arrives from:" (the link, page or state, and whether they are signed in) (U49). The gate refuses it without them, or when they differ from the sketch's.
Then the Promises block, written before the acceptance criteria: one to three bullets in the user's own words, the things that must never break, for example "- a billing notice is never switched off". The Critic treats a build that breaks one as a spec gap that comes back to the user. Only when the user says there is nothing, write the one line "Promises: none, on the user's say-so" in place of the block.
Under each promise, indented, how it is checked: "Check: `npx playwright test e2e/billing.spec.ts` | against: fake". The command fails when the promise breaks. "against:" is what it runs on: "real" (the real service, data or device), "preview" (a deployed preview, or an emulator) or "fake" (mocks, fixtures, a stub). Right under each check, the answer it has to give, quoted from the user: 'Kept when: "Billing notice"'. The test the command runs has to hold each quoted string, so what counts as kept comes from this SPEC, not from the Builder (U41). A promise no command can test says "Check: read, not checked", and only the Critic reads it. -->

Promises:

- 
  Check: 
  Kept when: 

## Acceptance criteria

<!-- A checklist. Each line is one observation that a reviewer can answer yes or no. Example: "- [ ] Turning a toggle off shows a saved confirmation within one second." If someone can leave partway through (a multi-step flow, a long form, an open dialog), one line says what happens to unsaved work when they leave mid-flow: kept, discarded with a warning, or discarded silently on purpose.
A line that rests on a design standard carries the Patterns Library line that backs it, indented under it, for example:
- [ ] Every control on the phone layout has a tap area of at least 44 × 44 pt.
  Library: touch-target-size | 44 × 44 pt | apple-hig-a11y, verified 2026-12-07
The gate checks the entry, the value, the source and the date. A value no entry covers says "not from the library" on the criterion.
A criterion with something that comes and goes (a toast, a sheet, a dialog, a popover) carries three lines indented under it (U50): "Dismissed by:" (tap outside, swipe, Escape, a button), "Stays:" (seconds, or "until" the person acts) and "Haptic:" (the action that buzzes on a touch device, or "none" and why). The gate refuses a new SPEC without them.
A criterion where a change on one page shows on another says which press sends it, indented under it (U121). The button names everything it sends:
- [ ] A new study shows on the index once it is published.
  Sent by: "Publish with home", which sends the study and its place on the index
A criterion for something a person can zoom, pan or drag, or scroll inside the page, carries one line for each way in, indented under it (U122): "Mouse press:", "Wheel:", "Trackpad swipe:", "Trackpad pinch:", "One finger:", "Two fingers:" and "Keys:". Each says what it does, or "nothing". A wheel and a trackpad swipe send the same event, so they get one answer. A pinch comes as Ctrl with the wheel, or as Safari's gesture events. "Tested by:" closes the list: the browser test, and the real device it is owed on.
A criterion for something that keeps going after the press (a publish, an upload, a send) says what follows the person who leaves, indented under it (U130): "If they leave:", then where the running work is kept, what the next page shows, and how they hear that it ended or failed.
A criterion for a control that acts on all of something (Publish all, Clear all) carries two lines, indented under it, on the owner's yes (U132): "All means: <what is included> | not: <what is left out> | if one fails: <what the rest do>", and under it "Its tests act on their own items only".
In a host with an editor on the page itself, the last criterion is followed by one line that says what edit mode shows (U124): "In edit mode: the same", or what differs, on the owner's yes and with the reason.
Then come the words a person reads (U94): every heading, button and message this build adds or changes, beside the state it shows in, approved by the owner. The Builder uses them exactly. A state with nothing to read says so: "- loading | no words: a spinner, nothing to read". A build that changes no words says "Words on the screen: none, <reason of three words or more>" in place of the list. Example:
Words on the screen:
- default | button: "Save changes"
- error | message: "Couldn't save. Your changes are still here." -->

- [ ] 

Words on the screen:

- 

## States to cover

<!-- A plain bullet list. One state name per line and nothing else on the line. The render plan and the Critic both read this list. Keep the standard names below, delete the ones that do not apply and add your own. Example: "- partially saved". Five of them are never deleted when the build shows anything: "default", "empty" (nothing in it yet, a field with no text included), "least room" (the narrowest place the piece really sits in, not the narrowest screen), "selected" and "shortest content" (one character, or the shortest real value). One that does not fit stays with its reason, "- selected | does not apply: <reason of three words or more>", and is not rendered. The gate refuses a new SPEC that is missing one. An older SPEC still builds. A build with nothing to look at says "Nothing visible: <reason>" on its own line above its states, and the five are not asked for. If the feature shows model output and the Button version line under Goal says the model is needed, add six more: "pending", "failed", "low confidence", "overridden", "out of scope" (the reply says what it won't do and offers the closest real control) and "answers with actions" (the reply carries real controls for the next step). One that waits on a later ticket stays, written "- overridden | not applicable until S6: <reason of three words or more>", and is not rendered. Ugly data cases from Data to cover go here too, by the names given in that section. -->

- default
- hover
- focus
- disabled
- loading
- empty
- error
- least room
- selected
- shortest content

## Data to cover

<!-- The ugly data cases the screen has to survive, and where the fixtures come from. One line per case, then the source. Each case you list also becomes a state under States to cover, so the harness renders it: "longest string", "missing optional fields", "one item", "many items". Count 0 is the standard "empty" state, so it is not repeated. If another state always shows count 0, write "Counts: 0 covered by <state>: <reason>; 1 and many, ..." and drop "empty". Fixtures are copied from a real API response or schema, never invented. A screen that shows no outside data says the literal words "none, not data-driven" and nothing else. Example:
- Longest realistic string: customer name, 64 characters in the live data ("Hartmann-Lindqvist Schmidt Consulting and Partners GmbH & Co. KG")
- Missing optional fields: phone and company are often absent, the row shows a dash
- Counts: 0, 1 and many, where many means 200 or more
- Fixture source: a saved response from GET /v1/customers, kept in tests/fixtures/customers.json -->

- 

## Motion to cover

<!-- Every transition on this screen that moves, one bullet each. The render harness films each one and the Critic reads the frame strip. A bullet has four fields in this order, split by " | ": the transition name (letters, digits, "-" and "_"), the state it belongs to (a name from States to cover), what starts it ("page load", "click on" or "hover on" a named control, "typing in" a named control, or "response <kind> after click on" a named control, such as "response 429 after click on Ask", or, for motion tied to the scroll position, "scrub through" a named section, filmed from when its top enters the viewport to when its bottom leaves, or "scrub through <section> while pinned" for a sticky section, filmed while it fills the viewport, such as "scrub through Work while pinned" (a scrub that happens in steps adds its steps as a field after the trigger, in percent of the pass, "| ranges: 0-20, 20-40, 40-60", and each step is filmed at its start, middle and end), or "scroll to" a named section for a reveal that plays once the section comes into view, or "pointer over" a named area for motion that follows the pointer (a cursor follower, a tilt, a magnetic button), or "drag" a named control, or "press <key> on" a named control for something a key starts while that control has focus, such as "press ArrowRight on the card strip"), and for a page load only, the primary action that must become usable (a name, or a CSS selector if you know it). Example:
- entrance | state: default | starts: page load | primary: the Save changes button
- open-menu | state: default | starts: click on the account menu button
A transition the harness cannot film ends with " | not filmable: <reason of three words or more>".
A screen with no motion says the literal words "none, no motion" and nothing else. -->

- 

## Visual baseline

<!-- A screenshot path, a Figma frame link, or the words "none, first build". Example: "https://www.figma.com/design/<file>?node-id=1-2"
When the host repo has a direction file, one more line under it: "Direction: docs/direction.md". The Critic audits the renders against it.
Every new SPEC then has one Sketch line: the folder the sketch round left, "Sketch: docs/sketches/<surface>/", or "Sketch: none, <reason of three words or more>", for example "Sketch: none, the layout does not change". The gate refuses a new SPEC without it. An older SPEC still builds. -->

Sketch:

## Out of scope and protected paths

<!-- What this build will not touch, then the protected paths. Remove a protected path only if this build must change it, and say why. Example: "Out of scope: email delivery settings."
Optional: when the build needs a component or token that neither the host system has nor this SPEC names, the Builder stops and hands back a gap note. A piece this SPEC names anywhere is already allowed. To let the Builder make others, one line on its own says so and what for, three words or more: "New components: allowed, a date range picker". -->

Out of scope:

- 

Protected paths:

- `auth/`
- `api/`
- `payments/`
- `lib/shared/`

## Definition of done

<!-- Done means the quality gates in quality.md pass and the build-session artefacts exist. A gate exception goes on that gate's own line, "- G4 Tests | exception: <reason of three words or more>", one line per exception, and the spec gate counts it. G9 carries the size line, written as the size rule in disciplines/size.md says. A check a person does by hand names what it needs (an env key by name, a script, an account). -->

Quality gates, by ID and name (see `quality.md`):

- G1 System fidelity
- G2 Types
- G3 Lint/format
- G4 Tests
- G5 Accessibility
- G6 Visual
- G7 Lane
- G8 Readability
- G9 PR hygiene
- G10 Taste
- G11 Motion

Build-session artefacts the PR gate checks:

- Screenshots rendered for every state under States to cover
- A frame strip for every transition under Motion to cover
- The assumptions log, `.atelier/assumptions.md`, reviewed at /wrap
- A passing test run, recorded in `.atelier/tests.json`
- A reviewed critique, `.atelier/critique.md`, ending in a `Verdict:` line

## Open questions

<!-- Anything unsettled, each with who can answer it. An empty list is fine. Example: "- Should digest emails be on by default? Owner: product." -->

- 
