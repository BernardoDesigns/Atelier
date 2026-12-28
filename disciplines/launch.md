# Before a project goes public

Run this once, on the day a project gets its public address, and again when it moves to another one (U106). Every line was found the hard way, after a launch. Write what you saw beside each line in the PR that opens it. A line that doesn't apply says why.

## On the real host

1. **The finished build, at its real address.** Not a dev server and not a laptop. Open every kind of page once and do the main task to the end.
2. **Everything the app writes.** Many hosts have a read-only disk. Search the code for each place that writes a file, and set each one off there. (Canon PR 138: every content request failed.)
3. **Every link that carries a switch**, such as `?password=1`, pressed on the host and not typed. A host may rewrite the address on the way (F155).
4. **What a stranger can reach.** The address of a file, an API route and a locked page, each opened signed out.
5. **What it costs, when a visitor can spend your money.** `spec-ai-cost.md` holds the five questions.

The same on every preview before that: it shows the live content (C110).

## As a stranger

6. **A walk while signed out**, in a fresh window: arrive on the first page with no history, do the main task, come back.
7. **All three browser engines**: Chromium, Firefox and WebKit, on the main task. Safari on a real phone goes on the owner's try-it list. (Canon PR 146: a calendar that broke only in Safari.)
8. **The keyboard alone.** Tab from the top. The skip link moves the focus, not only the scroll (F127, Canon PR 143).
9. **The tab.** An icon, a title on each page, and the picture that shows when the link is shared. (Canon PR 144.)

## For whoever opens the repo

10. **The README from a fresh copy.** Clone it into an empty folder and do exactly what it says, with no keys of your own. (Canon PR 142: the setup ended in a dead end.)
11. **Nothing private in the history** that the public repo will show: keys, names, drafts.

## After

12. **The way back.** Say in one line how to take it down, and who can.
