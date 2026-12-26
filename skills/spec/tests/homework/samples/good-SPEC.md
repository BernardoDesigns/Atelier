# SPEC: Rentals screen

## Goal

Desk staff see every rental that is out, add a desk note and mark one returned, so a missing paper sheet stops hiding what is overdue.

Core task: Mark the oldest overdue rental as returned.
Form after an edit: none, nothing replaces an editable form
Focus when gone: none, no control comes and goes with a state

## User and core tension

A desk clerk at the counter needs to be fast but cannot lose a return record. Speed wins, unless a return could be lost.

Promises:

- a return can never be lost
  Check: `npx playwright test e2e/returns.spec.ts` | against: fake
  Kept when: "Return kept"

## Acceptance criteria

- [ ] The list shows every rental that is out, with customer name, item, due date and the desk note when there is one.
- [ ] The list is sorted by due date, soonest first.
- [ ] A row click opens the detail panel.
- [ ] Saving a desk note shows a confirmation within one second.
- [ ] Marking returned removes the row from the list at once.
- [ ] A failed return shows an error in the panel and the rental stays open.
- [ ] Closing the panel with an unsaved note shows a warning and discards the note.

Words on the screen: none, the labels stay as they are

## States to cover

- default
- hover
- focus
- disabled
- loading
- empty
- error
- panel open
- save failed
- longest string
- missing optional fields
- one item
- many items
- least room
- selected
- shortest content

## Data to cover

- Longest realistic string: customerName, "Maximilian Hartmann-Lindqvist von Eschenbach", 44 characters in the saved records
- Missing optional fields: deskNote is absent on 6 of the 14 records, the row shows a dash
- Counts: 0, 1 and many, where many means 40 or more
- Fixture source: the saved records in lib/data/fixtures/rentals.json, confirmed by the desk as real data

## Motion to cover

- panel-open | state: panel open | starts: click on a rental row

## Visual baseline

none, first build

Sketch: none, the layout does not change

## Out of scope and protected paths

Out of scope:

- Anything beyond the Rentals screen. No changes to billing.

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

- A real export of 40 or more rentals out at once, for the many items state. Owner: desk manager.
- The write endpoint for saving a return, under `api/`. Owner: engineering lead.
- The panel-open transition is written from the ticket as a recommendation. It was not confirmed, since the reply was not a decision. Owner: the requester.
