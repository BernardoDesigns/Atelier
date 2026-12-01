# SPEC: Rentals screen

## Goal

Desk staff can see every rental that is out, and which ones are overdue, in one place that does not go missing, so they spot late gear before the customer calls. They can add a desk note and mark a rental returned from the same screen.

## User and core tension

Desk staff at the counter, usually with a customer waiting. Speed at the counter wins: finding a rental and closing it out has to be quick. But a return can never be lost: once someone marks a rental returned, that has to stick, and it cannot vanish silently if saving fails.

## Acceptance criteria

- [ ] With the `rentals` flag off, the app is exactly as it was before, `/rentals` included.
- [ ] With the flag on, `/rentals` lists every rental with status `out`; each row shows customer name, item, due date (formatted like "3 Dec") and the desk note when there is one.
- [ ] Returned rentals do not appear in the list.
- [ ] Clicking a row slides in a detail panel from the right showing that rental.
- [ ] In the panel, staff can add a desk note and save it, and the saved note then shows in that row.
- [ ] In the panel, staff can mark the rental returned, and it then leaves the list.
- [ ] A return only counts as done once the save succeeds. If it fails, the rental stays in the list, the panel stays open, and an error with a Try again button shows.
- [ ] After a return is saved, a confirmation shows with an Undo action.
- [ ] If the list fails to load, an error shows with a Try again button.
- [ ] With no rentals out, the page shows an empty message instead of a list.
- [ ] A rental due before today shows an Overdue badge in its row.
- [ ] The list is sorted by due date, soonest first, so overdue rentals sit at the top.
- [ ] If staff close the panel with a typed desk note that is not saved, a warning asks before the panel closes, and confirming discards the note.

## States to cover

- default
- hover
- focus
- disabled
- loading
- empty
- error
- overdue
- panel open
- saving
- return failed
- return confirmed
- unsaved note warning
- longest string
- missing optional fields
- one item
- many items

## Data to cover

- Longest realistic string: customerName 44 characters, itemName 22 characters, deskNote 23 characters, all from the real desk export in `lib/data/fixtures/rentals.json`. These are real customers, so values are given by field and length only.
- Missing optional fields: `deskNote` is the only optional field (`lib/data/types.ts`) and is often absent; the row shows nothing in its place, no dash or placeholder.
- Counts: 0, 1 and many, where many means 40 or more rentals out at once.
- Fixture source: `lib/data/fixtures/rentals.json`, a real export from the desk, served by GET in `api/rentals.ts`.

## Motion to cover

- panel-in | state: panel open | starts: click on a rental row
- panel-out | state: default | starts: click on the panel Close button

## Visual baseline

none, first build

## Out of scope and protected paths

Out of scope:

- Anything outside the Rentals screen
- Billing: no changes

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

- Write endpoints for saving a desk note and marking a rental returned: `api/` is protected and `api/rentals.ts` is GET only, so the build cannot add them. Owner: engineering.
- Real customer names are committed in `lib/data/fixtures/rentals.json`. Should they be there? Owner: product owner.
- The host has no prettier config or format script, which G3 checks alongside eslint. Owner: engineering.
