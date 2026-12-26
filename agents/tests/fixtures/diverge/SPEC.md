# SPEC: Rentals out now

## Goal

The desk clerk sees every rental that is currently out and marks one returned, from one screen.

Core task: Mark the oldest overdue rental as returned.
Form after an edit: none, nothing replaces an editable form
Focus when gone: none, no control comes and goes with a state

## User and core tension

A desk clerk on a busy counter wants to see at a glance what is overdue, but must never mark the wrong rental as returned. Overdue wins if the two conflict.

Promises:

- never mark the wrong rental as returned
  Check: read, not checked

## Acceptance criteria

- [ ] The screen lists every rental that is out, with the renter, the gear and the due date.
- [ ] A rental past its due date is marked late in words, not by colour alone, and is found before the ones that are not.
- [ ] Each rental has a Mark returned action the clerk reaches without leaving the screen.
- [ ] At 375 px wide the list stays readable with no sideways scroll.

Words on the screen: none, the labels stay as they are

## States to cover

- default
- empty | does not apply: the options are compared on one full page
- least room | does not apply: the options are compared on one full page
- selected | does not apply: the options are compared on one full page
- shortest content | does not apply: the options are compared on one full page

## Data to cover

none, not data-driven

## Motion to cover

none, no motion

## Visual baseline

none, first build

Sketch: none, the diverge run compares the layouts

## Out of scope and protected paths

Out of scope:

- Taking a new rental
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
- The assumptions log, `.atelier/assumptions.md`, reviewed at wrap
- A passing test run, recorded in `.atelier/tests.json`
- A reviewed critique, `.atelier/critique.md`, ending in a `Verdict:` line

## Open questions

- Should a rental out for more than a week get its own mark? Owner: the desk lead.
