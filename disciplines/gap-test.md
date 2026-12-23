# The gap test

A design system is only as complete as the questions it can answer without its designer. The gap test asks those questions before the build, when an answer costs a sentence, and not after it, when it costs a pass. It runs in the logic and sketch first lanes, once the SPEC is written and before the build opens. It pays most on the rebuild of a promoted Sketch: the Sketch answered its questions by guessing in throwaway code, and here the guesses come back as questions. A quick fix has no SPEC, a Sketch has no build, and in diverge mode the options are the guesses, so none of them runs it.

## Around the dry run

For the session that runs the build command. Each script is the only command on its line, run from the host repo's root.

1. `~/.claude/atelier/guardrails/gap-test.sh before <SPEC path>`.
2. A fresh `builder` subagent with the prompt `Gap test: <SPEC path>` and nothing else.
3. `~/.claude/atelier/guardrails/gap-test.sh after`. If it exits non-zero, stop and show the user what it printed: the dry run changed something, so its list can't be trusted.
4. More than 10 gaps means the SPEC isn't done. Ask none of them. Show the list, say it goes back to the spec interview, and stop.
5. Otherwise show the user the whole list in one message, each question with the answer the Builder would pick, and wait. Never answer one yourself. "your picks", right after the full list was shown, takes the suggested answers. With nobody to ask, stop and report.
6. Write the block under the SPEC's title, above `## Goal`, with who answered and the time of their message. No gaps is the one line `Gaps: 0`.

   ```
   Gaps: 2, 2 answered
   - Gap 1: What does the empty list say? | answer: "Nothing here yet" | Bernardo, 2026-12-24 09:10
   - Gap 2: Which icon for archived? | answer: your picks, shown the full list: the outlined box | Bernardo, 2026-12-24 09:11
   ```

7. An answer that adds or changes what gets built goes into the SPEC's own section too, so the Builder never needs this list to know what to build.

`session-open.sh` reads the block. A gap nobody answered refuses the build by name, and so does a SPEC with no block. With every gap answered it prints `Ready for Development` and opens.

## The dry run

For the Builder whose prompt starts with `Gap test:`. You build nothing, and you create, change and commit nothing, `.atelier/` and the branch included. A dry run that changed a file is refused.

Read what a build reads: the SPEC, the files step 2 of your Start section names, the stills on the host file's `- Frames:` list for the parts this SPEC touches, and the picked sketch when the `Sketch:` line names a folder. Go through the build in your head, state by state and part by part, and write down each question you would have to answer by guessing, where a wrong guess would show on the page or mean redoing work:

- a state that neither the SPEC nor a frame draws
- a part the host file doesn't list
- a token the direction doesn't give
- a behavior with no line

Look it up before you write it down. A question the files answer is not a gap. Neither is a choice nobody would notice: that goes in the assumptions log during the build, as always. Code in a promoted Sketch is no answer, because what it guessed is the question.

Hand back only the list, the gap that would cost most first, each with the answer you would pick and why in a few words, or the one line `Gaps: 0`:

```
Gaps: 2
- Gap 1: What does the empty list say? | would pick: "Nothing here yet", the words the host's other lists use
- Gap 2: Does the sheet close on a swipe down on desktop? | would pick: no, phones only, as the host's other sheet does
```
