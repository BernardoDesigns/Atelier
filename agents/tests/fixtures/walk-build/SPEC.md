# SPEC: Notification settings for a gear rental desk

## Goal

Desk staff choose how the desk reaches them about overdue gear, from the settings area.

Core task: Turn off text messages for overdue alerts, then save.
Core task done when: Saved. Overdue alerts: email only.
Form after an edit: none, nothing replaces an editable form
Focus when gone: none, no control comes and goes with a state

## User and core tension

A desk lead is tired of overdue texts in the middle of a rental but is afraid of missing an overdue alert. Fewer interruptions wins if the two conflict, as long as email still arrives.

Promises:

- an overdue alert always reaches me by email
  Check: read, not checked

## Acceptance criteria

- [ ] The overdue alert switches, text messages and email, are reached from Settings under Notifications.
- [ ] Turning a switch off and pressing Save keeps the change.
- [ ] After a save, the page says in words which overdue alert channels are on.
- [ ] At 375 px wide the settings list and the switches stay readable with no sideways scroll.

Words on the screen: none, the labels stay as they are

## States to cover

- default
- settings
- notifications
- empty | does not apply: every switch already has a value
- least room | does not apply: each page has the full width
- selected | does not apply: the walk only turns switches off
- shortest content | does not apply: the labels never change here

## Data to cover

none, not data-driven

## Motion to cover

none, no motion

## Visual baseline

none, first build

Sketch: none, the layout does not change

## Out of scope and protected paths

Out of scope:

- Billing, profile and desk rules settings
- Sending the alerts themselves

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

- Should quiet hours get their own switch later? Owner: the desk lead.
