# SPEC: data from outside the page

Read this at step 5 of the SPEC interview, when the screen shows data from outside the page.

Make the ugly cases explicit, one question each:
- The longest realistic string. Ask for the longest real value of each field that shows text (a name, a title, an address) and its length, not a made-up long one.
- Missing optional fields. Which fields can be absent, and what shows instead.
- Counts of 0, 1 and many. Ask what many means in numbers.
- Where the fixtures come from. A real API response or schema the user can point at, saved as a file. Never invent the data. If the user has no real shape yet, that goes in Open questions with an owner, and the block still names the source it is waiting for.
Each case that applies also becomes a state under `States to cover`, so the render harness shoots it. Use these exact names: `longest string`, `missing optional fields`, `one item`, `many items`. Count 0 is the standard `empty` state, so keep `empty` and do not add a second name for it. If another state already shows what count 0 looks like (zero items always means the handoff card), write `Counts: 0 covered by <state>: <reason>; 1 and many, ...` on the user's yes, drop `empty`, and keep that state in the list. The reason is at least three words. Add the new states to the list you confirmed in step 4 and say you did.
