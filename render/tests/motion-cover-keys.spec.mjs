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
let W;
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
  // A second batch, so neither CLI run nears the helper's 120s limit.
  W = await renderMotion('motion-w', [
    load('carried-own'),
    load('svg-partial', '#cta'),
    load('svg-use', '#cta'),
    load('dup-ids'),
  ], { tokens: TOKENS });
});

test('an element with motion of its own inside a moving parent is still listed, never carried', () => {
  // carried-own: the card slides. Inside it one paragraph only rides along, one block spins by its own
  // animation, one is moved by a script against the card, and one slides by its own animation of left.
  const m = motion(W.manifest, 'carried-own');
  const rm = m.checks['reduced-motion'];
  expect(rm.status).toBe('fail');
  const moving = rm.details.violations.filter((v) => v.kind === 'movement');
  const names = moving.map((v) => v.element).sort();
  expect(names, JSON.stringify(moving)).toEqual(['div#drifter', 'div.card', 'div.slider', 'div.spinner']);
  expect(moving.find((v) => v.element === 'div.spinner').value).toContain('transform');
  // The paragraph is the only thing carried.
  expect(rm.details.carriedElements).toBe(1);
  // The children's own animations are still seen by the Animation net and by the tokens check.
  const anim = rm.details.violations.filter((v) => v.kind === 'animation').map((v) => `${v.element} ${v.property}`).sort();
  expect(anim).toEqual(['div.card transform', 'div.slider left', 'div.spinner transform']);
  expect(m.checks.tokens.details.animations).toBe(3);
  // And the script-moved one is named as not explained by any Animation.
  expect(m.checks.tokens.details.unchecked.jsDriven.elements).toContain('div#drifter');
});

test('load-budget: an svg painted over part of the primary, missing its centre, still covers it', () => {
  const c = motion(W.manifest, 'svg-partial').checks['load-budget'];
  expect(c.status, JSON.stringify(c)).toBe('fail');
  expect(c.details.measuredMs).toBeNull();
  expect(c.details.lastBlocker).toContain('covered by rect#block over part of it');
});

test('load-budget: an svg that paints through use, under an inherited fill none, still covers', () => {
  const c = motion(W.manifest, 'svg-use').checks['load-budget'];
  expect(c.status, JSON.stringify(c)).toBe('fail');
  expect(c.details.lastBlocker).toContain('covered by');
});

test('violation keys tell apart two blocks that share an id', () => {
  const easing = motion(W.manifest, 'dup-ids').checks.tokens.details.violations.filter((v) => v.kind === 'easing' && v.property === 'rise');
  expect(easing.length, JSON.stringify(easing)).toBe(2);
  expect(new Set(easing.map((v) => v.key)).size).toBe(2);
  // The repeated id is not used as a root, so the paths run from body and differ by position.
  expect(easing.map((v) => v.path).sort()).toEqual(['body>main>section[1]>div', 'body>main>section[2]>div']);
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

test('load-budget: a full-page canvas that is empty over the primary does not cover it, and the pass says a canvas was not counted', () => {
  const c = motion(V.manifest, 'canvas-overlay').checks['load-budget'];
  expect(c.status, JSON.stringify(c)).toBe('pass');
  expect(c.details.unchecked.canvasAbove.count).toBe(1);
  expect(c.reason).toContain('canvas layer(s) above it not counted as a cover');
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
