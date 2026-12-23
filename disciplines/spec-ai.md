# SPEC: when the feature shows model output

Read this at step 4 of the SPEC interview, once the answer to "Does this feature show model output?" is yes. The spec gate refuses a SPEC that breaks what is below.

## Which part needs the model

Ask one more out loud before adding any AI state: "Which part truly needs the model, and what would the button version look like?" Recommend an answer from the ticket and the repo, then ask. Write the answer as one line under the goal sentences: `Button version: <what a plain control would do>. Model needed for: <the part only a model can do>`, each part at least three words. If nothing truly needs the model, the line ends `Model needed for: nothing, build the button`, and no AI state is added at all. Otherwise add these six states, with these exact names: `pending`, `failed`, `low confidence`, `overridden`, `out of scope`, `answers with actions`. Say in one line what each means for this feature (pending: the output is still being made; failed: it could not be made; low confidence: it is shown with a warning that it may be wrong; overridden: the person replaced or rejected it; out of scope: the reply says what it won't do and offers the closest real control; answers with actions: the reply carries real controls for the next step, not just text).

If one of the six cannot happen yet because what makes it is a later ticket, it stays in the list as a stated exception: `- overridden | not applicable until <ticket>: <reason>`. The ticket is an ID (`S6`, `#45`), the reason is at least three words, and it is written only on the user's yes. That state is not rendered and not scored.

## A model that acts

Ask one more out loud: "Does the model do anything, or only show?" Doing means it files, sends, changes or deletes something on its own. If it does, open with this question before any other about the actions: "Who does this by hand today, and what rule do they follow that isn't written down?" Their unwritten rules become `Never:` lines. Then write an AI actions block under the `Button version:` line, one line per action, each with how far it reaches and whether it can be undone:

```
AI actions:
- <action> | narrow, reversible | runs, then reports
- <action> | broad, reversible | shows the plan, then waits
- <action> | irreversible | the person starts it
Never: <what the model never does>
Unsure: asks with options
```

Autonomy matches reversibility. Narrow means one item the person is looking at; broad means many items, or ones out of view. A narrow, reversible action may run and then say what it did. A broad, reversible one shows its plan and waits for a yes. An irreversible one (a sent message, a payment, a delete with no restore) is started by the person every time. A stricter step is always fine; a looser one is never written. The `Unsure:` line is literal: when the model isn't sure, it asks, with options to pick from. Add the state `action log` (what the model did, newest first, each with who or what started it), and `undo window` when any action can be undone (the moment after an action when undo is on offer). Recommend the block from the ticket, show it in full, and write it only on the user's yes. A model that only shows output gets no block.
