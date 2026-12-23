# SPEC: checks on promises

Read this when the SPEC has at least one promise.

A promise the Critic only reads rests on one opinion. So under each promise goes a line that says how a machine would know it broke, indented, on the user's yes:

```
- a billing notice is never switched off
  Check: `npx playwright test e2e/billing.spec.ts` | against: fake
  Kept when: "Billing notice"
```

- **The command** exits 0 while the promise holds and fails when it breaks. It can be a test the build will write, an assertion on a render, or a frozen walk that ends where the promise would show. Use the host's own test runner, found in the homework. Say in plain words what it would catch, and put that beside the `Recommended:` line, since the user decides what counts as correct.
- **`against:`** is what the command really touches. `real`: the real service, the real data or the real device. `preview`: a deployed preview, or an emulator standing in for a device. `fake`: mocks, fixtures, a stub, a file standing in for a service. When parts differ, name the weakest. A green check against a fake says the code agrees with the fake and nothing more, so say that to the user when it is all a promise has. Its PR will owe a hand check on the real thing.
- **`Kept when:`** goes right under each check: the text the test has to look for, quoted, more than one joined with ` + `. Ask it out loud: "What does the screen say while this holds?" and recommend a string from the homework. This is the answer the check gives, and it comes from the user, not the Builder (U41). `promise-check.sh` refuses a run where the test the command names doesn't hold each string word for word (LOOSE), or the command names no file to look in (UNTIED). The SPEC itself never counts.
- A promise may have more than one check, one line each.
- **`Check: read, not checked`** is for a promise no command can test ("it never feels like a scolding"). Say why out loud. Don't use it because a test would be work.

The build runs them with `guardrails/promise-check.sh`, with no Critic involved. The gate refuses a new SPEC with a promise that has no line, or a check with no `against:`, or a check with no `Kept when:` line. An older SPEC still builds.

The checks are held as they read when the build opens: `session-open.sh` writes `.atelier/promise-lock.json`, and a check that is added, changed, loosened or dropped after that stops `promise-check.sh` (`promises: changed`) and the PR gate. Changing a check is the user's call. They change it in the SPEC and run `promise-check.sh --relock <SPEC>` themselves.
