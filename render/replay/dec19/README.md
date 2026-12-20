# The December 19 replay, as the reach check's test set (U47)

Four portfolio bugs that the owner found by hand on December 18, each with the commit just before its fix and
the commit of the fix. The reach check has to flag every bug before its fix and none after.

| Bug | Before | After | Plan | Where it shows |
|---|---|---|---|---|
| PR 199: on a phone the edit bar hides Page past the strip's edge, and the chevron is a picture, not a button | 765e36e | 6ba1d39 | `r199-*.json` | Storybook, `strips` at 375 |
| PR 208: edit mode draws its own page, without the site bar and the footer | 972295d | 473e28c | `r208-*.json` | the real editor, `frameMissing` |
| PR 210: a click into a text block swaps the block's tools for the text's, and Delete goes with them | c7f6272 | 2b5a7d8 | `r210-*.json` | the real editor, `lost` |
| PR 212: the header summary's text bar shows Duplicate and Delete, and both do nothing | 1548b71 | 1cdfea5 | `r212-*.json` | the real editor, `dead` |

Result on 2026-12-20, Atelier at the U47 PR: all four flagged before, none after. The PR 210 bug also shows on
the PR 208 pair, which is right: it was there until PR 210.

## How to run it again

1. Clone the portfolio, `npm ci`, and make one worktree per commit under `$REPLAY_ROOT` (default `~/replay`),
   each with its own copy of `node_modules` (hard links are fine; a symlink breaks the Next build).
2. For the six real-editor plans: `npm run build` in each worktree, then `serve.sh <sha> <port>` with the port the
   plan's `baseUrl` names (3301 to 3306). The plans sign in with the throwaway password first.
3. For the two Storybook plans: `npx storybook build -o <dir>` at 765e36e and 6ba1d39, and serve each folder on
   127.0.0.1:7110 and 127.0.0.1:7120.
4. From each worktree: `node <atelier>/render/cli.mjs --plan <atelier>/render/replay/dec19/<plan>.json --out <dir> --allow-outside`.
   Read the `WARNING` lines.
