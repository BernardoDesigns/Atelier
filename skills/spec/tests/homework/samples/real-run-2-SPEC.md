# SPEC: Rentals screen

## Goal

Desk staff can see every rental that is out right now, and spot what is overdue before a customer calls, add a desk note and check gear back in, without the paper sheet.

## User and core tension

A desk staffer, often with a customer at the counter, checking gear out of their head and back in. Speed at the counter wins over scanning the list, but a return can never be lost: once someone marks a rental returned, it is either saved or they clearly see it was not.

## Acceptance criteria

- [ ] With the rentals flag on, `/rentals` lists every rental with status `out`. Each row shows customer name, item, due date and the desk note when there is one.
- [ ] With the rentals flag off, `/rentals` is not reachable and every other screen looks exactly as before.
- [ ] Clicking a row opens a detail panel from the right showing that rental.
- [ ] In the panel a staffer can add a desk note and save it. After saving, the note shows on that row.
- [ ] In the panel a staffer can mark the rental returned. Once saved, it leaves the list.
- [ ] If marking returned fails to save, the panel stays open, the rental stays in the list, and an error message with a Try again button shows.
- [ ] Closing the panel or clicking another row with an unsaved note shows a warning. Confirming discards the note; cancelling keeps the panel open with the note intact.
- [ ] Marking a rental returned takes one row click plus one button click from the list.
- [ ] Rentals past their due date are marked overdue on the row with a word, not colour alone.
- [ ] After a return saves, a toast confirms which item came back, with an Undo.
- [ ] If the list fails to load, an error message with a Try again button shows.
- [ ] With no rentals out, the screen says so in a sentence instead of an empty table.
- [ ] The panel closes with its Close button and with Escape, and focus returns to the row that opened it.
- [ ] The list is sorted by due date, soonest first.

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
- return failed
- unsaved note warning
- overdue
- returned
- longest string
- missing optional fields
- one item
- many items

## Data to cover

- Longest realistic string: customer name, 44 characters in the seed ("Maximilian Hartmann-Lindqvist von Eschenbach"); item name, 22 characters ("Aputure 600d light kit"); desk note, 23 characters ("Returning with the case")
- Missing optional fields: `deskNote` is absent on 7 of 14 rentals; the row shows nothing in the note spot, no dash
- Counts: 0, 1 and many, where many means 14 (the seed size, a floor; see Open questions)
- Fixture source: `lib/data/fixtures/rentals.json`, served by GET in `api/rentals.ts`, typed by `Rental` in `lib/data/types.ts`. The one-item fixture is a single record taken from that file.

## Motion to cover

- panel-in | state: panel open | starts: click on a rental row
- panel-out | state: default | starts: click on the panel Close button
- toast-in | state: returned | starts: click on the Mark returned button

## Visual baseline

none, first build

## Out of scope and protected paths

Out of scope:

- Anything beyond the Rentals screen.
- No changes to billing.

Protected paths:

- `auth/`
- `api/`, except `api/rentals.ts`: this build adds the write that saves the desk note and the returned status, because a return can never be lost and local state alone cannot guarantee that. Nothing else in `api/` changes.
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

- What is the real busy-day peak of rentals out, to replace many = 14? Owner: desk lead.
- What is the shape of the new write in `api/rentals.ts` for the desk note and the returned status? Owner: API owner.
- The motion tokens (sheet-in 200ms, sheet-out 120ms, toast-in 120ms in `atelier.motion.json`) sit under the 300 to 500ms range in conventions C44. Which does the Critic hold the build to? Owner: design.
