# SPEC all: one press that acts on all of something

Read this at step 3 of the interview, when a control acts on all of something: Publish all, Clear all, Select all, Mark everything as read.

"All" sounds like a full answer, and two people read it differently. A "Publish all" was specified without saying whose drafts. The gap test found that it would also have published the drafts other tests were in the middle of. What it leaves out, such as drafts never published before, was the agent's call, and the owner saw it only once it was built (U132, portfolio PR 389).

Under the criterion goes one indented line:

```
- [ ] Publish all sends every case study with unpublished changes.
  All means: home's draft, and each study on the site with changes | not: drafts never published, and studies taken off the site | if one fails: it is named and stays a draft, and the rest still go
```

- It says three things: what is included, what is left out, and what the rest do when one fails.
- Fill in your picks and ask it as one question. The line is written on the owner's yes, before the build. An agent's own call about what is left out doesn't go in as settled.
- When nothing is left out, it says so: `not: nothing, every row goes`.
- The name on the control has to be true of the line. When too much is left out, change the name and not only the line.
- In the tests, limit it to the test's own items. Tests that share a store run side by side, and "all" reaches into the others. One test has an item that fails among items that go.
