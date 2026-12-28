# Failures: State and copy

Traps about data, async results, flags, error and pending states, and the words on screen. One page of the trap ledger: the index and the rules for every item are in `failures.md`.

### F4
Name: Copy bound to too coarse a source
Trap: Generated copy that reads a coarser source than the fact belongs to goes wrong in plausible-looking ways.
Shows up as: The wrong item named, a miscount, or a claim that spans more than it should.
Instead: Bind every noun and number to the narrowest source that owns the fact.
Source: log:A5
Status: checked

### F5
Name: Cutting a line that carried a duty
Trap: Replacing a footer-style line with something else silently drops the job it was doing, such as disclosure or attribution.
Shows up as: A cleaned-up screen that no longer discloses or credits something it used to.
Instead: Before cutting a line that reads as filler, name the job it may be doing, then decide on purpose whether something else takes it over.
Source: log:A14
Status: checked

### F7
Name: Commit by flag
Trap: Marking an item as committed with a flag means every code path has to honor that flag, and one forgets.
Shows up as: A committed item that is still counted, hit-tested or dragged.
Instead: Commit an item by removing it from the interactive collection.
Source: log:E2
Status: checked

### F11
Name: Totals that count an item twice
Trap: A total built over fluid and committed state counts an item in both places, or drops it between the two.
Shows up as: A count or sum that is off by one around the moment of a commit, or that ticks late after a confirmation beat.
Instead: Sum a ledger incremented at commit plus a live scan of uncommitted items. Decrement a counter in the frame the item visibly leaves, not when the commit lands.
Source: log:E2
Status: checked

### F12
Name: Array length as an ID
Trap: Using `array.length` as the next ID collides after a delete.
Shows up as: Two items with the same ID, or an edit that hits the wrong row after something was removed.
Instead: Use `Math.max(...ids) + 1`.
Source: log:E15
Status: checked

### F18
Name: Word swap that doubles an article
Trap: Replacing a word with a phrase by plain find and replace loses case and breaks the grammar around it.
Shows up as: A doubled "the", a wrong "a" or "an", or a lowercase word at the start of a sentence.
Instead: Make it a case-preserving swap and read the surrounding articles afterwards.
Source: log:E15
Status: checked

### F25
Name: Flag gates the control, not the layout
Trap: A feature flag hides the button but the column, header or skeleton cell built for it still renders.
Shows up as: An empty column or gap in production while the feature ships dark.
Instead: Derive the layout from the flag (columns, headers, skeleton and message cells), and test the flag-off render.
Source: wrap:2026-11-19 finding 1
Status: checked

### F27
Name: Only the error branch is handled
Trap: A result type with more than success and error (loading, empty) gets handled as success-or-error, and the other branches fall through silently.
Shows up as: A pending state that clears with no feedback.
Instead: Treat every non-success result as the failed state, and test each branch.
Source: wrap:2026-11-19 finding 8
Status: checked

### F32
Name: An older result overwrites a newer one
Trap: Each press starts async work, and whichever settles last sets the message, even when it belongs to an earlier press.
Shows up as: A slow failure replaces a newer success, so the person is told something failed when it worked.
Instead: Ignore results from older presses, and test two presses where the first settles last.
Source: wrap:2026-11-23 finding 4
Status: checked

### F35
Name: Another system's words shown as ours
Trap: An error screen shows whatever text came back, on the assumption that the app's own API wrote it.
Shows up as: A Wi-Fi sign-in page, a host's error or raw server text appears as if the app said it.
Instead: Show the API's words only when the reply is in the app's own error format, trimmed to one sentence. For anything else, one plain sentence of the app's own.
Source: wrap:2026-11-24 assumption A7
Status: checked

### F37
Name: Hidden status left out of date
Trap: A screen-reader status that announced a wait keeps its text after it has been announced.
Shows up as: Someone browsing with a screen reader reads "60 seconds" when 12 are left.
Instead: Clear the status once it has been announced, and test what it holds part way through, not only at the start and end.
Source: wrap:2026-11-24 finding 2
Status: checked

### F38
Name: A known miss shown as normal
Trap: An example list or demo includes a case whose own test or eval is known to fail, with nothing to say so.
Shows up as: A bug that reads as the product working, such as a search miss shown as a correct handoff.
Instead: Read each example's recorded result before choosing it. Leave failed ones out until they can be labelled as what they are.
Source: wrap:2026-11-24
Status: checked

### F39
Name: Deduplicated by wording alone
Trap: Two entries with the same words are treated as a duplicate and one is dropped, when a date, version or tenant makes them different.
Shows up as: The pair that best proves versioning is cut from the list as a repeat.
Instead: Compare the whole identity, such as the words and the date. Show both side by side, each labelled with what differs.
Source: wrap:2026-11-24 assumption A5
Status: checked

### F54
Name: A stub that is called when it shouldn't be
Trap: A test's own setup calls a stub by accident (a `beforeEach` arrow that returns the mock is run as a cleanup hook), and a lenient stub hides it.
Shows up as: A test that passes while exercising nothing, or a call count that is off by one.
Instead: Make a stub that must not be called throw when called, so it also catches the test's own mistakes.
Source: plan
Status: checked

### F91
Name: A shared callback widened in one lane
Trap: A shared callback's values or shape are widened in one lane.
Shows up as: The other lane's old handler takes the new value for an old one, and typecheck stays green.
Instead: Add a new optional callback or a trailing argument, so the old caller keeps working until its lane adopts it.
Source: wrap:2026-12-16
Status: checked

### F104
Name: Back hands a page its old props
Trap: A Next.js page takes server data as props and lets a person change it, and the build never checks what the browser's Back button shows after the change.
Shows up as: Back shows the page as it was first sent, with the old data, and no request reaches the server, so nothing in the logs says why.
Instead: Send the time the page was made along with its data, and keep whichever copy is newest on the client. Then test Back on its own: change something, go forward, press Back, check what shows.
Source: wrap:2026-12-21 (my generalisation)
Status: approved

### F105
Name: A refresh under someone typing
Trap: A page someone can type in calls `router.refresh()` (or reloads itself) when a request finishes.
Shows up as: A slow answer replaces the page under the person's half-typed words, and a failed one reloads it and the words are gone.
Instead: Never refresh a page with a field on it. Update the part that changed from the answer. Give every faked request in a story a slow version and a failing version, and type during both.
Source: wrap:2026-12-21 (my generalisation)
Status: approved

### F108
Name: A late arrival's message with stale numbers
Trap: Something that used to be ready on load can now arrive late (an answer, a count, a list), and the screen announces it when it arrives.
Shows up as: The announcement still carries the numbers from before it arrived, so a screen reader hears "0 results" over a full list.
Instead: When anything can arrive late, re-read every message it announces at the moment it arrives, and check the numbers in each against what is on screen.
Source: wrap:2026-12-21 (my generalisation)
Status: approved

### F117
Name: Two screens each decide which rules apply
Trap: A second screen needs the same yes or no the first one works out (what is in force, what is visible, who may see it), and writes its own check.
Shows up as: Counts match on today's data, and later one screen lists something the other leaves out.
Instead: Call the function the first screen uses, and test that both give the same ids.
Source: wrap:2026-12-22 (my generalisation)
Status: approved

### F121
Name: AI text labeled on one screen only
Trap: A new screen shows text that another screen already labels as written by AI, and the SPEC says only that it is already labeled.
Shows up as: The same words carry the AI label on one screen and none on the other.
Instead: Reuse the first screen's label part, and name that part in the SPEC line.
Source: wrap:2026-12-22 (my generalisation)
Status: approved

### F132
Name: A short answer without its question
Trap: A person's written answer is saved and shown to a model without the question it answered.
Shows up as: "We changed it to 7 days" reaches the model with nothing saying what "it" is, so it guesses or gives up.
Instead: Keep the question with the answer, hand the model both, and test with an answer that makes no sense alone.
Source: wrap:2026-12-23 (my generalisation)
Status: approved

### F135
Name: An explanation written for the usual result
Trap: A page explains a score or a result in fixed sentences, written with one typical result in mind.
Shows up as: An older or odder result gets a sentence that isn't true of it, such as "all good" beside a failure.
Instead: Before you build it, run the sentences over every saved result and read each one beside its numbers.
Source: wrap:2026-12-23 (my generalisation)
Status: approved

### F157
Name: Progress steps that claim work
Trap: A page shows the steps of some work, and a step's words say more than what happened.
Shows up as: Rules are called "read" that nobody read, and "Still working" hides a check that failed (Canon PR 151).
Instead: Tie each step to the event that proves it, count only what that event counted, and let a failure take the place of the step at once.
Source: wrap:2026-12-28 (my generalisation)
Status: approved
