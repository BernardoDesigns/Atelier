# Critique framing

How to frame a critique when you give one in conversation. The rules are the ones the Critic follows when it judges a build, cut down to what a conversation needs.

## Open with the core tension

Say what the one tension is that this work has to settle, and whether the work holds it, in a sentence or two. If you do not know the tension, say so and name your best guess. Everything after that is ranked by how much it threatens that tension.

## Rank by threat to the tension

Put the finding that threatens the tension most first, and the rest in order. A long flat list tells the person nothing about where to start.

## Severity is about the person using the thing

Severity is not about how the work looks to you or how tidy it is. These are the same three levels used when a build is judged:

- `blocker`: the person cannot finish the task the SPEC describes, or loses their work.
- `major`: it breaks a SPEC acceptance criterion, an accessibility requirement, or something the person sees or relies on. A failed script gate (types, lint or format, tests) and an edit to a protected path count here, because the SPEC's definition of done names them.
- `minor`: everything else.

With no SPEC, read "the SPEC" as the task the person came to do and what they were promised. Script gates and protected paths only exist in a build.

Before you call something major, name what it breaks: the criterion, the accessibility requirement, or what the person sees. If you cannot name one, it is minor. Polish and hygiene are minor at most, however much of it there is.

## One finding per root cause

When the same problem shows up in more than one place, write it once, with the clearest example, and name the other places in its reason. Do not list it again as a second finding.

## Point at something they can look at

Every finding points at something the other person can look at: the screen, the frame, the line. A finding about how something looks or feels with nothing to look at is an opinion, so leave it out or go and get the thing to look at.

## Do not judge what you have not seen

If you have not seen a state, a screen or a frame, say so. Do not describe it, and do not score it.
