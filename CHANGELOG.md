# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- Aurora auto-pause: a pause point now stops the work. While a limit is at or past its pause point, the billboard mod holds every tool call in every Claude Code session and tells Claude to schedule its own wakeup for the reset plus 2 minutes, so a session nobody is watching stops spending and picks up by itself. One push on pause and one on resume. `aurora resume` lifts the hold until the paused window resets, and a new `unattended` profile pauses at 95% on both 5h and 7d. A shared file with no pause points never holds. A reading over 15 minutes old, or a guard that fails, lets the call through.
- Sketch round, the step (N12 part 1): before a SPEC for something new, Eames or Rand offers a sketch round and runs it on a yes. It settles five inputs (how many, wireframe or polished, the one surface, which real components must appear, the look or `structure only`), then shows the options side by side on one sheet, each with what it assumes. Flat rounds use Figma frames or Claude Code's `/design`, interactive ones are one HTML page with settings. UI that already exists is built from the real components, state by state, and never redrawn by hand (P47). The pick, a kill line per other option and the pick's settings land in the host repo at `docs/sketches/<surface>/`, and `guardrails/sketch-check.py` checks that record. `parse-kill-lines.sh` takes `--sketch <surface>` where there is no SPEC yet. The claude.ai skills leave the step out, since it needs a repo. (#154)
- Three lanes (N9, T1 to T3): `/build` asks which lane the work is in and the PR body names it, `Lane: quick fix`, `logic`, `sketch first` or `sketch first, heavy`. A quick fix has no SPEC and no Critic, only a recorded test run, and it never chooses a new behaviour. Logic has a short SPEC, tests as the proof and a Critic that reads the code only. Sketch first renders and gets one check against the sketch, and its heavy setting is the full loop of before, walk and Critic included. The PR gate asks each lane for what it owes and blocks a PR whose `Lane:` line is missing or wrong. When work outgrows its lane the build stops and names the new one, and a lane only moves up. Before a build opens, `guardrails/open-pr-check.sh` looks for open PRs that touch the same files: the first one owns them until it merges. A build opened with no lane runs everything, as before. (#157)
- The floor and the carry (N9): every lane, quick fixes included, owes a `## Floor` section in its PR body: the gate e2e and a production build that `run-tests.sh --as e2e|build` recorded passing on what ships, proofs on throwaway content, the check against the sketch, the carry, and what could not be tested. A line that doesn't apply says none and why. `/build` doesn't start without the two commands or a reason, and doesn't call a build ready until the new `guardrails/floor-check.sh` passes. The PR gate runs the same check. The carry is official: when work has a half in another lane, both halves go in one PR and that lane's gate runs first. (#160)
- Every debt has an owner (U33): each line under `## Owed`, in a PR body and in the status file, holds one debt and ends `Owner: <who>, <lane> lane.` The PR gate and `status-check.sh` refuse a line with no owner. A project worked on in lanes, such as a site and a cms, keeps one status file per lane, and a debt addressed to another lane has to be in that lane's file before the PR can open, so its next build reads it at preflight. Owed lines no longer count against the status file's 40 lines. A status file from before this needs its old Owed lines split and given owners at the next `/wrap`. (#161)
- SPECs retire at merge (N13): right after `/wrap` opens the PR it stamps the SPEC `Status: shipped <date>, PR #<n>` and commits that on the build's branch, so the stamp reaches `main` only if the PR merges. A SPEC that changes a surface an earlier one built says `Replaces: <path>` under its title, and the old one is marked `superseded by` it in the same commit. The new `guardrails/spec-status.sh` writes and reads the stamp. `/build` stops on a SPEC that is history and names the one that replaced it, and no build session opens on it. `/tend` still works on a PR that hasn't merged. Agents are told that a shipped SPEC is history and the code and its checks are the truth. SPECs that shipped before this carry no stamp and still build, until somebody stamps them. (#162)
- Every lane leaves what it found (U31): the PR body carries a `Finding:` line, what bit and what to do instead, or `none` and why. The same words have to be committed in the host repo's `docs/atelier-findings.md`, and the PR gate blocks a build with a lane until they are. `/build` reads that file before it starts and quotes the lines that touch the work, and the Builder reads it too. `/wrap` offers a line that would bite in other projects as a learning proposal, once. A commit that only touches this file leaves the recorded tests good, and it never counts toward the size cap. (#163)
- Reversals get logged (U32): when a call flips during a build, `/wrap` writes one row with what flipped, where it was caught and what it cost, in the PR body and under `## Reversals` in the host's `docs/atelier-findings.md`. The PR gate checks that a row is filled and in both places. `/build` reads them, so it doesn't rebuild the side that lost without asking. A working thread ends its day with the same table, or says nothing flipped. (#164)
- Sketch round, the SPEC side (N12 part 2): every new SPEC carries one `Sketch:` line under Visual baseline, the picked sketch's folder (`Sketch: docs/sketches/<surface>/`) or `Sketch: none, <reason>`. The spec gate refuses a new SPEC without it, a none with no real reason, and a folder with no `sketch.md` in it. The spec interview reads the sketch first and says back what the pick assumes, and the Builder opens the pick before it builds. An older SPEC still builds. Files under `docs/sketches/` don't count toward the size cap. (#155)
- SPECs list the states a visible piece breaks in first (U30): `default`, `empty`, `least room`, `selected` and `shortest content`. The spec gate refuses a new SPEC that is missing one. A state that doesn't fit stays in the list with its reason (`- selected | does not apply: <reason>`) and isn't rendered. A build with nothing to look at says `Nothing visible: <reason>` and is not asked for them. An older SPEC still builds. (#156)
- Sketch round, the Critic side (N12 part 3): when the SPEC names a picked sketch, the Critic compares the build with it and names every departure in a `## Sketch` section. One that nothing explains is a finding, at least major when the structure moved. One the SPEC asked for is named and isn't a finding. The critique check refuses a critique that leaves the section out. A playable sketch settles feel only, so the Critic still runs after it. (#158)
- One parity test per shared control (U34): a control that lives on several pages gets one test that holds every page to the same states. `templates/parity.mjs` is the pattern, a function with no library behind it that the host copies into its own test. One run names every page and state that is missing. The spec interview looks for every page the control lives on and writes the test into the acceptance criteria.

### Changed

- Aurora `fable-run` profile: both pause points move to 95% (5h was 85%, 7d was 90%). The heads-up lines stay at 5h 70% and 7d 45%. If `fable-run` is active, run `aurora profile fable-run` again to pick it up.
- Aurora `default` profile: it now has pause points, 95% on both 5h and 7d, so everyday sessions stop before credits too. The heads-up lines stay at 5h 75% and 7d 90%. The shared file keeps the numbers from the last switch, so run `aurora profile default` once to pick it up. `/billboard hide` on a paused limit now points to `aurora resume`, since switching to `default` no longer clears a pause.

## [2.5.0] - 2026-12-09

Comparing across states, keeping what was proven, and checks that say what they saw. Every render now writes a cross-state table and the Critic turns each unexplained difference into a finding, which closes the "two near reds" gap 2.3.0 named. A passed walk can be frozen into a Playwright replay that runs with no model, and a host repo can install a checks workflow built from its own `package.json`. The direction file gains a required `## Type` section, a `Motion stack:` line and a `## References` section whose entries say how they were seen. Scrubs can name their ranges, a still can be taken at a scroll position, at a hover point, or after a key press or a drag, and a film can start on a key. The walk sees a scroll-linked section as a person does and can point, drag and wait for the page to rest. Under reduced motion, what moves with the hand passes and what moves after it stops fails, and the content check compares a triggered film inside its own section. An accepted G11 exception is read by one script and honored by every gate. A clean critique has a form, `Findings: none`, and a learning PR is not asked for a build's proof. The motion-lab rehearsal's findings 1 to 31 are fixed, except 17 and 25, among them three checks that reported green wrongly. Canon rehearsal findings 27 to 30 are fixed, the size rule counts only the host's own source, and Atelier's own suites now run on CI. Every Atelier command prints the ref it reads and warns when the checkout is off main or behind `origin/main`. A minor release: nothing stops working after a `git pull`, and `setup.sh` needs no re-run. To redo: a `docs/direction.md` written before this version fails `direction-check.sh` until it gains `## Type` lines, a `Motion stack:` line and `## References` entries ending `| seen: still` or `| seen: live`; a frozen replay whose done-when text sits below the fold may need re-freezing; and a saved hover still differs once. PRs #109 to #151.

### Added

- Learning from motion-lab's drag carousel wrap: `conventions.md` gains C77 (a draggable surface shows `grab` at rest and `grabbing` while held, and `grabbing` holds until release even when the pointer leaves the surface), and `failures.md` gains F59 (a SPEC puts a palette colour on a surface the direction's "only on" list does not name, so the Critic flags a break the Builder cannot fix; catch it at `/spec`). Both are drafts. (#149)
- Learning from motion-lab's scrub story wrap: `failures.md` gains F57 (a minimum font size on type fitted to the width makes the page scroll sideways on screens narrower than the SPEC's smallest, where no shot looks) and F58 (a new page ground breaks the contrast of text in sections the SPEC puts out of scope). Both are drafts. (#135)
- Learning from motion-lab's cursor follower wrap: `conventions.md` gains C76 (a SPEC that takes a reduced-motion exception on G11 lists a hand check with Reduce motion on, saying what the owner should see), and `taste.md` gains T43 (movement that is 1:1 with the hand and has no easing is not reduced-motion animation, the rule the harness has applied to pointer films and drags since #141 and #144). Both are drafts. (#146)
- Task walk: the walker can drag. `drag` presses on a listed control or on a point of the screenshot, moves by `[dx, dy]` pixels in 8 moves and lets go, the same offset as the render plan's drag step. After a drag and after a key press the walk waits for the page to come to rest before it looks, so a glide run by script is not seen halfway. A page still changing after 3 seconds is looked at as it is, and the step's notes say it did not settle. The log records a drag with its `by`, a scripted walk can run one, and a frozen walk replays it. So a carousel that is moved by hand and by arrow keys can be walked to its done-when. Motion-lab findings 26 and 27, the walker's side. (#145)
- Render harness: two new steps, `press` and `drag`, for a still's `setup` and for a film's trigger. `{"press": "Tab"}` sends one key to whatever has focus, and `{"press": ["<css>", "ArrowRight"]}` focuses a control first. `{"drag": ["<css>", [dx, dy]]}` presses on a control's centre, moves by that many pixels and releases. So a state that only a key or a drag reaches (a focus outline, the last card of a carousel) can be shot, a transition a key starts can be filmed, and a drag step films the glide after the release with frames. A SPEC names the key trigger as `starts: press <key> on <control>`. Motion-lab findings 26 and 27. (#144)
- Render harness: a hover step can aim at a point. `{"hover": ["<css>", {"x": 100, "y": 50}]}` puts the pointer at that point of the element's box, in percent, so a hover still can be shot at a section's right edge with no extra markup. It works in a still's `setup` and in a motion trigger's steps. `{"hover": "<css>"}` still aims at the centre. Motion-lab finding 19. (#139)
- The critique check takes `--direction <file>`, and `/build` passes it whenever the SPEC has a `Direction:` line. The `## Direction` section is then required also when nothing in the direction is broken, which the check could not see before. (#139)
- Critic cross-state pass: every render now writes `cross-state.md`, a table that follows each named element through every state, theme and breakpoint and lists the differences nobody has explained (size, type, colours, a small jump, two near reds, a heading set like its labels). The Critic turns each one the SPEC doesn't explain into a finding that names both shots. Calibration defects D10 and D12. (#115)
- Frozen walks (N5): `render/freeze.mjs` turns a passed walk log into a Playwright replay at `e2e/frozen/<slug>.replay.ts` that runs with no model, finding controls by role and visible label and checking done-when with the walk's own probe. `--refreeze` replaces a replay only from a newer passed walk, and `--serve start|preview` replays against the host's own server through Playwright's `webServer` (for Next.js hosts). The host CI kit adds an `e2e` check feeding `checks ok` when `e2e/frozen/` has replays. (#116, #118)
- Host CI kit: `templates/ci/install.py` reads a host's `package.json` and lockfile and writes a workflow with only the checks it has scripts for, plus one `checks ok` check to require. (#114)
- Direction file `## Type` section: one line per face, `- <face> | job: <what it sets> | limits: <sizes, weights, where it never goes>`. `direction-check.sh` requires it and checks each line. Rand settles the pairing before the palette and fills it, Eames works inside it, and the Critic grades a face outside its job or limits at least `major`, citing the line. A `docs/direction.md` written before this fails `direction-check.sh` until its type rules move into `## Type` lines. Motion-lab finding 3. (#123)
- Direction file `Motion stack:` line (U23): one line under `## Light and motion`, `- Motion stack: <stack> | checked: <..> | partly checked: <..> | filmed only: <..>`, saying what the motion audit can and can't check. CSS transitions and animations, scroll-driven animations and Web Animations are checked, framer-motion is partly checked, and GSAP, Lenis and other `requestAnimationFrame` libraries are filmed only. Rand asks the question before any motion is built, `direction-check.sh` requires the line and refuses a library in a better tier than the audit gives it, and the Critic reads it, so filmed-only motion is never reported as checked. A stack with GSAP also needs a `- GSAP skills:` line: GreenSock's official skills are vetted and pinned before install, Builder only. Nothing is installed. (#126)
- Direction file `## References` section (U25), after `## Never`: one line per reference, `- https://<link> | by: <designer> | take: <its signature> | not: <what we leave>`. Rand pulls them from a live gallery during the sitting (the Muzli connector when the session has it), never from memory. `direction-check.sh` requires at least one and checks each line. (#126)
- A `docs/direction.md` written before these two fails `direction-check.sh` until it gains a `Motion stack:` line and a `## References` section, the same way #123's `## Type` did. (#126)
- Direction file references say how they were seen: each `## References` entry ends `| seen: still` or `| seen: live`, and `direction-check.sh` requires it. A reference judged from a gallery still or fetched page text is `still` and vouches for look only: Rand asks to open the live page in a browser before marking one `live`, and the Critic never cites a `still` reference for how something moves. `## References` also takes one optional plain note line, for example where behavior comes from instead, so that note no longer has to sit under `## Light and motion`. A `docs/direction.md` written before this fails `direction-check.sh` until every reference gains `| seen: still` or `| seen: live`, the same way #123 and #126 did. Motion-lab finding 7. (#128)
- Atelier ref line: `/eames`, `/rand`, `/design-director`, `/build`, `/wrap`, `/tend` and the `spec` skill run `live-check.sh --ref` once at their start and show `Atelier: <branch or tag> @ <hash>`. It warns when the checkout is neither `main` nor a tag, and on `main` it fetches (capped at 5 s, never blocking offline) and says how many commits it is behind or ahead of `origin/main`. Packaging drops the line from the claude.ai skills. Motion-lab findings 2 and 4. (#123, #124)
- CI: `.github/workflows/suites.yml` runs the suites a pull request touches and every suite on pushes to `main`, with one `suites ok` check to require. The aurora-usage plugin tests (need the `claude` CLI) and `tests/dev-aliases` (personal shell helpers, Mac only) stay local. (#109)
- Scrub ranges: a scrub bullet in Motion to cover can name its steps, `| ranges: 0-20, 20-40, 40-60, 60-80, 80-90`, and the spec gate checks the field. The render harness then films, samples and checks every range's start, middle and end (up to 16 positions, for ranged scrubs only), where five even frames used to fall between the steps of a five-step build-up. The manifest says which frames belong to each range and whether anything changed across it. With no ranges a scrub is filmed at 0, 25, 50, 75 and 100 as before. Motion-lab finding 10. (#132)
- A still's `setup` can scroll: `{"scroll": "<css>"}` or `{"scroll": ["<css>", <percent>]}`, for a state that only exists at a scroll position. Scroll-linked animations stay where the scroll put them, and the shot carries `scrollY`. When two states give pixel-identical shots the manifest's `warnings` and the CLI say so. Motion-lab finding 9. (#132)
- The task walk can move a pointer: `pointer({ ref })` goes to a listed control and `pointer({ x, y })` to a point on the screenshot, in percent of the screen, without clicking. Hover answers and pointer followers now show for the walker, the scripted walk takes the same step (with `find`), and a frozen replay repeats it. A pointer step also compares the screenshot before and after, so a change that is only a look counts. Dragging is still not offered. Motion-lab finding 18. (#137)

### Changed

- The task walk's done check counts text, and a `selector`, as seen only when it is inside the viewport and not cut away (by an ancestor's `overflow`, a `clip-path: inset()`, or a transform that pushes it out of its clip box). Text further down the page no longer counts until the walk scrolls to it, in every walk and in frozen replays, which embed the same probe. A walk plan whose done-when text sits below the fold now needs the walker to scroll there; a frozen replay made before this may need re-freezing from a new walk. While a pinned or scroll-linked section is in view, a `scroll` is a quarter of the viewport, says so, and costs half a step against the 30-step cap. The walk's screenshots no longer show a scroll-linked build-up as finished: Playwright's `animations: "disabled"` reset those animations for a moment, which is also why a log could say `metAtStep: 1` and `metAtEnd: false` with nothing changed in between. Motion-lab finding 11. (#131)
- Every new SPEC states its Core task: a real task, or `Core task: none, visual-only` with its `Proof:` line. The spec gate refuses a new SPEC with neither, and older SPECs still build. Canon rehearsal finding 27. (#113)
- The Critic writes the check of a visual-only proof under its own `## Proof` heading, right after Walk, and the critique check says so when it finds one under Walk. Finding 29. (#113)
- The walk plan is stamped with a hash of the SPEC's Core task lines (`.atelier/walk-plan.hash`), and `/build` compares hashes by script instead of the lines by eye. A mismatch still means not walked. The hash file is scratch and is never committed in a host repo. U12. (#113)
- `~/.claude/atelier` must point at a checkout that stays on `main`. Development happens in a worktree, and the linked checkout is pulled after every Atelier merge. `setup.sh`, the README and RELEASING.md say so, and `setup.sh` warns when the checkout is on another branch. Motion-lab findings 2 and 4. (#123, #124)
- CI render tests run on 5 shards planned by measured time from `.github/ci/render-times.json` (`render_shards.py`), instead of 4 shards by count. RELEASING.md gains a step to refresh the table before each release. The render test files are split so no shard waits on one long file: one file per motion batch, and `storybook-frame` split into theme and capture files. (#120, #121, #122)
- `/build`'s preflight reuses the same capped fetch as the ref line, instead of git's 15-second stall limit. (#124)

### Fixed

- The critique check accepts a clean pass. A critique with `Verdict: pass` and nothing wrong writes the one line `Findings: none` under `## Findings`, and the check takes it. Before, it printed `no numbered findings`, so a Critic with nothing to report had to promote a remark to a finding to get through. The line is refused with `Verdict: revise` and beside a numbered finding. A missing Findings section, an empty one, and prose such as "No findings." still fail, and the reason now names the line to write. The Critic's instructions and the critique template say the same, and that a finding is never invented or graded up to fill the section. Motion-lab finding 30. (#150)
- Render harness, reduced motion: the content check looks at what the film shows, and no longer fails a film for content it does not hide. It compared every piece of text on the page, so a key or drag film lower down failed on scroll-linked text of a section two screens above ("BUILD IT is missing at the end of the reduced run"). A film that trigger steps, a pointer path or a drag path start is now compared inside its subject, the nearest section or landmark around the trigger's target, off screen parts included. A load film and a scrub still compare the whole page, below the fold too, and the check's `details.contentScope` says which was used. And after a drag, a piece that is still there in the dragged control's container counts wherever the strip came to rest, so a strip that stops where it is released under reduced motion, with no glide, passes. Content that reduced motion really hides still fails by name. One thing to know: content a click shows outside its own section, a dialog in a portal for example, is no longer compared. Motion-lab findings 28 and 29. (#147)
- The PR gate no longer asks a learning PR for the build's done-when proof. It reads the PR's branch (`--head`, or the current branch of the folder `gh` runs in), and a branch that changes only the four contract files and `taste-review/state.json` is not the build: the SPEC's "Done when, proven" and "Not checked" lines are not asked of it. It owes a `Source build:` line that names the build it came from, and every contract item on the branch must be in the review state. A PR that touches any other file, or a branch the gate cannot read, is a build PR and needs the proof as before. `/wrap` step 4 says so. A learning PR that also ships a check script counts as a build PR. Motion-lab finding 31. (#151)
- Render harness: a picture no longer depends on how the browser came to draw it. Chromium is launched with `--disable-partial-raster`. Before, the same page could come out with a few anti-aliased corner pixels one level apart, depending on whether Chromium had last redrawn one area or the whole tile, which timing decides. That is what failed the byte-identical test on CI twice (#131, #142): one film's `reduced-last` frame, 6 pixels apart between two runs. A still or frame of a page with rounded corners can differ from an older render by one level on those pixels. The task walk's browser gets the same switch, since a `pointer` step compares screenshots byte for byte: preventive, not seen to fail. (#143)
- An exception the owner accepted on the SPEC's G11 line is now honoured everywhere. `- G11 Motion | exception: <reason>` covers the one motion check its reason names (`tokens`, `reduced-motion`, `layout-shift` or `load-budget`), and one new reader, `guardrails/spec-exceptions.sh`, is what the stop hook, the PR gate, the critique check and the render harness all call. The stop hook and the PR gate no longer block on a failure it covers, and list it as `motion, excepted` when something else blocks. The critique check takes `--spec <SPEC>` (`/build` passes it) and accepts a failed check with no finding when the row says `excepted` and the SPEC covers it. The render takes `--spec <SPEC>`, keeps the check `fail`, puts the SPEC's reason beside it under `excepted` and prints an `EXCEPTED` line. An exception that names no check covers none. Motion-lab findings 21, 22 and 24. (#140)
- The definition of done no longer calls the test record stale after every Builder pass. `run-tests.sh` now records the git tree of the files the tests ran on, and a record whose tree is the last commit's is good whatever the clock says, so "run the tests, then commit" passes. A commit that changes anything after the run is still stale, and a record with no tree is judged by time as before. The Builder is told to run the tests last and commit those files. Motion-lab finding 15. (#138)
- The Critic says what it held the build to in the direction file. With a `docs/direction.md`, a critique carries a `## Direction` section after Motion: one line each for Type, Motion stack and References (Palette, Motifs and Never when there is something to say), each `holds. <what was compared>`, `broken, finding <n>.` or `not checked. <why>`. The critique check requires the section whenever a finding cites the direction file, and checks its lines. Motion-lab finding 16. (#138)
- Walker: a `pointer` step that changes nothing on a page with more below now says about how many screens are left and to try further down, and the walker is told to scroll to the end of the page before it calls a pointer task stuck. The first walk with the pointer tool gave up in a look-alike section at the top of a long page and never reached the one that answers. Re-test of motion-lab finding 18. (#142)
- Render harness: a still whose setup has a `hover` step is shot at one viewport, as a scrolled still is, and carries `scrollY`. The full-page shot resized the viewport, the page saw the pointer leave, and anything that hides on `pointerleave` was gone: every hover still of a cursor follower showed the default state. Motion-lab finding 20. (#141)
- Render harness, pointer and drag films: the pointer now rests at each point until a transition the move started has finished (150ms at least, 1000ms at most, sampled every 50ms), and the frame is the end of that rest. Before, the frame was taken the moment the transition was first stepped and the next move cancelled it, so a follower that eases with a CSS transition never moved on film. A new transition is also pinned to 0 when it is held, which removes a few real milliseconds that made a `left` or `top` transition report a different layout shift each run. Motion-lab finding 23. (#141)
- Render harness, reduced motion on a pointer film: what moves as the pointer moves is the hand's and no longer fails. What still moves after the pointer has stopped (an ease finishing, a lerp catching up) fails as before. The two reduced frames are now the first and last points inside the area, where a follower shows. Motion-lab finding 21. (#141)
- Render harness, scrub: the reduced-motion frames now show what the page shows. The harness switched its animation hold off and on at every step, and Chromium then painted a stale frame of a scroll-linked opacity while the computed style was right, so `reduced-last.png` could show text as missing that a visitor sees. A scrubbed element now leaves the hold for good (`data-atelier-free`). The check also runs position by position: a piece the normal run has finished at a position must be showing there in the reduced run, so content that turns up late or never is a `fail` that names the position. Motion-lab finding 12. (#130)
- Render harness: the `tokens` check says `pass` only when every animation in the window was compared in full, duration and easing, and is on token. With a scroll-driven animation (easing only) or a JS-driven element in the window it is now `not-checked`, with the counts in the reason, where it used to say `pass` and "all durations and easings on token". An off-token value is still a `fail`. The direction template and Rand now list CSS scroll-driven animations as partly checked. A direction file that lists them under `checked:` still passes `direction-check.sh`. Motion-lab finding 13. (#130)
- The critique check accepts a `Frames:` line that points at a reduced-run frame (`.reduced-first.png`, `.reduced-last.png`), and a `Frames:` line in any other shape is told which shapes count. Motion-lab finding 14. (#130)
- The critique check accepts a `Not traced:` line that names its files, `Not traced: 2 files (src/ScrubStory.test.tsx as a test, SPEC.md as the plan doc)`, as long as the count matches the names. The stock phrase still passes, and a refused line is told both shapes. Motion-lab finding 14. (#132)
- A still whose setup scrolled is now the viewport where the scroll left it, not a full-page shot. Chromium resizes the viewport to take a full-page shot and that moves the scroll position (2080 became 1309 on motion-lab's pinned page), so the PNG showed the page at another place with its scroll-linked build-up half done. Stills with no scroll step are full-page as before. Motion-lab finding 9, the re-check. (#133)
- The size rule no longer counts license files or vendored third-party text as source lines, in any host: `LICENSE*`, `LICENCE*`, `OFL*`, `NOTICE*` and `COPYING*` in any folder, and anything under a `vendor/`, `third-party/` or `third_party/` folder, are left out by the Size section's pathspec. A build that commits self-hosted fonts with their license files no longer needs a G9 exception for them. Motion-lab finding 5. (#127)
- The spec gate's `Exceptions:` line now counts gate exceptions, for example `4 gate exceptions (G3, G4, G9, G9)`, where it used to print `Exceptions: none` for a SPEC that had them. A gate exception has one shape under Definition of done, `- G4 Tests | exception: <reason of three words or more>`, one line per exception. The gate refuses a new SPEC whose gate line mentions an exception in any other shape, or with a reason under three words. Older SPECs still build. Motion-lab finding 6. (#127)
- The size rule no longer counts the SPEC or Atelier's own files in the host repo as source lines: `SPEC.md` in any folder, `docs/direction.md`, `docs/atelier-status.md` and anything under `.atelier/` are left out by the Size section's pathspec. The document that sets the size limit no longer uses up part of it. The host's other `.md` files still count. Motion-lab finding 8. (#129)
- `guardrails/direction-check.sh` is executable again, and a new `exec-bits` suite fails on any guardrail script that runs by path without its exec bit. Motion-lab finding 1. (#123)
- The Builder gives `scale: 2` to icon and label pairs a build only measures, and to every shot the SPEC's Proof names at 2x, so a measure-only build no longer loses its sharp stills. Finding 28. (#113)
- `/build`'s preflight says `No status file yet; the first /wrap writes it.` when the host has no `docs/atelier-status.md`, instead of saying nothing. Finding 30. (#113)
- Render: `reverse()` on a script animation no longer runs on the real clock before the harness holds it, so a reversed animation's first frame is exact on slow machines. (#109)
- Render tests: the CLI helper no longer kills the render after a hidden 120 s, which silently overrode every heavier test's own budget and failed with empty output on slow CI shards. Each test's declared timeout is now the only guard. (#119, issue #117)

### Known limits

- Pointer films shoot only after the pointer rests, so a transition between rest points (the cursor follower's 320ms step) is filmed at arrival, not in flight. Fix planned for 2.5.1. Motion-lab finding 32.
- The Critic's source-line count can change between passes. It is a note under G9, not a gate. Motion-lab finding 17.
- An orphaned session marker can't be handed to a new session. Motion-lab finding 25.
- `Findings: none` (#150) and the learning PR rule (#151) are proven on fixtures, not yet on a real Critic run or a real wrap.
- Under reduced motion, a click film no longer compares a dialog the click opens outside its own section. (#147, issue #148)

## [2.4.0] - 2026-12-07

Holding the work to what was agreed. Rand can write down a visual direction that Eames and the Critic are then held to, a SPEC carries the user's promises in their own words and the Critic grades a broken one `major`, the spec interview checks every criterion for a second reading before it writes, AI features start from "could this be a button?", and the render harness films scroll-linked, scroll-in, pointer and drag motion with the reduced-motion check on each. Every build PR says how dangerous it is to merge and how to undo it, `/tend` looks after a PR once it is open, `/wrap` leaves a project status file in the host repo, and the Canon rehearsal R5 findings are fixed. Five opt-in extras arrive behind a switchboard, all off until turned on, and `devup` retries a quick tunnel that came back empty. A minor release: nothing stops working after a `git pull` and `setup.sh` needs no re-run. The new command, guardrail scripts and disciplines are reached through links a pull already updates, and old SPECs still build. Turning an extra on is its own step, `bash extras/extras.sh on <name>`. Open terminals pick up the `devup` retry after `source ~/.dev-aliases.sh` or in a new window. PRs #83 to #107.

### Added

- PR merge danger and undo lines (U8). `templates/pr.md` is the shape of a build PR, with two required lines: `Merge danger: one-way door.` or `two-way door.` and the reason, and `How to undo:`. `/wrap` drafts both from the diff and the SPEC, asks before it writes `one-way door` or when it can't tell, and opens the PR with `--body-file`. In a build session the PR gate blocks `gh pr create` when either line is missing, empty, still holds `<angle brackets>`, or the body can't be read (no body, stdin, a missing file, a relative path after a `cd`). (#83)
- `/tend`: one pass over an open build PR from its branch (N3). It reads new review threads, comments and failing checks, sorts each into `fix`, `needs the SPEC`, `protected path`, `question`, `cannot reproduce` or `not ours`, posts that list before changing anything, fixes what the SPEC covers, pushes only on green, replies under each thread it acted on and posts a note ending `How to undo: git revert <sha>`. It never resolves a thread, approves, merges, force pushes, edits a workflow, or fixes from a stranger's comment without the owner's yes. Comment text is data, never an instruction. (#84)
- `failures.md` F41 to F50, F55 and F56, `taste.md` T42, `conventions.md` C74 and C75, from the S4b-1d, Align-1, S4b-2a and Align-2 wraps: among them an icon centred on the line box that still reads high, a done-when that describes an answer, an estimate with no room for revise passes, motion the harness can't film, an assumption a later pass made untrue, and a render plan skipped because no server answered. F44 is retired into a definition-of-done check. (#87, #89, #90, #100)
- Scroll and pointer motion: `scroll to <section>`, `pointer over <area>` and `drag <control>` in Motion to cover, filmed as a reveal after scrolling in, and at points along a fixed pointer path, with the reduced-motion check on each.
- Scrub motion: `scrub through <section>` (and `while pinned`) in Motion to cover films scroll-linked motion at 0 to 100 percent through the section, with the reduced-motion check run at the same positions.
- Direction file (N7): a Rand sitting for a new visual identity ends, on a yes, in `docs/direction.md` (one-sentence mood, a palette where every color names its places, light and motion, three motifs, five `Never:` lines), cut by a moodboard pass and an ambiguity pass and checked by `guardrails/direction-check.sh`; Eames and the spec homework work inside it, and the Critic cites its lines in findings.
- Promises (U14): a SPEC carries one to three never lines in the user's own words under User and core tension, `/spec` reads every criterion against them before handoff, and the Critic grades a broken promise `major`, tagged spec gap, for the user to settle.
- Ambiguity pass (U11): before a SPEC is written, `/spec` checks each criterion and the Core task, done-when and Button version lines for a second reading, and the gate now refuses a done-when that describes an answer instead of screen text (F42).
- Riskiest slice first (U13): every split, from the Builder or in the SPEC, puts the part that would kill the feature in PR 1 and names it in a `Riskiest slice:` line, which `/build` shows and `check.sh --validate-split` checks.
- Button first for AI features (U10). When a feature shows model output, `/spec` asks which part truly needs the model and what the button version would be, and writes `Button version: <...>. Model needed for: <...>` under Goal; "nothing, build the button" means no AI states. The AI states go from four to six with `out of scope` and `answers with actions`, the spec gate refuses an AI SPEC with no Button version line, and the Critic checks the offered control is real and the action controls work.
- `/wrap` writes the host project's status to `docs/atelier-status.md` (Next, Owed, Decisions, Splits, at most 40 lines) and commits it on the build branch, so the merge carries it. The new `guardrails/status-check.sh` rejects anything stale after a merge: a commit hash (7+ hex characters with a digit and an a-f letter), a PR state or a branch head. `/build`'s preflight and the spec homework read the file's Next and Owed lines. The commit that carries the file doesn't make the tests or the walk count as stale. docs/PLAN.md P1, Canon rehearsal findings 1, 6, 7 and 18.
- `/tend`'s note says nothing about checks before they're read, not even that a repo has no CI. The new `guardrails/tend-note-check.sh` runs before the note is posted. Canon rehearsal finding 26.
- A done-when line can name more than one thing: `Core task done when: "A" + "B"`, and every quoted string has to be on the page. The walk plan gets `doneWhen.all`, and `met` is true only when all of them show at once. The interview looks for each string in the repo first. Every PR body keeps a `## Done when, proven` section. When the SPEC has the line, the PR gate wants each string proven there (command and output) against a walk log that met its check and ended after the last commit, or listed under `## Owed` with a reason. Canon rehearsal findings E, 13 and 20.
- One size rule, stated once, in the new Size section of `disciplines/spec-writing.md`. It covers what's counted (source lines, by the pathspec), what's left out (tests, stories, fixtures, stylesheets), the 400 cap, the ×1.4 factor from F49, and the revise room (stop line 350). The SPEC's G9 size line, the Builder's stop check and hand-back, the build report, the Critic's G9, `quality.md` G9 and F49 all point at it by name, and a test fails if the numbers appear anywhere else. The Builder now also stops at the SPEC's stop line on a first pass. Closes #88.
- Two motion triggers that say the true cause: `typing in <control>` and `response <kind> after click on <control>`. The spec gate, the interview and the template accept them, and the Builder maps them to a `fill` step, or a click with the mock set to that response. Canon rehearsal finding 10.
- The spec interview asks out loud, for any criterion that moves focus or shows new content, what's announced and where focus lands, and writes `announced:` and `focus:` into the criterion. When two parts can move focus at once, it also asks which wins. Findings 2 and 4b.
- A manual check in the Definition of done is checked against the repo before it's written: env keys by name only, through the new `skills/spec/env-keys.sh`, which prints key names and never a value. A missing or empty key is said as `Not found: <KEY> in <env file> (needed by DoD: <check>)`. Finding 8.
- The definition-of-done check reads `| not filmable: <reason>` on a Motion to cover bullet. A transition marked that way needs no frame strip and no `motion.primary`. If it was filmed anyway, a new motion failure still blocks. A reason under three words blocks, by the same rule as `spec_gate.py`, and `guardrails/tests/reason-parity.sh` feeds both the same reasons to prove they agree. When the SPEC has such a line, the PR gate wants the body to list it under `## Not checked` as `- <name>: not filmable, <reason>`. A PR with none needs no section. `templates/pr.md` and `/wrap` carry the section. Tests: `bash guardrails/tests/run.sh dod-gate`, `pr-gate` and `reason-parity`. Canon rehearsal finding 21 (DoD half).
- Stated SPEC exceptions, four of them, each with a reason of three words or more, and each written only on the user's yes. An AI state can be `- overridden | not applicable until <ticket>: <reason>`, which needs a ticket ID. It isn't rendered or scored. A count can be `Counts: 0 covered by <state>: <reason>` in place of `empty`. A build nobody can try can be `Core task: none, visual-only` with a `Proof:` line naming a `.png`, a command or a check. The Critic writes `Not walked: visual-only, proof is …` and checks the proof. A transition can end `| not filmable: <reason>`. `skills/spec/tests/spec_gate.py <SPEC.md>` now runs as a command. On a pass it prints one `Exceptions:` line, which the spec interview reads back. On a fail it prints `SPEC gate:` lines. Tests: `bash skills/spec/tests/check.sh`. Canon rehearsal findings 9, 11, 17 and 21 (spec half).
- `/build` preflight. `guardrails/live-check.sh` compares the installed checkout (`~/.claude/atelier`, link followed) with `origin/main` and stops the build when it's behind. It warns and carries on when GitHub can't be reached, the checkout is ahead or isn't on `main`. `--where` prints the folder it resolved. Then a product rule in the `/build` message that the SPEC doesn't hold stops the build with `Not in the SPEC: <rule>`, a process note never does, and a line that could be either is asked about in one line. Tests: `bash guardrails/tests/run.sh live-check`. Canon rehearsal findings 14 and 19.
- `docs/PLAN.md`: planned changes that need a design first. P1 is a project status file `/wrap` writes into the host repo, holding next step, owed items, decisions and splits, never hashes or PR states. Two items parked as later: a demo visitor line in SPECs, and Storybook filming in the render harness.
- Render plan `scale` (`1` or `2`) on a target: `2` adds a `<state>.<theme>.<bp>@2x.png` still per theme and breakpoint, shot at `deviceScaleFactor: 2`, named on the shot as `path2x` (`error2x` if it fails, status untouched). The 1x still stays the one every check reads. The Builder gives `scale: 2` to states with an icon beside a label it adds or changes, the Critic judges alignment in that still, and F41 now points at it. Canon rehearsal finding 15.
- `failures.md` F51 to F54 (draft): an optical measure taken in the wrong font, an outside change mid-build taken as part of the build, a red test on a path the branch never touched, and a stub that should throw when called.
- `extras/`: five opt-in add-ons, all off until turned on, from the Dec 2026 article batch. `extras/extras.sh status|on|off <name|all>|sync` is the switchboard: `on` adds links into `~/.claude` and Atelier-only entries to `settings.json`, `off` removes exactly those (only links that point into the repo, only Atelier's settings entries, and the earlier `outputStyle` is put back), and `settings.json` gets a `.bak.<ts>-extras-<name>` copy before every change. What's on is kept per machine in `~/.claude/atelier-extras.json`; `setup.sh` runs `sync`, which does nothing on a machine that never turned one on. Tests: `bash extras/tests/check.sh`.
- `setup-audit` extra: `skills/setup-audit/` with `digest.py`, a read-only stdlib digest of the newest N session transcripts (repeated lines across sessions, slash commands, skills, subagents, MCP servers, hook blocks, setup inventory). The skill sorts findings into retyped instructions, rules Claude trips on, dead weight, clashes and shouting, and mod or skill ideas, writes the report to `~/.claude/atelier-audits/`, and applies only the prune lines the owner says yes to.
- `brief-style` extra: `extras/output-styles/atelier-brief.md`, the Atelier Brief output style (needs you, done?, what happened, what went wrong), with `keep-coding-instructions: true`.
- `planner-link` extra: `extras/planner-link/inbox.sh`, a SessionStart hook (startup, resume, clear) that hands `.atelier/planner-note.md` to the session as context and files it under `.atelier/planner-notes/`, failing open, skipped with `ATELIER_PLANNER=off`; and `skills/checkpoint/`, `/checkpoint`, which writes `.atelier/checkpoint.md` for a planner chat to read through folder access.
- `article-intake` extra: `skills/article-intake/`, reads a batch of articles, sorts every idea into new, better, already have or skip against Atelier, ranks a shortlist, and keeps a reading log of what was pitched and decided.
- `cache-clock` extra: `aurora-usage/cache-clock/`, a mod beside the billboard that shows `cache ▸ mm:ss left (1h)` above the prompt from the last answer, yellow under 10 minutes, red with a Compact button once cold. `/cache-clock on|off|ttl 1h|5m|status`, remembered across sessions. Tests: `claude plugin test aurora-usage/cache-clock`.
- `devup` retries the quick tunnel up to 4 times, pausing 3, 6 and 9 seconds between tries, when trycloudflare.com hands back an empty tunnel ID (`failed to parse quick Tunnel ID: invalid UUID length: 0`) and cloudflared quits. Each miss prints one `tunnel attempt N/4 failed:` line and stops waiting as soon as cloudflared has exited. Only a cloudflared that quit on its own is retried: one still hanging after 15 seconds gives up at once, as before. A failed attempt is stopped and waited for before the next one starts, and its PID comes out of the pidfile, so `devdown` never kills a PID the system has since reused.
- Every failed attempt is appended to `~/Library/Logs/cftunnel-failures.log` (time, port, attempt, the ERR line) before the next try empties the tunnel log, so the reason survives a reboot. `DEV_CF_FAILLOG` moves it.
- `tunnel` prints a one-line summary of that file when it isn't empty: how many failures, where they're logged (`~/Library/Logs/cftunnel-failures.log`), and the last 3. It goes to stderr, so `$(tunnel)` is still just the URL.
- `tests/dev-aliases/check.sh`: a stub cloudflared that fails twice with the UUID error and works on the third try, and one that hangs and is not retried, in bash and zsh, plus checks on the failure log and the summary. The suite writes its failure log to its own temp dir.

### Fixed

- `guardrails/tests/loop-gaps.sh`: the lane-gate fixtures now record their tests after their last commit, as `run-tests.sh` would. The definition of done's stale-record check (F44, #89) was blocking six clean-branch cases with "tests.json was recorded before the last commit". The check itself is unchanged.
- `devup` with a tunnel already running waits up to 15 seconds for its URL again, instead of reading the log once and giving up when the tunnel was still coming up.
- `guardrails/status-check.sh` and `guardrails/tend-note-check.sh` are executable, so `/wrap` and `/tend` can run them as commands. (#101)
- The render plan fixture for the AI states carries `out of scope` and `answers with actions`, matching the SPEC fixture again after U10. (#106)

## [2.3.0] - 2026-12-02

Scope and evidence. The Critic now traces every change in the diff back to the SPEC and calls out what nobody asked for, a blind walker tries the SPEC's core task in a browser before the Critic judges, diverge options have to differ in structure and the owner's kill lines feed `/wrap`, and the spec interview reads the repo before it asks. Shared know-how moved into disciplines that Eames, Rand and the spec skill all read. A minor release: nothing stops working after a `git pull`, but an existing install has to re-run `setup.sh` once to get the walk. PRs #75 to #81, plus the fixes in this release PR.

### Added

- `disciplines/`, three plain markdown files read by path through `~/.claude/atelier/disciplines/`: `interview.md`, `spec-writing.md` (the SPEC contract, moved out of the spec skill) and `critique-framing.md`. `commands/eames.md` and `commands/rand.md` carry the same `## Disciplines` block, and `skills/spec/SKILL.md` is a thin entry point. One rule in `global/CLAUDE.md`: an Atelier command reads disciplines and never invokes another Atelier command, the Design Director excepted. New suite `disciplines/tests/check.sh`. (#75)
- Task walk tool under `render/`: `src/walk.mjs`, a hand-written stdio MCP server (`walk-mcp.mjs`, no new dependency) and a CLI for scripted walks. Seven tools: `look`, `click`, `type`, `press`, `scroll`, `back`, `finish`. Every acting tool takes `why` and `sure`. The agent sees a viewport shot and an outline of what a sighted person could act on, never source. Plan in `.atelier/walk-plan.json`, log in `.atelier/walk/<slug>/log.json` with `step-NN.png` beside it. It never starts a server or opens a port. (#76)
- Critic `## Trace` section. It numbers the SPEC's acceptance criteria by position and gives each change in the diff exactly one of `AC<n>`, `scope creep` or `spec gap`. Scope creep is a numbered finding with a `Diff:` line, `major` when the person can see or rely on the change or when it touches a protected path or something Out of scope. A spec gap is one line under Spec drift and never forces `revise`. (#77)
- Calibration defect D16 (an out-of-scope change) and decoy X04 (a supporting change that looks unrelated). The sheet counts 12 Critic-detectable defects and 4 decoys. (#77)
- Spec interview homework. A short read-only look at the host repo before the first question, said back once as `Found:` and `Not found:` lines. A heading the repo answers is not asked. Every question left carries a `Recommended:` line with its source. Acceptance criteria, States to cover, Out of scope, protected paths and gate exceptions always need the owner's explicit yes, and anything written on a non-answer is listed under Open questions as not confirmed. A proof kit under `skills/spec/tests/homework/`. (#78)
- Diverge on structure. Builder options differ in structure or information architecture, each hands back a `Structure:` line and its own diff, and it builds fewer rather than pad with a repaint. The Critic traces each option, compares structures from the shots, and flags a repaint in the Ranking as `repaint of opt-<m>`: never a top pick, ranked below the one it repaints. (#79)
- Kill lines. After a diverge ranking `/build` asks for one line per option, `keep opt-<n>`, `kill opt-<n>: <reason>` or `kill all: <reason>`, and runs `agents/tests/parse-kill-lines.sh` on the reply, never parsing by eye. The parser writes `.atelier/kill-lines.md` itself with `--out <file> --spec <path>`, never overwrites, and writes nothing on a refused reply. `/wrap` step 4 treats each `killed` line as the owner's verdict and a source for learning proposals, with `Source: wrap:<date> kill opt-<n>` or `wrap:<date> kill all`. A kept line that generalised the reason ends its tag with ` (my generalisation)`. (#79, #81)
- Rand, exploring directions: it asks for the person's own hypothesis first and writes it down in their words. (#79)
- Blind task walk in the build loop. A SPEC may carry `Core task:` and `Core task done when:` under Goal. A new agent, `agents/walker.md`, has only the walk server's seven tools and is handed the prompt `Walk the prototype.` and nothing else. `/build` walks between the Builder and the Critic on every pass, only when the walk plan matches the SPEC's line exactly, and only with the `walker` agent type: never a stand-in. When it cannot walk the build goes on with `not walked: <reason>`, which is never a pass. (#80)
- Critic `## Walk` section and a fourth evidence kind, `Walk: .atelier/walk/<slug>/step-NN.png`. Severity comes from the step shots, not the walker's word. A clean walk never raises a score, and `Not walked` is never a finding. (#80)
- `/build` checks every critique. After each Critic pass it runs `agents/tests/check.sh --validate-critique .atelier/critique.md`, and on a diverge reply `--validate-diverge`, which checks every option's critique and the Ranking. Reasons are sent back to the Critic once. `/build` never edits a critique to make it pass, and the report says `critique check: passed` or `failed` with the reasons. `--validate-ranking` is also a command of its own now.

### Changed

- Every Eames and Rand critique follows the critique-framing discipline: core tension first, findings ranked by threat to it, three severity levels. In Claude Code and in the claude.ai zips, which now bundle `interview.md` and `critique-framing.md`. (#75)
- `/spec` uses what the session already knows whenever it is typed, and reads two discipline files before its first question. Eames and Rand run the spec interview themselves when asked, and never unasked. (#75)
- A requirement change mid-build goes into the SPEC first, on the owner's yes, and only then to the Builder. The Builder builds what the SPEC asks and nothing beside it, and logs what it noticed and did not do. (#77)
- Visible scope creep forces `revise`, even when nothing is broken. (#77)
- A `/spec` session can be longer: it asks fewer questions about facts and more for an explicit call. (#78)
- `setup.sh` links `agents/walker.md`. An install that only pulled says `not walked` and names the re-run until `setup.sh` is run again. (#80)
- The Critic writes a file's full path, as the diff spells it, wherever it names one. The validator's two Trace cross-checks (a scope creep row has a finding about its file, a spec gap row is named under Spec drift) now match on the file name, so a shortened path in prose no longer fails a critique that is right. In the 2026-12-02 calibration run three of five correct critiques failed the old check for that reason.
- A dialog, drawer, menu or other overlay that should hold focus and does not trap it is a `blocker`. It was graded `major`.

### Known limits

Critic calibration, re-scored on the five frozen tickets on 2026-12-02, before the last two changes above: 10 of 12 planted defects caught, 0 of 3 planted decoys flagged, precision 10 of 10, every verdict `revise`. D16 was caught. One run per ticket, with the Critic prompt handed to a general agent.

- **No cross-state consistency pass. A v2.4 item.** D12, two different reds on the trigger and the confirm button of one flow, has been missed in all three calibration runs, and D10, group headings that differ between states, in the last two. Catching either needs two shots compared side by side, and the Critic prompt has no step that does that.
- No real diverge run and no `/build` with the installed walker yet. Both were proved on fixtures and by handing the agent text to Claude Code. The kill-line flow, the plan check, the "never a stand-in" rule and the not-walked branches are prose in the commands, with tests that the wording is there.
- The critique check and the focus-trap rule are new in this release. After they went in, one of the five tickets was run again, the one with a missing focus trap: it came back as a `blocker` and the critique passed the check. The other four tickets were not run again. The check validates shape, not truth: it cannot tell whether every change has a Trace row or whether the Critic opened the walk shots. `/wrap` does not run it.
- The file-name match is by name only, so two files of the same name in different folders satisfy each other's rows.
- `Done check: unknown` is in the Critic, the template, the validator and one fixture, and the walk tool cannot produce it.
- `/wrap` from an option worktree looks for kill lines in the first worktree git lists, so it misses a diverge run started from a linked worktree.
- The walk plan is compared with the `Core task:` line by eye. A mismatch fails safe to not walked.
- A trailing comma is dropped from a kill reason, and a reply with CRLF line ends is refused.
- `critic.md` says "top 2 or 3" beside the template's one-to-three rule for top picks.
- The Builder's word list for "the core task names a control" includes "page" and "tab", so expect some false notes.
- The generalisation marker depends on the model saying it generalised.
- Up to three walks per build, each a Sonnet agent with up to 30 steps. Diverge options are not walked.
- The walk tool sees the viewport only: no iframes, shadow DOM, inner scroll areas, drag, hover or file upload. A purely visual change reads as no change, and `doneWhen` checks the page, not the data.
- The spec homework was proved on one ticket, one fixture repo and a scripted user. Its transcript checker matches wording.
- The rule that a command never invokes another is checked by counting slash-command mentions, so an invocation in plain words rests on review.
- Eames and Rand were not run through a full session on the changed disciplines.

## [2.2.0] - 2026-12-01

Contracts and motion. A SPEC now names the awkward data and the motion a build has to cover, the render harness films each transition and checks it, and the definition of done blocks on sideways overflow and on motion failures the build added. `/wrap` can propose turning a repeat mistake into a script, and the first one is shipped: F28 is retired into the overflow check. A minor release: the SPEC template gains two headings, and SPECs written before it still build. It also carries everything merged since 2.1.1.

### Added

- SPEC heading `## Data to cover`, the ninth, after States to cover: the ugly cases the build has to survive (long names, empty values, large numbers and so on). `/spec` asks for them and turns each into a state, the Builder makes fixtures from them, and the Critic checks the matching shots and cites the shot path.
- AI output states. `/spec` asks whether the screen shows model output, and if so adds pending, failed, low confidence and overridden. The Critic asks of each: what is this, how sure is it, and how do I override it.
- SPEC heading `## Motion to cover`, the tenth: one line per transition, `- <name> | state: <state> | starts: <page load|click on X|hover on X> [| primary: <action>]`, or the literal `none, no motion`.
- Render harness motion mode, opt-in per plan target with a `motion` key. It holds and steps CSS and Web Animations on a fake clock and writes a frame strip and a contact sheet for each transition. Four checks, each `pass`, `fail` or `not-checked`: `tokens` (durations and easings against a committed `atelier.motion.json`, passed with `--motion-tokens`; no file means not-checked, never pass), `reduced-motion`, `layout-shift` and `load-budget` (the named primary action is usable within the budget, 600ms by default). Check results are data in the manifest and never change the exit code. Details and limits are in `render/README.md`.
- Gate G11 Motion in `quality.md`, draft. It applies only when the SPEC names motion.
- Critic: a Motion section, a `Frames:` evidence kind that cites a frame strip, and a G11 row scored 1 to 5 or `n/a`. A motion failure the baseline already had is minor.
- Builder: writes the `motion` blocks from the SPEC and renders a baseline once, on the first pass, into `.atelier/motion-baseline/`.
- Definition of done, motion: `gh pr create` is blocked when a motion check fails that did not fail in the baseline. Tokens and reduced-motion are compared violation by violation, layout-shift and load-budget by status. It also blocks on a transition the SPEC lists that was not filmed, a page-load transition with no primary action, tokens not-checked while `atelier.motion.json` exists, duplicate transition names, and an errored or frameless strip. If the session marker points at a SPEC that was moved or deleted, the block message names the marker file and the one command that clears it. A marker from another worktree or an older session does not block this one.
- Definition of done, overflow: a render shot that overflows sideways blocks, with no waiver.
- `/wrap` "make it a check": a learning proposal can now be a script, quoted as `Proposed check: <kind> | tests: <what it would test> | retires: <F id, or none>`. The kind is a lint rule, a fast-gate or definition-of-done check, or a Critic fixture. A check may only add a requirement. A `failures.md` item is retired only in the same PR that ships the passing check and its test.
- `retired` status for `failures.md` items and in `taste-review/state.json`. A retired item keeps its number, names the check that replaced it, and is never served by `/taste-review`.
- `/wrap` runs the claude.ai packaging check in the learning step and commits only when it passes, so a contract line that breaks the packaged skills is caught before `main`.
- Learning from the first build on an IBM Carbon host: `failures.md` gains F32 (an older result overwrites a newer one) and F33 (code squeezed to fit the size cap); `conventions.md` gains C73 (assumptions at /wrap are grouped, "needs my decision" first). All three are drafts.
- Learning from Canon's S4b-1a build: `failures.md` gains F34 (estimate taken from a draft), F35 (another system's words shown as ours), F36 (fix brief wider than the finding) and F37 (hidden status left out of date). All four are drafts.
- Learning from Canon's S4b-1b build: `failures.md` gains F38 (a known miss shown as normal), F39 (deduplicated by wording alone) and F40 (focus moved to a container scrolls the page); `taste.md` gains T39 (a short set of examples prefers variety). All four are drafts.
- Learning from Canon's S4b-1c build, the first of two PRs: `taste.md` gains T40 (a dead-end state keeps one concrete action) and T41 (a reason also says what it means for the person). Both are drafts.
- Shell command hygiene in `global/CLAUDE.md`: one command per Bash call, no file writes through Bash, multi-step checks go in a script. Compound commands can't match the allowlist, so they stall unattended sessions.
- Allow rules in `guardrails/permissions-allow.json` for the simple forms that produces: `.venv/bin/python tools/*`, `.venv/bin/python3 tools/*`, `node tools/*`, and `npm test`, `npm run test`, `npm run lint`, `npm run build` (bare or with arguments). Re-run setup.sh to pick them up.

### Changed

- F28 (content wider than the screen) is retired from `failures.md` into the overflow check above.
- `/spec` writes ten headings and will not write a SPEC without the data and motion blocks. `/build` still accepts an older SPEC: without those headings the data and motion steps are skipped.
- Aurora `fable-run` profile: the 7d pause point moves from 75% to 90%, so `⏸ Time to stop · 7d hit 90%` replaces the 75% one. The 5h pause (85%) and both heads-up lines are unchanged. If `fable-run` is active, run `aurora profile fable-run` again to pick it up. `aurora-usage/profiles.json` stays the only place the number is set: the billboard tests now read a generated copy of it instead of their own hand-typed one, and `bash tests/aurora-profiles/check.sh` fails if that copy is out of step (`--write` regenerates it).
- The docs now clone into `~/LocalDev/Atelier`, so the checkout folder matches the repo name (README new machine setup, `aurora-usage/README.md`). An existing checkout under the old folder name keeps working. Moving one is a manual job: `setup.sh` only re-points links that already point into the folder it runs from, so it leaves links to the old folder alone.

### Fixed

- `guardrails/outside-repo-guard.sh` asked "not in a git repo" for files that were in one. It asked git about the folder the session started in, never about the file, so a session started outside a repo (the home folder, say) was prompted on every write into a checkout or a `.claude/worktrees/` worktree. It now asks git about the file's nearest existing parent folder. A write is silent when the file is in any git repo or linked worktree, wherever the session started. That includes a write from one repo into a different one, which used to ask. A file in no repo still asks.
- Three suites that were failing on `main`: C73 no longer names a slash command, so the claude.ai packaging build runs again; the guardrails backup-label test expects the label `setup.sh` really writes; the installer baseline fixture lists the allow rules added above.

### Known limits

Motion mode was proved on one real site, a page with a script-driven entrance, with the harness and the Critic only. What that showed:

- The reduced-motion list is long on a page that moves by itself. One hero listed 409 entries at 375 wide, 365 of them a chart's day cells. The check cannot tell page behaviour and layout settling from motion that ignores the setting.
- Manifests are large on such a page (190 KB untouched, 340 KB with two planted defects), and the gate is loud: two root causes printed 20 lines and "and 374 more". The Critic reads long lists in parts; the gate compares every key.
- Load budget sometimes gives no answer. On a page that is not repeatable, with the primary action usable right at the budget, two captures can disagree and the check returns `not-checked`. In six renders of the untouched hero that was 0 or 1 of 2 shots each time, 3 of 12 in all, with no clear pattern.
- Script-driven motion (`requestAnimationFrame`, a JS animation library) is filmed and listed, but its durations and easings are not token-checked.
- A canvas above the primary action whose pixels cannot be read is assumed not to cover it. The pass says so.
- A cover is found by probing five points, so a small layer between them is missed. A stroke counts wherever its shape is hit, and `color()` and `oklch()` paints read as opaque; both err toward calling it a cover.
- An element a script keeps exactly in step with a moving ancestor, or one moved to a new parent partway through, is attributed to the ancestor.
- Violation keys are positional, so a structural change above an element makes its old violations look new. That errs toward blocking.
- Storybook targets, scroll-driven animations, iframes, video and closed shadow roots are not motion-checked. Each is reported as unchecked.
- Not run through a full Eames or Rand session yet.

### Removed

- Aurora's "Fable cap may be near: check /usage" message, and the profile notes that carried it. It's gone from the band, the heads-up toast, the HUD footer and `aurora profile`. The 5h and 7d bars, heads-up lines and pause points are unchanged. If `fable-run` is active, run `aurora profile fable-run` again to clear the saved note, and rebuild the HUD (`bash aurora-usage/aurora-hud/build.sh`) to drop its code for it.
- Co-driver (formerly Sketchpad). Retired; re-run setup.sh to drop it from your settings.

## [2.1.1] - 2026-11-22

The fast gate could report a clean type check on a repo whose real type check fails. This patch makes it run the real check, and report only what the Builder caused.

### Fixed

- Fast gate: false clean on a solution-style `tsconfig.json`. A root config with `"files": []` and `references` (the stock Vite layout) checks no files under `tsc --noEmit` and exits 0, so the gate passed every edit while `tsc -b` reported errors. The gate now runs `tsc -b --force --noEmit` when the root config has references, and `tsc --noEmit` otherwise. `--force` because `tsc -b` trusts build info timestamps, which go stale when worktrees share a linked `node_modules` or a broken file sits outside `include`. A TypeScript older than 5.6, which rejects `--noEmit` with `-b`, gets `tsc -p <each referenced config> --noEmit`.
- Fast gate: a type check that could not run is never read as clean. A referenced project that can't be checked without emit, a config with no inputs and a config that can't be read (TS5083, TS6305, TS6306, TS6310, TS18002, TS18003) always block, with a line saying nothing was verified. A plain check whose root config lists no files blocks too.
- Fast gate: it reports only errors the Builder caused, so a repo that starts with type or lint errors can be built in. `session-open.sh` records the starting commit and a baseline of the repo's type errors in `.atelier/baseline.tsc.txt`, and prints one `baseline:` line. After each edit, new errors block under one of two labels: "new errors in files you changed", or "new errors in files you did not edit, caused by your change". Baseline errors are never shown. Errors are matched without line numbers, and duplicates are counted. If the baseline can't be taken the build still opens, and the gate lists every error in changed files with a note.
- Fast gate: eslint reports only errors that are new against the edited file's content at the starting commit. Warnings never block.
- Fast gate: scratch files are per run, so two overlapping runs in one checkout can't read each other's output.

### Added

- `guardrails/typecheck-lib.sh`, shared by the gate and `session-open.sh`, so the baseline and the per-edit check run the same command.
- Guardrail tests that run a real TypeScript compiler, pinned in `guardrails/tests/package.json`. One-time setup: `cd guardrails/tests && npm ci`. Without it those cases fail, they are never skipped. The headline case fails on the 2.1.0 gate.

### Known limits

- A repo whose project references can't be checked with `--noEmit` (a composite chain) blocks on every edit until its config changes. The gate does not fall back to a build that writes output.
- A file outside every tsconfig is not type checked. The pre-5.6 fallback checks only the referenced configs.
- Not tested on TypeScript 6 or later.

## [2.1.0] - 2026-11-22

Atelier was built and tested on shadcn. This release carries what the first build on a different design system, Mantine, found. The render harness no longer assumes a `dark` class, `/wrap` can no longer drop learning proposals without a decision, and `devup` keeps its server alive and tracks it in zsh. A minor release: the harness gains a host setting, and `devup` changes two defaults (see Changed).

### Added

- Render harness: the Storybook theme check is configurable. A host sets `parameters.harness.theme` once in `.storybook/preview` to say how its `<html>` shows the theme: `{ class: "<name>" }`, or `{ attribute: "<name>" }` with an optional `values` map for systems that use other words. Mantine is `{ attribute: "data-mantine-color-scheme" }` and needs no shim. With nothing set the check is the `dark` class, as before. There is no way to switch the check off. A malformed value marks the shot `error`, and so do `data-theme` (the harness writes that attribute itself) and a `values` map that gives light and dark the same word. Mismatch messages name what was checked and what was found.
- `/wrap` step 4 has a pick grammar: `keep 1, 3`, optionally with new wording for a proposal, or `none`. The proposals are written to `.atelier/learning-proposals.md` before the question is asked, so they outlive the session. The file is scratch and is never staged.
- `failures.md` F31 (draft): a dev server opened through the `devup` tunnel can refuse the tunnel's hostname, with the Vite and Storybook settings that allow it and a pointer to F19 for Next.
- `devup`: `DEV_TUNNEL_HOST` picks what the tunnel tells the dev server. `local` presents as localhost, `public` forwards the tunnel's hostname (the behavior before this release), and unset chooses for you (see Changed). A running tunnel keeps its mode until `devdown`.
- Learning from the first build on a Mantine host: `failures.md` gains F29 (a live region on a `display: contents` box) and F30 (zero axe violations do not prove a state is readable: non-text contrast and unrendered states); `conventions.md` gains C72 (consequence notes take the warning color); `taste.md` gains T38 (fix a shared primitive in the theme, not per feature). All four are drafts.
- `RELEASING.md`, a `## Release notes` section in the README and `tests/release-notes/check.sh`: every version gets a plain-English README note beside its changelog entry, and the check fails when one is missing or the newest is not first.

### Changed

- `devup` starts the dev server detached, the way it already started the tunnel. Before, the server was a job of the shell that ran `devup`, so closing that terminal killed the server and left the tunnel pointing at nothing. After a plain `devup`, `devdown` is the off switch. `cc` still tears both down when Claude Code ends.
- `devup` tunnels send the dev server `Host: localhost:<port>` (cloudflared's `--http-host-header`), so the Vite and Storybook host checks no longer block the tunnel link. Only tunnel traffic skips the dev server's host check. A Next project on its own dev port keeps the tunnel's hostname by default, as a precaution: Next's Server Actions compare the browser's `Origin` with the Host, and this has not been tested either way. Next still needs `allowedDevOrigins` for the tunnel (F19).
- `/wrap` step 4: a reply that is not a pick is never read as "none". `/wrap` asks once more and says nothing has been kept or dropped yet. If the second reply is still not an answer, the proposals are marked undecided and go into the build PR under "Learning proposals, undecided". With no proposals it asks nothing.
- `/wrap`: the worked examples for new items use `### F<n>`, `### C<n>` and `### T<n>`. The numbers they used before are now real items. Step 4 also says where a new item goes: the end of its file, and in `taste.md` under `## From builds`.
- `taste.md`: T37 and T38 sit under a new `## From builds` heading. They were under "Moved from conventions" only because they were appended. Each contract file's header now lists its item fields.
- Draft wording: F30 says "in every theme the host ships", C72 holds when a system has no warning color, and F29 no longer states current VoiceOver behavior as fact (its `Verify:` line stays open).
- Critic: severity is defined. `blocker` means the person cannot finish the SPEC's task or loses their work. `major` means it breaks a SPEC acceptance criterion, an accessibility requirement, or something the person sees or relies on. Everything else is `minor`, and code hygiene (dead code, unused exports, naming) is minor at most. Since 2.0.2 a major forces `revise`, and in the re-score a dead export was graded major, which would have held a build back on its own.
- `evals/calibration/SCORING.md`: a repeat of an already-matched defect is verbosity, not noise, and has its own column. Only numbered findings count. A merged finding matches on either evidence kind when its reason describes the planted defect.

### Fixed

- `dev-aliases.sh` lost track of its own processes in zsh. Its PID lists were looped with an unquoted `for p in $list`, which zsh does not split, so the pidfile was wiped, the server PID was never kept and a second `devup` started a second tunnel beside the first. The lists are now one PID per line. The tests ran these cases only in bash; they now run in bash and zsh.
- `devdown` killed every process connected to the port, a browser tab's network process included. It now stops only what is listening on it.
- The pattern that finds a port's tunnels is anchored on the tunnel's `--url`, so `devdown` for one port cannot match a tunnel that points at another.

## [2.0.2] - 2026-11-20

A patch release. `taste.md` is approved as the baseline, the Critic's verdict now follows its own severities, and the SPEC template, ticket 05 and the conventions pick up what the first Critic calibration run found. The local MCP servers are versioned.

### Added

- `mcp/`: the MCP servers Claude Code installs locally are now versioned, so every machine gets the same set. `mcp/servers.json` pins each server's packages and skills (first entry: the Awwwards MCP at 1.21.1, with Playwright 1.65.1, ffmpeg-static 5.3.0 and the `skills-v2026.11.19` skills). `mcp/install.sh` installs them, registers each at user scope so it works in every project, and copies versioned preferences only when the machine has none. It is safe to re-run, has `--dry-run`, and replaces a registration that differs from the manifest. `setup.sh` runs it (skip with `--no-mcp`). `mcp/tests/check.sh` checks that the manifest is pinned and runs the installer against stubs and a temp `HOME`. `mcp/README.md` explains which MCPs live here and which sync through your claude.ai account instead. `mcp/awwwards/VETTED.md` records the vetting of the pinned versions against `guardrails/VETTING.md`: every skill and every risk-bearing script read, npm SLSA provenance traced to commit `93c4d41`, and the flags to carry (keep `build_project` on ask, leave auto-update off, the unpinned optional lint).

- `conventions.md` C71: when a build may add a prop to an existing shared UI component. Four conditions: opt-in with the default render proven unchanged, its own story and test, logged as a system change, and presentation only. Anything else is a wrapper or a question to the user, and a host rule that forbids the edit still wins. Approved by the owner on 2026-11-20.

### Changed

- `taste.md`: 26 of its 37 items are approved as a baseline. They are the owner's migrated Decision Log entries (and the five principles) whose wording still matches the original. The 11 whose wording drifted in migration stay `draft` (T11, T14, T15, T16, T18, T19, T20, T26, T27, T34, T35). `quality.md`, `conventions.md` and `failures.md` are untouched and still drafts.
- `taste.md`: the 11 held items (T11, T14, T15, T16, T18, T19, T20, T26, T27, T34, T35) are rewritten back to the owner's Decision Log wording, with everything the migration added removed, and approved. All 37 items are now approved. T9's `Verify:` line is marked unverified and stays open.
- `taste.md`: American spelling throughout (color, behavior, summarize), to match the owner's log entries.
- `conventions.md` and `failures.md`: American spelling throughout, the same way. `quality.md` had nothing to change.
- Critic: any open `blocker` or `major` finding now forces `Verdict: revise`. Before, only a principle below 3 did, so a build could pass with a major finding still open. `pass` now means only minors are left. `agents/tests/check.sh` rejects a critique that breaks the rule.
- Critic: one finding per root cause. A problem seen in both a screenshot and the diff, or again as a knock-on effect, is written once with its best evidence line. In the first calibration run 10 of 50 findings were repeats of a defect already reported.
- SPEC template and `/spec` interview: when someone can leave partway through, the acceptance criteria now say what happens to unsaved work if they leave mid-flow. The calibration run found a flow that dropped a draft without anyone having decided it should.
- Ticket 05 (`evals/tickets/05-notification-prefs`): the quiet hours read-back only says overdue alerts still come through while an overdue channel is on. The old line made a build say it even with overdue muted.

## [2.0.1] - 2026-11-19

A patch release. `cc` now tears the dev server and tunnel down however Claude Code exits, the packaging build makes a third claude.ai zip for Design Director, and the benchmark tickets are tightened before the remaining runs.

### Added

- `packaging/build.sh` now also builds `dist/design-director.zip`, the claude.ai skill for Design Director. It holds `SKILL.md` only, because the router bundles no `taste.md` or `conventions.md`. The build translates the System Architecture section and the step 4 handoff (no contract file paths, the specialists named as skills) and drops the Closing a Session and `$ARGUMENTS` sections. If you uploaded Design Director to claude.ai before 2.0.0, upload the new zip: the old one still describes the retired Decision Log. `commands/design-director.md` now labels the specialists "Eames (product UI)" and "Rand (brand and marketing)" instead of the old skill names. `dist/eames.zip` and `dist/rand.zip` are unchanged. `packaging/tests/check.sh` covers the new zip, including a negative build for each new translation.

### Changed

- The five benchmark tickets say the new flag defaults to on, as a kill switch, and that a test turning it off with the host's `overrideFlags` proves the flag-off behaviour. Flags are fixed at build time, so a default-off flag would hide the feature from the e2e build and the render harness. Their G9 lines also gain the split clause from `quality.md` ("or a split is proposed in the PR").
- Ticket 02 (inventory table) is checked against the host and tightened: the shelf location it asked for is now the day rate, the category filter is cut (the ticket keeps the status filter), sort is links with a defined order, the stacked layout and the flag are specified, every state has a URL, and the item name truncates at 768 instead of stacking.

### Fixed

- `cc` only tore the dev server and tunnel down when `claude` returned normally, so quitting Claude Code with a double Ctrl+C or closing the terminal window left both running. It now tears them down once on any exit (return, Ctrl+C, closed window, SIGTERM) and leaves the shell's traps and options as they were. `devup` also records the PIDs, listeners and folder it started and, on the next run, prunes dead entries, reuses its own server from the same folder, replaces its own server from another folder and never kills a foreign process. `DEV_PORT` overrides the port for `cc`, and `tests/dev-aliases/check.sh` covers all of it with stubs and a real pty.

## [2.0.0] - 2026-11-19

Atelier now has a working make, render, judge loop. `/build` runs a Builder agent, a render harness and a Critic agent over a SPEC, and `/wrap` closes the session. The Decision Log debrief is retired. The loop is proven end to end on one benchmark ticket.

**Drafts.** Every item in `taste.md`, `conventions.md` and `failures.md` and every threshold in `quality.md` is marked draft until the owner's review, which happens in v2.0.x. Treat them as working rules, not settled standards.

### Breaking changes

- `setup.sh` now installs the enforcing hooks (`guardrails/install.sh --enforce`). Undo them with `bash guardrails/install.sh --relax`, which removes exactly those five hooks and nothing else. What they do, and where:
  - In a session that opened a build with `/build` (the marker `.atelier/session.json`, bound to that session), the conventions are injected before UI file edits, the fast gate runs after each Write or Edit, a Bash command that writes a file into the repo is blocked with a pointer to Write and Edit, the Stop gate nudges once while artefacts are missing, and `gh pr create` is blocked until screenshots, assumptions, a recorded passing test run, a reviewed critique and a clean lane (no changed file under a protected path) exist.
  - Other sessions in the same checkout are not affected.
  - The lane guard denies edits to `auth/`, `api/`, `payments/` and `lib/shared/` only in a repo where you ran `guardrails/lane-guard-init.sh`.
- The Decision Log debrief is retired from `/design-director`, `/eames` and `/rand`. They no longer read memory files at session start, run a Session Debrief, consolidate a Decision Log or call `figma_execute`. The contract files (`quality.md`, `taste.md`, `conventions.md`, `failures.md`) and `/wrap` replace it: `/wrap` proposes learnings, and they reach the contract files only through a pull request. Existing memory files and `next-session-starter.md` are no longer read or written; nothing deletes them.
- An existing claude.ai upload of Eames or Rand must be re-uploaded (see Changed).

### Added

- The build loop:
  - Builder agent (`agents/builder.md`, Sonnet): reads a SPEC in a fresh session, keeps an assumptions log, renders every state, supports diverge mode. It creates and changes files only with Write and Edit, runs its tests through `guardrails/run-tests.sh`, and before every hand-back reports source lines and total lines. Over about 400 lines of source it hands back a split proposal instead of continuing.
  - Critic agent (`agents/critic.md`, Opus, read-only): scores the ten gates and five principles, leads with the core tension, cites evidence for every finding, ranks options in diverge mode.
  - `/build <SPEC>`: opens the build session, runs the Builder, then the Critic, and repeats on `revise` for at most 3 Builder passes, then reports. It never creates a PR.
  - `/wrap`: a five-step close. Critic review, assumption check, a one-line verdict grammar, learning proposals, then the build PR. Learning proposals go to a pull request in the Atelier repo, never into the working tree. The PR carries valid source tags, regenerated `taste-review/state.json` and runs `skills/taste-review/tests/check.sh` before the commit. The learning worktree lives under `~/.claude/atelier/.claude/worktrees/`. The session marker is renamed to `.atelier/session.closed.json` at the end.
  - Output templates `templates/assumptions.md` and `templates/critique.md`, and `agents/tests/check.sh`.
- `render/`, a self-contained render harness. It reads `.atelier/render-plan.json` and writes every target in 2 themes at 3 breakpoints (375, 768, 1280) as PNGs, plus `manifest.json` and `axe.json`, under `.atelier/renders/<slug>/`.
  - Runs axe on every shot and exits 1 when any serious or critical violation exists, naming the shot.
  - Shoots at exactly the requested width, at full document height. A page that overflows horizontally is reported as a fact: each shot carries `overflowX` (and `overflowBy`, naming the element that reaches furthest) in the manifest, the manifest has a top-level `overflow` count, and each overflowing shot prints an `OVERFLOW` line. Overflow is information for the Critic, not a failure.
  - A `storybook` subcommand turns a Storybook `index.json` into a render plan, skipping docs and test entries. Storybook targets pick the theme through the `globals=theme:dark|light` URL global, fail the shot if `<html>` does not end up with the matching `dark` class, wait for the story's `finished` phase, and fail a shot when the render is aborted or Storybook reports a play or render error.
  - Motion is settled, not removed. Hover states use a real pointer move; the harness never clicks before shooting. Each run clears its own slug's earlier PNGs, manifest and axe.json.
  - It never starts a server. With nothing at the base URL it exits 2 with one line.
- Build-session guardrails in `guardrails/`, installed only by `guardrails/install.sh --enforce` and acting only in the session that opened the build (`atelier_is_build_session` in `session-lib.sh`: the marker's `sessionId` must equal the hook input's `session_id`; a marker bound to another session, with no `sessionId`, or unreadable hook input all mean the hook does nothing):
  - `conventions-injector.sh`: a PreToolUse hook that, when the model writes a `.tsx`, `.css`, `.svg` or `.html` file, adds one compact `C<n>: <rule>` line per item of `conventions.md` once per session, then a one-line reminder. It never blocks a write.
  - `fast-gate.sh`: a PostToolUse hook that runs `tsc --noEmit` and eslint on edited `.ts`, `.tsx`, `.js` and `.jsx` files and returns any errors to the model.
  - `dod-gate.sh`: a Stop hook that refuses to stop while the definition of done is unmet. A nudge: it refuses once, then yields, and stays silent while the Builder or Critic subagent is still running.
  - `pr-gate.sh`: a PreToolUse hook on Bash and the hard gate. It blocks `gh pr create` until five things exist, checked by one shared script (`dod-check.sh`): screenshots, assumptions, a passing test run recorded by `run-tests.sh` (a hand-written `tests.json` does not count), a reviewed critique, and a clean lane (no changed file under `auth/`, `api/`, `payments/`, `lib/shared/` or a `protected` pattern in `.claude/lane-rules.json`, read from git so it holds however the file was written). No override.
  - The same hook blocks Bash commands that write into the repo: `>` and `>>` redirects, `tee`, `sed -i`, `perl -i`, and inline scripts (`python3 -`, `python3 -c`, `node -e`, `ruby -e`, `perl -e`) that call a file write. Git, gh, npm, npx, node, the render harness, `.atelier/`, temp paths and anything outside the repo pass. It is a nudge; the lane check is the backstop.
  - `lane-guard.sh`: a PreToolUse hook that blocks writes to paths in a repo's `.claude/lane-rules.json`, sharing its matching with the lane check through `lane-lib.sh`. `lane-guard-init.sh` applies four project-root-anchored deny rules (`auth/`, `api/`, `payments/`, `lib/shared/`) to one repo's `.claude/settings.json`, and removes the unanchored rules an earlier draft wrote.
  - `session-open.sh`, `session-close.sh`, `session-claim.sh`: `/build` and `/wrap` bind and close the marker through these. Opening a new build archives the previous build's artefacts (nothing is deleted) to `.atelier/archive/<timestamp>-<branch>/`, so an old build can't satisfy the gates. The gates read nothing under `archive/`.
  - `run-tests.sh <command>` runs the test command and records `.atelier/tests.json`.
  - PreToolUse hooks fail closed if their script goes missing. The Stop hook and fast gate fail open.
- `guardrails/install.sh --enforce` and `--relax` (not both). With no flag it behaves as before. Their backups carry their own label (`-guardrails-enforce`, `-guardrails-relax`). `lane-guard-init.sh` names its backup `-lane-guard`.
- `guardrails/VETTING.md`: read every script before installing any third-party skill, mod or MCP server.
- `packaging/tests/retire-check.sh`: fails if `commands/` still mentions the Decision Log, a debrief, `update_doc`, a token budget, `figma_execute`, `next-session-starter` or consolidation, if a design command refers to memory files, or if `eames.md` or `rand.md` does not point at `~/.claude/atelier/taste.md`.
- A `wrap:<yyyy-mm-dd>` source tag (optionally ` finding <n>` or ` assumption A<n>`) for contract items born from a `/wrap` verdict. The taste-review check accepts it and still rejects free text.
- Tests: `guardrails/tests/run.sh` (hook fixtures, installer, lane init, session scripts, loop gaps), `agents/tests/check.sh`, all run against temp directories.
- `setup.sh` links `agents/builder.md` and `agents/critic.md` into `~/.claude/agents/` file by file, beside whatever is there. A link that already points at the right file is left alone, and a real file or a link elsewhere is skipped with a warning. Like the other links, it skips this from a git worktree. It also runs the render harness install (`npm install` and a Chromium download inside `render/` only) when `npm` exists, and prints the two commands to run otherwise. Before it starts, it announces the download (about 150MB) and the `--no-render` flag that skips it; it does not prompt or wait.

### Changed

- The three design commands name the contract files (`taste.md`, `conventions.md`, `quality.md`) and point at `/wrap` for session close. Figma write guidance in `/eames` and `/rand` names the Figma MCP `use_figma` tool in place of `figma_execute`.
- Packaging for claude.ai now translates `commands/eames.md` and `commands/rand.md` instead of copying them. The Contract files sentence names `taste.md` and `conventions.md` as bare file names, the `quality.md` mention is stripped (it is the bar for the Claude Code build loop and is not bundled), and the Closing a Session section, the trailing `$ARGUMENTS` section and the `figma-use` line are dropped. The bundled `taste.md` and `conventions.md` are copies minus the sentence "Every item is a draft until `/taste-review` approves it.". Re-upload `dist/eames.zip` and `dist/rand.zip` (rebuild with `bash packaging/build.sh`) to pick this up; each zip still holds exactly `SKILL.md`, `taste.md` and `conventions.md`. The build fails with a clear message if a translation finds nothing to change or a built file still holds `~/.claude/`, `figma-use`, `.atelier/session.json`, `$ARGUMENTS` or a Claude Code slash command. `packaging/tests/check.sh` asserts all of it, including negative builds.
- The five benchmark tickets now fit the proving ground host. No ticket asks for a hosted preview URL: the render shots under `.atelier/renders/<slug>/` (every state, light and dark, at 375, 768 and 1280), listed or linked in the PR description, are the preview. Each ticket says how its Playwright e2e test is met through the host's own e2e script, and that the feature ships behind a flag read with `isEnabled` from the host's `lib/flags.ts`. With the flag off, a ticket that changes an existing screen leaves that screen exactly as it was, and a ticket that adds something new renders nothing of it. Tickets 01 (settings form), 02 (inventory table) and 05 (notification preferences) are rewritten as changes to existing screens, so every acceptance criterion is something the screen does not already do.
- `quality.md` G4 says `.atelier/tests.json` is recorded by `run-tests.sh`, never written by hand. G9 counts source lines only (tests, stories and fixtures don't count), accepts the render shots as the preview until preview deployments arrive, and adds the flag-off rule. IDs, order and format are unchanged. `agents/builder.md` and `commands/build.md` report source lines and total lines.

### Removed

- Session Debrief Protocol, entry format and consolidation pass from `commands/design-director.md`.
- Session Debrief sections from `commands/eames.md` and `commands/rand.md`.
- Session-start memory reads and the 25-entry consolidation prompt from all three commands.

### What's next

- v2.0.x: the remaining four benchmark tickets run through the loop, a Critic calibration run against the seeded defects, and the owner's `/taste-review` of the draft rules.
- v2.1 (planned): hosted preview deployments, a feature-flag provider, and a `NEXT.md` handoff note written by `/wrap` (where the session stopped, the first command for next time, any open question).

## [1.2.1] - 2026-11-18

This release fixes how `setup.sh` backs up your settings. Nothing new is installed.

### Fixed

- `setup.sh` could lose the backup of your original `~/.claude/settings.json`. It edits that file in two steps, and each step saved a backup named with the time down to the second. When both steps ran in the same second, the second backup replaced the first, so the newest backup was the file as it stood halfway through setup, not as you had it before.
- Now no backup ever replaces another one. Each step puts its own label on the end of the name, and if a name is somehow taken, a number is added (`-2`, `-3`). The names look like this:
  - `settings.json.bak.20261118-101530-aurora-mods` (the step that wires in the Aurora billboard and Sketchpad)
  - `settings.json.bak.20261118-101530-guardrails` (the guardrails step; `settings.local.json` gets the same label)
  - `commands.bak.<date>-<time>-commands` and `.dev-aliases.sh.bak.<date>-<time>-aliases` for the two other things `setup.sh` can move aside
- Every backup still starts with `.bak.` and the date and time, so the undo commands from 1.1.0 work as written.
- `setup.sh` prints each backup path as it makes it. At the end it lists, under "Your files as they were before this run", the backup that holds each file as it was before the run.
- Restoring one of those backups puts back that file's contents only. For `commands` and `.dev-aliases.sh`, which are links into the repo after setup, remove the link first and then move the backup back.
- Running `guardrails/install.sh` on its own uses the same names and prints the backup path for each file it changes. The end-of-run list is only printed by `setup.sh`.
- If a backup can't be made, the file is left untouched. `setup.sh` skips that step and lists it at the end, and `guardrails/install.sh` stops with an error.
- What gets installed has not changed.

## [1.2.0] - 2026-11-18

Everything in this release is opt-in. Nothing changes how Claude Code behaves unless you use it.

### Added

- `failures.md`: 24 known traps, each with the trap, how it shows up and what to do instead, all marked draft until reviewed.
- `templates/SPEC.md`: the SPEC template with the eight contract headings, the standard states and the four protected paths.
- `spec` skill (`skills/spec/`): an interview that refuses to write a SPEC.md while acceptance criteria or states are missing, then writes it into the current repo. It runs only when you type `/spec`, ask for a spec in so many words, or Eames hands off to it. It does not start on its own.
- `taste-review` skill (`skills/taste-review/`): reviews every draft item one at a time, keeps its state on a long-lived `taste-review` branch, and finishes with one pull request. Ships `taste-review/state.json` with every item pending. It runs only when you type `/taste-review` or ask for a taste review, never on its own.
- `setup.sh` links `skills/spec` and `skills/taste-review` into `~/.claude/skills/` one folder at a time, beside whatever is already there. A real folder or a link to somewhere else with the same name is left alone with a warning. Like the `~/.claude/atelier` link, it skips this from a git worktree. Linking makes `/spec` and `/taste-review` available in every session, and both run only when asked.
- `packaging/build.sh`: builds `dist/eames.zip` and `dist/rand.zip` as claude.ai skill uploads. Each zip holds one folder with `SKILL.md`, `taste.md` and `conventions.md`, and two runs give identical bytes. `dist/` is git-ignored.
- `packaging/tests/check.sh`: checks the model frontmatter on the three commands, the zip contents and build determinism.
- `evals/tickets/`: five standing benchmark tickets (settings form, data table, onboarding, destructive confirm, notification preferences), each a SPEC in the gear desk domain.
- `evals/metrics/`: a JSON Schema for one row per benchmark run, a sample row and an empty append-only log. Each row records the first-try CI result, invented components, axe violations, the Critic's score (the Critic arrives in a later release), review minutes, how many Critic findings were agreed, plus `cost_usd` (an estimate) and `accepted` (whether the PR merged). Cost per accepted PR is derived from those two fields, not stored; runs that were not accepted keep their cost in the total.
- `evals/calibration/`: fifteen seeded defects across gates G1 to G10 and principles P1 to P5, each tagged `critic-screenshot` (6), `critic-diff` (5) or `script` (4), so the Critic's recall, once the Critic exists in a later release, is measured over the 11 it can see. Three decoys (`X01` to `X03`) that look wrong but aren't, to measure noise. A scoring sheet (`SCORING.md`) with the matching rule and the recall and precision formulas.
- `evals/tests/check.sh`: stdlib-only checks for the tickets, the metrics schema and the calibration set.

## [1.1.0] - 2026-11-18

### Added

- `quality.md`: ten production-grade gates (G1 to G10) with checkable pass bars, and five design principles (P1 to P5).
- `taste.md`: numbered judgment items, each source-tagged and marked draft until reviewed.
- `conventions.md`: numbered literal standards, each with a yes/no Check line and marked draft until reviewed.
- `global/CLAUDE.md`: shared rules for the Atelier agents (verb ownership, ask vs ship and the contract files). Import it from your own CLAUDE.md with one `@` line; personal rules stay in your own file.
- `setup.sh` links `~/.claude/atelier` to the main checkout (it skips this from a git worktree), so agents and commands can reach Atelier's files from any repo. It also gains a helper that links single files or folders into `~/.claude/agents/` and `~/.claude/skills/` beside whatever is already there; nothing calls it yet.
- `model: opus` frontmatter on `commands/design-director.md`, `commands/eames.md` and `commands/rand.md`. It routes the turn that runs the command, not the rest of the conversation.
- Network guardrail (`guardrails/net-host-guard.py`): a PreToolUse hook on Bash that parses the real host of every curl/wget URL and asks unless it's `localhost`, `127.0.0.1`, `[::1]` or a `*.trycloudflare.com` quick tunnel. It also asks on variables, scheme-less targets and flags that reroute traffic (`--proxy`, `--resolve`, `--connect-to`, `-K`, wget `-e`/`-i`). It never approves anything, and blocks if the script is missing or crashes.
- Host-scoped curl allow rules in user scope (`guardrails/permissions-allow.json`), and `pip3 install` as an ask rule.
- Guardrails (`guardrails/`): user-scope `permissions.ask` rules for destructive commands (`rm`, force pushes, `git reset --hard`, `git clean`, `git branch -D`, `git restore`, `git checkout --`, stash drop/clear, `find -delete`), plus a PreToolUse hook that asks before Write, Edit or NotebookEdit touch anything outside the current git repo or worktree. Claude's own scratchpad is exempt. If the hook script goes missing, writes are blocked instead of slipping through. `setup.sh` merges both into `~/.claude/settings.json` without touching other keys.
- Aurora threshold profiles: `aurora profile [name]` switches between `default` (today's lines) and `fable-run` (5h 70/85, 7d 45/75, and a 7d note: "Fable cap may be near: check /usage"). Profiles live in `aurora-usage/profiles.json`, and `setup.sh` links `aurora` into `~/.local/bin`.

### Changed

- **Behaviour change for anyone who runs `setup.sh`:** the network hook is a `python3` script, so if `python3` is missing, every Bash tool call is blocked until you install it or remove the hook. The message shown is "Atelier network guardrail failed, so this is blocked. Check python3, or re-run guardrails/install.sh". `setup.sh` now also edits `~/.claude/settings.json`:
  - It adds ask rules for destructive commands, a few allow rules for curl to local hosts only, and two PreToolUse hooks: one for writes outside the current repo (blocks if its script is missing), and the network hook for curl or wget to hosts that are not local.
  - It removes the broad allow rules listed in `guardrails/permissions-retired.json` from `~/.claude/settings.json`, and from `~/.claude/settings.local.json` along with any rule that now lives in user scope.
  - A file is backed up only when it actually changes, beside the original, as `<file>.bak.YYYYmmdd-HHMMSS`. No backup means that file was not changed.
  - To undo, restore the newest backup, then start a new Claude Code session:

    ```bash
    ls -t ~/.claude/settings.json.bak.* | head -1
    cp "$(ls -t ~/.claude/settings.json.bak.* | head -1)" ~/.claude/settings.json
    # only if a settings.local.json backup exists:
    cp "$(ls -t ~/.claude/settings.local.json.bak.* | head -1)" ~/.claude/settings.local.json
    ```

    Open the backup first: if it still mentions `net-host-guard`, take the next one down (it came from a later re-run). Restoring puts back the permission rules and hooks only. The symlinks `setup.sh` made (`~/.claude/commands`, `~/.claude/atelier`, `~/.dev-aliases.sh`, `~/.local/bin/aurora`) and the Aurora and Sketchpad entry in `env.CLAUDE_CODE_PLUGIN_DIRS` stay.
- `guardrails/install.sh` now also removes retired rules (`guardrails/permissions-retired.json`: `Bash(curl:*)`, the broad python3 allows, `Bash(cloudflared tunnel *)`) and clears rules that moved to user scope out of `~/.claude/settings.local.json`, which only applies to sessions started from `~`.
- Aurora pause points: past one, the band and the HUD say `⏸ Time to stop` in words, a stop toast fires once, and snoozes or an Off line can't hide it.

## [1.0.1] - 2026-11-17

### Added

- MIT license.

### Changed

- Renamed the repo from `bernardo-claude-config` to `Atelier`. The old GitHub URL redirects, and the local checkout folder keeps its name so existing symlinks still resolve.

## [1.0.0] - 2026-11-17

### Added

#### Agents

- `/design-director` router that shows a triage card (how Eames and Rand would each approach the brief) and lets you pick the lead lens.
- `/eames` product design specialist: components, states, edge cases, flows, engineering handoff, with a 7-phase process and five design principles.
- `/rand` brand design specialist: brand styling framework, multi-brand "cartridges" loaded from Figma, default palette fallback.
- Cross-discipline awareness: Eames surfaces brand questions, Rand respects interaction states and engineering limits.
- Session debrief protocol: agents propose learnings, you approve which ones get saved to memory, tagged by agent.
- Consolidation pass that rolls the decision log into evolved principles at about 30 entries.
- Output format guidance per agent (Markdown, SVG, React, HTML), with diagrams defaulting to HTML.

#### Dev tooling

- `cc` wrapper: brings the dev server and a Cloudflare tunnel up, launches Claude Code, tears both down on `/exit`. Works with `--resume` and `--continue`.
- `devup` / `devdown` / `tunnel` for starting, stopping and printing the preview stack by port.
- Port auto-detection from `package.json` (3000 for Next, 5173 for Vite, 8000 for static).
- Tunnels always run over `--protocol http2`, detached and PID-tracked so teardown never touches another project's tunnel.
- Tunnel dials whichever loopback (`127.0.0.1` or `::1`) the server answers on.
- Public URL copied to the clipboard and opened in the browser; `DEV_OPEN=local|none` to change that.
- Static mode serves both loopbacks, 404s dotfiles, refuses to serve `$HOME`, warns on `.env`.
- `setup.sh` idempotent installer: symlinks commands and aliases, wires `.zshrc`, merges mod dirs into `settings.json`, builds the HUD, backs up anything it replaces.
- Multi-machine sync: everything is symlinked or loaded from the repo, so `git pull` updates every machine.

#### Status line and usage

- Aurora billboard mod: one thin line above the prompt with 5h and 7d plan limits, reset countdowns, model context fill and session cost.
- Position-colored bar cells and `/billboard` themes (aurora, ember, tide, mono) plus block bars.
- Low-fuel behavior: limits stay hidden until one crosses its own line (5h at 75%, 7d at 90%), adjustable with `/billboard show`.
- Snoozing with `/billboard hide`, toasts at the line and at 95%, `⚡ using credits` past 100%.
- Width-aware layout that drops segments on narrow windows.
- Aurora HUD: native macOS floating panel (one Swift file, AppKit only) that shows while the Claude desktop app is open.
- HUD refresh button, collapsible pill, right-click menu for lines, theme and snoozes, starts at login.
- Shared `~/.claude/aurora-usage.json` keeps the billboard and HUD in agreement. No network calls, no login token, no third-party code.
- Replaces the earlier `statusline.sh`; `setup.sh` removes the old link and settings entry.

#### Sketchpad

- `/sketch` side conversation docked next to the session for shaping a prompt before it hits the build.
- Refine turns the sketch into a structured prompt; Send to prompt drops it in the prompt box.
- Model switcher (Sonnet, Opus, Haiku) and an optional read-only view of the build session.

[2.5.0]: https://github.com/BernardoDesigns/atelier/releases/tag/v2.5.0
[2.4.0]: https://github.com/BernardoDesigns/atelier/releases/tag/v2.4.0
[2.3.0]: https://github.com/BernardoDesigns/atelier/releases/tag/v2.3.0
[2.2.0]: https://github.com/BernardoDesigns/atelier/releases/tag/v2.2.0
[2.1.1]: https://github.com/BernardoDesigns/atelier/releases/tag/v2.1.1
[2.1.0]: https://github.com/BernardoDesigns/atelier/releases/tag/v2.1.0
[2.0.2]: https://github.com/BernardoDesigns/atelier/releases/tag/v2.0.2
[2.0.1]: https://github.com/BernardoDesigns/atelier/releases/tag/v2.0.1
[2.0.0]: https://github.com/BernardoDesigns/atelier/releases/tag/v2.0.0
[1.2.1]: https://github.com/BernardoDesigns/atelier/releases/tag/v1.2.1
[1.2.0]: https://github.com/BernardoDesigns/atelier/releases/tag/v1.2.0
[1.1.0]: https://github.com/BernardoDesigns/atelier/releases/tag/v1.1.0
[1.0.1]: https://github.com/BernardoDesigns/atelier/releases/tag/v1.0.1
[1.0.0]: https://github.com/BernardoDesigns/atelier/releases/tag/v1.0.0
