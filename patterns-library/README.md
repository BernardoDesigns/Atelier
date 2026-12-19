# Patterns Library

v0.2, 2026-12-19. One entry: touch-target-size. Moved into Atelier from `~/LocalDev/plans/patterns-library/` (v0.1, commit ed3b5ab, study S-01).

A knowledge base of design standards. Agents look things up here and cite it instead of answering from memory, because memory sounds sure even when it's wrong. This is not the Canon app.

## Who wins

The host's own design system and contract files beat the library, and the library beats model memory. Spacing checks still take their scale from the host, never from here.

## Structure

```
patterns-library/
  README.md        this file: the structure, the answer contract, how to answer
  sources.md       one row per standard: who publishes it, how current it is, when we checked
  entries/         one file per question topic, e.g. entries/touch-target-size.md
  studies/         study logs, kept apart from the library content
  tests/check.py   the entry check (below)
```

Two kinds of record:

- **A source** says what a standard is and how current it is. It lives in `sources.md` and only there. Entries refer to sources by ID.
- **An entry** answers one topic. It holds the recommendation for each context, the rule for when the context isn't given, every claim with its verbatim quote, the disagreements, and the terms that trip people up.

## Answer contract

An answer from the library is done only when it has all four parts.

| # | Part | Pass check (yes/no) |
|---|---|---|
| A1 | Recommendation | Exactly one value, for the context the question asked. If the question left the context open, the entry's default rule picks it and the answer says which rule fired. |
| A2 | Source | The source ID and name, the section, and the verbatim quote the value rests on. When the source we read defers to another, both are named. |
| A3 | Currency | The claim's own date when it has one, else the source's date, plus the date we last verified it. If none exists, the answer says so. |
| A4 | Disagreement | Every other source in the entry that gives a different value, with its value and the reason it differs. |

## How to answer from the library

1. Find the entry whose `answers` list matches the question.
2. Work out the context from the question. If it isn't stated, apply the entry's default rule and name it.
3. Take the one value from the entry's recommendation table. Don't add values that aren't in the entry.
4. Look up the claim's date in the entry and the source in `sources.md` for currency.
5. Copy the entry's disagreement rows.
6. Check the four parts against the contract above before answering.

If no entry covers the question, or the entry doesn't cover the context, say so in one line and answer as memory, marked `not from the library`. Never pass memory off as an entry.

## Citing an entry

Anywhere an agent cites the library (a SPEC, a critique, an answer), it writes one line:

```
Library: <entry id> | <value> | <source id>, verified <yyyy-mm-dd>
```

<<<<<<< HEAD
`python3 -I patterns-library/cite.py "<the line>"` holds that line to the entry: the entry exists, the value is a bold value in its Recommendation by context table, the source is on that value's row, and the date is the entry's own `verified` date. The spec gate runs it on every `Library:` line in a SPEC, and the critique validator on every one in a critique's findings.

Who cites it: the spec interview (a criterion that rests on a standard), the Critic (a finding that rests on one), Eames and Rand. The Design Director gives no value on its triage card and leaves it to them.

=======
>>>>>>> origin/main
## The entry check

`python3 -I patterns-library/tests/check.py` reads every entry and refuses one that:

- has no `id`, `answers`, `contexts`, `sources` or `verified` in its front matter
- lacks any of the sections Recommendation by context, Default rule, Claims, Disagreements, Terms that trip people up
- cites a source ID that `sources.md` doesn't list
- has a claim with no verbatim quote, or no date column
- recommends a value from a source marked not verified

It checks the shape, not the truth. Whether a quote is really on the page is checked by reading the page, and the verified date says when.

## Growing it

New entries come from questions the agents actually got wrong in real builds: Canon findings, Critic notes, `failures.md`. Each entry passes the four checks, judged by the owner, never by the library itself.

## The airlock

Anything a study learns about the library goes in the Loop Ledger as an observation first, never as a direct edit. Every study names the library version it pinned. A change only one study supports stays provisional. Each observation gets the owner's verdict: promote, fix in Atelier, park or drop. The ledger is kept in the Loop Control project.

## Versions

| Version | What changed | Backed by | Date |
|---|---|---|---|
| v0.1 | Skeleton and first entry (touch-target-size) | S-01 | 2026-12-07 |
| v0.2 | Moved into Atelier. Fixes from S-01 verdicts (ledger numbers): terms section required (O-01), claim dates (O-02), two dates kept per source (O-04), read via and not verified (O-05), primary vs read source (O-06), edition vs first publication (O-09), the entry check (O-10) | S-01, owner's verdicts 2026-12-19 | 2026-12-19 |
