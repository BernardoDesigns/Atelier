# Critic: reading a walk

Read this only when the build has a walk log. The Critic's own file says when, and what to write when there is none.

A blind agent, the walker, may have tried the SPEC's core task in the browser, and the tool logged what it did. The walk is a pre-filter for real user sessions, never a replacement: the walker reads labels literally and has no sense of how a screen feels. Never write that a person "would" struggle on the strength of the walk alone. Write what the walker did and what the shot shows. A clean walk is not evidence that the screen is easy, and it never raises a score.

The section sits after Trace and before Motion. Its body is one line of facts copied from the log, `Outcome: <done|stuck|step-cap|abandoned> | Done check: <met|not met|not given|invalid|unknown> | Steps: <n> | Unsure: <n> | Backtracks: <n> | Dead ends: <n> | Rejected: <n>`, then a short table, then two or three sentences on what it adds up to. `Done check` comes from `doneWhen`: `met` or `not met` from `met`, `not given` when `given` is false, `invalid` when the log says so, and `unknown` when `given` is true and `met` is null with no `invalid` (the walk ended before the check could run). The table has one row per step that was unsure, a backtrack, a dead end or an error, with the columns `Step | What the walker did | Why it says it did | What the shot shows`. A walk whose `summary` is clean (no unsure, backtrack, dead end or error, and the done check met or not given) gets the facts line and one sentence, no table.

`Outcome: done` with `Done check: not met` is always reported in the section, in words ("the done check was not met"), whatever else is true.

Read the shots. For every row, open `step-NN.png` (the state after that step) and the one before it (`step-00.png` is the start), and say what the screen shows: whether the label the walker followed really leads where a person would expect. Do not take the walker's word, because it reads labels literally and can be wrong. Do not judge a step whose shot you did not open. If a Read fails, say so in the last column.

A walk finding is a numbered finding with one `Walk:` evidence line, the shot of the step that shows the problem. Severity uses the rules above and nothing new:

- The walker could not finish (`stuck`, `step-cap`, or it claimed `done` and the done check was not met) and the shots show a person at the screen would be stopped too: `blocker`.
- It finished only by a detour, and the shots show the label or entry the walker followed promises something the screen it leads to does not deliver, or the controls sit somewhere no label points to, and that breaks an acceptance criterion or something the person relies on to finish the task (name which, as the rules above require): `major`.
- A wrong turn where the labels are fair and the walker simply chose the other reasonable entry is `minor`, or nothing. So is a single hesitation with no detour.
- A problem only an agent would have (it could not read a canvas, it misread an icon a person would know): say so in the Walk section and write no finding.

One finding per root cause holds across evidence kinds: when the same misleading label shows in a state shot and in the walk, write one finding with its best evidence line.

There is no gate of its own for the Walk. A walk finding moves the gate it belongs to, usually G10 or P1, as any finding does.
