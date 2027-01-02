<!--
The body of the build PR that /wrap opens. Write it to .atelier/pr-body.md and pass it
with --body-file. Delete this comment first. Fill every <placeholder>, then remove the
sections that have nothing in them.

The two lines at the bottom are required. Each starts at the left edge of its own line.
The PR gate blocks the PR until both are there and filled.

Merge danger is exactly "one-way door" or "two-way door", then a full stop, then a reason.
  One-way door: merging cannot be cleanly undone. A data migration, a deleted thing,
  something sent to people.
  Two-way door: a revert or a flag restores the old behaviour.
How to undo is the steps to back it out: the commit to revert, the flag to turn off.
If you are not sure which door it is, ask. A data migration, a deletion, or anything sent
to people is one-way even when the code reverts.
Any text in angle brackets counts as a placeholder, so write component names and links
without them (FilterBar, not the tag form).

A filled example (indented here so the gate does not count it):
    Merge danger: two-way door. The new filter ships behind a flag, and with it off the table is as before.
    How to undo: turn off the `table-filter` flag, or revert the merge commit.

The Lane line says which lane the build ran in: quick fix, logic, sketch first, or
sketch first, heavy. The gate checks it against the build's marker.

The Finding line is what this build ran into and what to do instead, or: none, and why. The
same words have to be in the branch's own file in the host's docs/atelier-findings/, committed, or the gate blocks.

A PR that says it makes something faster carries one more line, or the host's check refuses it (U95).
Each time is the middle one of three runs or more:
    Speed: the browser check | before 14.2 min | after 7.5 min | its GitHub job, 5 runs each

Reversals: none says no earlier pick was undone. With one undone, leave that line out and fill
the ## Reversals table instead.

Only when a locked file changed, one more line, read by the host's paperwork check (U70, U80).
The question the owner answered names each rule:
    Locked files: engine/ | asked: "May I change engine/ to fix the three rounding bugs?" | "yes, fix all of them" | 2026-12-23 13:13

Only when the owner asked for a change to content the CMS publishes, one more line (U112). The
question names each file, and it is the one that first showed the owner the change, so one yes is
enough (C116). Without that ask, put the files back as the main branch has them:
    Published files: content/studies/clinic.json | asked: "May I add the new field to content/studies/clinic.json?" | "yes, do that" | 2026-12-28 13:13

Before the PR opens, bash .github/atelier/pr-check.sh .atelier/pr-body.md says what GitHub's
paperwork check would refuse (U91).
-->

Lane: <quick fix, logic, sketch first, or sketch first, heavy>
Steps run: <each step of the lane that ran, as disciplines/lanes.md names them. A quick fix leaves out these six lines, except in a locked folder: there it says Critic, and has the Last fix and Critic read up to lines>
Steps not run: <none, or the rest. Why: the reason>
Gap test: <n gaps, n answered>
Last fix: <read by a fresh Critic, and what it said. Or none, the last pass asked for no change>
Critic read up to: <the commit the last Critic had in front of it. Code pushed after it goes to a fresh Critic first>
Test proof: <what test-proof.sh show prints, as disciplines/test-proof.md says. A quick fix leaves this out>
Not checked in the cloud: <blind walk, motion check. Only in a sketch first build made in a cloud container>
Models: <Builder and the alias it ran on, one per piece when the build was split, Critic and the alias, as disciplines/models.md says. A quick fix leaves this out>
Finding: <what bit. Instead: what to do>
Reversals: none

## Done when, proven

<Every PR keeps this section. One entry per thing the PR says is done: the command you ran and the line it printed. With no SPEC, write them free-form, the command in backticks and its output beside it. A bug that was fixed shows its before and after here, pasted from fix-proof.sh show. When the SPEC has a Core task done when line, one line per quoted string (or the whole text, if it quotes nothing), as - "the string": `the walk command` printed `the met line`. The PR gate checks each against the walk log, which must have met its check and ended after the last commit.>

## Changed for you

<What this PR changes that the owner already had and didn't ask to change, one line each: what it was, what it is now, and why. A size says both numbers at phone, tablet and desktop, measured. Or: Nothing you already had has changed. The merge ask opens with these same lines (U99, disciplines/asks.md).>

## Owed

<What can't be proven yet, one line each with why. A done-when string goes here as - "the string": why it can't be proven yet, in three words or more. The PR gate accepts that in place of a proof. Every line ends with who owes it and in which lane of the project, as Owner: Bernardo, this lane. The gate refuses a line with no owner, and one addressed to another lane has to be in that lane's status file too, word for word. A check handed to a person names one of real phone, by ear or real time; anything else is run by Claude and logged in the line as mock run <yyyy-mm-dd>: <what you saw>, Owner: Claude (U55). A line Claude owes is also in docs/atelier-status.md, word for word, or says Not filed: <why> before its Owner (U105). Two debts are owed by default: the hand check of a promise checked only against a fake, and a real phone for touch work, as - Touch on a real phone: what to try and where. against: preview. The forms are in disciplines/lanes.md. Delete this section when nothing is owed.>

## Hand check

<Only when Owed hands the owner something to try: a promise checked only against a fake, a real phone for touch, anything to do by hand. Run it yourself first, once, in the owner's browser (the Mac session, or computer use), and write what you did. Then a line Run first: <who>, <yyyy-mm-dd hh:mm>, a line Start: <the state it starts from, such as signed out, in a fresh window>, and numbered steps that each open with the tab: 1. [Tab A] <what to do and what to see>. The PR gate refuses Owed hand checks without all three. The owner still does the final look. Delete this section when nothing is handed over.>

## Floor

<The section from .atelier/floor.md, as it is: Gate e2e, Production build, Throwaway content, Sketch, Carry and Could not test, one line each. The form is in disciplines/lanes.md. In a cloud container the browser tests run too, before the push, with .github/atelier/cloud-browsers.sh (U88), and Gate e2e says it was the container's browser. The PR gate checks every line of a build that has a lane. Delete this section when the build has none.>

## Sketch beside build

<Only when the SPEC's Sketch line names a folder. Paste what sketch-pair.sh show <commit> prints: the picked still and built.png side by side, then - Changed since the pick: what a person would notice, colour, line weight, size and density included, or none and why. After a walk that struggled, also its Rough walk line, with where it struggled. The PR gate blocks without them. Delete this section when there is no sketch.>

## Reversals

<One table row per call that flipped, under the header | When | What flipped | Caught at | Cost |, the same rows as in the branch's file in docs/atelier-findings/. The form is in disciplines/lanes.md. Delete this section when nothing flipped, and the Reversals: none line when something did.>

## Critique

<The Critic's verdict line and the ranked findings, one line each.>

## Verdicts

<The user's verdict on each finding and each assumption, as given in /wrap step 3. A verdict the user handed to Claude gets its own line, Claude's call: <what Claude decided>. Handed over: "<the user's words>". Delete that line when the user gave every verdict.>

## Deferred

<Findings marked `later`. Delete this section when there are none.>

## Not addressed

<Findings with no verdict token. Delete this section when there are none.>

## Not checked

<One line per transition the SPEC marks not filmable, as "- name: not filmable, the SPEC's reason". The PR gate blocks without it. Delete this section when there are none.>

## Learning

<Link to the learning PR from step 4, or "no learning PR". Delete the line when step 4 did not run.>

## Learning proposals, undecided

<The proposals the user did not answer, verbatim. Delete this section when there are none.>

## Merge danger

Merge danger: <one-way door or two-way door>. <why it is, or why it is safe to back out>
How to undo: <the steps, for example the commit to revert or the flag to turn off>
