# SPEC: Thread summaries

## Goal

Support agents read an AI summary of each customer thread, and fix it when it is wrong.

Core task: Fix the summary of a thread that got it wrong, then save your version.
Form after an edit: none, nothing replaces an editable form
Focus when gone: none, no control comes and goes with a state

Button version: a Show first and last message toggle that expands the row in place. Model needed for: condensing a long thread into two plain sentences.
Public and paid: no, only signed-in agents of one company use it

AI actions:
- tags the thread with its topic | narrow, reversible | runs, then reports
- closes every thread the summary calls resolved | broad, reversible | shows the plan, then waits
- emails the customer a recap | irreversible | the person starts it
Never: touches a thread under legal hold
Never: writes over a summary the agent edited
Unsure: asks with options

## User and core tension

A support agent wants to skim fast but cannot afford to act on a wrong summary. The agent's own judgment wins over the model's.

Promises:

- the model never overwrites what the agent wrote
  Check: `npx playwright test e2e/summary.spec.ts` | against: fake
  Kept when: "Agent draft kept"

## Acceptance criteria

- [ ] Each thread row shows the AI summary with a label that says it was written by a model.
- [ ] A low confidence summary shows a visible warning in words.
- [ ] The agent can replace a summary with their own text, and the row says it was edited.
- [ ] A failed summary shows an error and a retry button.
- [ ] A thread under legal hold says it won't be summarised and offers the Open thread button.
- [ ] A summary that mentions a refund carries an Open refund button that opens the refund form for that thread.

Words on the screen: none, the labels stay as they are

## States to cover

- default
- empty
- loading
- error
- longest string
- missing optional fields
- one item
- many items
- pending
- failed
- low confidence
- overridden
- out of scope
- answers with actions
- least room
- selected
- shortest content
- action log
- undo window

## Data to cover

- Longest realistic string: customer name, 64 characters in the live data
- Missing optional fields: company and assignee are often absent, the row shows a dash
- Counts: 0, 1 and many, where many means 40 or more
- Fixture source: a saved response from GET /v1/threads, kept in tests/fixtures/threads.json

## Motion to cover

- list-entrance | state: default | starts: page load | primary: the first thread row
- edit-open | state: overridden | starts: click on the Edit summary button

## Visual baseline

none, first build

Sketch: none, the layout does not change

## Out of scope and protected paths

Out of scope:

- Writing the summaries

Protected paths:

- `auth/`
- `api/`
- `payments/`
- `lib/shared/`

## Definition of done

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

- 
