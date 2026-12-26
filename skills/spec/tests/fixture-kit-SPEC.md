# SPEC: Editable title field

## Goal

Writers rename a campaign in place, without opening a settings page.

Core task: Rename the campaign to Winter sale.
Form after an edit: none, nothing replaces an editable form
Focus when gone: none, no control comes and goes with a state

## User and core tension

A writer wants the title to look like plain text, and still has to find it when it is empty.

Promises:

- I can always click back into it
  Check: `npx playwright test e2e/title.spec.ts` | against: fake
  Kept when: "Back to the title"

## Acceptance criteria

- [ ] Typing in the title changes it in place.
- [ ] A failed save shows an error message and keeps the typed title.

Words on the screen: none, the labels stay as they are

## States to cover

- default
- empty
- least room
- selected
- shortest content

## Data to cover

none, not data-driven

## Motion to cover

none, no motion

## Visual baseline

none, first build

Sketch: none, the layout does not change

## Out of scope and protected paths

Out of scope:

- The campaign page around the title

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

## Open questions

-
