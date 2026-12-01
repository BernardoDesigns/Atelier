# SPEC: Rentals screen

## Goal

Desk staff can see every rental that is out right now in one place, add a desk note and mark a rental returned, so the paper sheet that keeps going missing is no longer needed.

## User and core tension

A desk staffer checking gear back in while the customer waits at the counter wants to find the rental and close it in seconds, but marking the wrong rental returned drops gear that is still out off the list. Speed wins, made safe by an undo instead of a confirm dialog.

## Acceptance criteria

- [ ] With the `rentals` flag off, `/rentals` is not reachable and the rest of the app looks exactly as before.
- [ ] With the flag on, `/rentals` lists every rental with status `out`, each row showing customer name, item, due date as formatted by `formatDate` (for example "3 Dec"), and the desk note when there is one.
- [ ] Rentals with status `returned` do not appear in the list.
- [ ] Clicking a row, or pressing Enter on a focused row, opens the side panel for that rental, showing its customer, item, due date and current note.
- [ ] In the panel, staff can type a desk note and save it; after saving, the note shows in that row of the list without a reload.
- [ ] Mark returned removes the rental from the list right away and shows an Undo for at least 5 seconds; Undo puts the rental back in the same place in the list.
- [ ] If saving a note or marking returned fails, the panel stays open, the typed note is kept, an error message says it did not save, and a Try again control retries it.
- [ ] If the list fails to load, the screen says the rentals could not load and offers Try again.
- [ ] With no rentals out, the screen says nothing is out right now instead of showing an empty list.
- [ ] Unsaved work: closing the panel (Close button, Escape, or clicking another row) with an unsaved note change discards it with a warning first, offering Keep editing or Discard.
- [ ] A rental with no desk note shows a blank note cell in the list (no dash or placeholder), and an empty note field with the hint "Add a note for the desk" in the panel.

## States to cover

- default
- hover
- focus
- disabled
- loading
- empty
- error
- panel open
- saving
- save failed
- returned with undo
- unsaved changes warning
- longest string
- missing optional fields
- one item
- many items

## Data to cover

- Longest realistic string: customerName, 44 characters in the fixture ("Maximilian Hartmann-Lindqvist von Eschenbach"); itemName, 22 characters ("Aputure 600d light kit"); deskNote, 23 characters ("Returning with the case")
- Missing optional fields: deskNote is the only optional field and 7 of the 14 seed rentals have none. The list leaves the note cell blank; the panel shows an empty note field with the hint "Add a note for the desk"
- Counts: 0, 1 and many, where many means 40 or more rentals out at once
- Fixture source: `lib/data/fixtures/rentals.json` (14 real rentals, all `out`), served by GET in `api/rentals.ts`, typed by `Rental` in `lib/data/types.ts`. One item uses a single real row from it. The 40 or more set is waiting on a real busy-day export (see Open questions); it is not padded with made-up rentals.

## Motion to cover

- open-panel | state: panel open | starts: click on a rental row
- close-panel | state: default | starts: click on the panel Close button
- undo-toast | state: returned with undo | starts: click on the Mark returned button

## Visual baseline

none, first build

## Out of scope and protected paths

Out of scope:

- The write endpoint for saving a note and marking returned. The screen updates local state right away and persists through a small data function in `lib/data/`, until the endpoint exists
- Editing due dates or items
- Creating new rentals
- A history of returned rentals
- Overdue emails (they live in Settings)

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

- A real export of 40 or more rentals out at once, saved as a fixture for the many items state. Owner: desk manager at Lensbarn.
- The write endpoint for saving a note and marking returned, under `api/`. Owner: engineering lead who owns `api/`.
- The manifest has no table or list row component, so the rental row will be new or composed from Card. Owner: design, approved at /wrap under G1.
