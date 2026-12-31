# SPEC edit mode: what the editor shows

Read this at step 3 of the interview, when the host has an editor that works on the page itself, such as an `/edit` address or an edit mode.

An opening animation, a slide show's phone size and an embed's phone height were each built for the public page alone. Nobody had asked about edit mode, and each needed a second pull request after the owner missed it there (U124, portfolio PRs 354, 358 and 360, fixed in 362 and 363).

For anything a visitor sees, one line goes under the last criterion:

```
In edit mode: the same
In edit mode: the same, but a slide show on a phone has no corner points, because its size there isn't the owner's to set
```

- `the same` is the recommended answer, because edit mode is the real page (C99). It counts for how the page opens and moves, and for phone sizes, as well as for how it looks at rest.
- A difference is the owner's to choose. Ask before the build, with the reason, and write it down only on a yes. An agent never leaves edit mode out by itself.
- Whatever the line says gets a test or a walk step in edit mode too.
- A build with nothing a visitor sees, or a host with no such editor, leaves the line out.
