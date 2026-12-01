// Motion mode, two things a real site showed (the portfolio proof, 2026-12-01):
//   - the "usable" test counted any <svg> or <canvas> box above the primary as a cover, so a full-page layer
//     that draws one small thing made the load budget fail for ever;
//   - violation keys were built from the short element description, so two plain divs shared one key.
import { test, expect } from '@playwright/test';
import { renderMotion, cleanupTmp, fixtures } from './helpers.mjs';
import path from 'node:path';

test.describe.configure({ mode: 'serial' });
test.afterAll(cleanupTmp);

const TOKENS = path.join(fixtures('motion-tokens'), 'atelier.motion.json');
const LIGHT_SM = [{ theme: 'light', bp: 'sm' }];
const load = (state, primary) => ({ state, url: `/${state}.html`, motion: { ...(primary ? { primary } : {}), shots: LIGHT_SM, transitions: [{ name: 't', trigger: 'load', windowMs: 800 }] } });
const motion = (m, state) => m.shots.find((s) => s.state === state && s.theme === 'light' && s.bp === 'sm').motion[0];

let V;
test.beforeAll(async () => {
  test.setTimeout(300000);
  V = await renderMotion('motion-v', [
    load('svg-overlay', '#cta'),
    load('svg-cover', '#cta'),
    load('canvas-overlay', '#cta'),
    load('canvas-cover', '#cta'),
    load('two-divs'),
    load('no-reduced', '#cta'),
  ], { tokens: TOKENS });
});

test('an element that only rides along with a moving ancestor is counted as carried, not listed', () => {
  // no-reduced: the card slides and has no reduced-motion rule. Its heading, paragraph and button move with it.
  const c = motion(V.manifest, 'no-reduced').checks['reduced-motion'];
  expect(c.status).toBe('fail');
  const moving = c.details.violations.filter((v) => v.kind === 'movement');
  expect(moving.map((v) => v.element), JSON.stringify(moving)).toEqual(['div.card']);
  expect(c.details.carriedElements).toBeGreaterThanOrEqual(3);
});

test('load-budget: a full-page svg layer that draws one dot elsewhere does not cover the primary', () => {
  const c = motion(V.manifest, 'svg-overlay').checks['load-budget'];
  expect(c.status, JSON.stringify(c)).toBe('pass');
  expect(c.details.measuredMs).toBe(0);
});

test('load-budget: an svg shape painted over the primary still covers it, pointer-events none or not', () => {
  const c = motion(V.manifest, 'svg-cover').checks['load-budget'];
  expect(c.status, JSON.stringify(c)).toBe('fail');
  // The sheet fades from 900ms over 150ms and stops counting once it is under half opaque.
  expect(c.details.measuredMs).toBeGreaterThanOrEqual(900);
  expect(c.details.measuredMs).toBeLessThanOrEqual(1075);
});

test('load-budget: a full-page canvas that is empty over the primary does not cover it, and the pass says a canvas was not inspected', () => {
  const c = motion(V.manifest, 'canvas-overlay').checks['load-budget'];
  expect(c.status, JSON.stringify(c)).toBe('pass');
  expect(c.details.unchecked.canvasAbove.count).toBe(1);
  expect(c.reason).toContain('canvas layer(s) above it not inspected');
});

test('load-budget: a canvas painted opaque over the primary covers it until it is cleared', () => {
  const c = motion(V.manifest, 'canvas-cover').checks['load-budget'];
  expect(c.status, JSON.stringify(c)).toBe('fail');
  expect(c.details.measuredMs).toBeGreaterThanOrEqual(900);
  expect(c.details.measuredMs).toBeLessThanOrEqual(950);
});

test('violation keys tell two plain divs apart: same description, different path, different key', () => {
  const m = motion(V.manifest, 'two-divs');
  const easing = m.checks.tokens.details.violations.filter((v) => v.kind === 'easing' && v.property === 'rise');
  expect(easing.length, JSON.stringify(m.checks.tokens)).toBe(2);
  expect(easing.map((v) => v.element)).toEqual(['div', 'div']);
  expect(new Set(easing.map((v) => v.key)).size).toBe(2);
  expect(easing.map((v) => v.path).sort()).toEqual(['body>main>div[1]', 'body>main>div[2]']);
  for (const v of easing) expect(v.key.startsWith(v.path + '|')).toBe(true);
  // The reduced-motion check lists them as two as well, by animation and by movement.
  const rm = m.checks['reduced-motion'];
  expect(rm.status).toBe('fail');
  for (const kind of ['animation', 'movement']) {
    const keys = rm.details.violations.filter((v) => v.kind === kind && v.element === 'div').map((v) => v.key);
    expect(new Set(keys).size, `${kind}: ${JSON.stringify(keys)}`).toBeGreaterThanOrEqual(2);
  }
});

test('a key is the same in two separate runs of the same page', async () => {
  const again = await renderMotion('motion-v2', [load('two-divs')], { tokens: TOKENS });
  const keys = (r) => motion(r.manifest, 'two-divs').checks.tokens.details.violations.map((v) => v.key).sort();
  expect(keys(again)).toEqual(keys(V));
});
