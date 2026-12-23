// The cross-state table: the harness records named elements per shot, and elements.mjs compares the same
// element across states, themes and breakpoints. The two calibration defects the Critic missed by eye,
// D12 (two reds on one kind of button, across two states) and D10 (group headings set like the labels
// under them), are seeded in tests/fixtures/cross-state with ?planted, and the same pages without it are
// the clean case: no candidate at all.
import { test, expect } from '@playwright/test';
import { readFile, writeFile } from 'node:fs/promises';
import path from 'node:path';
import { runCli, mkTmp, cleanupTmp, fixtures } from './helpers.mjs';
import { candidates, crossStateMarkdown } from '../src/elements.mjs';

test.afterAll(cleanupTmp);
test.setTimeout(60_000); // 8 shots a state: three states come close to the default 30s

async function render(slug, query) {
  const dir = await mkTmp();
  const planFile = path.join(dir, 'plan.json');
  await writeFile(planFile, JSON.stringify({
    baseUrl: 'http://fixture.test', slug,
    targets: [
      { state: 'populated', url: `/inventory.html?${query}` },
      { state: 'open', url: `/inventory.html?open&${query}` },
      { state: 'loaded', url: `/notifications.html?${query}` },
    ],
  }));
  const out = path.join(dir, 'renders');
  const res = await runCli(['--plan', planFile, '--out', out, '--fixtures-dir', fixtures('cross-state')]);
  const read = (f) => readFile(path.join(out, slug, f), 'utf8');
  return { res, out, manifest: JSON.parse(await read('manifest.json')), elements: JSON.parse(await read('elements.json')), table: await read('cross-state.md') };
}

test('the harness writes elements.json and cross-state.md, and the manifest names the table', async () => {
  const { manifest, elements, table } = await render('gear-clean', 'clean');
  expect(manifest.crossState).toBe('cross-state.md');
  expect(elements.shots.length).toBe(24);
  const retire = elements.shots.find((s) => s.state === 'populated' && s.theme === 'light' && s.bp === 'md').elements.find((e) => e.name === 'Retire');
  expect(retire).toMatchObject({ role: 'button', w: expect.any(Number), h: 40, background: '#b91c1c', color: '#ffffff', type: '14px/500 Arial' });
  expect(table).toContain('# Cross-state table: gear-clean');
  expect(table).toContain('| button "Retire" | ');
});

test('clean pages: no candidate, so the Critic gets no new lead on a clean build', async () => {
  const { elements, table } = await render('gear-clean', 'clean');
  expect(candidates(elements.shots)).toEqual([]);
  expect(table).toContain('## Candidates\n\nNone.');
});

test('D12: the row Retire button and the dialog confirm button are two reds, with both shots named', async () => {
  const { elements, table } = await render('gear-planted', 'planted');
  const reds = candidates(elements.shots).filter((c) => c.property === 'near fills');
  expect(reds.length).toBe(2); // once per theme
  expect(reds[0]).toMatchObject({ a: '#b91c1c', b: '#dc2626', shotA: 'populated.light.sm.png', shotB: 'open.light.sm.png' });
  expect(reds[0].element).toBe('button "Retire" and button "Retire cinema camera body"');
  expect(table).toMatch(/\| button "Retire" and button "Retire cinema camera body" \| near fills \| #b91c1c \| #dc2626 \| populated\.light\.sm\.png \| open\.light\.sm\.png \|/);
});

test('D10: a group heading in the same size and weight as the alert names, in the loaded shot', async () => {
  const { elements } = await render('gear-planted', 'planted');
  const flat = candidates(elements.shots).filter((c) => c.property === 'flat type');
  expect(flat.map((c) => c.element)).toEqual(['h3 "Customers" and rowheader "Pickup reminder"', 'h3 "Inventory" and rowheader "Pickup reminder"']);
  expect(flat[0]).toMatchObject({ a: '14px/400 Arial', shotA: 'loaded.light.sm.png', shotB: 'loaded.light.sm.png' });
  // Nothing else is flagged on the planted pages: two defects, two kinds of candidate.
  expect(new Set(candidates(elements.shots).map((c) => c.property))).toEqual(new Set(['near fills', 'flat type']));
});

test('cross-state --manifest rebuilds the table from elements.json without rendering', async () => {
  const { out, table } = await render('gear-planted', 'planted');
  const file = path.join(out, 'gear-planted', 'cross-state.md');
  await writeFile(file, 'stale');
  const res = await runCli(['cross-state', '--manifest', path.join(out, 'gear-planted', 'manifest.json')], { strictOut: true });
  expect(res.code, res.stderr).toBe(0);
  expect(await readFile(file, 'utf8')).toBe(table);
});

// The comparison itself, on hand-made elements: no browser.
const el = (over = {}) => ({ role: 'button', name: 'Save', x: 24, y: 300, w: 96, h: 40, color: '#ffffff', background: '#1d4ed8', border: 'none', type: '14px/500 Inter', ...over });
const shot = (state, elements, theme = 'light', bp = 'md') => ({ state, theme, bp, elements });

test('the same button 40px tall in default and 36px in error is a size candidate naming both shots', () => {
  const found = candidates([shot('default', [el()]), shot('error', [el({ h: 36 })])]);
  expect(found).toEqual([{ element: 'button "Save"', property: 'size', a: '96x40', b: '96x36', shotA: 'default.light.md.png', shotB: 'error.light.md.png', note: '' }]);
});

test('a disabled colour is still listed, with a note that says the element is disabled there', () => {
  const found = candidates([shot('default', [el()]), shot('saving', [el({ background: '#93c5fd', flags: 'disabled' })])]);
  expect(found.length).toBe(1);
  expect(found[0]).toMatchObject({ property: 'background', note: 'disabled in saving.light.md.png' });
});

test('what may differ does not flag: colours across themes, size across breakpoints, a big move between states', () => {
  const found = candidates([
    shot('default', [el()]), shot('default', [el({ background: '#60a5fa', color: '#111827' })], 'dark'),
    shot('default', [el({ w: 327 })], 'light', 'sm'), shot('error', [el({ y: 420 })]),
  ]);
  expect(found).toEqual([]);
});

test('a 4px jump between two states is a position candidate, and a type change is its own', () => {
  const found = candidates([shot('default', [el()]), shot('error', [el({ y: 304 })]), shot('saving', [el({ y: 300, type: '14px/400 Inter' })])]);
  expect(found.map((c) => [c.property, c.note])).toEqual([['type', ''], ['position', 'moved 4px']]);
});

test('a page title and a group heading of the same name are two elements, and a text block is never sized', () => {
  const h = (role, over) => el({ role, name: 'Inventory', background: 'transparent', color: '#111827', ...over });
  const found = candidates([
    shot('populated', [h('h1', { type: '24px/600 Inter', w: 720, h: 36 })]),
    shot('loaded', [h('h3', { type: '16px/600 Inter', w: 720, h: 24 }), h('rowheader', { name: 'Overdue', w: 138 }), h('rowheader', { name: 'Overdue', w: 109 })]),
  ]);
  expect(found).toEqual([]);
});

test('two greys and two far colours are not near fills, and the table escapes a pipe in a name', () => {
  const shots = [shot('default', [el({ name: 'A', background: '#e5e7eb' }), el({ name: 'B', background: '#d1d5db' }),
    el({ name: 'C', background: '#b91c1c' }), el({ name: 'Yes | No', background: '#1d4ed8' })])];
  expect(candidates(shots)).toEqual([]);
  expect(crossStateMarkdown('x', shots)).toContain('| button "Yes \\| No" | 96x40 |');
});
