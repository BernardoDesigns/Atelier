# Trap sort

A read of every draft trap in `failures.md` as it stood on 2026-12-19 (F1 to F98, 96 drafts, 2 already retired), sorted into two piles. F99 to F103, from Canon's findings file (v2.9.0, U45), were added the same way, and so were F104 to F116, the first batch an audit carried from Canon (v2.10.0, U53), and F117 to F124, the second (U59). F126 came with U65, F127 to F133 from Canon's fourth audit (U68), F134 to F137 from its fifth (U71), F138 to F140 from its sixth (U77), and F141 to F147 from the portfolio's sixth audit (U78). F148 came with U87, and F149 to F159 from the portfolio's and Canon's audits of Dec 28 (U102), as were F160 and F161 later that day. F162 came with the audit of Dec 29, F163 and F164 with the one of Dec 30, F165 with the one of Jan 1, F166 and F167 with the one of Jan 2. F62 and F71 were cut on 2026-12-22, because `disciplines/size.md` and F33 already say them (U61). No trap is retired, edited or renumbered here; the retire step happens in `failures.md` and this file records it. It is a worklist for the retire step that `failures.md` describes in its own header.

- **script**: a check can answer yes or no for any build, without knowing the design. The last column says what the check would be. "Rough" means it will have false hits and suits a warning more than a refusal.
- **judgment**: someone has to read the work to know. A test inside one build can often prove it for that build, and the reason says so where it applies, but no kit check can ask the question for every build.

## Counts

| Pile | Traps |
|---|---|
| script | 72 |
| judgment | 86 |
| retired | 5 (F28, F44, F83, F84, F87) |

Six traps looked at least half answered by a check that already ships. Each was read against its check on 2026-12-22. F83 and F87 are retired, and so is F84, which the first sort had missed. F50, F56, F79 and F93 stay, because their checks cover only part of the trap; their rows say which part is left.

## The sort

| Trap | Pile | Why | The check it would become |
|---|---|---|---|
| F1 Lookalike components | judgment | "Closely resembles" is a call. The gates now refuse a logged invention (U38), but nothing can see an unlogged one | |
| F2 Empty FigJam from generate_diagram | script | An empty board is a count of zero | After the tool reports success, read the board back and refuse zero nodes. Needs the Figma connector, so it is an agent step and not a shell check |
| F3 Key dismissal during a locked beat | judgment | Only the SPEC knows which beats lock. One build can test it: Escape mid-beat, no console error | |
| F4 Copy bound to too coarse a source | judgment | Whether a noun reads the right source is a reading of the data model | |
| F5 Cutting a line that carried a duty | judgment | The duty of a line is not in the code | |
| F6 Entrance state that can strand UI invisible | judgment | The miss happens on some loads only, and a scan for hidden-at-rest rules can't tell a safe one from a risky one | |
| F7 Commit by flag | judgment | A design choice in the code, seen by reading it | |
| F8 Dismiss tap that reopens its surface | judgment | The harness does not know which control dismisses what. One build can test it on touch | |
| F9 Offscreen only at scrollTop 0 | script | Scroll position is a number | Render: resize the viewport, then fail when the root's scrollTop moved on a page whose root clips overflow |
| F10 Vertical drag canceled on touch | judgment | Which surfaces are gesture surfaces is not readable across frameworks | |
| F11 Totals that count an item twice | judgment | Needs the build's own ledger. One build can test the count around a commit | |
| F12 Array length as an ID | script | A pattern in the diff | Diff scan for an id set from `.length`. Rough |
| F13 Background shorthand wipes the image | script | Two CSS rules side by side | CSS scan: a `:hover` rule that uses the `background` shorthand on an element whose base rule sets `background-image` |
| F14 Bold on a font with weight gaps | script | Computed weight against the loaded faces | Render: warn on text whose computed `font-weight` is not a weight the loaded family ships |
| F15 Unscoped CSS order leaks | judgment | A bare selector is sometimes right. Whether it leaks is a read of the page | |
| F16 Tailwind v4 buttons lose the pointer cursor | script | Computed cursor is a value | Render: every enabled button and `role="button"` has `cursor: pointer` |
| F17 Orphaned CSS after deleting an element | script | A selector matches something or it does not | Render: CSS coverage over all states, limited to rules in files the diff touches. Rough, a state the plan never renders reads as dead |
| F18 Word swap that doubles an article | script | A doubled word is a pattern in the text | Render: scan each shot's text for a doubled word and for "a" before a vowel sound. Rough on the a/an half |
| F19 Tunneled Next.js dev app never hydrates | script | A key in a config file | Setup audit: a Next host has `allowedDevOrigins` with the tunnel domain |
| F20 Paint-timing bugs hidden by dev overhead | script | Dev or production is a fact about the server | Render manifest records a dev server (HMR client on the page), and the definition of done asks for one pass on a production build. The "make it unpaintable" half stays judgment |
| F21 Case mismatch that only breaks on Vercel | script | Exact string compare | Every relative import and asset path in the diff matches `git ls-files` case for case |
| F22 Regression caused by the browser, not the code | judgment | A habit of looking before editing | |
| F23 Stale assets through a quick tunnel | script | A response header | Setup audit: the dev server sends a cache header on an asset. Rough, it is about the owner's tunnel and not the build |
| F24 Mid-animation frames without the OS setting | judgment | A how-to, not a question a check asks. Motion mode already films what it can | |
| F25 Flag gates the control, not the layout | script | A keyword in the SPEC and a state name | Spec gate: a SPEC that names a feature flag lists a flag-off state. Rough, whether the layout follows the flag is still read from the shot |
| F26 Pending state with nothing focusable | script | Focus is on something or on body | Render: in every state with an open dialog, focus is inside it and it holds at least one focusable control |
| F27 Only the error branch is handled | judgment | The branches are the build's own types. One build can test each | |
| F29 Live region on a display: contents box | script | Role and computed display | Render: no element with `role="status"`, `role="alert"` or `aria-live` computes to `display: contents` |
| F30 axe passes, state still unreadable | script | Contrast is arithmetic | Render: 3:1 for the track and thumb of each switch, checkbox and input border against what touches it, in every theme. Rendering each state that brings a new colour stays judgment |
| F31 Dev server refuses the tunnel hostname | script | A key in a config file | Setup audit: Vite `server.allowedHosts` and Storybook `core.allowedHosts` carry the tunnel domain |
| F32 An older result overwrites a newer one | judgment | Needs two presses timed against the build's own async work. One build can test it | |
| F33 Code squeezed to fit the size cap | script | Line length is a number | Size count: refuse added lines over 140 characters, and count them unpacked |
| F34 Estimate taken from a draft | judgment | Where a number came from is not on the page | |
| F35 Another system's words shown as ours | judgment | Needs the app's own error format. One build can test it | |
| F36 Fix brief wider than the finding | judgment | Wider than what was asked is a comparison of meaning | |
| F37 Hidden status left out of date | judgment | Needs the build's own timing. One build can test the middle of the wait | |
| F38 A known miss shown as normal | judgment | Which examples have a failed result on record differs per project | |
| F39 Deduplicated by wording alone | judgment | What makes two entries different is domain knowledge | |
| F40 Focus moved to a container scrolls the page | script | A call with or without an option | Diff scan: `.focus()` with no `preventScroll` on something that is not a form control. Rough |
| F41 Centred on the line box, high to the eye | judgment | Optical by definition | |
| F42 A done-when that describes an answer | script | The text is on the screen or it is not | After render: the done-when text is found in at least one shot, or the SPEC marks it as checked by reading the walker's answer |
| F43 Scope read from a plan row, not the code | script | An import exists or it does not | Spec gate: when a SPEC says a component shows in Storybook only, search the app for its imports |
| F45 A metric tuned between two engines | judgment | Whether every engine was measured is in the session, not the code | |
| F46 A last-pass fix that creates a major | judgment | Which fix is risky is a call about focus, layout and shared styles | |
| F47 A rule in the brief that the SPEC doesn't hold | judgment | The brief is prose from the session | |
| F48 Real-app steps that point at the wrong place | judgment | The steps are prose. Where output goes can be looked up, but matching it to the words is a read | |
| F49 An estimate with no room for revise passes | script | Arithmetic on numbers the SPEC states | Spec gate: estimate times the factor plus revise room, against the split line |
| F50 Motion that the harness can't film | script | Target kind is known at SPEC time | Spec gate: a Motion to cover entry on a target the harness can't film needs the stated exception. The definition-of-done side looks shipped (the `motion-spec-not-filmable` fixtures). Checked 2026-12-22, kept: nothing asks for the exception while the SPEC is written, only after the build has rendered |
| F51 An optical measure taken in the wrong font | script | A font is loaded or it is not | The measure helper refuses to return a number unless the family's `FontFace.status` is `loaded`, and prints the font it used |
| F52 An outside change mid-build taken as part of the build | script | A file differs from the branch start or it does not | Before the final checks: `package.json`, the lockfile and `CLAUDE.md` match the branch start plus the session's own commits |
| F53 A red test on a path the branch never touched | script | Paths compared with paths | Test record: mark each failing test whose file and imports sit outside the diff. Whose fault it is stays judgment |
| F54 A stub that is called when it shouldn't be | judgment | Which stubs must stay silent is the test author's intent | |
| F55 An assumption a later pass made untrue | judgment | True or stale is a comparison of prose with the build | |
| F56 A render plan skipped because no server answered | script | A server answers or it does not | Builder preflight: no answer at the base URL stops the build, and a log entry about a missing render plan is refused. Partly held already where the gates ask for shots. Checked 2026-12-22, kept: the gap still surfaces only when the session tries to close |
| F57 A minimum size on fitted type | script | Overflow is a number | Render: one extra width below the SPEC's smallest, same overflow rule |
| F58 A new ground under out-of-scope text | script | Contrast is arithmetic | When the diff changes a ground token, run the contrast check on the whole page of each route, not only the SPEC's states |
| F59 SPEC colour on a surface the direction does not list | judgment | The direction's "only on" list is prose | |
| F60 A closed palette still ships Tailwind's defaults | script | A string in the built CSS | When the direction closes the palette: the built CSS holds only token colours, and `@theme` starts with `--color-*: initial` |
| F61 A named source swapped for another | judgment | What the owner named is in the conversation | |
| F63 A criterion that breaks the direction's own limit | judgment | The limits are prose, and a clash is a reading of both files | |
| F64 Type baseline taken without the generated types | script | Which command ran is on record | Baseline: run the project's own typecheck script from `package.json`, and refuse a baseline taken with bare `tsc` when one exists |
| F65 A Counts line that says counts do not apply | script | It is the gate's own parsing | Spec gate: read a Counts line that says counts do not apply and say what to write in its place |
| F66 One SPEC for a split build | script | A count of files against a count of PRs | After an accepted split: one SPEC file per PR, or the gate refuses |
| F67 Spec files that are not named SPEC.md count as source | script | It is the counter's own rule | Size count: leave out a file with the SPEC's headings whatever its name |
| F68 Promises asked without the limit | script | A sentence is in the interview file or it is not | Pin test: the interview's promise question says "up to three" |
| F69 Pushing to a merged stack base | script | A PR is merged or it is not | PR gate or pre-push: the base branch's PR is still open |
| F70 Sketch groupings dropped as "not asked" | judgment | Reading a sketch | |
| F72 The keyboard promise that skips the first step | judgment | Walking the task on paper is a read. A keyboard-only walk is an agent run, not a yes or no | |
| F73 A Core task that names its target loosely | judgment | Whether a word fits two things on a screen needs the screen and the sense of the word | |
| F74 A parent's contract kept in the build log | judgment | What counts as a contract is a read of the code | |
| F75 New chrome with the direction out of scope | judgment | Nothing marks a new piece as one that draws a colour | |
| F76 A new criterion that narrows an old behaviour without naming it | judgment | Two criteria describing one behaviour is a match of meaning | |
| F77 A timing claim proven only under the test harness | judgment | Which code leans on ordering is a read | |
| F78 A new control that goes live before the other lane wires it | judgment | A control that is drawn and does nothing looks fine to the render. The walk half of C98 would be the mechanical route, and it is not built | |
| F79 A hit-area story with the neighbours left out | script | What sits on top at a point is a lookup | The render's reach check (C98) on the real page already names a covered control. What is left: a story alone is not accepted as proof of a hit area. Checked 2026-12-22, kept: a story alone still passes as proof |
| F80 pointer-events gated on :hover | script | Two CSS rules side by side | CSS scan: a control with `pointer-events: none` that a `:hover` rule on its parent turns back on |
| F81 An inline link around an image | script | Computed display is a value | Render: an anchor whose only content is an image does not compute to `display: inline` |
| F82 A size pinned from hand geometry | judgment | Where a number came from is not on the page | |
| F83 Shots from someone else's server | retired | A process has a working directory | Retired 2026-12-22: `checkServer` refuses the render or walk |
| F84 The walk reads the wrong checkout | retired | A path is inside the worktree or it is not | Retired 2026-12-22: `buildRoot` picks the build's own worktree or refuses |
| F85 A morph that only moves the box | judgment | Reading a frame strip for in-between sizes | |
| F86 A ViewTransition boundary that never enters | script | Frames differ or they do not | Motion: a filmed enter whose frames are all the same fails |
| F87 A critique with nothing to trace | retired | A diff was given or it was not | Retired 2026-12-22: the critique check rejects it |
| F88 A second copy of a layout rule | judgment | Two rules that happen to match are sometimes right | |
| F89 A nested grid that counts its own columns | script | Track counts are numbers | Render: a grid inside a grid with the same column count that is not a subgrid. Rough |
| F90 Margins that leaned on collapsing | script | A pattern in the diff | Diff scan: a container moves to `gap` while its children keep negative margins. Rough |
| F91 A shared callback widened in one lane | judgment | Widened or just changed is a read of both lanes | |
| F92 A dimmed state given as a fraction | script | Contrast is arithmetic | Render: text under an opacity is checked at its blended colour, 4.5:1 for small type |
| F93 A focus ring nobody asked for | script | Focus on load is a fact | The page-load half ships as a render warning. What is left: click a layer open and check its first control shows no ring. Checked 2026-12-22, kept: no check covers a layer opened by a click |
| F94 The numbers say it is fine | judgment | It is about asking the owner | |
| F95 The host page's window inside an editor canvas | script | A global is named or it is not | Diff scan: bare `window` or `document` in a component the host marks as drawn inside a canvas. Rough, and only for hosts with a canvas |
| F96 One platform's keys in an e2e test | script | Key names in test files | Scan e2e tests for caret keys (`Meta+Arrow`, `End`, `Home`, `Control+End`) used outside the one helper |
| F97 The wrong element, fixed well | judgment | It is about saying the element back to the owner | |
| F98 A desktop toolbar made to fit a phone | judgment | Which controls belong at a width is a design call. The reach check catches the symptom, a control pushed past the edge | |
| F99 A clock change inside a story's play function | script | Where the clock moves is in the test file | Scan stories for a fake-clock call (`vi.advanceTimersByTime`, `clock.tick`, `setSystemTime`) inside a `play` function |
| F100 Clicking an aria-disabled control | judgment | Which control is `aria-disabled` at that moment is runtime state the test file doesn't show | |
| F101 Checking the page right after a faked reload | judgment | What only the new page does is particular to each page | |
| F102 A capture-phase fake navigation that runs first | script | The pattern is in the code | Diff scan: an `addEventListener('click', ..., true)` or `{ capture: true }` handler that changes location or history. Rough |
| F103 Text a hidden popover also holds | judgment | Which text a popover repeats is particular to the page. One build can scope its checks to the card | |
| F104 Back hands a page its old props | script | Whether a test presses Back is in the test file | Scan e2e tests touching a server-rendered page that changes data for a `goBack()` call. Rough |
| F105 A refresh under someone typing | script | The call and the field are both in the code | Diff scan: `router.refresh()` in a component that also renders an input or textarea. Rough |
| F106 A render prop the library treats as a component | script | An inline function passed to a named prop is in the diff | Diff scan: an arrow function written inline as `render=` on `HeaderContainer` (and any other component the host lists). Rough |
| F107 A play function that throws and still passes | script | A console error is a fact the browser test can see | Render: a story whose console logs an error fails, with the error text |
| F108 A late arrival's message with stale numbers | judgment | Which message goes with which arrival is particular to the page |  |
| F109 A new API route that only fails in the running app | judgment | Calling a route on a live server needs a server and a sign-in the scripts don't have |  |
| F110 A fake clock timing out on real files | script | A fake clock and a file read are both in the test file | Scan tests that call a fake-clock API and also read from disk for a step-count loop with no real-time limit. Rough |
| F111 WebKit run on Linux stands in for Safari | script | The runner a job uses is in the workflow file | CI kit: a WebKit job not on a `macos-` runner warns. Rough |
| F112 Filming where requests are rate limited | script | A 429 is a status code | Shipped in v2.10.0 (U56): a render or film that gets a 429 warns `Tool failure:` and logs it to `.atelier/tool-bugs.md`. The owner approved it as an active trap on 2026-12-21, so it stays |
| F113 A size change checked in one state | judgment | Which states a component shows in is a read of the product |  |
| F114 A library nav width kept without measuring | script | Whether a label fits is a measurement | Render: text inside a nav element that wraps or overflows its box. Rough |
| F115 A dev server started with real keys for a hand check | script | Whether a file was copied and what the first answer says are both facts | Hand check record: the first answer of the run says `model: mock`, and the build's worktree has no `.env.local`. Rough |
| F116 A known limit offered without its worst case | judgment | Whether a number was worked out honestly is a read |  |
| F117 Two screens each decide which rules apply | judgment | Whether two checks answer the same question is a read |  |
| F118 A keyboard test that moves the focus itself | script | The focus call after the press is in the test file | Scan keyboard tests for a `.focus()` after a press with no focus assertion between them. Rough |
| F119 A late answer removes the thing you are on | judgment | Which answers come late, and what they take away, depends on the build |  |
| F120 A focus fix for one reason out of two | judgment | The reasons a control can go are in the build's logic |  |
| F121 AI text labeled on one screen only | judgment | Whether text came from a model is known only to the build |  |
| F122 A Back fix that passes once | judgment | How many times a check was run isn't in the diff |  |
| F123 Contrast checked only at rest | script | Hover and selected states can be set before the contrast check | Run the contrast check on hovered and selected rows in the render. Rough |
| F124 A test clock that starts at the real time | script | The fake clock call and its start time are in the test file | Scan tests that use fake timers and advance them by an hour or more with no fixed start time. Rough |
| F125 Two rules that switch at two widths | looks shipped | The off center warning catches the gap that shows at 744, not one between other widths | `offCenter` in the render, U63 |
| F126 Patching the app around the system | judgment | An override can be right for one screen; only a reader can tell a patch from a choice | |
| F127 A jump link that reads as Back | script | The placeholder address and the history listener are both in the code | Scan for a bare `#` address in files under a page that listens for `popstate` or `hashchange`. Rough |
| F128 A story test that moves on too early | judgment | Whether a sweep waits for the steps is seen by reading the test |  |
| F129 A phone menu that stays open over the page | judgment | Which menus cover the page is known only to the design |  |
| F130 A library menu that differs between server and browser | script | React names the mismatch in the console | Render: fail on a hydration error in the console of the running app, not only in Storybook |
| F131 Test runs that share a folder | judgment | Two runs side by side aren't in the diff |  |
| F132 A short answer without its question | judgment | Whether an answer stands alone is a reading of its words |  |
| F133 A number the test mode can't produce | judgment | What a fake can and can't do is known only to its author |  |
| F134 A part no picture is wide enough to show | looks shipped | The page's CSS and its `matchMedia` calls say where it changes, but not a width it measures itself | The `wide` shot in the render, U71 |
| F135 An explanation written for the usual result | judgment | Whether a sentence is true of a result is a reading of both |  |
| F136 A result saved without its test | judgment | What has to be kept with a result is known only to the design |  |
| F137 Two files a Mac sees as one | script | Two names in one folder that match once case is ignored | Scan the names a test writes. Rough |
| F138 Hidden text read as if it counted | judgment | Which words a reader can't see depends on the file and its styles |  |
| F139 A spending limit checked but not reserved | judgment | Whether two calls can start together is known only to the design |  |
| F140 The last fix nobody read | judgment | Whether a fix came after the last review isn't in the diff |  |
| F141 A lock on the page, not on its copies | script | The build's own output lists every address | Fetch each built address signed out on the preview. Needs a locked preview |
| F142 A form picked from a press that never came | judgment | Whether a press decides a form is a reading of the code |  |
| F143 A hover look that stays on after a tap | script | A `:hover` rule either sits inside a hover query or doesn't | Warn on a `:hover` rule outside one. Rough |
| F144 A drawer stuck inside its section's layer | judgment | What lies behind a drawer depends on the scroll and the page |  |
| F145 A switch that shuts its owner out | judgment | What a way back is depends on the feature |  |
| F146 A list of exceptions that keeps growing | judgment | Whether a rule is being patched again is in its history, not in the diff |  |
| F147 A field that zooms the phone in | script | A field's computed size is a number | Render: warn on a field under 16px at a phone size |
| F148 A test that waits for silence, over and over | script | The word and the loop are both in the file | Ships: `guardrails/wait-check.py` warns on the line |
| F149 A drag tested with made-up events | script | A `dragstart` or `drop` sent by a test is in the file | Warn on a dispatched drag event in a test |
| F150 Motion that crosses a page load | judgment | What the next page needs to know depends on the motion |  |
| F151 Two ways in, each right alone | judgment | Which paths cross a sign-in is known only to the design |  |
| F152 A new address the lock doesn't know | script | The routes a PR adds are in its diff | Ask each new route signed out on a locked preview. Shares F141's check |
| F153 A wrapper that cuts off a style | judgment | A selector that stops matching leaves no trace in the diff |  |
| F154 A part that follows from another layer | judgment | Which layer a part lives in is a design choice |  |
| F155 A link switch with no value | script | A link that ends in a bare `?word` is in the file | Warn on one. Rough |
| F156 A short animation the test missed | judgment | How long an animation lasts and how often a test looks are in two files |  |
| F157 Progress steps that claim work | judgment | Whether the words match the work is a reading of both |  |
| F158 A test that reads leftover folders | judgment | Which folders a scan should skip depends on the test |  |
| F159 A log check tripped by the machine itself | judgment | Whose address a line holds is known only to the test |  |
| F160 A preview that publishes to the live site | judgment | Where a publish lands depends on the host's CMS. A test in the build can prove it |  |
| F161 A helper that outlives its field | judgment | A script can't tell a stale element from a live one by reading. A browser test can |  |
| F162 A limit set from the wrong measure | judgment | What runs out depends on the server. One build can test a file at the limit |  |
| F163 Tools placed by the window's height | judgment | A bar at the bottom of a page with no field is fine. A build can test the arithmetic, and a real phone the rest |  |
| F164 A neighbour found by its place | script | A search of the diff for `nextElementSibling`, `previousElementSibling`, `:nth-child` and `children[` | Rough: warn in a component outside a list, since a list may count its own rows |
| F165 A handle that moves without being pressed | judgment | A move handler can ask whether it was pressed in many ways, and a diff can't show that it does. A browser test that drags across the handle can |  |
| F166 A control where the phone draws its own bar | judgment | The page can't see the phone's bars, and no test browser draws them. Only a real phone shows it |  |
| F167 A redirect that outlives its page | script | A redirect's end is an address that opens or doesn't | On the finished build, follow each redirect in the host's list and refuse one that doesn't end on a page that opens |

## What this does not say

- That any check here is worth building. A rough check that cries wolf costs more than the trap.
- That a "looks shipped" trap is ready to retire. Someone names the script and its test first, the way F28, F44, F83, F84 and F87 did.
- That a judgment trap is safe from a script for good. F78 moves the day the walk half of C98 exists.
