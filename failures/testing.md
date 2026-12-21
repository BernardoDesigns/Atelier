# Failures: Testing

Traps about Storybook, Playwright, the render harness and test records. One page of the trap ledger: the index and the rules for every item are in `failures.md`.

### F22
Name: Regression caused by the browser, not the code
Trap: A visual regression can come from a browser extension, so editing the code chases a cause that is not there.
Shows up as: A style that looks wrong in one browser profile and right in a clean one.
Instead: Pull the live computed style before editing anything.
Source: log:E16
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

### F53
Name: A red test on a path the branch never touched
Trap: A test fails at the wrap on code the branch didn't change, and everyone assumes the build broke it.
Shows up as: Engine tests that fake `Date` from the real clock failing near midnight UTC and passing minutes later.
Instead: Check a red test against the diff before blaming the build. A test that fakes `Date` pins `now`. A clock or flake fix on an untouched path goes to its own session.
Source: plan
Status: draft

### F56
Name: A render plan skipped because no server answered
Trap: Nothing answers at the base URL, so the Builder skips the render plan and logs it as an assumption instead of stopping.
Shows up as: No manifest and no scale 2 targets, and the gap found only when the session tries to close.
Instead: With no base URL, stop and ask the owner to start the server. A missing render plan is never an assumption.
Source: wrap:2026-12-07 assumption A8
Status: draft

### F77
Name: A timing claim proven only under the test harness
Trap: Code depends on what runs first (a microtask, React's flush, a timer), and its tests run inside act() or a helper that flushes React before anything else.
Shows up as: All tests pass and the behaviour is wrong in a browser. Storybook plays wrap user events in act() too, so they do not catch it either.
Instead: Give a timing claim one test with a real root and a real event outside act(), and show that it fails on the wrong ordering before trusting it.
Source: wrap:2026-12-11 (my generalisation)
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

### F96
Name: One platform's keys in an e2e test
Trap: An e2e test moves the caret with keys that mean something else on another platform: Cmd+Arrow on macOS, End, Home and Control+End elsewhere.
Shows up as: The gate passes on the CI's Linux and fails on the owner's Mac, or the other way round, with no change in the code.
Instead: Keep one helper that picks the keys by platform, and use it in every test that moves the caret. Run the gate once on each platform the team works on.
Source: wrap:2026-12-18 (my generalisation)
Status: draft

### F99
Name: A clock change inside a story's play function
Trap: A story's play function moves the fake clock and expects an effect to run after it.
Shows up as: The story passes or hangs for no clear reason, because Storybook's play function runs under React's test mode, where an effect scheduled after a clock change never runs.
Instead: Move the clock from the browser test (Playwright), not from the play function, and assert there.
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
