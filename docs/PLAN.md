# Atelier plan

Planned changes that need a design before any rule or code. Each entry says what it is, why, the design, how we'd know it worked, and its status. A rule or a fix with no open design question skips this file and goes straight to a PR.

## P1. A project status file written by `/wrap`

**Status:** built in `feat/wrap-status-tend-note`, approved 2026-12-06 (Canon rehearsal R5, item 2). Waiting on the Done when below.

**Why.** Between sessions, the state of a project lived in a status file outside any repo. It fell behind GitHub three times in one rehearsal (Canon findings 1, 6 and 18), and a ticket split lived only in an agent's memory (finding 7). The session that merges or wraps never wrote it, so the next gate always found it stale.

**The design.**

- `/wrap` writes `docs/atelier-status.md` in the host repo during step 5, before the PR is created, and commits it on the build branch by name. It lands on `main` when the owner merges the PR, so the merge carries the status, and nothing has to be updated afterwards.
- It holds only what GitHub can't tell you. Four sections, in this order, at most 40 lines in all:
  - `## Next`: one line, the next ticket or step and who moves.
  - `## Owed`: one line per item another ticket owes, taken from this PR's Deferred section and the ones still open from the previous file, each naming the ticket it's owed to.
  - `## Decisions`: one dated line per owner call made in this session that outlives the PR (a split, a scope cut, an exception), newest last. Older lines stay.
  - `## Splits`: one line per ticket split, with what each half carries and its estimate. A split decided in a session goes here the same day.
- **It never holds a commit hash, a PR's state or a branch head.** `/wrap` runs before the merge, so any of those would be stale the moment the owner merges. Whoever needs heads or PR states reads them from GitHub at that moment.
- A check, `guardrails/status-check.sh`, rejects the file when it has a run of 7 or more hex characters with at least one digit and at least one a-f letter (so "defaced" and a date like 2026-12-06 pass), a PR-state phrase (`#12 merged`, `#12 is open`, `open PR`, `PR #12 is`, `head is`, `branch head`; the bare word "merged", as in "merged the two tickets", passes), more than 40 lines, a missing or out-of-order section, or a `## Next` that isn't one line. It runs before the commit, and a failing file is fixed, never committed.
- The commit that carries the file ships nothing, so the definition-of-done checks don't count it when they ask whether the tests or the walk ran after the last commit.
- Readers: `/build`'s preflight and the spec interview's homework read the file when it exists and say back its `Next` and `Owed` lines. A ticket that depends on something under `Owed` is flagged before work starts (finding 1).
- A project with no file is fine: the first `/wrap` creates it.

**Done when.** After the next `/wrap` in a host project, the build PR's diff adds or updates `docs/atelier-status.md` with a `## Next` line and no 7-character hex string, and the gate that follows logs no status correction.

## Later

Approved as later on 2026-12-06 (Canon rehearsal R5). Not designed yet.

- **A second user on demo SPECs** (item 14, Canon finding 5). An optional SPEC line naming the visitor who judges a demo and their one takeaway per showcase question, so the Critic can check it. Closer to Eames's product judgment than to a gate.
- **The render harness films Storybook iframes** (item 17, Canon finding 21). Motion mode skips Storybook targets today, so a Storybook-only host can't make a strip. Until then, a SPEC marks those transitions `not filmable: <reason>`.
