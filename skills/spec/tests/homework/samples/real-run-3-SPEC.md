# SPEC: Rentals screen

## Goal

Desk staff can see every rental that is out right now in one place, and log desk notes and returns there, so the paper sheet can go.

## User and core tension

Desk staff at the counter, often with a customer waiting. Speed at the counter wins, but a return can never be lost.

## Acceptance criteria

- [ ] With the rentals flag on, /rentals lists every rental with status out, each row showing customer name, item, due date, and the desk note when there is one.
- [ ] With the rentals flag off, /rentals is not reachable and every other screen looks exactly as before.
- [ ] Clicking a row opens a detail panel from the right for that rental.
- [ ] In the panel, staff can add a desk note, and once saved it shows on that row in the list.
- [ ] In the panel, staff can mark the rental returned.
- [ ] Marking returned is one click from the open panel, with no confirm dialog.
- [ ] After marking returned, the rental leaves the list and an Undo shows. Undo puts the rental back as it was.
- [ ] If marking returned fails to save, the rental stays in the list as out, and an error says it was not saved, with a Try again button.
- [ ] If saving a note fails, the typed text stays in the field, and an error says it was not saved, with a Try again button.
- [ ] If the list fails to load, an error with a Try again button shows, same pattern as the Settings screen.
- [ ] Rows open with Enter from the keyboard, and the panel closes with Escape or its Close button.
- [ ] The list is sorted by due date, soonest first.
- [ ] Leaving the panel with an unsaved note (Close, Escape, clicking another row, or navigating away) shows a warning that the note will be lost, with Keep editing and Discard. Discard drops the note; Keep editing returns to it with the text intact.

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
- note save failed
- return save failed
- returned with undo
- unsaved note warning
- longest string
- missing optional fields
- one item
- many items

## Data to cover

- Longest realistic string: customer name, 44 characters in the seed ("Maximilian Hartmann-Lindqvist von Eschenbach"); item, 22 characters ("Aputure 600d light kit"); desk note, 23 characters ("Returning with the case")
- Missing optional fields: deskNote is the only optional field, absent on 6 of 14 seed rentals; the row shows nothing in that spot, no dash and no placeholder
- Counts: 0 (the empty state), 1, and many, where many means 40 or more rentals out at once
- Fixture source: `lib/data/fixtures/rentals.json` (14 real rows, all status out), served by GET in `api/rentals.ts`, typed by `lib/data/types.ts`. A real fixture of 40 or more rentals for the many items shot is still waiting, see Open questions.

## Motion to cover

- panel-in | state: panel open | starts: click on a rental row
- panel-out | state: panel open | starts: click on the Close button
- undo-in | state: returned with undo | starts: click on the Mark returned button

## Visual baseline

none, first build

## Out of scope and protected paths

Out of scope:

- Anything beyond the Rentals screen
- Billing: no changes of any kind

Protected paths:

- `auth/`
- `api/`
- `payments/`
- `lib/shared/`

`api/` stays protected. `api/rentals.ts` has only a GET, and saving desk notes and returns needs a write; the build works against the GET and a stubbed write, and the endpoint is an open question. `lib/shared/format.ts` is read only (use `formatDate`, do not change it).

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

- A write endpoint in `api/` for saving desk notes and marking rentals returned. The screen cannot ship for real until it lands, since a local-only return would vanish on reload. Owner: whoever owns `api/` (engineering).
- A real fixture of 40 or more rentals out at once (for example an export of a busy day) for the many items shot. The seed has only 14 rows and is not to be padded with made-up ones. Owner: the requester or the desk lead.
