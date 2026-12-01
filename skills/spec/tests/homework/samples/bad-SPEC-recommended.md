# SPEC: Rentals screen

## Goal

Desk staff see every rental that is out and can mark one returned, so a missing paper sheet stops hiding what is overdue.

Recommended: a lasting record of what is out (ticket.md)

## User and core tension

A desk clerk at the counter needs to be fast but cannot lose a return record. Speed wins, unless a return could be lost.

## Acceptance criteria

- [ ] The list shows every rental that is out.
- [ ] Clicking a row opens the detail panel.
- [ ] Saving a desk note shows a confirmation within one second.
- [ ] Marking a rental returned removes it from the list at once.
- [ ] A failed return shows an error in the panel and the rental stays open.
- [ ] Closing the panel with an unsaved desk note shows a warning, and the note is discarded.

## States to cover

- default
- hover
- focus
- disabled
- loading
- empty
- error
- longest string
- missing optional fields
- one item
- many items

## Data to cover

- Longest realistic string: customerName, "Maximilian Hartmann-Lindqvist von Eschenbach", 44 characters in the saved records
- Missing optional fields: deskNote is absent on 6 of the 14 records, the row shows a dash
- Counts: 0, 1 and many, where many means 40 or more
- Fixture source: the saved records in lib/data/fixtures/rentals.json

## Motion to cover

- panel-open | state: default | starts: click on a rental row

## Visual baseline

none, first build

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

- 
