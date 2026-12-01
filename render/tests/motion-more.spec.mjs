// Motion mode, review round: stepping fidelity (page intent, chains, scroll timelines), trigger kinds, the
// element cap, the error path and the demo plan.
import { test, expect } from '@playwright/test';
import { renderMotion, cleanupTmp, fixtures } from './helpers.mjs';
import { readdir } from 'node:fs/promises';
import path from 'node:path';
import { loadPlan, normalizeEasing } from '../src/plan.mjs';

test.describe.configure({ mode: 'serial' });
test.afterAll(cleanupTmp);

const TOKENS = path.join(fixtures('motion-tokens'), 'atelier.motion.json');
const LIGHT_SM = [{ theme: 'light', bp: 'sm' }];
const load = (state, extra = {}) => ({ state, url: `/${state}.html`, motion: { shots: LIGHT_SM, transitions: [{ name: 't', trigger: 'load', windowMs: 800 }] }, ...extra });
const steps = (state, trigger, extra = {}) => ({ state, url: `/${state}.html`, motion: { shots: LIGHT_SM, transitions: [{ name: 't', trigger, windowMs: 800 }] }, ...extra });
const motion = (m, state) => m.shots.find((s) => s.state === state && s.theme === 'light' && s.bp === 'sm').motion[0];

let Q; // fidelity run
let R; // chains again, for byte-identical frames across runs
let C; // element cap and error path
test.beforeAll(async () => {
  test.setTimeout(500000);
  Q = await renderMotion('motion-q', [
    load('waapi'),
    load('infinite'),
    load('chain-waapi'),
    load('chain-css'),
    load('paused'),
    load('scroll'),
    steps('two-step', [{ click: '#go' }], { setup: [{ click: '#prep' }] }),
    steps('hover', [{ hover: '.btn' }]),
    steps('click-push', [{ click: '#open' }]),
  ], { tokens: TOKENS });
  R = await renderMotion('motion-r', [load('chain-waapi'), load('chain-css'), load('waapi')], { tokens: TOKENS });
  C = await renderMotion('motion-c', [
    load('many'),
    { state: 'broken', url: '/clean.html', motion: { shots: LIGHT_SM, transitions: [{ name: 't', trigger: [{ click: '#nope' }], windowMs: 400 }] } },
  ], { tokens: TOKENS, env: { ATELIER_RENDER_MOTION_ELEMENT_CAP: '20', ATELIER_RENDER_STEP_TIMEOUT_MS: '1500' } });
});

test('el.animate: a single effect easing and per-keyframe easings are both on token, with no phantom linear', () => {
  const t = motion(Q.manifest, 'waapi');
  expect(t.checks.tokens.status, JSON.stringify(t.checks.tokens)).toBe('pass');
  expect(t.checks.tokens.details.animations).toBe(2);
  expect(t.checks.tokens.details.violations).toEqual([]);
  expect(t.deterministic).toBe(true);
});

test('an infinite animation: strip captured, on token, reduced-motion removes it', async () => {
  const t = motion(Q.manifest, 'infinite');
  expect(t.frames).toHaveLength(6);
  expect(t.checks.tokens.status).toBe('pass');
  expect(t.checks['reduced-motion'].status).toBe('pass');
  expect((await Q.file(t.frames[0])).equals(await Q.file(t.frames[2]))).toBe(false);
});

test('chains: a two-stage Web Animation and an animationend-chained CSS sequence both reach stage two', async () => {
  for (const state of ['chain-waapi', 'chain-css']) {
    const t = motion(Q.manifest, state);
    expect(t.checks.tokens.details.animations, state).toBe(2);
    expect(t.checks.tokens.status, state).toBe('pass');
    // Stage two is a vertical move from about 250ms to 500ms: the frames at 320 and 640 differ.
    expect((await Q.file(t.frames[2])).equals(await Q.file(t.frames[4])), state).toBe(false);
  }
});

test('chains and Web Animations are byte-identical across runs, and frame 0 is the start state', async () => {
  // deterministic: true is set by construction for these, so the frames themselves are compared.
  const w = motion(Q.manifest, 'waapi');
  expect((await Q.file(w.frames[0])).equals(await Q.file(w.frames[2]))).toBe(false);
  expect((await Q.file(w.frames[2])).equals(await Q.file(w.frames[4]))).toBe(true);
  for (const state of ['chain-waapi', 'chain-css', 'waapi']) {
    const a = motion(Q.manifest, state);
    const b = motion(R.manifest, state);
    expect(b.frames).toEqual(a.frames);
    for (const f of [...a.frames, a.contactSheet]) expect((await Q.file(f)).equals(await R.file(f)), `${state} ${f}`).toBe(true);
  }
});

test('an animation the page keeps paused is token-checked, listed as pagePaused, and not stepped', () => {
  const t = motion(Q.manifest, 'paused');
  expect(t.pagePaused).toEqual([{ element: 'div.reveal', property: 'rise' }]);
  expect(t.checks.tokens.details.animations).toBe(2);
  // Only the card moves; its heading rides along with it and is counted as carried, not listed. The reveal
  // block would add one more if it were stepped.
  expect(t.checks['reduced-motion'].details.normalMovingElements).toBe(1);
});

test('a scroll-driven animation is not stepped and is listed under unchecked.scrollDriven', () => {
  const t = motion(Q.manifest, 'scroll');
  expect(t.scrollDriven.join(' ')).toContain('div.bar');
  expect(t.checks.tokens.details.unchecked.scrollDriven.join(' ')).toContain('div.bar');
  expect(t.stepErrors).toBeUndefined();
});

test('setup then trigger: only the trigger transition is in the strip', () => {
  const t = motion(Q.manifest, 'two-step');
  expect(t.trigger).toBe('steps');
  // The panel fade from the setup click is settled before the trigger, so only the box transition is seen.
  expect(t.checks.tokens.details.animations).toBe(1);
  expect(t.checks.tokens.status).toBe('pass');
  expect(t.frames).toHaveLength(6);
});

test('a hover trigger captures a strip', async () => {
  const t = motion(Q.manifest, 'hover');
  expect(t.frames).toHaveLength(6);
  expect(t.checks.tokens.status).toBe('pass');
  expect((await Q.file(t.frames[0])).equals(await Q.file(t.frames[5]))).toBe(false);
});

test('a click that pushes content is counted even though the browser calls it input-caused', () => {
  const c = motion(Q.manifest, 'click-push').checks['layout-shift'];
  expect(c.status).toBe('fail');
  expect(c.details.violations.map((v) => v.element)).toContain('div#article');
});

test('over the element cap: reduced-motion is not-checked and tokens carry the truncation note', () => {
  const t = motion(C.manifest, 'many');
  expect(t.checks['reduced-motion'].status).toBe('not-checked');
  expect(t.checks['reduced-motion'].reason).toContain('more than 20 elements');
  expect(t.checks['reduced-motion'].details.unchecked.truncated.elementCap).toBe(20);
  expect(t.checks.tokens.details.unchecked.truncated.elementCap).toBe(20);
  expect(t.checks.tokens.status).toBe('pass');
});

test('the transition-error path: shot stays ok, all four checks not-checked, deterministic null, no orphan frames', async () => {
  const shot = C.manifest.shots.find((s) => s.state === 'broken' && s.theme === 'light' && s.bp === 'sm');
  expect(shot.status).toBe('ok');
  const [t] = shot.motion;
  expect(t.error).toMatch(/^transition failed:/);
  expect(t.deterministic).toBe(null);
  expect(t.frames).toEqual([]);
  expect(t.contactSheet).toBe(null);
  for (const c of ['tokens', 'reduced-motion', 'layout-shift', 'load-budget']) expect(t.checks[c].status).toBe('not-checked');
  expect(await C.exists('broken.light.sm.motion-t.f0.png')).toBe(false);
  expect(await C.exists('broken.light.sm.motion-t.sheet.png')).toBe(false);
  expect(C.res.code, C.res.stdout + C.res.stderr).toBe(0);
});

test('easings: steps and step keywords compare the way Chromium serialises them', () => {
  expect(normalizeEasing('steps(4, end)')).toBe(normalizeEasing('steps(4)'));
  expect(normalizeEasing('steps(4, jump-end)')).toBe(normalizeEasing('steps(4)'));
  expect(normalizeEasing('step-end')).toBe(normalizeEasing('steps(1)'));
  expect(normalizeEasing('step-start')).toBe(normalizeEasing('steps(1, start)'));
  expect(normalizeEasing('steps(4, jump-start)')).toBe(normalizeEasing('steps(4, start)'));
  expect(normalizeEasing('steps(4, jump-both)')).not.toBe(normalizeEasing('steps(4)'));
  expect(normalizeEasing('steps(0)')).toBe(null);
  expect(normalizeEasing('linear(0,0.25 50%,1 100%)')).toBe(normalizeEasing('linear(0, 0.25 50%, 1 100%)'));
});

test('the demo plan validates and covers every motion fixture', async () => {
  const plan = await loadPlan(path.join(fixtures(''), 'motion-plan.json'));
  const used = new Set(plan.targets.map((t) => t.url.replace(/^\//, '').replace(/\.html$/, '')));
  const files = (await readdir(fixtures('motion'))).filter((f) => f.endsWith('.html')).map((f) => f.replace(/\.html$/, ''));
  for (const f of files) expect(used.has(f), `${f} is in motion-plan.json`).toBe(true);
  expect(plan.targets.every((t) => t.motion)).toBe(true);
});
