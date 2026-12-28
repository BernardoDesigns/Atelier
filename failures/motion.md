# Failures: Motion

Traps about transitions, entrances, beats, morphs, view transitions and filming them. One page of the trap ledger: the index and the rules for every item are in `failures.md`.

### F3
Name: Key dismissal during a locked beat
Trap: A beat that freezes pointer input still lets a key such as Escape close the surface. The timer that was meant to end the beat then acts on a surface that no longer exists.
Shows up as: A console error or a stuck state a moment after dismissing a surface mid-beat with the keyboard.
Instead: Block key dismissal for the length of the beat, and make timer callbacks safe when the surface is already gone.
Source: log:A3
Status: checked

### F6
Name: Entrance state that can strand UI invisible
Trap: Hiding elements with a class flip means that a missed recalc leaves them invisible for good.
Shows up as: Elements that never appear on some loads or devices, with no error anywhere.
Instead: Rest elements visible in the stylesheet and run entrances as one-shot WAAPI animations with backwards fill, so a failed animation just appears instantly.
Source: log:E2
Status: checked

### F20
Name: Paint-timing bugs hidden by dev overhead
Trap: Dev-mode overhead masks paint-timing bugs, so a flash or wrong first frame never shows up in dev.
Shows up as: A clean dev session followed by a flicker in the production build.
Instead: Run visual QA on a production build, and make the bad state unpaintable rather than winning the race.
Source: log:E16
Status: checked

### F24
Name: Mid-animation frames without the OS setting
Trap: When the OS reduced-motion setting is off-limits, there is no easy way to see motion states, and guessing at them goes wrong.
Shows up as: Animation frames that were never looked at before the build was called done.
Instead: Boot the page in a same-origin `srcdoc` iframe with `matchMedia` stubbed, and step WAAPI `currentTime` to capture mid-animation frames.
Source: log:E16
Status: checked

### F50
Name: Motion that the harness can't film
Trap: A SPEC lists transitions under Motion to cover on a target the render harness can't film, so the definition-of-done check can never pass.
Shows up as: "motion mode does not support Storybook targets yet" on every entry, and the session blocked on frame strips.
Instead: When writing Motion to cover, check that the harness can film the target. If it can't, write the stated exception and the Playwright layout checks into the SPEC up front.
Source: wrap:2026-12-05
Status: checked

### F85
Name: A morph that only moves the box
Trap: A shared-element transition between elements of different shapes keeps each snapshot at its natural size, so the box grows while the content inside it crossfades small-out, big-in.
Shows up as: Frames with the old element at its own size and the new one already at full size, with no size in between.
Instead: Name the smallest shared thing (the type, not the row), let the group move it, and scale old and new together by the size ratio from a matching origin; check the sheet for in-between sizes before the Critic sees it.
Source: wrap:2026-12-13
Status: checked

### F86
Name: A ViewTransition boundary that never enters
Trap: A React `ViewTransition` sits inside a host element that mounts at the same time as it does, and React drops the enter for a boundary nested that way.
Shows up as: The exit plays and the enter never does, with no error.
Instead: Wrap the parent that mounts, once, so the boundary is the outermost thing that enters.
Source: wrap:2026-12-13
Status: checked

### F112
Name: Filming where requests are rate limited
Trap: Motion is filmed against a demo or preview that limits how many requests it takes.
Shows up as: The film stalls or shows an error state, and the time goes into fixing selectors that were never wrong.
Instead: Film where requests aren't rate limited, and read the app log for 429 before blaming a selector.
Source: wrap:2026-12-21 (my generalisation)
Status: approved

### F150
Name: Motion that crosses a page load
Trap: A transition starts on one page and ends on the next, and it was sketched on one page.
Shows up as: The second half loses the pointer or jumps, because a new page hears nothing about the mouse until it moves.
Instead: List what the new page can't know when it first draws (the mouse, the scroll, the focus), carry it over, and test with the mouse at rest.
Source: wrap:2026-12-28 (my generalisation)
Status: approved

### F151
Name: Two ways in, each right alone
Trap: A transition is built once for someone signed in and once for someone signed out.
Shows up as: Someone who signs in on the way sees it twice (portfolio PR 304). Each half passed its own test.
Instead: Walk the path that goes through the sign-in, not only each side of it: a browser that has been here before and is signed out.
Source: wrap:2026-12-28 (my generalisation)
Status: approved
