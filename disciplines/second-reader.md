# Second reader

Who reads the code nobody has read yet, and what a cloud build says it couldn't check. `lanes.md` and the build command point here.

## The last fix (U104)

When the Critic's last pass asks for a change, the code that answers it is the only code no second reader saw. So after the last commit, run a fresh `critic` on that fix alone. It doesn't count as one of the three passes. Give it:

- the diff since the pass that asked, saved to `.atelier/last-fix.diff`
- the finding it answers, word for word
- these words: `Code-only review of one fix. Say whether it answers the finding and whether it breaks anything beside it. No scores and no Trace. Open with "Last fix: holds" or "Last fix: does not hold", then each finding with its Diff: line.`

If it doesn't hold, fix it, then have the new fix read the same way. After a second one that doesn't hold, stop and show the user. The PR body says which it was, and the check refuses a PR without it:

- `Last fix: read by a fresh Critic, <what it said>`
- `Last fix: none, the last pass asked for no change`

## A quick fix in a locked folder (U107)

A quick fix skips the reviews, but not when it changes a file under a locked rule. There a fresh `critic` reads the diff after the last commit, as a code-only review, with the fix in one sentence instead of a SPEC. The body says `Steps run: Critic` and has its `Last fix:` line. It owes no gap test. Refreshing the CI kit's own copies isn't counted.

## In a cloud container (U109)

When `CLAUDE_CODE_REMOTE` is `true`, the blind walk and the motion check are dropped: neither runs there against Storybook. Record the walk as `not walked: a cloud build, the walk doesn't run here`. The PR body says so in both sketch first lanes:

- heavy: `Not checked in the cloud: blind walk, motion check`, and the walk goes on `Steps not run:` too
- the light one: `Not checked in the cloud: motion check`
- when they did run, or nothing moves: `Not checked in the cloud: none, <three words or more>`

Never call them checked another way.

## A host with a PR check of its own (U98)

Such a host has `.github/atelier/pr-steps.sh` from the CI kit (`install.py --tests-only`). It asks for the steps lines and `Last fix:` on every PR, and reads the lane in the host's own words. Run it on the draft before the PR opens: `bash .github/atelier/pr-steps.sh <body file>`.
