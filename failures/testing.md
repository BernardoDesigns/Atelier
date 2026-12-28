# Failures: Testing

Traps about Storybook, Playwright, the render harness and test records. One page of the trap ledger: the index and the rules for every item are in `failures.md`.

### F22
Name: Regression caused by the browser, not the code
Trap: A visual regression can come from a browser extension, so editing the code chases a cause that is not there.
Shows up as: A style that looks wrong in one browser profile and right in a clean one.
Instead: Pull the live computed style before editing anything.
Source: log:E16
Status: checked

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
Status: checked

### F53
Name: A red test on a path the branch never touched
Trap: A test fails at the wrap on code the branch didn't change, and everyone assumes the build broke it.
Shows up as: Engine tests that fake `Date` from the real clock failing near midnight UTC and passing minutes later.
Instead: Check a red test against the diff before blaming the build. A test that fakes `Date` pins `now`. A clock or flake fix on an untouched path goes to its own session.
Source: plan
Status: checked

### F56
Name: A render plan skipped because no server answered
Trap: Nothing answers at the base URL, so the Builder skips the render plan and logs it as an assumption instead of stopping.
Shows up as: No manifest and no scale 2 targets, and the gap found only when the session tries to close.
Instead: With no base URL, stop and ask the owner to start the server. A missing render plan is never an assumption.
Source: wrap:2026-12-07 assumption A8
Status: checked

### F77
Name: A timing claim proven only under the test harness
Trap: Code depends on what runs first (a microtask, React's flush, a timer), and its tests run inside act() or a helper that flushes React before anything else.
Shows up as: All tests pass and the behaviour is wrong in a browser. Storybook plays wrap user events in act() too, so they do not catch it either.
Instead: Give a timing claim one test with a real root and a real event outside act(), and show that it fails on the wrong ordering before trusting it.
Source: wrap:2026-12-11 (my generalisation)
Status: checked

### F83
Name: Shots from someone else's server
Source: wrap:2026-12-13
Check: The render harness `render/src/worktree.mjs` (`checkServer`) refuses a render or a live walk when the server on the port runs from another checkout, and warns when there is no telling, tested by `render/tests/worktree.spec.mjs`.
Status: retired

### F84
Name: The walk reads the wrong checkout
Source: wrap:2026-12-13
Check: The walk server `render/src/worktree.mjs` (`buildRoot`) reads the plan and writes the log in the worktree whose open build belongs to the session, and refuses when none does, tested by `render/tests/worktree.spec.mjs`.
Status: retired

### F96
Name: One platform's keys in an e2e test
Trap: An e2e test moves the caret with keys that mean something else on another platform: Cmd+Arrow on macOS, End, Home and Control+End elsewhere.
Shows up as: The gate passes on the CI's Linux and fails on the owner's Mac, or the other way round, with no change in the code.
Instead: Keep one helper that picks the keys by platform, and use it in every test that moves the caret. Run the gate once on each platform the team works on.
Source: wrap:2026-12-18 (my generalisation)
Status: checked

### F99
Name: A clock change inside a story's play function
Trap: A story's play function moves the fake clock and expects an effect to run after it.
Shows up as: The story passes or hangs for no clear reason, because Storybook's play function runs under React's test mode, where an effect scheduled after a clock change never runs.
Instead: Move the clock from the browser test (Playwright), not from the play function, and assert there.
Source: wrap:2026-12-19 (my generalisation)
Status: checked

### F101
Name: Checking the page right after a faked reload
Trap: After a test fakes a reload or a return to the page, it checks the screen at once.
Shows up as: The check passes against the old page, which is still on screen for a moment, so the test proves nothing about the new one.
Instead: Wait for something only the new page does (a request it sends, an element only it draws) before checking anything.
Source: wrap:2026-12-19 (my generalisation)
Status: checked

### F102
Name: A capture-phase fake navigation that runs first
Trap: A capture-phase click handler that fakes leaving the page runs before the link's own handler.
Shows up as: The link's handler never sees the click, so what it was meant to save or announce is lost, while a test that calls the handler directly still passes.
Instead: Fake the navigation one tick later, and prove it with a real click on the real link.
Source: wrap:2026-12-19 (my generalisation)
Status: checked

### F103
Name: Text a hidden popover also holds
Trap: A test checks for text on the page that both the visible card and a hidden popover contain.
Shows up as: The check passes while the card itself shows something else, because the match came from the popover.
Instead: Check the text as it reads on the card, scoped to the card, the way a person sees it.
Source: wrap:2026-12-19 (my generalisation)
Status: checked

### F107
Name: A play function that throws and still passes
Trap: A Storybook play function checks something and the check throws.
Shows up as: The story still shows as passing in the browser test, because the error goes to the console and nothing fails on it.
Instead: Make the browser test that opens stories fail on any console error, and keep that rule in the shared helper.
Source: wrap:2026-12-21 (my generalisation)
Status: approved

### F110
Name: A fake clock timing out on real files
Trap: A test fakes time and also reads real files, and its wait is a number of clock steps.
Shows up as: The test hangs or flakes, because the files take real time to read and the steps run out first, or never come.
Instead: Bound the wait by the real clock, with a time limit in milliseconds, not by a count of fake steps.
Source: wrap:2026-12-21 (my generalisation)
Status: approved

### F111
Name: WebKit run on Linux stands in for Safari
Trap: A test suite runs WebKit on a Linux runner and calls it the Safari check, and loosens a limit when it fails there.
Shows up as: Linux WebKit draws and times things differently from Safari, so the loosened limit hides a real Safari bug or fails on nothing.
Instead: Run WebKit on a Mac runner when it stands in for Safari, and never loosen a limit to make Linux pass.
Source: wrap:2026-12-21 (my generalisation)
Status: approved

### F118
Name: A keyboard test that moves the focus itself
Trap: A keyboard test presses a control and then moves the focus by hand before the next step.
Shows up as: The tests pass while the control a real person pressed loses the focus.
Instead: After each press, assert where the focus is before moving it.
Source: wrap:2026-12-22 (my generalisation)
Status: approved

### F122
Name: A Back fix that passes once
Trap: A fix for the browser's Back button is called done after one passing run.
Shows up as: The next runs fail, because the fix races the link's own navigation.
Instead: Run the Back check several times in a row before calling it fixed, and keep what the person last saw somewhere that outlives the page. F104 is the trap about old data.
Source: wrap:2026-12-22 (my generalisation)
Status: approved

### F123
Name: Contrast checked only at rest
Trap: The contrast check runs on a list or table at rest, and nobody runs it on a hovered or selected row.
Shows up as: Link or label text is too faint on the hover color, often in one theme only.
Instead: Run the contrast check on hovered and selected rows too, in both themes.
Source: wrap:2026-12-22 (my generalisation)
Status: approved

### F124
Name: A test clock that starts at the real time
Trap: A test starts its fake clock at the real time and runs it hours forward, over something that is kept per day.
Shows up as: The test fails only late in the UTC day, when the run crosses midnight, and passes on a rerun in the morning.
Instead: Start the fake clock at a fixed time, such as noon UTC.
Source: wrap:2026-12-22 (my generalisation)
Status: approved

### F128
Name: A story test that moves on too early
Trap: A test opens every story in turn and goes to the next as soon as the page has loaded.
Shows up as: A story's own steps are still running, so one of its presses cancels the next page load, and the run fails now and then.
Instead: Wait for each story's steps to finish before opening the next, and fail when the steps fail.
Source: wrap:2026-12-23 (my generalisation)
Status: approved

### F131
Name: Test runs that share a folder
Trap: Two test runs go side by side to save time, and both write to one build or results folder, or a size is read while its part still moves.
Shows up as: A test fails once, on a missing file or an odd size, and passes when run on its own.
Instead: Give each run its own folder, wait for the movement to end before measuring, and rerun alone before you call it flaky.
Source: wrap:2026-12-23 (my generalisation)
Status: approved

### F136
Name: A result saved without its test
Trap: A score is saved, but the question, expected answer and rule that made it stay in files that keep changing.
Shows up as: An old result is explained with today's test, and a pass reads like a fail.
Instead: Save the test with its result. For older ones, say the test wasn't kept.
Source: wrap:2026-12-23 (my generalisation)
Status: approved

### F137
Name: Two files a Mac sees as one
Trap: A test makes two files in one folder whose names differ only by a capital letter.
Shows up as: It passes on GitHub's Linux machines and fails on every Mac, because the second file overwrites the first.
Instead: Give each its own folder, or a name that differs by more than case.
Source: wrap:2026-12-23 (my generalisation)
Status: approved

### F148
Name: A test that waits for silence, over and over
Trap: One test opens every story or page, and waits each time for the network to go quiet (`networkidle`).
Shows up as: One file takes most of a check's time, and a busy machine pushes it over the limit.
Instead: Wait for the thing itself: the story is drawn and its own steps are done. For a late request, wind the page's clock forward: silence missed 33 of 33 (Canon PR 153).
Source: wrap:2026-12-26 (my generalisation)
Status: approved

### F149
Name: A drag tested with made-up events
Trap: A browser test of a drag sends the page its own `dragstart` and `drop` events.
Shows up as: The test passes, and nobody with a real mouse can start the drag. Reordering photos never worked for the owner (portfolio PR 305).
Instead: Press, move and release a real pointer in the test, and build the drag on pointer events, so touch works too.
Source: wrap:2026-12-28 (my generalisation)
Status: approved

### F156
Name: A short animation the test missed
Trap: A test looks for an animation after the press that starts it.
Shows up as: The animation lasts 0.4 seconds and the test looks again every half second, so a busy machine misses it. It had been passing by luck (Canon PR 157).
Instead: Note it as it starts: add an `animationstart` listener before the press, and check the note.
Source: wrap:2026-12-28 (my generalisation)
Status: approved

### F158
Name: A test that reads leftover folders
Trap: A test scans the project's files and doesn't say which ones are the project's.
Shows up as: It fails on one machine only, on a copy of a file in a work folder an earlier session left behind (Canon PR 133).
Instead: Ask git which files are tracked (`git ls-files`) and scan those.
Source: wrap:2026-12-28 (my generalisation)
Status: approved

### F159
Name: A log check tripped by the machine itself
Trap: A test checks that no visitor's address is in the server's log, and its visitors share the machine's own address.
Shows up as: The server logs its own address when it starts, so the check fails with nothing leaked, or gets loosened until it can't fail.
Instead: Give the test's visitors addresses set aside for examples (`203.0.113.7`), and look for exactly those (Canon PR 152).
Source: wrap:2026-12-28 (my generalisation)
Status: approved
