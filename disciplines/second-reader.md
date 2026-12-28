# Second reader

## The last fix (U104)

When the Critic's last pass asks for a change, no second reader saw the code that answers it. After the last commit, run a fresh `critic` on that fix alone. It doesn't count as one of the three passes. Give it:

- the diff since that pass, saved to `.atelier/last-fix.diff`
- the finding it answers, word for word
- these words: `Code-only review of one fix. Say whether it answers the finding and whether it breaks anything beside it. No scores and no Trace. Open with "Last fix: holds" or "Last fix: does not hold", then each finding with its Diff: line.`

If it doesn't hold, fix it, then have the new fix read the same way. After a second one that doesn't hold, stop and show the user. The PR body says which it was, and the check refuses a PR without it:

- `Last fix: read by a fresh Critic, <what it said>`
- `Last fix: none, the last pass asked for no change`

Either way it says `Critic read up to: <commit>`, the last commit a Critic had in front of it (U113). Later code, a lint fix too, goes to a fresh `critic` first, or the check refuses the PR. Docs and main merged in don't count. Only the owner waives it: `Critic read up to: <commit>, the rest on the owner's word: "<their words>"`.

## A quick fix in a locked folder (U107)

A quick fix skips the reviews, but not when it changes a file under a locked rule. There a fresh `critic` reads the diff, code-only, with the fix in one sentence as its SPEC. The body says `Steps run: Critic` and has both lines above. No gap test. Refreshing the CI kit's own copies isn't counted.

## In a cloud container (U109)

When `CLAUDE_CODE_REMOTE` is `true`, the blind walk and the motion check don't run. Record the walk as `not walked: a cloud build, the walk doesn't run here`. The PR body says so in both sketch first lanes:

- heavy: `Not checked in the cloud: blind walk, motion check`, and the walk goes on `Steps not run:` too
- the light one: `Not checked in the cloud: motion check`
- when they did run, or nothing moves: `Not checked in the cloud: none, <three words or more>`

Never call them checked another way.

## A host with a PR check of its own (U98)

Before the PR opens, run `bash .github/atelier/pr-steps.sh <body file>` and `python3 .github/atelier/read-up-to.py <body file> origin/main`.

If `published-content.py` is there (U112), before a push: `python3 .github/atelier/published-content.py - origin/main`.
