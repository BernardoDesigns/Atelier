# The try-it list

What the owner still has to try by hand, in the host's `docs/atelier-try-it.md` (or `docs/eyeball-list.md`). A list that only grows is a list nobody reads: the portfolio's reached 81 lines (U100).

## What goes on it

Only what needs the owner:

- **Their phone.** A real one. An emulator is a preview.
- **Their ears.** A screen reader, or anything that makes a sound.
- **Real time.** A clock, a limit that lifts, a day that turns.
- **Their eyes or an account of theirs.** End the line with `Needs: <their eyes on what, or which account>`.

Claude runs everything else before the PR opens, and logs it as a mock run (`lanes.md`). "I only tried it in a simulated browser" is a reason to run it better, not a reason to hand it over.

`pr-ledgers.py` refuses a new line that says none of the four. Each line says what to open, what to do and what to see, so nobody has to read the PR.

## Ticking it off

**When the owner says they used something, the thread they said it in ticks its line.** "The menu works great on my phone" ticks the phone menu, whoever built it. Move the line to `## Done` with the date and their words, in that thread's next PR, and say in one line which one you ticked. If you can't tell which line they mean, ask.

- Using it counts. Saying they saw a screenshot of it doesn't.
- A problem they report leaves the line open until they have tried the fix.
- Never tick a line on your own word.

## Handing it over

The owner gets what is left as one batch at the end of a stretch, grouped by where they do it (one round on the phone, one at the desk), not a line at a time.

## Sorting a long one

At ten open lines or more, sort before adding another. Each line is one of three:

- **Done.** A later build replaced it, or the owner already said it works. Quote what says so.
- **Claude's.** Run it now, and move it to Done with the date and what you saw.
- **The owner's.** It names one of the four. Two lines that one visit answers become one.

Show the owner the three counts and only their own pile.
