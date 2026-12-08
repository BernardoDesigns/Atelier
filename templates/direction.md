<!--
One project's direction, written by Rand at the end of a sitting for a new visual identity, to
docs/direction.md in the host repo, on the user's yes. It is this project's taste only:
~/.claude/atelier/taste.md stays the house taste. Eames and the spec interview work inside it, and
the Critic audits renders against it and cites its lines by number, so keep one rule per line.
Seven sections, in this order. Delete this comment first. Before the file is final, run
bash ~/.claude/atelier/guardrails/direction-check.sh docs/direction.md
-->
# Direction: <project name>

## Mood

<one sentence: the core mood, every adjective held by a noun>

## Palette

<one line per color: - #RRGGBB <name> | only on: <the places it may appear>. A place the line doesn't name is a place the color never appears.>

## Type

<one line per face: - <face> | job: <what it sets> | limits: <sizes, weights, and where it never goes>. A job the line doesn't name is a job the face never does.>

## Light and motion

<one line per rule: how light falls (shadow, glow, contrast) and what moves, how far and how fast>
<exactly one line, settled before any motion is built: - Motion stack: <what moves the page> | checked: <the part Atelier's motion audit checks in full, or none> | partly checked: <or none> | filmed only: <or none>. CSS transitions, CSS animations and Web Animations are checked. CSS scroll-driven animations are partly checked: easing yes, duration no, since scroll is not time. framer-motion is partly checked: opacity and filter yes, script-driven transforms no. GSAP, Lenis and any other requestAnimationFrame library is filmed only, never token-checked.>
<only when the stack has GSAP, one more line: - GSAP skills: GreenSock's official skills are vetted and pinned before install, Builder only.>

## Motifs

<exactly three lines, one recurring device each, and where it recurs: - <motif>>

## Never

<exactly five lines, each - Never: <a thing this direction never does>>

## References

<one line per reference, at least one, each found in a live gallery during the sitting and never from memory: - https://<link> | by: <designer or studio> | take: <its signature, the one thing we borrow> | not: <what we leave behind> | seen: <still or live>. The link is bare, with no angle brackets. seen: live only when the page was opened in a browser and watched; a gallery still or fetched page text is seen: still, and vouches for look only, never motion.>
<optional, at most one plain line that does not start with a dash: a note about the references, for example where behavior comes from instead.>
