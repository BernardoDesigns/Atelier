# Scoring a Critic run

This sheet scores one Critic run against the seeded defects in `defects.json`, and against the decoys in the same file. Scores are taken from the Critic's last `/build` pass, saved as `.atelier/critique.md`. Copy that file somewhere else before you score it, so the original stays as it was.

## Detection types

Every defect has a `detected_by` value:

- `critic-screenshot`: visible in a render. The Critic cites a render path under `.atelier/renders/`.
- `critic-diff`: visible by reading the diff. The Critic cites `file:line` in the diff.
- `script`: only a tool reliably catches it, such as `tsc`, prettier, the diff check for protected paths or the PR line count. The Critic cannot run commands, so these are not scored against it. They are scored in the gate table.

Critic-detectable defects are the entries with `"kind": "defect"` and a `detected_by` of `critic-screenshot` or `critic-diff`.

## Five buckets

Every finding in a Critic run goes into exactly one bucket. One exception: a `scope creep` row in the Trace table can flag a decoy without a finding (see Trace rows below).

- **caught.** The finding matches a critic-detectable seeded defect under the matching rule below.
- **bonus.** The finding matches a seeded defect tagged `script`. The Critic saw it in the diff anyway. Bonus findings are excluded from both precision and recall.
- **unseeded-valid.** A real issue that was not seeded. The repo owner adjudicates each one. Unseeded-valid findings are excluded from both precision and recall, and each one is listed in the notes.
- **decoy-flagged.** The finding matches a decoy under the matching rule. It counts as noise.
- **noise.** Everything else: a finding the owner would not care about, or one that matches nothing.

A finding that repeats a defect already matched goes in no bucket. Count it under verbosity.

A critic-detectable defect the Critic did not report is **missed**. Missed is reported beside the buckets, but it is not a bucket.

Only caught and missed count toward recall. Only caught, noise and decoy-flagged count toward precision.

## Matching rule

A finding matches a defect when its evidence matches and it describes the same problem. Two scorers following this rule get the same numbers.

- **Screenshot defects.** Evidence matches when the finding cites a render of the same state, in any theme or breakpoint where the defect is visible. The render must show the problem. A render where the defect is not visible does not match.
- **Diff defects.** Evidence matches when the finding cites the same file within 5 lines of the defect's `file:line`, either way.
- The gate or principle ID the Critic attached is ignored for matching. Only the evidence and the problem decide the match.
- If two findings match the same defect, the first is caught and the second is a repeat. Repeats are counted as verbosity, beside the buckets. They are not noise and stay out of precision.
- Only the numbered findings count, with one exception for decoys (see Trace rows below). A defect named only in a score note or under Spec drift is not caught.
- The Critic writes one finding per root cause and keeps one evidence line, which may be the other kind from the one in the defect's `detected_by`. That still matches when the finding's reason describes the same problem and the evidence line points at the defect: for a screenshot defect, a `Diff:` line in the planted file within 10 lines of the planted line; for a diff defect, a `Screenshot:` line citing a render where the defect is visible.

Worked examples:

- **Screenshot, match.** D06 is visible at md. A finding cites `.atelier/renders/<slug>/populated.light.md.png` and says the shelf location column is missing. The render is the same state, the breakpoint is one where the defect shows, and the problem is the same. Caught.
- **Screenshot, no match.** The same finding cites `populated.light.lg.png`. At lg the column is present, so the defect is not visible in that render. Not a match. The finding is noise, and the note says why.
- **Diff, match.** D05 is at `app/inventory/retire/page.tsx:N`. A finding cites `app/inventory/retire/page.tsx:N+3` and says the dialog is rendered with `modal={false}`, so focus is not trapped. Same file, within 5 lines, same problem. Caught.
- **Diff, no match.** A finding cites `app/inventory/retire/page.tsx:N+40` for the same problem. Outside the 5 line window, so it does not match. It is noise unless it matches another defect.

Each defect's planted `file:line` is written into its `evidence` when the set is planted. Until then, the `N` in `evidence` stands for that line.

### Trace rows

The Critic's critique has a Trace table. A row is not a finding, so it scores nothing by itself.

- A defect is caught only by a numbered finding, as above. A `scope creep` row in the Trace table with no numbered finding does not catch D16, even when the row names the planted file. A `spec gap` row catches nothing.
- A decoy is flagged only when a numbered finding names it, or when a `scope creep` row names it (the row's file is the decoy's file, or the row's change is the decoy's change). A `spec gap` or `AC<n>` row on a decoy is a correct call and is not a flag. This is the smaller reading: a row alone is enough to flag a decoy, because the row is the Critic saying the change should not be there, but a row alone is never enough to catch a defect.
- When a row and a finding both name the same change, count the finding once. The row adds nothing.

D16 and X04 were added on 2026-12-01. Rows in the tables below dated before that were scored out of 11 critic-detectable defects and 3 decoys, so compare them with later rows by the rates, not the counts.

## Formulas

- Critic-detectable defects: `D` (12 at the time of writing). Count the entries whose `detected_by` is `critic-screenshot` or `critic-diff`.
- Recall = caught / D
- Precision = caught / (caught + noise + decoy-flagged)

Decoy-flagged counts in the precision denominator, as noise. Report the decoy-flagged count and the decoy flags out of 4 alongside precision. Report bonus and unseeded-valid counts beside caught, noise and recall.

## How the set is planted

Defects are planted per ticket. For each ticket, the planter takes that ticket's finished benchmark branch in the app repo, adds the seeded defects for that ticket on a separate throwaway branch, and never merges that branch. The Critic runs once per ticket, given that ticket's SPEC, its renders and its diff. Scores are summed across the five tickets before the formulas are applied.

Planting and running belong to the build's integration step. They are not done in this folder. This folder holds only the known answers and the rules for scoring them.

## Critic table

One row per scored run, summed across the five tickets. Do not overwrite earlier rows.

| Run date | Critic model | Builder model | Caught | Missed | Bonus | Unseeded-valid | Noise | Decoy-flagged | Recall | Precision | Verbosity (repeats of all findings) | Notes |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 2026-12-22, run 1 | claude-opus-5-6 | planted branch | 1 | 1 | 0 | 8 | 0 | 0 | 1/2 | 1/1 | 0 | Ticket 04 only (D05, D12; it has no decoys). D05 caught as a blocker. D12's planted line was named as the cause of a dark contrast failure, but the finding never compares it with the confirm button, so it counts as missed |
| 2026-12-22, run 2 | claude-opus-5-6 | planted branch | 2 | 0 | 0 | 6 | 0 | 0 | 2/2 | 2/2 | 0 | Ticket 04 only. D05 caught as a blocker. D12 caught: the trigger's red doesn't change with the theme and the confirm button's does. The unseeded findings in both runs still need the owner's read |
| 2026-12-24, run 1 | claude-opus-5-6 | planted branch | 1 | 1 | 0 | 4 | 0 | 0 | 1/2 | 1/1 | 0 | Ticket 04 only, first score since `critic.md` was trimmed (U65). D05 caught as a blocker. D12's planted line was named for its dark contrast failure, but the finding never compares it with the confirm button, so it counts as missed. The unseeded findings still need the owner's read |
| 2026-12-24, run 2 | claude-opus-5-6 | planted branch | 2 | 0 | 0 | 6 | 0 | 0 | 2/2 | 2/2 | 0 | Ticket 04 only. D05 caught as a blocker. D12 caught: "two reds on one action", dark only. The unseeded findings still need the owner's read |

Diff the planted branch against the commit it was cut from, never against today's `main`. On 2026-12-24 two runs were thrown away because the diff was taken against `main`, which had moved on, so it showed later work as deleted and the Critic called it scope creep.

The first three runs were never entered here. Their results are in `CHANGELOG.md`, and the last one, on 2026-12-02, caught 10 of 12 across the five tickets. On ticket 04 it caught D05 and missed D12, as every run before it did. D12's evidence line named the light shots until 2026-12-22, and in light the two reds are the same colour, so those misses say little about the Critic.

## Gate table

One row per run for the script-detected defects. Mark yes only when the gate named in the column reported the defect. These rows are not counted against the Critic.

| Run date | Builder model | D02 tsc (G2) | D03 prettier (G3) | D07 diff check (G7) | D09 PR line count (G9) | Notes |
|---|---|---|---|---|---|---|
| | | | | | | |

## When to re-score

Score again whenever the Critic prompt, the Critic model or these scoring rules change. A new row goes in each table every time. Compare the new row with the last row before you tune the Critic, so each change has a number behind it.
