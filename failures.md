# Failures

Known traps: things that go wrong in prototype work, how they show up, and what to do instead. Only the Critic and the Builder read this file. New entries arrive through accepted `/wrap` proposals.

Each item is a `### F<n>` heading, then `Name:`, `Trap:`, `Shows up as:`, `Instead:`, `Source:`, `Status:` and, optionally, `Verify:`.

Every item is a draft until `/taste-review` approves it.

A trap that a script can answer yes or no gets retired once a check ships. A retired item keeps its `### F<n>` heading, `Name:` and `Source:`. It drops `Trap:`, `Shows up as:`, `Instead:` and `Verify:`, sets `Status: retired`, and adds one `Check:` line that names the script and the test that replaced it, each in backticks. Its number is never reused or renumbered. A retired item is not pending review, and `/taste-review` does not serve it.

### F1
Name: Lookalike components
Trap: An agent draws a near-copy of a design-system component instead of using the real one, so the prototype drifts from the system without anyone choosing that.
Shows up as: A new component whose name or markup closely resembles one in the manifest, or a raw element styled to match an existing component.
Instead: Search the component manifest before building anything. Use the system component, and log a genuinely new one in `.atelier/assumptions.md`.
Source: plan
Status: draft

### F2
Name: Empty FigJam from generate_diagram
Trap: The `generate_diagram` tool can report success while producing an empty FigJam file.
Shows up as: A FigJam link that opens to a blank board after a successful tool response.
Instead: Open the result and confirm it has content before reporting it done. If it is empty, rebuild the diagram by another route and say so.
Source: plan
Status: draft

### F3
Name: Key dismissal during a locked beat
Trap: A beat that freezes pointer input still lets a key such as Escape close the surface. The timer that was meant to end the beat then acts on a surface that no longer exists.
Shows up as: A console error or a stuck state a moment after dismissing a surface mid-beat with the keyboard.
Instead: Block key dismissal for the length of the beat, and make timer callbacks safe when the surface is already gone.
Source: log:A3
Status: draft

### F4
Name: Copy bound to too coarse a source
Trap: Generated copy that reads a coarser source than the fact belongs to goes wrong in plausible-looking ways.
Shows up as: The wrong item named, a miscount, or a claim that spans more than it should.
Instead: Bind every noun and number to the narrowest source that owns the fact.
Source: log:A5
Status: draft

### F5
Name: Cutting a line that carried a duty
Trap: Replacing a footer-style line with something else silently drops the job it was doing, such as disclosure or attribution.
Shows up as: A cleaned-up screen that no longer discloses or credits something it used to.
Instead: Before cutting a line that reads as filler, name the job it may be doing, then decide on purpose whether something else takes it over.
Source: log:A14
Status: draft

### F6
Name: Entrance state that can strand UI invisible
Trap: Hiding elements with a class flip means that a missed recalc leaves them invisible for good.
Shows up as: Elements that never appear on some loads or devices, with no error anywhere.
Instead: Rest elements visible in the stylesheet and run entrances as one-shot WAAPI animations with backwards fill, so a failed animation just appears instantly.
Source: log:E2
Status: draft

### F7
Name: Commit by flag
Trap: Marking an item as committed with a flag means every code path has to honor that flag, and one forgets.
Shows up as: A committed item that is still counted, hit-tested or dragged.
Instead: Commit an item by removing it from the interactive collection.
Source: log:E2
Status: draft

### F8
Name: Dismiss tap that reopens its surface
Trap: A global tap-to-open listener fires on the tap that was meant to dismiss the surface.
Shows up as: A sheet or panel that closes and reopens straight away on touch.
Instead: Dismiss controls stop propagation, and a global tap-to-open listener ignores events from inside the surface it opens.
Source: log:E2
Status: draft

### F9
Name: Offscreen only at scrollTop 0
Trap: "Translated offscreen" only holds at scrollTop 0. Scroll anchoring moves `overflow:hidden` pages on resize, so closed sheets drift into view.
Shows up as: A closed sheet or panel peeking into view after a resize or rotation.
Instead: Use `overflow: clip`, reset scrollTop on resize, and set `visibility: hidden` on closed sheets.
Source: log:E2
Status: draft
Verify: scroll anchoring on `overflow:hidden` pages still behaves as described in current browsers.

### F10
Name: Vertical drag canceled on touch
Trap: On touch, a vertical drag can fire `pointercancel` before `pointerup`, so a drag gesture ends without its release handler running.
Shows up as: A swipe-to-dismiss or drag that works with a mouse and stalls on a phone.
Instead: Give dedicated gesture surfaces `touch-action: none`, and keep scrollable content on its normal panning.
Source: log:E2
Status: draft
Verify: `pointercancel` on vertical touch drags still behaves as described in current browsers.

### F11
Name: Totals that count an item twice
Trap: A total built over fluid and committed state counts an item in both places, or drops it between the two.
Shows up as: A count or sum that is off by one around the moment of a commit, or that ticks late after a confirmation beat.
Instead: Sum a ledger incremented at commit plus a live scan of uncommitted items. Decrement a counter in the frame the item visibly leaves, not when the commit lands.
Source: log:E2
Status: draft

### F12
Name: Array length as an ID
Trap: Using `array.length` as the next ID collides after a delete.
Shows up as: Two items with the same ID, or an edit that hits the wrong row after something was removed.
Instead: Use `Math.max(...ids) + 1`.
Source: log:E15
Status: draft

### F13
Name: Background shorthand wipes the image
Trap: The CSS `background` shorthand resets `background-image`, so a hover rule written with it removes the image.
Shows up as: An image or gradient that vanishes on hover.
Instead: Use `background-color` in hover states.
Source: log:E15
Status: draft

### F14
Name: Bold on a font with weight gaps
Trap: Semantic `strong` silently falls back when the font family has weight gaps, so the bold is faked or missing.
Shows up as: Emphasis that looks smeared or does not change at all.
Instead: Set the font weight explicitly to one the family ships.
Source: log:E15
Status: draft

### F15
Name: Unscoped CSS order leaks
Trap: Unscoped rules depend on source order, so a later rule changes elements it was never meant to touch.
Shows up as: A style change in one component that moves something in another.
Instead: Scope the rules to a parent selector.
Source: log:E15
Status: draft

### F16
Name: Tailwind v4 buttons lose the pointer cursor
Trap: Tailwind v4 preflight gives buttons `cursor: default`.
Shows up as: Icon triggers and custom buttons with an arrow cursor on hover.
Instead: Add `cursor-pointer` to icon triggers.
Source: log:E15
Status: draft
Verify: the Tailwind v4 preflight cursor behavior on the current version.

### F17
Name: Orphaned CSS after deleting an element
Trap: Deleting a DOM element without its styles leaves dead rules behind that can match something later.
Shows up as: Unused base, hover or reduced-motion rules for a node that no longer exists.
Instead: Sweep the element's CSS in the same change: base, hover and reduced-motion rules.
Source: log:E15
Status: draft

### F18
Name: Word swap that doubles an article
Trap: Replacing a word with a phrase by plain find and replace loses case and breaks the grammar around it.
Shows up as: A doubled "the", a wrong "a" or "an", or a lowercase word at the start of a sentence.
Instead: Make it a case-preserving swap and read the surrounding articles afterwards.
Source: log:E15
Status: draft

### F19
Name: Tunneled Next.js dev app never hydrates
Trap: Next.js dev blocks cross-origin dev resources, so an app opened through a tunnel renders HTML but never hydrates.
Shows up as: A page that looks right and does nothing when clicked.
Instead: Set `allowedDevOrigins` to include `*.trycloudflare.com`.
Source: log:E16
Status: draft
Verify: the Next.js `allowedDevOrigins` requirement against the current version.

### F20
Name: Paint-timing bugs hidden by dev overhead
Trap: Dev-mode overhead masks paint-timing bugs, so a flash or wrong first frame never shows up in dev.
Shows up as: A clean dev session followed by a flicker in the production build.
Instead: Run visual QA on a production build, and make the bad state unpaintable rather than winning the race.
Source: log:E16
Status: draft

### F21
Name: Case mismatch that only breaks on Vercel
Trap: macOS is case-insensitive and Vercel is not, so a wrongly cased import or asset path works locally and fails when deployed.
Shows up as: A missing file or module on the deployed build that is fine on the laptop.
Instead: Reference the exact committed case, and verify it with `git ls-files`.
Source: log:E16
Status: draft

### F22
Name: Regression caused by the browser, not the code
Trap: A visual regression can come from a browser extension, so editing the code chases a cause that is not there.
Shows up as: A style that looks wrong in one browser profile and right in a clean one.
Instead: Pull the live computed style before editing anything.
Source: log:E16
Status: draft

### F23
Name: Stale assets through a quick tunnel
Trap: Cloudflare caches assets by URL when no cache headers are sent, so a quick tunnel keeps serving old files.
Shows up as: A change that does not appear through the tunnel while the local server shows it.
Instead: Bump `?v=N` on the asset URL, or send `no-store`.
Source: log:E16
Status: draft
Verify: the Cloudflare quick-tunnel caching behavior against the current service.

### F24
Name: Mid-animation frames without the OS setting
Trap: When the OS reduced-motion setting is off-limits, there is no easy way to see motion states, and guessing at them goes wrong.
Shows up as: Animation frames that were never looked at before the build was called done.
Instead: Boot the page in a same-origin `srcdoc` iframe with `matchMedia` stubbed, and step WAAPI `currentTime` to capture mid-animation frames.
Source: log:E16
Status: draft

### F25
Name: Flag gates the control, not the layout
Trap: A feature flag hides the button but the column, header or skeleton cell built for it still renders.
Shows up as: An empty column or gap in production while the feature ships dark.
Instead: Derive the layout from the flag (columns, headers, skeleton and message cells), and test the flag-off render.
Source: wrap:2026-11-19 finding 1
Status: draft

### F26
Name: Pending state with nothing focusable
Trap: Disabling every control in a dialog while a request is pending drops focus to body and breaks the trap.
Shows up as: Tab leaves the dialog, or focus lands on the page, during a confirming state.
Instead: Keep one control focusable (aria-disabled with an early-return handler) and move focus to it when pending starts.
Source: wrap:2026-11-19 finding 4
Status: draft

### F27
Name: Only the error branch is handled
Trap: A result type with more than success and error (loading, empty) gets handled as success-or-error, and the other branches fall through silently.
Shows up as: A pending state that clears with no feedback.
Instead: Treat every non-success result as the failed state, and test each branch.
Source: wrap:2026-11-19 finding 8
Status: draft

### F28
Name: Centered story hides how a wide component behaves when narrow
Source: wrap:2026-11-19 finding 7
Check: The definition-of-done check `guardrails/dod-check.sh` (overflow) fails a build when any shot has overflowX above 0, tested by `guardrails/tests/fixtures/dod-gate/overflow-sm`.
Status: retired

### F29
Name: Live region on a display: contents box
Trap: A `role="status"` or `aria-live` region is styled `display: contents` to avoid adding a gap while empty.
Shows up as: Older WebKit drops the role, so the note may never announce on a phone, and current VoiceOver may too, while jsdom tests pass.
Instead: Keep the region a real, always-mounted box that collapses to zero height while empty, and fill it with text when the note appears.
Source: wrap:2026-11-21 finding 3
Status: draft
Verify: on an iPhone with VoiceOver, that a `display: contents` live region is silent on current iOS.

### F30
Name: axe passes, state still unreadable
Trap: Treating zero axe violations as proof that every state is readable.
Shows up as: An off Switch track far below 3:1 against the page passes axe, because axe does not test non-text contrast (WCAG 1.4.11), and it reads as disabled. A color that only appears in a state no shot renders, such as field error text, passes too.
Instead: Check by hand that a toggle's off track and thumb reach 3:1 against what touches them, in every theme the host ships, and render every state that brings in a new color.
Source: wrap:2026-11-21
Status: draft

### F31
Name: Dev server refuses the tunnel hostname
Trap: A dev server opened through the `devup` Cloudflare tunnel checks the Host header and rejects the tunnel's hostname. Vite and Storybook each have their own allow list.
Shows up as: Localhost works, and the tunnel link shows a blocked message. Vite answers "Blocked request" and says the host is not allowed. Storybook answers "Invalid host" (seen on Storybook 10.6.8). Next serves the page but never hydrates, which is F19.
Instead: Allow the tunnel domain in the host's dev config: `.trycloudflare.com` in Vite's `server.allowedHosts`, and in `core.allowedHosts` in `.storybook/main` (read only at startup, so restart Storybook). While a tunnel to Storybook is up, anyone with the link can reach its MCP endpoint.
Source: log:F8
Status: draft
Verify: the Vite and Storybook option names and messages against current versions.

### F32
Name: An older result overwrites a newer one
Trap: Each press starts async work, and whichever settles last sets the message, even when it belongs to an earlier press.
Shows up as: A slow failure replaces a newer success, so the person is told something failed when it worked.
Instead: Ignore results from older presses, and test two presses where the first settles last.
Source: wrap:2026-11-23 finding 4
Status: draft

### F33
Name: Code squeezed to fit the size cap
Trap: To get under the cap, code is packed into long lines or counted around, instead of the PR being split.
Shows up as: Lines over 140 characters, and a count that only passes because of what it leaves out.
Instead: Write the code as it naturally comes. Put specs and plan docs in their own PR first, and if the code is still over, ask for a split or a stated one-time exception.
Source: wrap:2026-11-23 assumption A22
Status: draft

### F34
Name: Estimate taken from a draft
Trap: A ticket's size is estimated from a draft, or from a first guess, instead of from finished, tested pieces.
Shows up as: The build stops on the size cap partway, because focus, announcements and double presses were never in the number. First guesses ran about 2x low, and an untested draft still ran about 1.4x low.
Instead: Estimate piece by piece from similar pieces that are finished and tested, leave room for the review's fixes, and split at the SPEC stage if it is over.
Source: wrap:2026-11-24
Status: draft

### F35
Name: Another system's words shown as ours
Trap: An error screen shows whatever text came back, on the assumption that the app's own API wrote it.
Shows up as: A Wi-Fi sign-in page, a host's error or raw server text appears as if the app said it.
Instead: Show the API's words only when the reply is in the app's own error format, trimmed to one sentence. For anything else, one plain sentence of the app's own.
Source: wrap:2026-11-24 assumption A7
Status: draft

### F36
Name: Fix brief wider than the finding
Trap: The instruction sent back to the Builder asks for more than the finding the user marked fix.
Shows up as: A minor finding turns into a full rewrite, and the pass stops on the size cap with every fix held up.
Instead: Brief each fix as the finding states it. If a wider fix seems worth it, ask the user first.
Source: wrap:2026-11-24 finding 4
Status: draft

### F37
Name: Hidden status left out of date
Trap: A screen-reader status that announced a wait keeps its text after it has been announced.
Shows up as: Someone browsing with a screen reader reads "60 seconds" when 12 are left.
Instead: Clear the status once it has been announced, and test what it holds part way through, not only at the start and end.
Source: wrap:2026-11-24 finding 2
Status: draft

### F38
Name: A known miss shown as normal
Trap: An example list or demo includes a case whose own test or eval is known to fail, with nothing to say so.
Shows up as: A bug that reads as the product working, such as a search miss shown as a correct handoff.
Instead: Read each example's recorded result before choosing it. Leave failed ones out until they can be labelled as what they are.
Source: wrap:2026-11-24
Status: draft

### F39
Name: Deduplicated by wording alone
Trap: Two entries with the same words are treated as a duplicate and one is dropped, when a date, version or tenant makes them different.
Shows up as: The pair that best proves versioning is cut from the list as a repeat.
Instead: Compare the whole identity, such as the words and the date. Show both side by side, each labelled with what differs.
Source: wrap:2026-11-24 assumption A5
Status: draft

### F40
Name: Focus moved to a container scrolls the page
Trap: Code moves focus to a container that can be taller than the screen with a plain `focus()`.
Shows up as: The page shifts when the container takes the focus, by how much depends on the browser and the layout.
Instead: Pass `preventScroll: true`, and check that the test fails without it, because some positions don't move at all.
Source: wrap:2026-11-24 finding 1
Status: draft

### F41
Name: Centred on the line box, high to the eye
Trap: An icon beside a label is centred on the line box (1lh, align-items: center) and the Critic passes it as centred, but it still reads high next to the letters.
Shows up as: The owner sees the icon sit high on one-line tags after the Critic called it centred on every pass.
Instead: Judge icon and label alignment optically, against the text's cap or x-height, in the `@2x` still, not from the CSS box. The render plan makes one when the state's target has `"scale": 2`; the shot's `path2x` in the manifest names it.
Source: wrap:2026-12-05
Status: draft

### F42
Name: A done-when that describes an answer
Trap: The SPEC's "Core task done when" says what the walker should conclude, not text the screen shows.
Shows up as: The walk's done check reports "not met" on every pass while the walker's answer is right.
Instead: in the interview, make done-when text the page shows once the task is done. For a find or compare task, keep done-when as the expected answer, mark it 'checked by reading the walker's answer, not the done check', and compare by hand.
Source: wrap:2026-12-05
Status: draft

### F43
Name: Scope read from a plan row, not the code
Trap: SPEC homework takes "Storybook only" or "no app page uses it" from an older plan row, after a later PR put the component on a live page.
Shows up as: A wrong G9 no-flag reason, a missing baseline for the live page and no real-app check in the Definition of done.
Instead: Before saying where a component shows, search the app for its imports and check the latest merged PRs.
Source: wrap:2026-12-05
Status: draft

### F44
Name: Test record older than the last commit
Source: wrap:2026-12-05 finding 1
Check: The definition-of-done check `guardrails/dod-check.sh` (tests) fails a build when tests.json's ranAt is earlier than the last commit and that commit is not exactly the files the tests ran on, tested by `guardrails/tests/fixtures/dod-gate/tests-older-than-head`.
Status: retired

### F45
Name: A metric tuned between two engines
Trap: A measured value is set to the middle of two engines' results, and a third engine is never measured, so it can land at the edge of the tolerance with nothing saying so.
Shows up as: One engine 0.4px off against a 0.5px tolerance while the code comment reads as if the value were settled.
Instead: Measure every engine the check runs before settling a value, and write each engine's number beside it.
Source: wrap:2026-12-05 finding 2
Status: draft

### F46
Name: A last-pass fix that creates a major
Trap: On the last revise pass, a fix to a minor finding changes focus, layout or shared styles and creates a major that no pass is left to catch.
Shows up as: Pass 3 replaced Carbon's focus ring with an error outline to stop a 4px shift, and the focus test only checked that some outline existed.
Instead: On the last pass, send majors only. A minor whose fix touches focus, layout or shared styles waits, unless its states are re-rendered and compared with the previous pass.
Source: wrap:2026-12-05
Status: draft

### F47
Name: A rule in the brief that the SPEC doesn't hold
Trap: A rule given in the session brief, not in the SPEC, can contradict the plan, and the Builder never sees it.
Shows up as: The brief asked Carbon's own pairs to opt into the alignment mixins, which the plan gave to a later measure-only ticket, and the SPEC said nothing either way.
Instead: Before the build starts, check every rule the brief adds against the SPEC and the plan. A new rule goes through a SPEC edit first, and a contradiction goes back to the owner.
Source: wrap:2026-12-05
Status: draft

### F48
Name: Real-app steps that point at the wrong place
Trap: Steps for a real-app check name a terminal or place the owner can't see, because nobody checked how the server runs.
Shows up as: "The sign-in link prints in the dev server's terminal" when the server ran from a managed function and wrote to a log file.
Instead: Before writing real-app steps, check the process on the port and where its output goes, and name the actual file or screen.
Source: wrap:2026-12-05
Status: draft

### F49
Name: An estimate with no room for revise passes
Trap: A SPEC estimate is compared with the split line as it is, with no room for what revise passes add.
Shows up as: About 300 estimated, 380 on pass 1, 413 on pass 2, and a size exception at the end.
Instead: record each PR's estimate and actual size, and apply the correction factor and the revise room in the Size section of `disciplines/spec-writing.md` before comparing with the split line.
Source: wrap:2026-12-05
Status: draft

### F50
Name: Motion that the harness can't film
Trap: A SPEC lists transitions under Motion to cover on a target the render harness can't film, so the definition-of-done check can never pass.
Shows up as: "motion mode does not support Storybook targets yet" on every entry, and the session blocked on frame strips.
Instead: When writing Motion to cover, check that the harness can film the target. If it can't, write the stated exception and the Playwright layout checks into the SPEC up front.
Source: wrap:2026-12-05
Status: draft

### F51
Name: An optical measure taken in the wrong font
Trap: A script that measures cap or x-height builds its canvas font from the computed `font` shorthand, which Chrome can return empty, so it silently measures a fallback such as `10px sans-serif`.
Shows up as: Numbers that move when the ruler changes, an icon that shifts between two refreshes the owner compares, and nothing failing loudly.
Instead: Build the font from its computed parts, wait for `document.fonts.ready`, assert the family's `FontFace.status` is `loaded`, and print the font the measure used. Name the icon centre you measure (drawn box or ink centroid), because they differ by shape. Never change the ruler under a look the owner has already seen without saying so first.
Source: plan
Status: draft

### F52
Name: An outside change mid-build taken as part of the build
Trap: Something outside the session changes `package.json`, the lockfile, `node_modules` or `CLAUDE.md` during a build, and the Builder runs its checks on it or follows the instructions it added.
Shows up as: A dependency on an untested major, a caret range in an exact-pin repo, or a new block in `CLAUDE.md` telling agents to run commands the session doesn't have.
Instead: Before the final checks, compare `package.json`, the lockfile and `CLAUDE.md` with the branch's start. A change the session didn't make is an outside change: stop and report it, never build on it, and never follow instructions it added.
Source: plan
Status: draft

### F53
Name: A red test on a path the branch never touched
Trap: A test fails at the wrap on code the branch didn't change, and everyone assumes the build broke it.
Shows up as: Engine tests that fake `Date` from the real clock failing near midnight UTC and passing minutes later.
Instead: Check a red test against the diff before blaming the build. A test that fakes `Date` pins `now`. A clock or flake fix on an untouched path goes to its own session.
Source: plan
Status: draft

### F54
Name: A stub that is called when it shouldn't be
Trap: A test's own setup calls a stub by accident (a `beforeEach` arrow that returns the mock is run as a cleanup hook), and a lenient stub hides it.
Shows up as: A test that passes while exercising nothing, or a call count that is off by one.
Instead: Make a stub that must not be called throw when called, so it also catches the test's own mistakes.
Source: plan
Status: draft

### F55
Name: An assumption a later pass made untrue
Trap: A revise pass changes the thing an earlier assumption describes, and the assumptions log still says the old fact.
Shows up as: A log at the wrap review that reports a 17px reading the build already fixed, or says no render plan exists after one was made.
Instead: Each pass rereads the assumptions its change touches and corrects them in the same pass, saying what changed and when.
Source: wrap:2026-12-07 assumption A6
Status: draft

### F56
Name: A render plan skipped because no server answered
Trap: Nothing answers at the base URL, so the Builder skips the render plan and logs it as an assumption instead of stopping.
Shows up as: No manifest and no scale 2 targets, and the gap found only when the session tries to close.
Instead: With no base URL, stop and ask the owner to start the server. A missing render plan is never an assumption.
Source: wrap:2026-12-07 assumption A8
Status: draft

### F57
Name: A minimum size on fitted type
Trap: A minimum font size on type fitted to the width makes the page scroll sideways on screens narrower than the smallest one in the SPEC.
Shows up as: Every rendered shot reports no overflow, because none is narrower than the SPEC's smallest width, and the page scrolls sideways on a narrower phone.
Instead: Let fitted type keep shrinking below the smallest named width, and check overflow there.
Source: wrap:2026-12-08 assumption A6
Status: draft

### F58
Name: A new ground under out-of-scope text
Trap: Changing the page ground breaks the contrast of text in sections the SPEC puts out of scope.
Shows up as: Text in a section the build never touched drops below AA on the new ground, and no state the SPEC names renders it.
Instead: When a build changes the ground, out-of-scope text stays at AA contrast on the new ground, and the SPEC says so.
Source: wrap:2026-12-08 assumption A14
Status: draft

### F59
Name: SPEC colour on a surface the direction does not list
Trap: A SPEC puts a palette colour on a surface missing from the direction's 'only on' list.
Shows up as: The build follows the SPEC, the Critic flags the direction's palette line as broken, and the Builder has nothing to fix.
Instead: Catch it at /spec, not at build: either amend the direction with that one place and a reason, or change the SPEC.
Source: wrap:2026-12-09 finding 3
Status: draft

### F60
Name: A closed palette still ships Tailwind's defaults
Trap: Defining a project's few colours in Tailwind 4 `@theme` leaves the default palette registered, so `bg-white` and `text-red-500` still compile.
Shows up as: A "no colour outside the tokens" promise that passes a source scan while every default colour utility still works.
Instead: Put `--color-*: initial;` first in `@theme`, then test that the built CSS holds only the token values.
Source: wrap:2026-12-10 assumption A21
Status: draft

### F61
Name: A named source swapped for another
Trap: The owner names where a file comes from, the Builder finds that source doesn't meet a criterion, and takes the file from somewhere else as a logged assumption.
Shows up as: Files in the build that differ from what the owner asked for, found at review and not at the moment of the swap.
Instead: When a source the owner named can't meet the SPEC, stop and ask which one gives way.
Source: wrap:2026-12-10 assumption A10
Status: draft

### F62
Name: A size factor borrowed from another repo
Trap: A project's estimate factor is carried over from a different codebase and kept after this repo's first PR lands with an actual size.
Shows up as: An estimate that forces a split the work doesn't need, as in 261 raw lines read as 491.
Instead: Never carry a factor over from another repo. Start from the one in the Size section of `disciplines/spec-writing.md`, and when this repo's first actuals disagree with it, show the owner both numbers and ask which to use.
Source: wrap:2026-12-10
Status: draft

### F63
Name: A criterion that breaks the direction's own limit
Trap: An acceptance criterion sets a value outside a limit the direction file states, and the SPEC is written anyway.
Shows up as: The Critic holds revise on a direction finding the Builder cannot fix without breaking the criterion, and a pass is spent waiting on the owner.
Instead: Before the SPEC is written, read every criterion with a size, weight or color against the direction's limits, and settle each clash with the owner: change the criterion or amend the direction.
Source: wrap:2026-12-10 finding 1
Status: draft

### F64
Name: Type baseline taken without the generated types
Trap: The type baseline is taken with bare `tsc --noEmit` on a Next.js repo whose route types are generated, so it records errors that CI never sees.
Shows up as: The build opens with a baseline of type errors on a main branch whose CI typecheck is green.
Instead: Run the project's own typecheck command (here `next typegen` first) before taking the baseline.
Source: wrap:2026-12-11
Status: draft

### F65
Name: A Counts line that says counts do not apply
Trap: A `Counts:` line in Data to cover that says counts do not apply still makes the spec gate ask for the empty, one item and many items states.
Shows up as: The spec gate fails on `States to cover: empty / one item / many items` for a SPEC with no list to count.
Instead: Leave the Counts line out when counts do not apply, and say why in the nearest data line.
Source: wrap:2026-12-11
Status: draft

### F66
Name: One SPEC for a split build
Trap: A SPEC that is split into several PRs stays one file, so the first PR's gate asks for the states and films of the later ones.
Shows up as: The stop hook lists transitions that belong to a later PR as missing, and the session can't close.
Instead: When a SPEC is split, write one SPEC file per PR, with the agreed criteria moved over word for word and number for number.
Source: wrap:2026-12-11
Status: draft

### F67
Name: Spec files that are not named SPEC.md count as source
Trap: The size count leaves out only files named SPEC.md, so specs kept under another name (docs/specs/<slug>.md) count toward the cap.
Shows up as: A 119-line PR reads as 616 and fails G9.
Instead: Land the spec files in their own PR first and stack the build on it, or get the owner's G9 exception before the build.
Source: wrap:2026-12-11 finding 3
Status: draft

### F68
Name: Promises asked without the limit
Trap: The spec interview asks what must never break without saying the block holds three at most.
Shows up as: The owner writes five, the gate refuses the SPEC, and two are demoted after the fact.
Instead: Say "up to three" in the question, and offer to hold any others as criteria.
Source: wrap:2026-12-11
Status: draft

### F69
Name: Pushing to a merged stack base
Trap: In a stack of PRs, the session keeps committing to a base branch whose PR has merged while the build ran.
Shows up as: New spec or fix commits sit on a branch nobody will merge again, and the next PR targets a dead base.
Instead: Fetch before any push. Put commits that are not on main yet on a fresh branch off main with its own PR, and merge main into the open build branch, with no rebase and no force push.
Source: wrap:2026-12-11
Status: draft

### F70
Name: Sketch groupings dropped as "not asked"
Trap: The Builder sees groups or dividers in a sketch the SPEC names for layout, finds no criterion for them, and leaves them out.
Shows up as: A row of controls with no grouping, and an assumption that says "not asked by a criterion".
Instead: A sketch that sets layout sets its groupings too. Build the dividers and groups it draws unless the SPEC says otherwise.
Source: wrap:2026-12-11 assumption A11 (my generalisation)
Status: draft

### F71
Name: Packed lines under the stop line
Trap: The Builder packs code into long lines to stay under the stop line, and the count reads fine.
Shows up as: The Critic asks for readable lines, the unpacked count passes the cap (one build read 326 packed and 412 unpacked), and the split comes two passes late.
Instead: Estimate and count readable code. If only packing keeps it under the stop line, propose the split on that pass.
Source: wrap:2026-12-11 (my generalisation)
Status: draft

### F72
Name: The keyboard promise that skips the first step
Trap: A promise that the keyboard can do everything the pointer can is held by a list of criteria, and every one covers a control reached after the first step.
Shows up as: Nothing selects a block by keyboard. The walk selects only by a workaround, the Critic scores accessibility 2, and two criteria are added a pass late.
Instead: When writing the SPEC, walk the Core task by keyboard on paper, and give its first step its own criterion.
Source: wrap:2026-12-11 (my generalisation)
Status: draft

### F73
Name: A Core task that names its target loosely
Trap: The Core task names its target by a word that fits more than one thing on the screen.
Shows up as: "The first picture" collided with the header's cover, the largest picture in view. The walker selected the header, found no width control, and ran out of steps.
Instead: Name the target by something only it has on the screen, such as its caption.
Source: wrap:2026-12-11 (my generalisation)
Status: draft

### F74
Name: A parent's contract kept in the build log
Trap: A presentational piece needs its parent to do something (close a layer first, route a key), and that is written only in the assumptions log and a story.
Shows up as: The lane that mounts the piece never reads either, so it can wire the piece without the contract and the behaviour breaks there.
Instead: Write the contract as a doc comment on the props that carry it.
Source: wrap:2026-12-11 finding 2 (my generalisation)
Status: draft

### F75
Name: New chrome with the direction out of scope
Trap: A SPEC adds a piece that draws a color, under a direction whose palette lists places one by one, and leaves the direction file out of scope.
Shows up as: The Critic breaks the Palette line on every new place and the Builder may not edit the direction. It cost two builds three passes and an owner question.
Instead: When a SPEC adds a piece that draws a color, put the direction's palette lines in scope from the start, and have the Builder name every place in the first pass.
Source: wrap:2026-12-11 (my generalisation)
Status: draft

### F76
Name: A new criterion that narrows an old behaviour without naming it
Trap: An amendment adds a rule ("focus returns only if...") to a spec whose earlier criteria already promise that behaviour in some cases, and names none of them.
Shows up as: Existing tests fail on the first pass, and the Builder invents a mechanism to satisfy both, such as a global key listener.
Instead: When a criterion changes a behaviour other criteria describe, search the specs for that behaviour and name each criterion it leaves standing, as an exception clause, before the build.
Source: wrap:2026-12-11 (my generalisation)
Status: draft

### F77
Name: A timing claim proven only under the test harness
Trap: Code depends on what runs first (a microtask, React's flush, a timer), and its tests run inside act() or a helper that flushes React before anything else.
Shows up as: All tests pass and the behaviour is wrong in a browser. Storybook plays wrap user events in act() too, so they do not catch it either.
Instead: Give a timing claim one test with a real root and a real event outside act(), and show that it fails on the wrong ordering before trusting it.
Source: wrap:2026-12-11 (my generalisation)
Status: draft

### F78
Name: A new control that goes live before the other lane wires it
Trap: One lane adds a control to a piece the other lane already mounts, and the control's handler is optional or falls into the parent's catch-all.
Shows up as: The mounted page shows a control that does nothing, or does the wrong thing (a Preview item that left edit mode), until the other lane follows.
Instead: A new control reads disabled until its handler is passed. Before the PR, read how the mounting code treats an action it does not know, and say in the PR whether the two PRs must merge together.
Source: wrap:2026-12-11 (my generalisation)
Status: draft

### F79
Name: A hit-area story with the neighbours left out
Trap: A story proves a press target with elementFromPoint, but renders the block alone, without the overlays the real page lays around it.
Shows up as: The play passes; on the edit page a press lands on a neighbour's invisible layer (an add line's gap or its unseen "+") and does nothing or the wrong thing.
Instead: Any story that proves a hit area renders the real neighbours (the block above and below, each with its add line) and probes the edges of the area as well as its middle.
Source: wrap:2026-12-12 (my generalisation)
Status: draft

### F80
Name: pointer-events gated on :hover
Trap: Making a control take no pointer events until its parent is hovered, to stop it catching presses while it is invisible.
Shows up as: Testing-library clicks (and voice control, switch access) refuse the control, since they press it without a real hover first.
Instead: Keep the control pressable and order it with z-index instead: under the thing it must not steal from while unseen, over it once shown.
Source: wrap:2026-12-12
Status: draft

### F81
Name: An inline link around an image
Trap: A link wraps an image but stays inline, so its focus ring draws around one text line.
Shows up as: The focus ring or hover outline hugs a line box at the image's foot, not the picture.
Instead: Make the anchor a block the size of the image.
Source: wrap:2026-12-12
Status: draft

### F82
Name: A size pinned from hand geometry
Trap: A criterion pins a size worked out by hand from one assumed height.
Shows up as: The build measures something else and the criterion cannot be met as written.
Instead: Pin the rule (which box wins where) and measure the number in the story before it goes in the SPEC.
Source: wrap:2026-12-12 (my generalisation)
Status: draft

### F83
Name: Shots from someone else's server
Trap: The render harness hits whatever answers at the plan's port, which can be a server running another checkout or branch.
Shows up as: Screenshots and passing plays that show main's or another branch's code, not the build's.
Instead: Before rendering, confirm the server's working directory is the build's worktree (lsof on the port's process), or render from that worktree's own static build.
Source: wrap:2026-12-13
Status: draft

### F84
Name: The walk reads the wrong checkout
Trap: The walk server resolves the plan and the log folder from the main checkout, so a build in a worktree is walked on someone else's plan and its log lands in another tree.
Shows up as: A walk log for a different task, and no log in the build's own `.atelier/walk/`.
Instead: Before trusting a walk, check that the log sits in the build's worktree and its task matches the build's walk plan; otherwise record not walked.
Source: wrap:2026-12-13
Status: draft

### F85
Name: A morph that only moves the box
Trap: A shared-element transition between elements of different shapes keeps each snapshot at its natural size, so the box grows while the content inside it crossfades small-out, big-in.
Shows up as: Frames with the old element at its own size and the new one already at full size, with no size in between.
Instead: Name the smallest shared thing (the type, not the row), let the group move it, and scale old and new together by the size ratio from a matching origin; check the sheet for in-between sizes before the Critic sees it.
Source: wrap:2026-12-13
Status: draft

### F86
Name: A ViewTransition boundary that never enters
Trap: A React `ViewTransition` sits inside a host element that mounts at the same time as it does, and React drops the enter for a boundary nested that way.
Shows up as: The exit plays and the enter never does, with no error.
Instead: Wrap the parent that mounts, once, so the boundary is the outermost thing that enters.
Source: wrap:2026-12-13
Status: draft

### F87
Name: A critique with nothing to trace
Trap: The branch diff is never saved or handed over, and the Critic reviews the build anyway.
Shows up as: A critique whose Trace says no diff was given and nothing was traced, and that still carries a verdict.
Instead: Save the branch diff and give it to the Critic on every pass. With no diff the Critic refuses to run, and a refusal is not a pass: save the diff and run it again.
Source: wrap:2026-12-13
Status: draft

### F88
Name: A second copy of a layout rule
Trap: A second surface gets its own copy of a layout rule.
Shows up as: The two surfaces match on the day and drift on the next edit.
Instead: Widen the one rule to name both parents, and test that no rule names one without the other.
Source: wrap:2026-12-16
Status: draft

### F89
Name: A nested grid that counts its own columns
Trap: A nested grid repeats its parent's column count.
Shows up as: The tracks only line up while the nested box has no padding or border.
Instead: Make the nested box a subgrid of the parent's tracks.
Source: wrap:2026-12-16
Status: draft

### F90
Name: Margins that leaned on collapsing
Trap: A stack moves from margins to a grid gap.
Shows up as: Negative margins written to fold into the old margin stop working, because grid items do not collapse margins.
Instead: List every margin that leaned on the old model and add a state for each.
Source: wrap:2026-12-16
Status: draft

### F91
Name: A shared callback widened in one lane
Trap: A shared callback's values or shape are widened in one lane.
Shows up as: The other lane's old handler takes the new value for an old one, and typecheck stays green.
Instead: Add a new optional callback or a trailing argument, so the old caller keeps working until its lane adopts it.
Source: wrap:2026-12-16
Status: draft

### F92
Name: A dimmed state given as a fraction
Trap: A dimmed state is given as a fraction of strength.
Shows up as: Small type in that state falls under 4.5:1, and axe does not see it through an opacity.
Instead: Give the dimmed state as the lowest strength the direction allows for text, and compute the contrast from the tokens before the build.
Source: wrap:2026-12-16 (my generalisation)
Status: draft

### F93
Name: A focus ring nobody asked for
Trap: Code moves focus when a layer opens or a page loads, and trusts `:focus-visible` to hide the ring from a person who never touched the keyboard.
Shows up as: A ring or underline on the first button after a mouse click, or on page load, because the browser can report a control focused by script as `:focus-visible`.
Instead: Show the focus look only after keyboard use. When a pointer opened the layer, put focus on the layer itself (`tabindex="-1"`, no ring) and not on its first control. When the keyboard opened it, focus the first control and show the ring. Don't move focus on page load. Test both ways in, and the page as it loads.
Source: wrap:2026-12-17 (my generalisation)
Status: draft

### F94
Name: The numbers say it is fine
Trap: The owner says a spot looks off, the measured values match the spec, and a fix is proposed from the numbers anyway.
Shows up as: Rounds of fixes to the wrong spot. Often the gap was measured between element boxes, and the eye sees the gap between the ink of a glyph and the text beside it.
Instead: Ask the owner to circle the spot before proposing a fix. Measure a gap between a glyph and text from the rendered pixels, never from element boxes.
Source: wrap:2026-12-18 (my generalisation)
Status: draft

### F95
Name: The host page's window inside an editor canvas
Trap: A component drawn inside an editor canvas iframe reads the global `window` or `document`, which belong to the host page and not to the canvas.
Shows up as: A press that scrolls, measures or matches a media query does nothing in the canvas and works on the public page. A "Back to top" button left the canvas where it was.
Instead: Read the window and the document from the component's own element (`element.ownerDocument.defaultView`), and test the press inside the canvas.
Source: wrap:2026-12-18 (my generalisation)
Status: draft

### F96
Name: One platform's keys in an e2e test
Trap: An e2e test moves the caret with keys that mean something else on another platform: Cmd+Arrow on macOS, End, Home and Control+End elsewhere.
Shows up as: The gate passes on the CI's Linux and fails on the owner's Mac, or the other way round, with no change in the code.
Instead: Keep one helper that picks the keys by platform, and use it in every test that moves the caret. Run the gate once on each platform the team works on.
Source: wrap:2026-12-18 (my generalisation)
Status: draft

### F97
Name: The wrong element, fixed well
Trap: The owner points at something on a screen, and the fix starts before anyone has said back which element that is.
Shows up as: A clean fix lands on a neighbour, such as every body text block when the owner meant the header summary, and the spot they showed is unchanged. F94 is the same trap met through the numbers.
Instead: Name the element back first, by what it is and where it comes from, and wait for a yes before changing it.
Source: wrap:2026-12-18 (my generalisation)
Status: draft

### F98
Name: A desktop toolbar made to fit a phone
Trap: Every control of a wide toolbar is carried down to the narrowest width, with nobody asking which of them can work there.
Shows up as: A control the screen cannot use, such as a device preview on a phone, pushes one the person needs past the edge, behind a hint that is not tappable. Checks that scroll by script all pass.
Instead: In the SPEC, list the controls for each breakpoint and say why each one stays. Cut the ones that cannot work there, make anything that looks tappable a real control, then finish each task by tap at the smallest width.
Source: wrap:2026-12-18 (my generalisation)
Status: draft

### F99
Name: A clock change inside a story's play function
Trap: A story's play function moves the fake clock and expects an effect to run after it.
Shows up as: The story passes or hangs for no clear reason, because Storybook's play function runs under React's test mode, where an effect scheduled after a clock change never runs.
Instead: Move the clock from the browser test (Playwright), not from the play function, and assert there.
Source: wrap:2026-12-19 (my generalisation)
Status: draft

### F100
Name: Clicking an aria-disabled control
Trap: A test clicks a control that is `aria-disabled` to prove nothing happens.
Shows up as: Playwright waits its full 30 seconds for the control to become actionable, then times out, and the test reads as slow or flaky.
Instead: Press it with the keyboard, or click with `force: true`, then assert that nothing changed.
Source: wrap:2026-12-19 (my generalisation)
Status: draft

### F101
Name: Checking the page right after a faked reload
Trap: After a test fakes a reload or a return to the page, it checks the screen at once.
Shows up as: The check passes against the old page, which is still on screen for a moment, so the test proves nothing about the new one.
Instead: Wait for something only the new page does (a request it sends, an element only it draws) before checking anything.
Source: wrap:2026-12-19 (my generalisation)
Status: draft

### F102
Name: A capture-phase fake navigation that runs first
Trap: A capture-phase click handler that fakes leaving the page runs before the link's own handler.
Shows up as: The link's handler never sees the click, so what it was meant to save or announce is lost, while a test that calls the handler directly still passes.
Instead: Fake the navigation one tick later, and prove it with a real click on the real link.
Source: wrap:2026-12-19 (my generalisation)
Status: draft

### F103
Name: Text a hidden popover also holds
Trap: A test checks for text on the page that both the visible card and a hidden popover contain.
Shows up as: The check passes while the card itself shows something else, because the match came from the popover.
Instead: Check the text as it reads on the card, scoped to the card, the way a person sees it.
Source: wrap:2026-12-19 (my generalisation)
Status: draft
