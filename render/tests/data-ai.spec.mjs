import { test, expect } from '@playwright/test';
import { runCli, mkTmp, cleanupTmp } from './helpers.mjs';
import { validatePlan, slugify } from '../src/plan.mjs';
import { writeFile, readFile, readdir } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

test.afterAll(cleanupTmp);

const here = path.dirname(fileURLToPath(import.meta.url));
const fixtures = path.join(here, 'fixtures', 'data-ai');
const specFile = path.resolve(here, '..', '..', 'skills', 'spec', 'tests', 'fixture-ai-SPEC.md');

// Same job the Builder does by hand: one target per bullet under "States to cover".
// The state name goes through the plan's own slugging, and the page reads it from ?state=.
function statesFromSpec(text) {
  const out = [];
  let inside = false;
  for (const line of text.split('\n')) {
    if (line.startsWith('## ')) {
      inside = line.slice(3).trim() === 'States to cover';
      continue;
    }
    if (inside && line.startsWith('- ')) out.push(line.slice(2).trim());
  }
  return out;
}

const UGLY = ['longest string', 'missing optional fields', 'one item', 'many items'];
const AI = ['pending', 'failed', 'low confidence', 'overridden', 'out of scope', 'answers with actions'];

test('the plan from the AI and data SPEC has a target for every ugly case and AI state', async () => {
  const states = statesFromSpec(await readFile(specFile, 'utf8'));
  for (const s of [...UGLY, 'empty', ...AI]) expect(states, s).toContain(s);

  const plan = validatePlan({
    baseUrl: 'http://fixture.test',
    slug: 'thread-summaries',
    targets: states.map((s) => ({ state: s, url: `/index.html?state=${slugify(s)}` })),
  });
  expect(plan.targets.length).toBe(states.length);
  // The checked-in plan used for manual runs must not drift from the SPEC.
  const filePlan = JSON.parse(await readFile(path.join(here, 'fixtures', 'data-ai-plan.json'), 'utf8'));
  expect(filePlan.targets.map((t) => t.state)).toEqual(states);
  expect(validatePlan(filePlan).targets.map((t) => t.state)).toEqual(plan.targets.map((t) => t.state));
  for (const t of filePlan.targets) expect(t.url).toBe(`/index.html?state=${slugify(t.state)}`);
  // Names with spaces survive as hyphenated slugs, none collide.
  expect(plan.targets.map((t) => t.state)).toEqual(expect.arrayContaining([
    'longest-string', 'missing-optional-fields', 'one-item', 'many-items',
    'pending', 'failed', 'low-confidence', 'overridden', 'empty',
  ]));
});

test('rendering the fixture gives a shot for each ugly case and AI state, with the planted overflow at 375', async () => {
  test.setTimeout(210000); // 14 states x 6 shots
  const states = statesFromSpec(await readFile(specFile, 'utf8'));
  const dir = await mkTmp();
  const planFile = path.join(dir, 'plan.json');
  await writeFile(planFile, JSON.stringify({
    baseUrl: 'http://fixture.test',
    slug: 'thread-summaries',
    targets: states.map((s) => ({ state: s, url: `/index.html?state=${slugify(s)}` })),
  }));
  const out = path.join(dir, 'renders');
  const res = await runCli(['--plan', planFile, '--out', out, '--fixtures-dir', fixtures]);
  expect(res.code, res.stderr + res.stdout).toBe(0);

  const folder = path.join(out, 'thread-summaries');
  const pngs = (await readdir(folder)).filter((f) => f.endsWith('.png'));
  expect(pngs.length).toBe(states.length * 6);
  for (const s of [...UGLY, 'empty', ...AI]) {
    expect(pngs, s).toContain(`${slugify(s)}.light.sm.png`);
    expect(pngs, s).toContain(`${slugify(s)}.dark.lg.png`);
  }

  const manifest = JSON.parse(await readFile(path.join(folder, 'manifest.json'), 'utf8'));
  for (const s of manifest.shots) expect(s.status, `${s.state}.${s.theme}.${s.bp}`).toBe('ok');

  // The planted defect: the longest name is nowrap, so the page is wider than 375.
  const longSm = manifest.shots.filter((s) => s.state === 'longest-string' && s.bp === 'sm');
  expect(longSm.length).toBe(2);
  for (const s of longSm) {
    expect(s.overflowX, `${s.state}.${s.theme}.${s.bp}`).toBeGreaterThan(0);
    expect(s.overflowBy).toBeTruthy();
  }
  // Every other state fits at 375, so the long string is the only overflow.
  const others = manifest.shots.filter((s) => s.bp === 'sm' && s.state !== 'longest-string');
  for (const s of others) expect(s.overflowX, `${s.state}.${s.theme}.${s.bp}`).toBe(0);
  expect(manifest.overflow).toBeGreaterThan(0);
});
