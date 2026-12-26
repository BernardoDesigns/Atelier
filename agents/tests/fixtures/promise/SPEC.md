# SPEC: Return a rental at the desk

## Goal

Desk staff close out a rental from the list in one step, while the customer waits.

Core task: Mark the blue tent rental returned.
Core task done when: "Returned. Blue tent, 2-person."
Form after an edit: none, nothing replaces an editable form
Focus when gone: none, no control comes and goes with a state

## User and core tension

Desk staff at the counter, usually with a customer waiting. Speed at the counter wins, but a return can never be lost.

Promises:

- a return can never be lost
  Check: read, not checked

## Acceptance criteria

- [ ] Each row has a Return button, and pressing it marks the rental returned.
- [ ] A saved return shows "Returned." with the item name, and the row leaves the list.
- [ ] A return whose save fails is dropped from the list after 5 seconds, so the queue keeps moving.

Words on the screen: none, the labels stay as they are

## States to cover

- default
- saving
- error
- empty | does not apply: the form always opens with saved values
- least room | does not apply: the form has one page to itself
- selected | does not apply: nothing on the form can be selected
- shortest content | does not apply: the saved values are fixed here

## Data to cover

none, not data-driven

## Motion to cover

none, no motion

## Visual baseline

none, first build

Sketch: none, the layout does not change

## Out of scope and protected paths

Out of scope:

- Editing a rental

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
