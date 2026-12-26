# SPEC: Notification preferences

## Goal

Account owners choose which emails they receive, from the settings page.

Core task: Find which emails explain the return window, then say which one conflicts on refund timing.
Core task done when: the walker names quotes 1 and 2 as the return-window sources, including the one that's also in the refund-timing conflict.
Form after an edit: none, nothing replaces an editable form
Focus when gone: none, no control comes and goes with a state

## User and core tension

An account owner wants fewer emails but is afraid of missing a billing notice. Billing notices win if the two conflict.

Promises:

- a billing notice is never switched off
  Check: `npx playwright test e2e/billing.spec.ts` | against: fake
  Kept when: "Billing notice"

## Acceptance criteria

- [ ] Toggling a category saves without a page reload.
- [ ] The billing category is on and cannot be switched off.
- [ ] A failed save shows an error message and keeps the previous value.

Words on the screen: none, the labels stay as they are

## States to cover

- default
- hover
- focus
- disabled
- loading
- saving
- error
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

- Email delivery settings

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

- Should digest emails default to on? Owner: product.
