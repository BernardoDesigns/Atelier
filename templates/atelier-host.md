<!--
One host repo's setup for Atelier, written by the host-setup skill to docs/atelier-host.md in the
host repo, on the user's yes. It says what Atelier can't guess about this repo: where the design
system lives, the breakpoints in pixels, the spacing scale, the paths no build touches, and the
commands that lint and test it. The Builder, the spec interview and the Critic read it. Where it
and Atelier's defaults disagree, this file wins for this repo.
Eleven sections and an optional last one, in this order. One fact per line. Delete this comment first. Before the file is
final, run from the host repo's root:
python3 -I -B ~/.claude/atelier/guardrails/host-check.py docs/atelier-host.md
-->
# Atelier host: <project name>

## Design system

- Kind: <package, in-repo or none>
- Package: <npm name@version range, for example @mantine/core@^7. Only when Kind is package; otherwise none>
- Wrappers: <the folder of this repo's own wrappers around the package, or the in-repo system's folder, or none>
- Look up parts: <where a part is looked up: storybook, a docs https link, or a folder in this repo>
- Source of truth: <optional, only for a project that started in Figma and still answers to it: figma and the file key from its link, such as figma AbC123dEf456GhI789. Leave the line out when the code is the truth>
- Frames: <only with the line above: the list of frames a build is held to, docs/figma/frames.json. The figma-seam skill says how to make it>

## Approved and legacy

<what a build copies and what it never copies, because something existing in the repo is not a reason to repeat it. One line per part or folder: - approved: <part, or a path in this repo> | why: <one reason>, and - legacy: <part, or a path> | instead: <the approved thing to use>. A path is one word with a slash, or put it in backticks; a package name like @scope/name is not a path. At least one approved line.>

## Tokens

- Use: <semantic or primitive: the layer a build reaches for>
- Source: <the file in this repo that defines that layer>
- Never: <what a build never uses directly, for example raw hex values or the primitive palette, or none>

## Breakpoints

<exactly three lines, one each for Atelier's sm, md and lg, narrowest first: - <sm|md|lg> = <width>px | host: <this repo's own name for that width, or none>. When the repo calls a different width by the same name (Mantine's sm is 768px), the host: field is how the Builder tells them apart.>

## Spacing scale

- Unit: <px or rem>
- Scale: <the steps, smallest first, commas between: 0, 4, 8, 12, 16, 24, 32, 48, 64>
- Source: <the file in this repo that defines the scale>
- Parts prefix: <optional, only when Kind is package: the class prefix the package's own parts carry, such as cds-- for Carbon or mantine- for Mantine, so the spacing checks leave those parts out; or none, or leave the line out>

## Protected paths

<one line per path no build edits: - <path, a folder ending in /, or a glob> | why: <one reason>. Or the one line - None. They go into .claude/lane-rules.json, beside Atelier's four defaults.>

## Commands

- Lint: <command, or none>
- Typecheck: <command, or none>
- Test: <command, or none>
- E2E: <command, or none>
- Build: <command>

## Glossary

<the product's own words, one per line, so labels and SPECs use them the way the team does: - <term> | means: <one line>. Or the one line - None.>

## Contradictions

<places the repo disagrees with itself (two radii on cards, two near greys, two names for one thing), one per line: - <topic> | found: <each version, with its file> | ruling: <the owner's call in one line, or pending>. Or the one line - None found. A pending line is a question for the owner before a build touches it.>

## Review

<how a critique reads this product. Lines, in any order:
- major: <something that counts as major here, beyond Atelier's own rules>, zero or more. They only ever raise a finding, never lower one.
- quiet: <path, folder or glob> | why: <one reason>, zero or more: paths a critique never comments on, short of a blocker.
- Minor cap: <how many minor findings a critique lists, 5 unless the owner says otherwise; the rest become a count>, exactly once.>

## Team constraints

<one line per rule the team holds that the code doesn't show, for example - Release branches are cut on Thursdays. Or the one line - None.>

## Saved data

- Live site: <where the live app keeps what people save: a database, a blob store, files in a repo, or nothing>
- Previews: <one of: own store, can't save, nothing saved, shared, unknown. After the first two, add how: own store | drafts go under preview/. Shared means a preview writes where the live site reads, and that is a gap to fix before a build adds anything that saves>
