# Walk the house

Every piece already gets its states. This walks the whole view before anything is drawn: how it lives from the first visit to its worst day, and what each part is for. Think of a house: the SPEC inspects every room, the walk goes through the front door and out the back, and finds the room with no door.

Eames runs it for product views, Rand for brand surfaces. It comes right after the `User:` and `Arrives from:` lines of a sketch round, before the five inputs. On the Sketch track with one working sketch, it comes before the first line of code and goes in the hand-over, above the `Faked:` lines. A quick fix and logic with nothing to see skip it.

Say back what the session knows, and ask only what is missing, one question at a time, each with a `Recommended:` line, as `interview.md` says. It takes about five minutes for a new view, less for a change.

## Life: six stops, always these, in this order

```
## Life
- Arrive: <what is there before they do anything> | next: <what they can do> | feels: <word or short phrase>
- Empty: <the view with nothing in it yet> | next: ... | feels: ...
- First: <the moment the first thing lands> | next: ... | feels: ...
- Crowded: <the view at the real "many", with the number> | next: ... | feels: ...
- Broken: <each way it fails, split by semicolons> | next: ... | feels: ...
- Return: <coming back later: what is kept, what is gone> | next: ... | feels: ...
Hardest: <stop>, because <reason>
```

- **No dead ends.** Every stop has a `next:`, and the way out counts. `next: nothing` is refused: a stop with no way forward and no way out is what this walk is for.
- **feels:** is the emotional register Eames names for tone-setting screens, given to every stop.
- **Empty** may be the one line `- Empty: same as Arrive` when the person lands in it.
- **A stop that can't happen says why:** `- Return | does not happen: <reason, three words or more>`, on the owner's yes. Arrive always happens.
- **Crowded carries a number,** the owner's real "many", never the size of a seed file. When nobody knows yet: `Crowded: many = unknown, asked in the SPEC; <what the view does>`.
- **Broken lists the real failures,** not "error": a file it can't read, a network drop, a model with no answer, a limit hit. One stop, every failure.
- **Hardest** names the stop where the options are most likely to go wrong, and why. Every option on the sheet draws it, beside its arrival frame, so the owner picks on the view's worst day too.

For a brand surface, Rand reads the same six stops: Empty is the page before its images or content arrive, First is the hero loaded, Crowded is the longest headline and the most cards, Broken is a missing image or a mail client that strips styles.

## Jobs: what each new part is for

```
## Jobs
- <part> | job: <one verb phrase> | also on: <other views it lives on or will, or "this view only"> | never: <what it must never do>
```

- One line per new part, or a part whose job changes. With none, the one line `none, no new parts`.
- **One job.** A job that needs "and" gets a question: split the part, or say which job wins.
- **also on:** a part that will live on a second view is designed for both now, or says `<view>, designed later`, so the second view starts from a question.
- **A part that already exists with another job** is named and asked about before anything is drawn: reuse it as it is, change its job (a contract change, C107), or make a new part.

## What it feeds

- **The pick.** The picked option has a still for every stop that happens, each written `- Shot: <file> | stop: <stop>`, or `- Faked: <stop> | <what the sketch fakes>`.
- **The SPEC.** The homework says back each stop as the state it maps to, so the stops become states without being asked twice. The five visible states stay: they are per piece, the walk is per view.
- **The gap test.** A stop with no still and no SPEC line is a gap.

`python3 -I -B ~/.claude/atelier/guardrails/sketch-check.py docs/sketches/<surface>` checks both blocks. A host's CI refuses a new sketch folder without them (`--new`). Source: plan P3 (U72), the owner on 2026-12-24.
