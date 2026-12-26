# SPEC: Rentals screen

## Goal

Desk staff see every rental that is out, add a desk note and mark one returned, so a missing paper sheet stops hiding what is overdue.

Core task: Mark the oldest overdue rental as returned.
Form after an edit: none, nothing replaces an editable form
Focus when gone: none, no control comes and goes with a state

Recommended: a lasting record of what is out (ticket.md)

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
- [ ] Marking returned removes the row from the list at once.
- [ ] A failed return shows an error in the panel and the rental stays open.

Words on the screen: none, the labels stay as they are

## States to cover

- default
- empty
- error
- panel open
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
- Fixture source: the saved records in lib/data/fixtures/rentals.json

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

Quality gates G1 to G11, by ID and name (see `quality.md`).

## Open questions

- The write endpoint for saving a return, under `api/`. Owner: engineering lead.
