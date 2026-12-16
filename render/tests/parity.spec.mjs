import { test, expect } from '@playwright/test';
import path from 'node:path';
import { pathToFileURL } from 'node:url';
import { fixtures } from './helpers.mjs';
import { parity } from '../../templates/parity.mjs';

// U34: the pattern in templates/parity.mjs, run on real pages where home forgot two states of a shared bar.
const site = pathToFileURL(path.join(fixtures('shared-control'), 'index.html'));
const LOCATE = {
  exit: (page) => page.getByRole('link', { name: 'Exit editing' }),
  saving: (page) => page.getByRole('status'),
  'save failed': (page) => page.getByRole('alert'),
};

const run = (page, { fixed = '', pages = ['home', 'about', 'work'], states = Object.keys(LOCATE) } = {}) => parity({
  control: 'PublishBar',
  pages,
  states,
  check: async (name, state) => {
    await page.goto(`${site}?page=${name}&state=${encodeURIComponent(state)}${fixed}`);
    if (!(await LOCATE[state](page).isVisible())) throw new Error('not on the page');
  },
});

test('a shared control with a missing state on one page fails, and every gap is named', async ({ page }) => {
  const err = await run(page).then(() => null, (e) => e);
  expect(err?.message).toBe([
    'PublishBar is missing states on some pages:',
    '  home | exit | not on the page',
    '  home | save failed | not on the page',
  ].join('\n'));
});

test('the same control with every state on every page passes', async ({ page }) => {
  await run(page, { fixed: '&fixed=1' });
});

test('one page, the same page twice, or no states is refused: it would pass and prove nothing', async ({ page }) => {
  await expect(run(page, { pages: ['about'] })).rejects.toThrow('two pages or more');
  await expect(run(page, { pages: ['about', 'about'] })).rejects.toThrow('two pages or more');
  await expect(run(page, { states: [] })).rejects.toThrow('needs the states');
});
