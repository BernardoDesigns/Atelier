# SPEC: when strangers can spend your money on a model

Read this from `spec-ai.md`, when the model is needed for something. Ask out loud: "Can someone who isn't you or your team set off a call that you pay for?" Write the answer under the `Button version:` line (U108). The spec gate wants it in every SPEC that needs a model:

`Public and paid: no, <why, three words or more>`

Or, on a yes, with an answer to each of the five:

```
Public and paid: yes
- Cap a day: <the most it can cost in a day, and what happens to the call that would pass it>
- Cap a visitor: <how many each one gets, and how you tell visitors apart>
- At the limit: <what the person sees, in the words on the screen>
- Logged: <what is kept, for how long, and what never is>
- Off switch: <what turns it off, who can, and how fast>
```

Recommend each from the ticket and the repo, and ask them one at a time.

- **The cap holds the cost before the call**, not after it. Two calls at the same moment both pass a cap that is only counted afterwards (F139).
- **Cap a visitor** is about one person with a script. A signed-out visitor is told apart by something they can change, so the cap a day is the one that protects you.
- **At the limit** is a state like any other. Add it to States to cover, and say when it lifts.
- **Logged** never means what a visitor typed, unless the page says so where they type.
- **The off switch** works without a deploy.

## A test run that costs money

Write the expected answers first and commit them, so the run can't be read to fit. The script says what it will cost and stops if the answers aren't there. It keeps the result, and refuses to run again on the same questions unless it is told to with a flag, because a second paid run is how a bad result gets replaced with a lucky one.
