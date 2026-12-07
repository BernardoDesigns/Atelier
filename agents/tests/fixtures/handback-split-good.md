Branch: feat/live-asking
Built: the question box and the pending state. Stopped past the cap.
Size: 412 source lines, 640 total lines.

Split proposal:
- PR 1: the streamed answer with its quoted sources, behind the flag.
- PR 2, stacked on PR 1: the countdown, the "Still working" line at 10 seconds and the retry.
Riskiest slice: the streamed answer with quoted sources. Why riskiest: if the model can't cite the policy text inline, the feature has nothing to show.
