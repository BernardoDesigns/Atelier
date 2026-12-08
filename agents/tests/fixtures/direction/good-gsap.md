# Direction: Harbor Line Ferries

## Mood

A tide table you can trust at 6am: plain numbers on painted steel, with one signal orange for the thing you must not miss.

## Palette

- #1B2A33 Hull | only on: body text, timetable numerals and the wordmark
- #F2EFE6 Deck paint | only on: page and card backgrounds
- #E8562A Signal | only on: departures under 15 minutes away and the one primary button per screen
- #8FA3AD Fog | only on: rules, dividers and past departures

## Type

- IBM Plex Mono | job: every timetable numeral, fare and countdown | limits: 16px to 56px, tabular figures, never in running text
- Atkinson Hyperlegible | job: body text, labels and buttons | limits: 15px to 20px, regular and bold only

## Light and motion

- Flat light: no drop shadows, depth comes from a 1px Hull rule and never from blur.
- Every timetable numeral holds a contrast of 7:1 or more against its background.
- Only the next-departure row and the route map move: the row slides up 8px in 200ms when the time rolls over, and the route draws itself as the map scrolls past.
- Motion stack: CSS transitions for the row, GSAP ScrollTrigger for the route map | checked: the CSS transitions | partly checked: none | filmed only: GSAP, the whole route map
- GSAP skills: GreenSock's official skills are vetted and pinned before install, Builder only.

## Motifs

- Tide-table numerals: tabular figures set large, in every timetable, fare and countdown.
- The waterline rule: one 1px Hull line under each section heading, broken once where the heading ends.
- Pier numbers in a filled circle, beside every departure and on every map pin.

## Never

- Never: photos of sunsets, gulls or anything a stock search for "ferry" returns.
- Never: a gradient, in any color, on any surface.
- Never: Signal orange on anything that is not time running out or the primary action.
- Never: corners rounder than 2px on a card or a button.
- Never: an icon standing in for a word in the timetable.

## References

- https://gallery.example/north-sea-tide-tables | by: Example Studio | take: tabular numerals set as large as the headline | not: its navy on navy, too low in contrast for 6am | seen: still
- https://gallery.example/river-crossing | by: A. Example | take: a route that draws itself as you scroll | not: the sound design | seen: live
The row's 200ms slide comes from the SPEC, not from a reference.
