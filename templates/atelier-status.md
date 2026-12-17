<!--
The host project's status, written by /wrap in step 5 to docs/atelier-status.md and committed on
the build branch, so it lands on main with the merge. Delete this comment first.
It holds only what GitHub can't tell you. Never a commit hash, a PR's state or a branch head:
/wrap runs before the merge, so those are stale the moment the owner merges.
Four sections, in this order, at most 40 lines without the Owed ones. Check it before the commit with
~/.claude/atelier/guardrails/status-check.sh docs/atelier-status.md
A project worked on in lanes (a site and a cms, say) has one file per lane, and the title says whose
it is: "# Atelier status, cms lane" in docs/atelier-status-cms.md. See "What is owed" in
disciplines/lanes.md.
-->
# Atelier status

## Next

<one line: the next ticket or step, and who moves>

## Owed

<one line per thing owed, naming the ticket it waits for, from this PR's Deferred and Owed sections and the previous file's lines still open. One debt per line, each ending: Owner: Bernardo, this lane.>

## Decisions

<one dated line per owner call that outlives the PR (a split, a scope cut, an exception), YYYY-MM-DD first, newest last; older lines stay>

## Splits

<one line per ticket split: what each half carries and its estimate>
