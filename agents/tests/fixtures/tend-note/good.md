Tend note, 2026-12-06

- Changed the empty-state copy, as the review on AnswerCard.tsx asked. I'll double-check the copy with the owner.
- Fixed the failing test in answer.test.ts: the date line now reads the UTC day.
- Kept the component under the size check in the Size section; nothing was split.
- Left the hover colour as it is: the SPEC doesn't cover it.
- The tests passed locally through run-tests.sh.

How to undo: git revert the tend commit.
