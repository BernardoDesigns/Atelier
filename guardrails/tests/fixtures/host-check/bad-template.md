<!--
One host repo's setup for Atelier, written by the host-setup skill to docs/atelier-host.md in the
host repo, on the user's yes. It says what Atelier can't guess about this repo: where the design
system lives, the breakpoints in pixels, the spacing scale, the paths no build touches, and the
commands that lint and test it. The Builder, the spec interview and the Critic read it. Where it
and Atelier's defaults disagree, this file wins for this repo.
Six sections, in this order. One fact per line. Delete this comment first. Before the file is
final, run from the host repo's root:
python3 -I -B ~/.claude/atelier/guardrails/host-check.py docs/atelier-host.md
-->
# Atelier host: <project name>

## Design system

- Kind: <package, in-repo or none>
- Package: <npm name@version range, for example @mantine/core@^7. Only when Kind is package; otherwise none>
- Wrappers: <the folder of this repo's own wrappers around the package, or the in-repo system's folder, or none>
- Look up parts: <where a part is looked up: storybook, a docs https link, or a folder in this repo>

## Breakpoints

<exactly three lines, one each for Atelier's sm, md and lg, narrowest first: - <sm|md|lg> = <width>px | host: <this repo's own name for that width, or none>. When the repo calls a different width by the same name (Mantine's sm is 768px), the host: field is how the Builder tells them apart.>

## Spacing scale

- Unit: <px or rem>
- Scale: <the steps, smallest first, commas between: 0, 4, 8, 12, 16, 24, 32, 48, 64>
- Source: <the file in this repo that defines the scale>

## Protected paths

<one line per path no build edits: - <path, a folder ending in /, or a glob> | why: <one reason>. Or the one line - None. They go into .claude/lane-rules.json, beside Atelier's four defaults.>

## Commands

- Lint: <command, or none>
- Typecheck: <command, or none>
- Test: <command, or none>
- E2E: <command, or none>
- Build: <command>

## Team constraints

<one line per rule the team holds that the code doesn't show, for example - Release branches are cut on Thursdays. Or the one line - None.>
