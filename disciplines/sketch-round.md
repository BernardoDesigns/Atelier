# Sketch round

Several cheap sketches of one surface, side by side, before anyone writes a SPEC. The owner kills most of them, and the one that is left feeds the SPEC. Think of it as paper models before the foundation is poured: moving a wall costs nothing here.

Whoever is running the session (Eames or Rand) runs the round in their own voice. How you ask is in `~/.claude/atelier/disciplines/interview.md`.

## When

- For something new that a person will look at. Offer it in one line before the spec interview, and start only on a yes. When the owner asks for sketches outright, start.
- Not for logic with nothing to see, and not for a small fix whose value is already picked.
- A sketch round is the Sketch track (`~/.claude/atelier/disciplines/tracks.md`) with two or more options side by side. One working sketch, hosted to share, is the same track with one. A promoted Sketch is recorded here with `Kind: promoted` and its one option.

## Who, and from where

Every round opens with two lines, before the five inputs and before anything is drawn:

- `User:` a real person and their situation, for example `User: a recruiter skimming the index on a laptop between calls`. Never just "users", "people" or "customers". The interview asks about the person later; the sketches come first, so they have to start from someone.
- `Arrives from:` the link, page or state they come in from, and whether they are signed in, for example `Arrives from: a link in an email to the home page, no sign-in`.

Say both back and ask only for what the session doesn't know, with a `Recommended:` line. The first frame of every option shows that arrival: the state the person lands in, before they do anything. The SPEC carries both lines over, word for word, into User and core tension. Source: Canon S4b-2b, where the pick turned on exactly this, "a user has to sign in first before they ever see a ask question box".

## The five inputs

Settle these before you draw. Say back what the session already knows, and ask only for what is missing, one at a time, each with a `Recommended:` line.

1. **How many.** Two or more, usually 3 to 5. One picture is not a round: there is nothing to choose between.
2. **Wireframe or polished.**
3. **The one surface,** by name. Two surfaces are two rounds.
4. **Which real components must appear.** Look in the host repo first, then name them. `none, everything is new` is an answer.
5. **The look.** A named look (the host's `docs/direction.md` when it has one), or `structure only`.

## Flat or interactive

Pick by what has to be judged, and say which one and why.

- **Flat,** for layout and hierarchy: Figma frames, or Claude Code's `/design` artboards. `/design` is a preview and its picks are saved by hand.
- **Interactive,** when motion or feel is the question: one self-contained HTML page with the options on it and a control for every value worth tuning (duration, distance, easing, size). Each control shows its current value, so the owner can read the pick's settings off the page. Give the owner the file to open. Never start a server for it.

A playable sketch settles feel, not edges. It says nothing about the empty, crowded or failed state, so the SPEC after it still lists its states and the Critic still runs on the build.

## Hard rule: UI that already exists is never redrawn

A sketch that shows UI which already exists is built from the real components, state by state. Drawing by hand is only for the parts that are new.

- Real means the component itself: imported from the host's code, its story, its instance from the Figma library, or a capture of the running build. A lookalike made from boxes and text is a redraw, however close it is.
- List every existing component on the sheet with where it came from and which states are shown.
- If you can't get at the real one, say so and stop. Leave it out and label the gap, or ask the owner for a way in. Never fill the gap by hand.

Source: portfolio finding P47. A publish bar redrawn by hand showed signals the real bar does not have, and put settled ones in doubt.

## Draw the options

- Put every option on one sheet, side by side, at the same size and with the same real content, labelled `opt-1`, `opt-2` and so on. Each option's first frame is the arrival from `Arrives from:`.
- Options disagree about hierarchy or structure: what is on the surface, how it is grouped and ordered, what comes first, how a person moves through it. Colour, type, spacing and copy tone are not a difference. Write each option's structure in one line first. If two lines say the same thing, you have one option.
- In an interactive round the structure is how the thing behaves: what moves, from where, set off by what. The same motion at two speeds is one option with a setting.
- If you can't find as many as were asked for, draw fewer and say so. Never pad with a repaint.
- Each option lists what it assumes: anything the owner did not say that the option depends on. Show the assumptions beside the option, not at the end.
- A look given to a state at one width, such as a search match in light blue on a phone, gets a question before the pick is written down: what do the other widths show? Write the answer as a `Setting:` line (U58). Canon's Wiki shipped that colour on phones only, because nobody had asked.
- What every option has in common goes on one `Shared: <note>` line under the options in `sketch.md`, for example `Shared: home is the same in both`. One line at most.
- A sheet that the cloud side or another thread has to see is committed and pushed in the host's `docs/sketches/<surface>/`. A file sent from a session on the Mac does not reach a project thread.

Show the sheet, name the one you would pick and why in a line, and wait.

While the pick is open, the parts no option changes can always be built. The option you recommend can be built only when switching to another one is a styling change, and the message that shows it says so. Anything dearer waits for the pick.

## The kill lines

Ask for one line per option in one reply: `keep opt-<n>`, or `kill opt-<n>: <reason>`. One option is kept. A reason is at least three words and the owner's own. `kill all: <reason>` ends the round with no pick.

A pick said in a sentence counts too: `my choice is opt-<n> because <reason>`, and the same with `my pick is`, `I pick`, `I like`, `I prefer` or `going with`. `opt 2` and `option 2` name `opt-2`, the reason may follow `because`, `since`, `as`, `with`, `but` or a dash, and the pick may sit inside a longer line. It keeps that option and kills every option with no line of its own, each with that reason exactly as written, typos included. Other talk in the same reply is left out when it names no option. Two things are still refused, never guessed at: a line that names an option and does not parse, and a line straight under a kill or a pick with no blank line between, since it may be the rest of the reason.

Never parse the reply by eye, and never write, soften or shorten a reason. Write the reply unchanged to `.atelier/kill-reply.txt` with the Write tool, make sure the folder `docs/sketches/<surface>/` exists, then run this as the only command on the line:

`bash ~/.claude/atelier/agents/tests/parse-kill-lines.sh --file .atelier/kill-reply.txt --out docs/sketches/<surface>/kill-lines.md --sketch <surface> opt-1 opt-2 ...`

A non-zero exit means it could not read the reply: show its message and ask again. If it also prints `Would record, with --loose:`, show those lines word for word and ask `record this?` first; on a yes, run the same command again with `--loose` added. On exit 0, show the owner the option lines it printed, word for word, and every `left out as talk` line, so they see what was recorded and what was not. If the owner wants parts of two options, draw that as a new option and run another round. A new round first moves the old file aside as `kill-lines-round-<n>.md`, with `mv`. Nothing is deleted.

## What the round leaves behind

A folder in the host repo, `docs/sketches/<surface>/`, named in lowercase with hyphens. It is committed with the SPEC, since the build and the Critic both read it:

- `sketch.md`, filled from `~/.claude/atelier/templates/sketch.md`.
- `kill-lines.md`, written by the parser and by nothing else.
- The picked sketch: a still of it for every state the sheet shows, and the HTML page when it was interactive. A flat pick's `Source:` is its link, a file in the folder, or the path inside the repo of the file it was drawn in, such as `stories/EditFrame.stories.tsx`. A path that leads out of the repo is refused, for `Source:` and for an existing component's `from:`. A Figma link alone is not enough. A link can change after the pick, and the Critic can't open it.
- The pick's settings, every value as the owner left it.

Then run `python3 -I -B ~/.claude/atelier/guardrails/sketch-check.py docs/sketches/<surface>` from the root of the host repo, and fix every line it prints. The round is closed only at `sketch: ok`. It checks that the record is complete. It can't see whether a component was redrawn or whether two options are a repaint, so look at the sheet yourself for those two.

End by saying where the pick is, and offer the spec interview in one line. Start it only on a yes.
