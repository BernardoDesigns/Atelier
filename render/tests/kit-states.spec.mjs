import { test, expect } from '@playwright/test';
import { readFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { cleanupTmp, fixtures, renderMotion } from './helpers.mjs';
import { slugify } from '../src/plan.mjs';

test.afterAll(cleanupTmp);

// U30: the five visible states a kit SPEC lists are what puts the planted defect in front of the Critic.
// The fixture's field is as wide as its text, so with no text it is zero wide.
const here = path.dirname(fileURLToPath(import.meta.url));
const specFile = path.resolve(here, '..', '..', 'skills', 'spec', 'tests', 'fixture-kit-SPEC.md');
const VISIBLE = ['default', 'empty', 'least room', 'selected', 'shortest content'];

test('every visible state of the kit SPEC is rendered, the planted empty field included', async ({ page }) => {
  test.setTimeout(120000); // 5 states x 6 shots
  const block = (await readFile(specFile, 'utf8')).split('## States to cover')[1].split('\n## ')[0];
  const states = block.split('\n').filter((l) => l.startsWith('- ')).map((l) => l.slice(2).trim());
  expect(states).toEqual(VISIBLE);

  const r = await renderMotion('title-field', states.map((s) => ({ state: s, url: `/index.html?state=${slugify(s)}` })), { fixtureDir: 'kit-states' });
  expect(r.res.code, r.res.stderr + r.res.stdout).toBe(0);
  expect(r.manifest.shots.length).toBe(states.length * 6);
  for (const s of r.manifest.shots) expect(s.status, `${s.state}.${s.theme}.${s.bp}`).toBe('ok');
  for (const s of states) expect(await r.exists(`${slugify(s)}.light.sm.png`), s).toBe(true);

  // The shot shows the defect: the field is gone when empty, and only then.
  const width = async (state) => {
    await page.goto(`${pathToFileURL(path.join(fixtures('kit-states'), 'index.html'))}?state=${slugify(state)}`);
    return page.locator('#field').evaluate((el) => el.getBoundingClientRect().width);
  };
  expect(await width('empty')).toBe(0);
  for (const s of VISIBLE.filter((x) => x !== 'empty')) expect(await width(s), s).toBeGreaterThan(0);
  expect((await r.file('empty.light.sm.png')).equals(await r.file('default.light.sm.png'))).toBe(false);
});
