# Failures: Design system

Traps about components, the direction, colours and tokens. One page of the trap ledger: the index and the rules for every item are in `failures.md`.

### F1
Name: Lookalike components
Trap: An agent draws a near-copy of a design-system component instead of using the real one, so the prototype drifts from the system without anyone choosing that.
Shows up as: A new component whose name or markup closely resembles one in the manifest, or a raw element styled to match an existing component.
Instead: Search the component manifest before building anything. Use the system component, and log a genuinely new one in `.atelier/assumptions.md`.
Source: plan
Status: checked

### F59
Name: SPEC colour on a surface the direction does not list
Trap: A SPEC puts a palette colour on a surface missing from the direction's 'only on' list.
Shows up as: The build follows the SPEC, the Critic flags the direction's palette line as broken, and the Builder has nothing to fix.
Instead: Catch it at /spec, not at build: either amend the direction with that one place and a reason, or change the SPEC.
Source: wrap:2026-12-09 finding 3
Status: checked

### F60
Name: A closed palette still ships Tailwind's defaults
Trap: Defining a project's few colours in Tailwind 4 `@theme` leaves the default palette registered, so `bg-white` and `text-red-500` still compile.
Shows up as: A "no colour outside the tokens" promise that passes a source scan while every default colour utility still works.
Instead: Put `--color-*: initial;` first in `@theme`, then test that the built CSS holds only the token values.
Source: wrap:2026-12-10 assumption A21
Status: checked

### F61
Name: A named source swapped for another
Trap: The owner names where a file comes from, the Builder finds that source doesn't meet a criterion, and takes the file from somewhere else as a logged assumption.
Shows up as: Files in the build that differ from what the owner asked for, found at review and not at the moment of the swap.
Instead: When a source the owner named can't meet the SPEC, stop and ask which one gives way.
Source: wrap:2026-12-10 assumption A10
Status: checked

### F63
Name: A criterion that breaks the direction's own limit
Trap: An acceptance criterion sets a value outside a limit the direction file states, and the SPEC is written anyway.
Shows up as: The Critic holds revise on a direction finding the Builder cannot fix without breaking the criterion, and a pass is spent waiting on the owner.
Instead: Before the SPEC is written, read every criterion with a size, weight or color against the direction's limits, and settle each clash with the owner: change the criterion or amend the direction.
Source: wrap:2026-12-10 finding 1
Status: checked

### F75
Name: New chrome with the direction out of scope
Trap: A SPEC adds a piece that draws a color, under a direction whose palette lists places one by one, and leaves the direction file out of scope.
Shows up as: The Critic breaks the Palette line on every new place and the Builder may not edit the direction. It cost two builds three passes and an owner question.
Instead: When a SPEC adds a piece that draws a color, put the direction's palette lines in scope from the start, and have the Builder name every place in the first pass.
Source: wrap:2026-12-11 (my generalisation)
Status: checked

### F126
Name: Patching the app around the system
Trap: A shared component is wrong, and the build fixes it in the app, with an override, a wrapper around a wrapper or a one-off class.
Shows up as: The next screen hits the same bug, and two screens show the same part two ways.
Instead: Fix it in the host's own design system first, in its own PR when it takes something away (C107). When an app patch can't wait, log it in the PR under `## Owed` with an owner, naming the system fix it is waiting for. A vendor's package is not yours to fix, so there the fix goes in the host's own wrapper.
Source: plan
Status: approved
