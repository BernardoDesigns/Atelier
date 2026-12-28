# Asks: before the pick, after the pick, and before the merge

How to put a choice to the owner so the answer holds. `interview.md` says how to ask one question. This says when a question needs to stand alone, and what comes first when you ask for a merge.

## A pick that works against the goal (U101)

Name each option by what the owner can then do, not by how it works: "Visitors see a locked page, and you can't share the link" rather than "Middleware gate".

Read the pick before you build it. Two kinds get one question of their own, in one line, and wait for a yes:

- **It stops the thing they asked for.** "You asked for a page you can share. This pick locks it, so a shared link shows the lock. Build it anyway?" Recommending the other option on the card doesn't count as having said it.
- **It bends a decision already made.** Look in `## Decisions` in the host's `docs/atelier-status*.md`, in `## Reversals` in its `docs/atelier-findings.md`, and in `docs/direction.md`. Name the decision and its date: "On Dec 23 you decided sources start closed. This opens them on the demo. Change that rule, make this one exception, or keep the rule?"

A pick that bends a decision is never a line in a batch. When you put up several picks at once, take it out and ask it alone, before or after the batch. A yes to all of them is no yes to that one, and a note on the card doesn't change that.

**A pick that only differs from what you recommended goes straight through.** No second question, no "are you sure".

Once they say yes, write it under `## Decisions` with the date and their words, so the next build doesn't ask again.

## What comes first when you ask for a merge (U99)

Open with what you changed that the owner already had, and didn't ask you to change. One line each, before the summary and the link:

- **What it was, what it is now, and why.** "The edit dot no longer follows your mouse. It sat over the new menu."
- **A size or a spacing says both numbers at three widths**, phone, tablet and desktop, the ones they didn't ask about included: "The band: 88 to 88px on a phone, 96 to 110 on a tablet, 100 to 129 on desktop." Measure them, don't work them out.
- **Something taken away counts**, and so does a default, a word on a button, an order and a shortcut.

With none, say `Nothing you already had has changed.` Look at the diff before you write that. The same lines open the PR body, under `## Changed for you`.

Two portfolio builds are why. One took the edit dot off the mouse and said so in its last lines, and it was asked back 21 minutes after the merge. One made a band taller on desktop while fixing it for phones, and was undone within the hour.
