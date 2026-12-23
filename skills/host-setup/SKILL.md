---
name: host-setup
description: Set a repo up as an Atelier host before the first build in it. Reads the repo for its design system, what is approved and what is legacy, its token layer, breakpoints, spacing scale, protected paths, commands, product words, the places it contradicts itself and how a critique should read it, drafts docs/atelier-host.md with the evidence for each line, asks only what the repo can't answer, and on a yes writes the file, an AGENTS.md block and the lane rules through a pull request. Use when a build, a SPEC or a sketch round starts in a repo with no docs/atelier-host.md, or when asked to set up or refresh a host.
---

# Host setup

Atelier's defaults were made on Bernardo's own repos. A stranger's repo has its own design system, its own breakpoint names and its own spacing scale, and when nobody says so the Builder reads the house defaults literally. The Mantine trial showed both: every Mantine part looked "missing" because the component manifest only listed the host's wrappers, and Atelier's `sm` was not Mantine's `sm`. This skill writes down what the repo is, once, in a file every Atelier step reads.

It reads the repo and proposes. It writes nothing until the user says yes, and then only through a branch and a pull request in the host repo.

## 1. Look before asking

From the host repo's root, read only as far as you need. Note the file and line behind every value you find, because the draft shows them.

- **Design system.** `package.json` dependencies (a UI kit such as `@mantine/core`, `@mui/material`, `@chakra-ui/react`, `@radix-ui/*`), a `components.json` (shadcn), a components or `ui` folder, Storybook config (`.storybook/`). Kind is `package` when parts come from a dependency, `in-repo` when the repo owns them, `none` when there is no system yet. Wrappers is the folder of the repo's own parts. Look up parts is `storybook` when Storybook runs, else the package's docs link, else the folder.
- **Source of truth.** Usually the code, and then nothing is written. When the project started in Figma, ask the owner whether the file is still what a build answers to: a `docs/figma.md`, Figma links in the README or `*.figma.tsx` files are the hint, never the answer. On a yes, write `- Source of truth: figma <file key>` and make the frames list the way the `figma-seam` skill says (U52).
- **Approved and legacy.** Something existing in the repo is not a reason to repeat it. Recent commits, the folder new screens import from, deprecation comments, a `legacy` or `old` folder and the team's docs say which parts are the way forward. Each approved part gets a reason, each legacy part names what to use instead. When you can't tell, ask; never mark a part legacy on a guess.
- **Tokens.** Which layer a build reaches for: semantic tokens (`color.text.muted`) or primitives (`gray.500`). Name the file, and what is never used directly (raw hex, the primitive palette).
- **Breakpoints.** The theme file, Tailwind's `screens`, CSS custom properties or media queries that repeat. Turn em and rem into pixels at 16px. Map the three that matter to Atelier's `sm`, `md` and `lg` (Atelier renders at 375, 768 and 1280 by default, and always at 744, an iPad mini held upright), and write the repo's own name for each width beside it.
- **Spacing scale.** The theme's spacing, Tailwind's `spacing`, or the gap values the CSS repeats most. The render holds every build to it, so a scale that misses a value the repo uses on purpose makes noise in every build. Name the file it comes from. When the repo has no scale, say so and propose one from the values it already uses; never invent one it doesn't use. When Kind is package, also find the class prefix the package's own parts carry in the DOM (`cds--` for Carbon, `mantine-` for Mantine, by reading a built page or the package's CSS) and write it as `- Parts prefix:`. The spacing checks then leave those parts out: their spacing is set upstream, so a warning on one is noise nobody can act on. Leave the line out when the parts carry no shared prefix.
- **Protected paths.** `CODEOWNERS`, an existing `.claude/lane-rules.json`, folders such as billing, auth or migrations, generated code. Each one needs a reason in one line.
- **Glossary.** The product's own words, from labels, routes, types and docs: what the team calls things, so a SPEC and a label use the same word.
- **Contradictions.** While you read, note every place the repo disagrees with itself: two radii on cards, two near greys, two names for one thing, two spacing values doing one job. Write what you found and where. You never rule on one: each is the owner's call.
- **Review.** How a critique should read this product: what counts as major here beyond Atelier's own rules (a payment total that can be misread, say), paths a critique stays quiet on (generated code, vendored files) with a reason, and how many minor findings it lists, five unless the owner says otherwise. Ask the owner for the major lines; the repo rarely says them.
- **Commands.** `package.json` scripts and the CI workflow. Prefer what CI runs: that is what has to pass.
- **Team constraints.** The existing `AGENTS.md`, `CLAUDE.md`, `CONTRIBUTING.md`. Only rules the code doesn't show.

## 2. Draft

Copy `~/.claude/atelier/templates/atelier-host.md` to `docs/atelier-host.md` in your working tree and fill it. Show the draft in the session with the evidence beside each line (`src/theme.ts:12`), and mark every value you guessed. Then ask only what the repo couldn't answer, in one short list: usually which breakpoints matter, the reason a path is protected, and the team rules. Never ask for something a file already says. Put each contradiction to the owner as its own question with the versions side by side, and write their answer as its ruling. One they don't settle now stays `pending`: the checker counts it, and the Builder asks before touching it.

Check it, and fix it until it passes:

```
python3 -I -B ~/.claude/atelier/guardrails/host-check.py docs/atelier-host.md
```

## 3. Write, only on a yes

Ask the user to approve the draft. On a yes:

1. Make a branch in the host repo (a worktree if a build is running in the main checkout). Never commit to `main`.
2. Run, from that tree's root: `python3 -I -B ~/.claude/atelier/guardrails/host-check.py docs/atelier-host.md --write`. It writes the `atelier:host` block into `AGENTS.md` (made if missing, the rest of the file kept, a second run replaces the block) and adds the protected paths to `.claude/lane-rules.json` (other rules kept, a `.bak` copy beside it).
3. Commit the three files and open a pull request. Its description carries the repo's own paperwork when it has some, and the evidence list from the draft.

Changing a fact later means changing `docs/atelier-host.md` and running `--write` again, never editing the block by hand.

## What reads it

- The Builder reads it before the component manifest: a part the package has is not missing because the manifest doesn't list it, the repo's breakpoint names are translated, never assumed, a legacy part is never copied, and tokens come from the named layer.
- The Critic holds a build to the approved and legacy lines and the rulings, and its Review section sets what counts as major here, where it stays quiet and how many minor findings it lists.
- The spec interview reads it for the breakpoints and the commands, so a SPEC's checks name commands that exist.
- The render harness shoots at its three widths and holds the page to its spacing scale (`--host docs/atelier-host.md`): a gap off the scale, and a group that holds more space inside than between it and its neighbour, are warnings each build answers.
- The lane guard enforces the protected paths from `.claude/lane-rules.json`.
- The host CI kit (`~/.claude/atelier/templates/ci/install.py`) runs its Commands as the repo's checks, and names any `none` as skipped (U54). Once the checks have run on `main`, its `require.py` turns them into required checks, only after the owner says yes in words, since it changes the repo's settings.

What it can't do: tell whether the scale in the file is the one the code really uses, or whether a command passes today. Run each command once before the first build and say which ones failed.
