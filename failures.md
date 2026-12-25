# Failures

Known traps: things that go wrong in prototype work, how they show up, and what to do instead. Only the Critic and the Builder read the ledger. New entries arrive through accepted `/wrap` proposals.

The ledger is this index plus one page per area under `failures/`. Read this index every time. Then open only the pages for the areas the SPEC touches, and any page an index line sends you to. Don't load every page.

Each trap lives on exactly one page as a `### F<n>` heading, then `Name:`, `Trap:`, `Shows up as:`, `Instead:`, `Source:`, `Status:` and, optionally, `Verify:`. Each trap also has exactly one line below, `- F<n> <Name> | <page> | <status>`, in number order, with the same name and status as its page. A new trap goes on its page and gets its line here in the same change. `skills/taste-review/tests/check.sh` fails when the two disagree.

`Status:` says who stands behind an item. `approved`: the owner said yes to it. `checked`: Claude checked it on the owner's word (2026-12-22), and it is in use without waiting for the owner. `draft`: something in it is still unproven, and its `Verify:` line says what.

A trap that a script can answer yes or no gets retired once a check ships. A retired item keeps its `### F<n>` heading, `Name:` and `Source:`. It drops `Trap:`, `Shows up as:`, `Instead:` and `Verify:`, sets `Status: retired`, and adds one `Check:` line that names the script and the test that replaced it, each in backticks. Its index line says `retired`. Its number is never reused or renumbered. A retired item is not pending review, and `/taste-review` does not serve it.

## Pages

- `failures/motion.md`: transitions, entrances, beats, morphs, view transitions and filming them (8)
- `failures/focus-and-input.md`: focus, keyboard, touch, pointer, live regions and disabled controls (20)
- `failures/layout-and-type.md`: CSS, grids, spacing, sizes, fonts and optical alignment (22)
- `failures/state-and-copy.md`: data, async results, flags, error and pending states, and the words on screen (22)
- `failures/testing.md`: Storybook, Playwright, the render harness and test records (24)
- `failures/environment.md`: dev servers, tunnels, deploys, git and outside tools (13)
- `failures/design-system.md`: components, the direction, colours and tokens (7)
- `failures/process.md`: SPECs, estimates, scope, lanes, critiques and reading the owner (26)

## Index

- F1 Lookalike components | design-system | checked
- F2 Empty FigJam from generate_diagram | environment | checked
- F3 Key dismissal during a locked beat | motion | checked
- F4 Copy bound to too coarse a source | state-and-copy | checked
- F5 Cutting a line that carried a duty | state-and-copy | checked
- F6 Entrance state that can strand UI invisible | motion | checked
- F7 Commit by flag | state-and-copy | checked
- F8 Dismiss tap that reopens its surface | focus-and-input | checked
- F9 Offscreen only at scrollTop 0 | layout-and-type | draft
- F10 Vertical drag canceled on touch | focus-and-input | checked
- F11 Totals that count an item twice | state-and-copy | checked
- F12 Array length as an ID | state-and-copy | checked
- F13 Background shorthand wipes the image | layout-and-type | checked
- F14 Bold on a font with weight gaps | layout-and-type | checked
- F15 Unscoped CSS order leaks | layout-and-type | checked
- F16 Tailwind v4 buttons lose the pointer cursor | layout-and-type | checked
- F17 Orphaned CSS after deleting an element | layout-and-type | checked
- F18 Word swap that doubles an article | state-and-copy | checked
- F19 Tunneled Next.js dev app never hydrates | environment | checked
- F20 Paint-timing bugs hidden by dev overhead | motion | checked
- F21 Case mismatch that only breaks on Vercel | environment | checked
- F22 Regression caused by the browser, not the code | testing | checked
- F23 Stale assets through a quick tunnel | environment | checked
- F24 Mid-animation frames without the OS setting | motion | checked
- F25 Flag gates the control, not the layout | state-and-copy | checked
- F26 Pending state with nothing focusable | focus-and-input | checked
- F27 Only the error branch is handled | state-and-copy | checked
- F28 Centered story hides how a wide component behaves when narrow | layout-and-type | retired
- F29 Live region on a display: contents box | focus-and-input | draft
- F30 axe passes, state still unreadable | focus-and-input | checked
- F31 Dev server refuses the tunnel hostname | environment | checked
- F32 An older result overwrites a newer one | state-and-copy | checked
- F33 Code squeezed to fit the size cap | process | checked
- F34 Estimate taken from a draft | process | checked
- F35 Another system's words shown as ours | state-and-copy | checked
- F36 Fix brief wider than the finding | process | checked
- F37 Hidden status left out of date | state-and-copy | checked
- F38 A known miss shown as normal | state-and-copy | checked
- F39 Deduplicated by wording alone | state-and-copy | checked
- F40 Focus moved to a container scrolls the page | focus-and-input | checked
- F41 Centred on the line box, high to the eye | layout-and-type | checked
- F42 A done-when that describes an answer | process | checked
- F43 Scope read from a plan row, not the code | process | checked
- F44 Test record older than the last commit | testing | retired
- F45 A metric tuned between two engines | testing | checked
- F46 A last-pass fix that creates a major | process | checked
- F47 A rule in the brief that the SPEC doesn't hold | process | checked
- F48 Real-app steps that point at the wrong place | process | checked
- F49 An estimate with no room for revise passes | process | checked
- F50 Motion that the harness can't film | motion | checked
- F51 An optical measure taken in the wrong font | layout-and-type | checked
- F52 An outside change mid-build taken as part of the build | process | checked
- F53 A red test on a path the branch never touched | testing | checked
- F54 A stub that is called when it shouldn't be | state-and-copy | checked
- F55 An assumption a later pass made untrue | process | checked
- F56 A render plan skipped because no server answered | testing | checked
- F57 A minimum size on fitted type | layout-and-type | checked
- F58 A new ground under out-of-scope text | layout-and-type | checked
- F59 SPEC colour on a surface the direction does not list | design-system | checked
- F60 A closed palette still ships Tailwind's defaults | design-system | checked
- F61 A named source swapped for another | design-system | checked
- F63 A criterion that breaks the direction's own limit | design-system | checked
- F64 Type baseline taken without the generated types | environment | checked
- F65 A Counts line that says counts do not apply | process | checked
- F66 One SPEC for a split build | process | checked
- F67 Spec files that are not named SPEC.md count as source | environment | checked
- F68 Promises asked without the limit | process | checked
- F69 Pushing to a merged stack base | environment | checked
- F70 Sketch groupings dropped as "not asked" | process | checked
- F72 The keyboard promise that skips the first step | focus-and-input | checked
- F73 A Core task that names its target loosely | process | checked
- F74 A parent's contract kept in the build log | process | checked
- F75 New chrome with the direction out of scope | design-system | checked
- F76 A new criterion that narrows an old behaviour without naming it | process | checked
- F77 A timing claim proven only under the test harness | testing | checked
- F78 A new control that goes live before the other lane wires it | process | checked
- F79 A hit-area story with the neighbours left out | focus-and-input | checked
- F80 pointer-events gated on :hover | focus-and-input | checked
- F81 An inline link around an image | layout-and-type | checked
- F82 A size pinned from hand geometry | layout-and-type | checked
- F83 Shots from someone else's server | testing | retired
- F84 The walk reads the wrong checkout | testing | retired
- F85 A morph that only moves the box | motion | checked
- F86 A ViewTransition boundary that never enters | motion | checked
- F87 A critique with nothing to trace | process | retired
- F88 A second copy of a layout rule | layout-and-type | checked
- F89 A nested grid that counts its own columns | layout-and-type | checked
- F90 Margins that leaned on collapsing | layout-and-type | checked
- F91 A shared callback widened in one lane | state-and-copy | checked
- F92 A dimmed state given as a fraction | layout-and-type | checked
- F93 A focus ring nobody asked for | focus-and-input | checked
- F94 The numbers say it is fine | process | checked
- F95 The host page's window inside an editor canvas | environment | checked
- F96 One platform's keys in an e2e test | testing | checked
- F97 The wrong element, fixed well | process | checked
- F98 A desktop toolbar made to fit a phone | focus-and-input | checked
- F99 A clock change inside a story's play function | testing | checked
- F100 Clicking an aria-disabled control | focus-and-input | checked
- F101 Checking the page right after a faked reload | testing | checked
- F102 A capture-phase fake navigation that runs first | testing | checked
- F103 Text a hidden popover also holds | testing | checked
- F104 Back hands a page its old props | state-and-copy | approved
- F105 A refresh under someone typing | state-and-copy | approved
- F106 A render prop the library treats as a component | focus-and-input | approved
- F107 A play function that throws and still passes | testing | approved
- F108 A late arrival's message with stale numbers | state-and-copy | approved
- F109 A new API route that only fails in the running app | environment | approved
- F110 A fake clock timing out on real files | testing | approved
- F111 WebKit run on Linux stands in for Safari | testing | approved
- F112 Filming where requests are rate limited | motion | approved
- F113 A size change checked in one state | layout-and-type | approved
- F114 A library nav width kept without measuring | layout-and-type | approved
- F115 A dev server started with real keys for a hand check | environment | approved
- F116 A known limit offered without its worst case | process | approved
- F117 Two screens each decide which rules apply | state-and-copy | approved
- F118 A keyboard test that moves the focus itself | testing | approved
- F119 A late answer removes the thing you are on | focus-and-input | approved
- F120 A focus fix for one reason out of two | focus-and-input | approved
- F121 AI text labeled on one screen only | state-and-copy | approved
- F122 A Back fix that passes once | testing | approved
- F123 Contrast checked only at rest | testing | approved
- F124 A test clock that starts at the real time | testing | approved
- F125 Two rules that switch at two widths | layout-and-type | approved
- F126 Patching the app around the system | design-system | approved
- F127 A jump link that reads as Back | focus-and-input | approved
- F128 A story test that moves on too early | testing | approved
- F129 A phone menu that stays open over the page | focus-and-input | approved
- F130 A library menu that differs between server and browser | environment | approved
- F131 Test runs that share a folder | testing | approved
- F132 A short answer without its question | state-and-copy | approved
- F133 A number the test mode can't produce | process | approved
- F134 A part no picture is wide enough to show | layout-and-type | approved
- F135 An explanation written for the usual result | state-and-copy | approved
- F136 A result saved without its test | testing | approved
- F137 Two files a Mac sees as one | testing | approved
- F138 Hidden text read as if it counted | environment | approved
- F139 A spending limit checked but not reserved | process | approved
- F140 The last fix nobody read | process | approved
- F141 A lock on the page, not on its copies | environment | approved
- F142 A form picked from a press that never came | focus-and-input | approved
- F143 A hover look that stays on after a tap | focus-and-input | approved
- F144 A drawer stuck inside its section's layer | layout-and-type | approved
- F145 A switch that shuts its owner out | process | approved
- F146 A list of exceptions that keeps growing | process | approved
- F147 A field that zooms the phone in | focus-and-input | approved
