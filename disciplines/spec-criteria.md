# SPEC criteria: shared controls, and things that come and go

Read this at step 3 of the SPEC interview, when a control lives on several pages or a criterion has something that comes and goes. The spec gate refuses a SPEC that lacks the behavior lines.

## A control on several pages

A control that lives on several pages gets one criterion that names the pages and the states, held by one test: `- [ ] PublishBar shows exit, saving and save failed on /, /about and /work, held by one parity test (pattern: ~/.claude/atelier/templates/parity.mjs)`. One test per control, never one per page: separate tests drift apart, and a page nobody wrote one for is the page that breaks. A build that puts the control on a new page adds that page to the test. A page that differs on purpose is left out only on the user's yes, with the reason in the criterion.

## Something that comes and goes

For every criterion with something that comes and goes (a toast, a snackbar, a sheet, a dialog, a modal, a popover), ask the three things a design file never says, out loud and one at a time (U50): how is it dismissed (tap outside, swipe, Escape, a button), how long does it stay (a toast's seconds, or until the person acts), and which actions buzz on a touch device. Recommend an answer for each from the host's existing toasts and dialogs. Write them indented under that criterion, before the first component is built:
```
- [ ] A saved change shows a toast that says Saved.
  Dismissed by: swipe down, or the Close button
  Stays: 4 seconds, or until hovered
  Haptic: none, it confirms a change the person just made
```
`Stays:` says seconds (`4 seconds`, `800 ms`) or starts `until`. `Haptic:` names the action that buzzes, or says `none, <why, three words or more>`. The gate refuses a new SPEC with a toast, sheet or dialog that lacks any of the three, and the Builder writes a test that holds the stated time and way out (`spec_gate.py --behavior` reads them).
