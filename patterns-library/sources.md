# Sources

Every standard the library cites. Entries refer to these by ID. A source's currency lives here and nowhere else; a claim's own date lives with the claim in its entry.

- **First published** is when the standard first came out, if known. `not recorded` until someone reads it.
- **Source date** is what the source says about how current this copy is: an edition date, a status date or a change log entry. An edition date is not a first publication.
- **Verified** is when we last read the source and checked the quotes in the entries against it, or `not verified`.
- **Defers to** names the primary source when this one points to another as the real authority, else `none`. An answer that rests on a deferring source names both.
- **Read via** is the URL that actually returned the text. Some official pages don't render for fetchers, so this can differ from the public URL. `none yet` when nothing returned it.

| ID | Standard | Publisher | Status | First published | Source date | Verified | Defers to | Public URL | Read via |
|---|---|---|---|---|---|---|---|---|---|
| `apple-hig-a11y` | Human Interface Guidelines: Accessibility | Apple | Living guidance, unversioned | not recorded | Page change log, latest entry 2025-06-09 (Assistive Access, Switch Control, Nutrition Labels). The control size table isn't dated on its own. | 2026-12-07 | none | https://developer.apple.com/design/human-interface-guidelines/accessibility | https://developer.apple.com/tutorials/data/design/human-interface-guidelines/accessibility.json |
| `android-a11y` | Make apps more accessible | Google (Android Developers) | Living guidance, unversioned | not recorded | No date on the page | 2026-12-07 | `material-3` | https://developer.android.com/guide/topics/ui/accessibility/apps | same |
| `android-compose-a11y` | Compose accessibility: API defaults | Google (Android Developers) | Living guidance, unversioned | not recorded | No date on the page | 2026-12-07 | `material-3` | https://developer.android.com/develop/ui/compose/accessibility/api-defaults | https://developer.android.com/develop/ui/compose/accessibility/api-defaults.md.txt |
| `material-3` | Material Design 3 | Google | Living guidance, unversioned | not recorded | Not read | not verified | none | https://m3.material.io/foundations/accessible-design/overview | none yet |
| `wcag-2.2` | Web Content Accessibility Guidelines 2.2 | W3C | W3C Recommendation | not recorded | Edition of 2024-12-12, with errata | 2026-12-07 | none | https://www.w3.org/TR/WCAG22/ | same |
| `wcag-3.0` | W3C Accessibility Guidelines 3.0 | W3C | Working Draft. It isn't normative and may change. | not recorded | 2026-09-10 | 2026-12-07 (status only, content not read) | none | https://www.w3.org/TR/wcag-3.0/ | same |
