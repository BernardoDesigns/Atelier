# Assumptions

One entry per choice the SPEC did not specify, and one per component or token built that the system does not have. The Builder appends entries to `.atelier/assumptions.md` as it works. Ids run `A1`, `A2`, `A3` in order, so a verdict like `A2 wrong` points at one entry.

## A1
- Choice: <what was decided>
- Why: <one line>
- Kind: <unspecified | invented-component | invented-token>
- Where: <file path>
- Verdict:

## A2
- Choice: <what was decided>
- Why: <one line>
- Kind: <unspecified | invented-component | invented-token>
- Where: <file path>
- Verdict:

An invented piece also carries `- Name: <its name, as the SPEC writes it>`. The definition of done refuses one the SPEC neither names nor allows with a `New components: allowed, <what for>` line: the Builder hands back a gap note for those and builds nothing.

A render warning left standing is one line, anywhere in the file, quoting the warning's opening words from the manifest (24 characters or more) and naming its cause. When nobody has looked into it yet, the line names who will and by when. "Not looked into" is not a reason.

- Warning: "<opening words>" | reason: <the cause, three words or more>
- Warning: "<opening words>" | owner: <who>, <yyyy-mm-dd>

The "two states, one picture" warnings can share one line, with the number the manifest has:

- Warnings: same picture | reason: <the cause, three words or more> | covers: <how many>

In diverge mode each option has its own `.atelier/assumptions.md` in its own worktree.

The Verdict line stays blank until `/wrap`, where it becomes `right` or `wrong`. An entry not mentioned in the verdict line counts as right.
