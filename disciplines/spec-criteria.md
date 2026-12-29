# SPEC criteria: shared controls, and things that come and go

Read this at step 3 of the interview, when a control lives on several pages, a change shows on another page, or something comes and goes.

## A control on several pages

A control that lives on several pages gets one criterion that names the pages and the states, held by one test: `- [ ] PublishBar shows exit, saving and save failed on /, /about and /work, held by one parity test (pattern: ~/.claude/atelier/templates/parity.mjs)`. One test per control, never one per page: separate tests drift apart, and the page without one breaks. A build that puts the control on a new page adds that page to the test. A page that differs on purpose is left out only on the user's yes, with the reason in the criterion.

When a change on one page shows on another, ask which press sends it (U121): `Sent by: <the button>, which sends <everything it sends>`.

## Something that comes and goes

For every criterion with something that comes and goes (a toast, a snackbar, a sheet, a dialog, a modal, a popover), ask three things, one at a time (U50): how is it dismissed (tap outside, swipe, Escape, a button), how long does it stay (a toast's seconds, or until the person acts), and which actions buzz on a touch device. Recommend each from the host's own toasts and dialogs. Write them indented under that criterion, before the first component is built:
```
- [ ] A saved change shows a toast that says Saved.
  Dismissed by: swipe down, or the Close button
  Stays: 4 seconds, or until hovered
  Haptic: none, it confirms a change the person just made
```
`Stays:` says seconds (`4 seconds`, `800 ms`) or starts `until`. `Haptic:` names the action that buzzes, or says `none, <why, three words or more>`. The gate refuses a new SPEC with a toast, sheet or dialog that lacks any of the three, and the Builder writes a test that holds the stated time and way out (`spec_gate.py --behavior` reads them).
