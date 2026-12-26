# SPEC words: what the screen says

Read this once States to cover and Data to cover are agreed, for anything a person will see. Of 43 guesses in six Canon builds, 10 were about wording (U94). A word costs a sentence here and a pass after the build.

1. Draft every word the build adds or changes, one line each, beside the state it shows in: headings, buttons, labels, and the messages for empty, loading, error and success. Use the voice the host already has: its own strings first, the glossary in `docs/atelier-host.md`, the `Never:` lines of `docs/direction.md`. Leave out words that stay as they are.
2. A message says what happened and what the person can do next. A button says what it does. No line blames the person.
3. Show the whole list in one message, and mark each line that is your own rather than the host's or the ticket's. The owner edits it or says yes to it. A reply that is not a decision leaves the line in, and it goes to Open questions as not confirmed.
4. Write it as the last thing under Acceptance criteria, after the last criterion:

```
Words on the screen:
- default | heading: "Email preferences"
- default | button: "Save changes"
- empty | message: "You get no emails yet."
- loading | no words: a spinner, nothing to read
- error | message: "Couldn't save. Your changes are still here."
```

A part that changes with the data keeps its slot in curly brackets: `"Deleted {name}"`. A build that changes no words says `Words on the screen: none, <why, three words or more>`. The gate refuses a new SPEC with no list, and names each of `empty`, `loading`, `error` and the AI states that has neither words nor a `no words:` reason. An older SPEC without the list still builds.
