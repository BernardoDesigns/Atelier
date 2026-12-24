<!--
The record of one sketch round, written by Eames or Rand to docs/sketches/<surface>/sketch.md in the
host repo, beside kill-lines.md and the picked sketch. How the round runs:
~/.claude/atelier/disciplines/sketch-round.md. Delete this comment first. Then, from the host repo's
root, run python3 -I -B ~/.claude/atelier/guardrails/sketch-check.py docs/sketches/<surface>
-->
# Sketch: <surface>

## Inputs

- User: <a real person and their situation, never just "users">
- Arrives from: <the link, page or state they come from, and whether they are signed in>
- Options: <how many are on the sheet, two or more>
- Finish: <wireframe or polished>
- Surface: <the one surface, by name>
- Real components: <names, split by commas, or: none, everything is new>
- Look: <the named look, or: structure only>
- Kind: <flat or interactive, or promoted for a Sketch the owner validated (one option, disciplines/tracks.md)>
- Sheet: <the sheet with every option on it: a file in this folder, or an https link>

## Life

<the walk, disciplines/walk-the-house.md: one line per stop, in this order: Arrive, Empty, First, Crowded, Broken, Return>
<- <stop>: <what they see> | next: <what they can do> | feels: <word>; or - <stop> | does not happen: <reason>; or - Empty: same as Arrive>
<Hardest: <stop>, because <reason>>

## Jobs

<one line per new part: - <part> | job: <..> | also on: <..> | never: <..>. With none: none, no new parts>

## Options

<one line per option: - opt-1 | structure: <what is on it, in what order, what comes first> | assumes: <each assumption, split by semicolons>>
<optional, one line at most, for what every option has in common: Shared: <the note>>

## Existing UI

<one line per real component named above: - <name> | from: <its path inside the repo, read from the repo's root, or an https link> | states: <the states shown>. With no existing UI, the one line: none, everything is new>

## Pick

- Pick: <opt-n, the one kept>
- Shot: <a .png still of the pick in this folder, one line per still, ending " | stop: <stop>" for the Life stop it shows>
- Faked: <a stop the sketch fakes: <stop> | <what>. Leave the line out when none is faked>
- Source: <the .html page in this folder for an interactive sketch. For a flat one: the https link to the frame, a file in this folder, or the path inside the repo of the file it was drawn in, such as its story>
- Setting: <name> = <value, as the owner left it; one line per setting. A flat sketch with none has the one line "- Settings: none">
