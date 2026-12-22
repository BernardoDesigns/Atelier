# Failures

Known traps: things that go wrong in prototype work, how they show up, and what to do instead. Only the Critic and the Builder read the ledger. New entries arrive through accepted `/wrap` proposals.

The ledger is this index plus one page per area under `failures/`. Read this index every time. Then open only the pages for the areas the SPEC touches, and any page an index line sends you to. Don't load every page.

Each trap lives on exactly one page as a `### F<n>` heading, then `Name:`, `Trap:`, `Shows up as:`, `Instead:`, `Source:`, `Status:` and, optionally, `Verify:`. Each trap also has exactly one line below, `- F<n> <Name> | <page> | <status>`, in number order, with the same name and status as its page. A new trap goes on its page and gets its line here in the same change. `skills/taste-review/tests/check.sh` fails when the two disagree.

Every item is a draft until `/taste-review` approves it.

A trap that a script can answer yes or no gets retired once a check ships. A retired item keeps its `### F<n>` heading, `Name:` and `Source:`. It drops `Trap:`, `Shows up as:`, `Instead:` and `Verify:`, sets `Status: retired`, and adds one `Check:` line that names the script and the test that replaced it, each in backticks. Its index line says `retired`. Its number is never reused or renumbered. A retired item is not pending review, and `/taste-review` does not serve it.

## Pages

- `failures/motion.md`: transitions, entrances, beats, morphs, view transitions and filming them (8)
- `failures/focus-and-input.md`: focus, keyboard, touch, pointer, live regions and disabled controls (13)
- `failures/layout-and-type.md`: CSS, grids, spacing, sizes, fonts and optical alignment (19)
- `failures/state-and-copy.md`: data, async results, flags, error and pending states, and the words on screen (18)
- `failures/testing.md`: Storybook, Playwright, the render harness and test records (16)
- `failures/environment.md`: dev servers, tunnels, deploys, git and outside tools (11)
- `failures/design-system.md`: components, the direction, colours and tokens (7)
- `failures/process.md`: SPECs, estimates, scope, lanes, critiques and reading the owner (24)

## Index

- F1 Lookalike components | design-system | draft
- F2 Empty FigJam from generate_diagram | environment | draft
- F3 Key dismissal during a locked beat | motion | draft
- F4 Copy bound to too coarse a source | state-and-copy | draft
- F5 Cutting a line that carried a duty | state-and-copy | draft
- F6 Entrance state that can strand UI invisible | motion | draft
- F7 Commit by flag | state-and-copy | draft
- F8 Dismiss tap that reopens its surface | focus-and-input | draft
- F9 Offscreen only at scrollTop 0 | layout-and-type | draft
- F10 Vertical drag canceled on touch | focus-and-input | draft
- F11 Totals that count an item twice | state-and-copy | draft
- F12 Array length as an ID | state-and-copy | draft
- F13 Background shorthand wipes the image | layout-and-type | draft
- F14 Bold on a font with weight gaps | layout-and-type | draft
- F15 Unscoped CSS order leaks | layout-and-type | draft
- F16 Tailwind v4 buttons lose the pointer cursor | layout-and-type | draft
- F17 Orphaned CSS after deleting an element | layout-and-type | draft
- F18 Word swap that doubles an article | state-and-copy | draft
- F19 Tunneled Next.js dev app never hydrates | environment | draft
- F20 Paint-timing bugs hidden by dev overhead | motion | draft
- F21 Case mismatch that only breaks on Vercel | environment | draft
- F22 Regression caused by the browser, not the code | testing | draft
- F23 Stale assets through a quick tunnel | environment | draft
- F24 Mid-animation frames without the OS setting | motion | draft
- F25 Flag gates the control, not the layout | state-and-copy | draft
- F26 Pending state with nothing focusable | focus-and-input | draft
- F27 Only the error branch is handled | state-and-copy | draft
- F28 Centered story hides how a wide component behaves when narrow | layout-and-type | retired
- F29 Live region on a display: contents box | focus-and-input | draft
- F30 axe passes, state still unreadable | focus-and-input | draft
- F31 Dev server refuses the tunnel hostname | environment | draft
- F32 An older result overwrites a newer one | state-and-copy | draft
- F33 Code squeezed to fit the size cap | process | draft
- F34 Estimate taken from a draft | process | draft
- F35 Another system's words shown as ours | state-and-copy | draft
- F36 Fix brief wider than the finding | process | draft
- F37 Hidden status left out of date | state-and-copy | draft
- F38 A known miss shown as normal | state-and-copy | draft
- F39 Deduplicated by wording alone | state-and-copy | draft
- F40 Focus moved to a container scrolls the page | focus-and-input | draft
- F41 Centred on the line box, high to the eye | layout-and-type | draft
- F42 A done-when that describes an answer | process | draft
- F43 Scope read from a plan row, not the code | process | draft
- F44 Test record older than the last commit | testing | retired
- F45 A metric tuned between two engines | testing | draft
- F46 A last-pass fix that creates a major | process | draft
- F47 A rule in the brief that the SPEC doesn't hold | process | draft
- F48 Real-app steps that point at the wrong place | process | draft
- F49 An estimate with no room for revise passes | process | draft
- F50 Motion that the harness can't film | motion | draft
- F51 An optical measure taken in the wrong font | layout-and-type | draft
- F52 An outside change mid-build taken as part of the build | process | draft
- F53 A red test on a path the branch never touched | testing | draft
- F54 A stub that is called when it shouldn't be | state-and-copy | draft
- F55 An assumption a later pass made untrue | process | draft
- F56 A render plan skipped because no server answered | testing | draft
- F57 A minimum size on fitted type | layout-and-type | draft
- F58 A new ground under out-of-scope text | layout-and-type | draft
- F59 SPEC colour on a surface the direction does not list | design-system | draft
- F60 A closed palette still ships Tailwind's defaults | design-system | draft
- F61 A named source swapped for another | design-system | draft
- F62 A size factor borrowed from another repo | design-system | draft
- F63 A criterion that breaks the direction's own limit | design-system | draft
- F64 Type baseline taken without the generated types | environment | draft
- F65 A Counts line that says counts do not apply | process | draft
- F66 One SPEC for a split build | process | draft
- F67 Spec files that are not named SPEC.md count as source | environment | draft
- F68 Promises asked without the limit | process | draft
- F69 Pushing to a merged stack base | environment | draft
- F70 Sketch groupings dropped as "not asked" | process | draft
- F71 Packed lines under the stop line | process | draft
- F72 The keyboard promise that skips the first step | focus-and-input | draft
- F73 A Core task that names its target loosely | process | draft
- F74 A parent's contract kept in the build log | process | draft
- F75 New chrome with the direction out of scope | design-system | draft
- F76 A new criterion that narrows an old behaviour without naming it | process | draft
- F77 A timing claim proven only under the test harness | testing | draft
- F78 A new control that goes live before the other lane wires it | process | draft
- F79 A hit-area story with the neighbours left out | focus-and-input | draft
- F80 pointer-events gated on :hover | focus-and-input | draft
- F81 An inline link around an image | layout-and-type | draft
- F82 A size pinned from hand geometry | layout-and-type | draft
- F83 Shots from someone else's server | testing | retired
- F84 The walk reads the wrong checkout | testing | retired
- F85 A morph that only moves the box | motion | draft
- F86 A ViewTransition boundary that never enters | motion | draft
- F87 A critique with nothing to trace | process | retired
- F88 A second copy of a layout rule | layout-and-type | draft
- F89 A nested grid that counts its own columns | layout-and-type | draft
- F90 Margins that leaned on collapsing | layout-and-type | draft
- F91 A shared callback widened in one lane | state-and-copy | draft
- F92 A dimmed state given as a fraction | layout-and-type | draft
- F93 A focus ring nobody asked for | focus-and-input | draft
- F94 The numbers say it is fine | process | draft
- F95 The host page's window inside an editor canvas | environment | draft
- F96 One platform's keys in an e2e test | testing | draft
- F97 The wrong element, fixed well | process | draft
- F98 A desktop toolbar made to fit a phone | focus-and-input | draft
- F99 A clock change inside a story's play function | testing | draft
- F100 Clicking an aria-disabled control | focus-and-input | draft
- F101 Checking the page right after a faked reload | testing | draft
- F102 A capture-phase fake navigation that runs first | testing | draft
- F103 Text a hidden popover also holds | testing | draft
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
