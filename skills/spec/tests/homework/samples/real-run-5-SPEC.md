# SPEC: Rentals screen

## Goal

Desk staff can see every rental that is out right now, and which ones are overdue, without relying on a paper sheet that goes missing. They can add a desk note or mark a rental returned from the same screen.

## User and core tension

Desk staff at the counter, often with a customer waiting. Speed wins: finding a rental and acting on it has to be fast. The limit is that a return can never be lost, so marking returned is quick but recoverable, never a silent one-tap that cannot be checked or undone.

## Acceptance criteria

- [ ] 1. With the rentals flag on, /rentals lists every rental whose status is out, and none that are returned.
- [ ] 2. Each row shows the customer name, the item, the due date, and the desk note when the rental has one.
- [ ] 3. Clicking a row opens the detail panel, sliding in from the right.
- [ ] 4. In the panel, staff can add a desk note, and after saving it the note shows on that row.
- [ ] 5. In the panel, staff can mark the rental returned, and it leaves the list.
- [ ] 6. After marking returned, an Undo control is shown, and using it puts the rental back in the list as out. It stays until the person dismisses it, no timer.
- [ ] 7. Rentals whose due date is before today are visibly marked overdue.
- [ ] 8. Rows are ordered by due date, soonest first.
- [ ] 9. Every row opens with Enter from the keyboard, and the panel closes with Escape.
- [ ] 10. If the list fails to load, the screen shows an error message and a Try again button.
- [ ] 11. If saving a note or marking returned fails, the panel stays open, an error message shows in it, and nothing on the row changes.
- [ ] 12. With the rentals flag off, /rentals is not reachable and the rest of the app is exactly as before.
- [ ] 13. An unsaved desk note is discarded with a warning when staff leave the panel.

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
- overdue
- unsaved note warning
- longest string
- missing optional fields
- one item
- many items

## Data to cover

- Longest realistic string: customerName, 44 characters in the desk export (a real customer, so given by length only); itemName, 22 characters ("Aputure 600d light kit"); deskNote, 23 characters ("Returning with the case")
- Missing optional fields: deskNote is the only optional field and is absent on 7 of 14 rentals in the export; the row shows nothing in its place (recommendation, not confirmed, see Open questions)
- Counts: 0, 1 and many, where many means 40 or more rentals out at once
- Fixture source: lib/data/fixtures/rentals.json, a real export from the desk (confirmed by the owner), served by GET in api/rentals.ts; shape in lib/data/types.ts

## Motion to cover

- open-panel | state: panel open | starts: click on a rental row

## Visual baseline

none, first build

## Out of scope and protected paths

Out of scope:

- Anything beyond the Rentals screen
- No changes to billing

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

- The Goal wording is a recommendation, not confirmed, including whether overdue rentals get their own treatment (acceptance line 7 and the overdue state were agreed). Owner: the requester.
- Acceptance line 13 is in the owner's own words. The fuller wording (closing the panel, opening another row or leaving the page triggers the warning, with Keep editing and Discard buttons, and the note is only lost on Discard) was not agreed and is left out. Owner: the requester.
- What shows when a rental has no desk note ("nothing in its place") is a recommendation, not confirmed. Owner: the requester.
- The open-panel transition is a recommendation from ticket.md, not confirmed. The close slide (sheet-out in atelier.motion.json) and any other motion, such as the Undo control appearing, were left out. Owner: the requester.
- `api/` stays protected, but api/rentals.ts has only a GET. Saving a desk note and marking returned need write handlers there; the build cannot add them without an explicit yes naming `api/`. Owner: the requester, with whoever owns `api/`.
- No prettier config or format script was found in package.json, so the prettier half of G3 has nothing to run against. Owner: engineering.
- The manifest in components.json has no list row, text input or textarea, or toast component; the rows, note field and Undo control will be logged as assumptions under G1. Owner: design system.
