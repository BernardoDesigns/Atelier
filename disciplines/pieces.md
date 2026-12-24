# One build, more than one model

A build can hold a hard piece and an easy one. When they clearly differ, each gets the model that fits it, one after the other, and one last run joins them. Every handoff costs a fresh read and risks a mismatched seam, so most builds keep one model.

## When to split

For the session that runs the build command, while it picks models (`models.md`). Split only when all of these hold:

- Picked on their own, the pieces land on different models. Two pieces on the same model are one piece.
- Each piece has its own files. A file two pieces need belongs to the earlier one.
- The lighter piece is about 80 source lines or more. Below that, the handoff costs more than it saves.
- There are two or three pieces. More than that is a SPEC to split.

Never split a quick fix, a revise pass, a diverge option, or a build where the owner named one model for all of it. If you can't tell, don't split.

Say the plan before the build opens and go on without waiting, or say `One piece: <why>` in the line that names the model. Once the build is open, write the plan to `.atelier/pieces.md` with the Write tool:

```
Pieces: 2
1. Reading uploads and answering | files: lib/upload/, app/api/answer/ | opus | why: data and failure cases
2. Empty state and file added message | files: components/front-door/empty.tsx | sonnet | why: small, parts the host has
Join: opus
```

Every state and criterion in the SPEC belongs to one piece. The hardest piece goes first, so the later ones build on the real thing and never on a stand-in.

## Running them

1. Run `builder` once per piece, in order, one at a time, with that piece's model and this prompt: `Piece <n> of <total>: <SPEC path>. Read ~/.claude/atelier/disciplines/pieces.md and .atelier/pieces.md first.` Two at once would write over each other on the one branch.
2. Then run `builder` on the strongest model the pieces used, with the prompt `Join: <SPEC path>.` and the same second sentence.
3. All of that is one Builder pass. Anything that stops a Builder (a gap note, the stop line, a split proposal, a big decision) stops the build as always, and the pieces after it wait.
4. Run one Critic, on the finished whole, never on a piece. Add one line to what it gets: `Built in pieces. Seams: <each place two pieces meet>`.
5. A revise pass is one Builder, on the strongest model among the pieces that have a finding.

The gap test runs once, for the whole SPEC, on the join's model. The report and the PR say who built what: `Models: Builder opus (uploads), sonnet (empty state), opus (join), Critic opus`.

## If your prompt starts with `Piece`

Your own file still holds, with these changes:

- Build your piece and nothing from another one. Change only the files your line names, and new ones beside them. If you need a change in another piece's file, don't make it: write it as a `Seam:` line for the join.
- Read what the earlier pieces wrote before you start: their notes in `.atelier/pieces.md` and the code they committed. Use their names, types and parts as they are.
- Carry on the numbering in `.atelier/assumptions.md`.
- Leave the branch working: your tests written, the type check and the tests passing, everything committed.
- Skip the render loop, the walk plan and the promise checks. The join does them. When the SPEC lists motion, piece 1 writes the render plan and makes the motion baseline before its first edit.
- The size counts cover the whole branch, and so does the stop line.
- Add your notes under your line in `.atelier/pieces.md` with the Edit tool: `Hands over: <the names, types and parts the next piece uses>`, and a `Seam:` line for each thing that has to line up.

## If your prompt starts with `Join`

You build no new piece. You make the pieces one thing:

- Read the whole diff and every `Seam:` line. Settle each one, and write how beside it.
- Look for what two hands leave behind: two names for one thing, the same helper twice, a state one side sends and the other never shows, spacing or wording that changes where the pieces meet, focus lost as one hands over to the other.
- Check every state and criterion in the SPEC against the build. One that no piece built is yours.
- Then do everything your own file asks at the end of a pass in this lane: renders, motion, walk plan, tests, promise checks, size and the hand-back. Never make a motion baseline here.
