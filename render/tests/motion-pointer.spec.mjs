// Motion mode: scroll to a section, pointer over an area, drag a control.
import { test, expect } from '@playwright/test';
import { renderMotion, cleanupTmp, fixtures } from './helpers.mjs';
import { validatePlan, PlanError } from '../src/plan.mjs';
import path from 'node:path';

test.describe.configure({ mode: 'serial' });
test.afterAll(cleanupTmp);

const TOKENS = path.join(fixtures('motion-tokens'), 'atelier.motion.json');
const LIGHT_SM = [{ theme: 'light', bp: 'sm' }];
const t = (state, url, transition) => ({ state, url, motion: { shots: LIGHT_SM, transitions: [{ name: 'm', ...transition }] } });
const motion = (m, state) => m.shots.find((s) => s.state === state && s.theme === 'light' && s.bp === 'sm').motion[0];
const SCROLL = { trigger: [{ scroll: '#work' }], windowMs: 600 };
const POINTER = { trigger: { pointer: '#area' } };
const DRAG = { trigger: { drag: '#first', by: [-200, 0] } };

let P;
test.beforeAll(async () => {
  test.setTimeout(300000);
  P = await renderMotion('motion-pointer', [
    t('scroll-reveal', '/scroll-reveal.html', SCROLL),
    t('scroll-reveal-ignored', '/scroll-reveal.html?ignore-reduced', SCROLL),
    t('scroll-missing', '/scroll-reveal.html', { trigger: [{ scroll: '#nope' }] }),
    t('pointer-follow', '/pointer-follow.html', POINTER),
    t('pointer-follow-ignored', '/pointer-follow.html?ignore-reduced', POINTER),
    t('drag', '/drag.html', DRAG),
    t('drag-ignored', '/drag.html?ignore-reduced', DRAG),
  ], { tokens: TOKENS });
});

test('the run exits 0', () => {
  expect(P.res.code, P.res.stdout + P.res.stderr).toBe(0);
});

test('plan: scroll in a trigger or a setup; pointer and drag take frames as points, no windowMs; drag by defaults and limits', () => {
  const plan = (target) => ({ baseUrl: 'http://x.test', slug: 's', targets: [{ state: 'a', url: '/', ...target }] });
  const tr = (x) => plan({ motion: { transitions: [{ name: 'm', ...x }] } });
  // A still's setup may scroll too, since finding 9 (motion-scrub.spec.mjs has the rest).
  expect(validatePlan(plan({ setup: [{ scroll: '#work' }] })).targets[0].setup).toEqual([{ scroll: '#work' }]);
  expect(validatePlan(tr(SCROLL)).targets[0].motion.transitions[0].trigger).toEqual([{ scroll: '#work' }]);
  expect(validatePlan(tr(POINTER)).targets[0].motion.transitions[0]).toEqual({ name: 'm', trigger: { pointer: '#area' }, frames: 6 });
  expect(validatePlan(tr({ trigger: { drag: '#h' } })).targets[0].motion.transitions[0].trigger).toEqual({ drag: '#h', by: [200, 0] });
  expect(() => validatePlan(tr({ ...POINTER, windowMs: 500 }))).toThrow(/windowMs does not apply to a pointer/);
  expect(() => validatePlan(tr({ trigger: { drag: '#h', by: [0, 0] } }))).toThrow(/by must be \[dx, dy\]/);
  expect(() => validatePlan(tr({ trigger: { drag: '#h', by: [1.5, 0] } }))).toThrow(PlanError);
  expect(() => validatePlan(tr({ trigger: { pointer: '#a', by: [1, 0] } }))).toThrow(/unknown key "by"/);
  // A normalised plan validates again unchanged (run() re-validates what the CLI loaded).
  expect(validatePlan(validatePlan(tr(DRAG)))).toBeTruthy();
});

test('scroll to: the section is scrolled in, the reveal plays over the window, reduced motion keeps only the fade', async () => {
  const m = motion(P.manifest, 'scroll-reveal');
  expect(m.error).toBeUndefined();
  expect(m.trigger).toBe('steps');
  expect(m.frames, JSON.stringify(m)).toHaveLength(6);
  const bufs = (await Promise.all(m.frames.map((f) => P.file(f)))).map((b) => b.toString('base64'));
  expect(bufs[0]).not.toBe(bufs[5]);
  const rm = m.checks['reduced-motion'];
  expect(rm.status, JSON.stringify(rm)).toBe('pass');
  expect(m.checks.tokens.status).toBe('pass');
  expect(m.checks.tokens.details.animations).toBe(2);
  expect(m.deterministic).toBe(true);
});

test('scroll to, ignoring reduced motion: the rise stays and the check fails on the card', () => {
  const rm = motion(P.manifest, 'scroll-reveal-ignored').checks['reduced-motion'];
  expect(rm.status, JSON.stringify(rm)).toBe('fail');
  expect([...new Set(rm.details.violations.map((v) => v.element))]).toEqual(['div.card']);
});

test('scroll to a section that matches nothing is a failed transition with the reason', () => {
  const m = motion(P.manifest, 'scroll-missing');
  expect(m.error).toContain('scroll target #nope: no element matches');
  expect(m.frames).toEqual([]);
});

test('pointer over: six frames along the diagonal, labelled by position; the follower and the lift move; reduced passes', () => {
  const m = motion(P.manifest, 'pointer-follow');
  expect(m.error).toBeUndefined();
  expect(m).toMatchObject({ trigger: 'pointer', area: '#area', frameTimes: [] });
  expect(m.frames).toHaveLength(6);
  expect(m.pointerPath).toHaveLength(6);
  // The path goes down and to the right, starting outside the area.
  const xy = m.pointerPath.map((l) => l.match(/x (\d+), y (\d+)/).slice(1).map(Number));
  for (let i = 1; i < xy.length; i++) { expect(xy[i][0]).toBeGreaterThan(xy[i - 1][0]); expect(xy[i][1]).toBeGreaterThan(xy[i - 1][1]); }
  expect(m.contactSheet).toBe('pointer-follow.light.sm.motion-m.sheet.png');
  const rm = m.checks['reduced-motion'];
  expect(rm.status, JSON.stringify(rm)).toBe('pass');
  expect(rm.details.normalMovingElements).toBeGreaterThanOrEqual(2);
  expect(m.jsDriven.elements).toContain('div#blob');
  // The script-moved follower was never compared, so tokens is not a pass (finding 13).
  expect(m.checks.tokens.status).toBe('not-checked');
  expect(m.checks['load-budget'].status).toBe('not-checked');
  expect(m.deterministic).toBe(true);
});

test('pointer over, ignoring reduced motion: the follower and the lift both fail', () => {
  const rm = motion(P.manifest, 'pointer-follow-ignored').checks['reduced-motion'];
  expect(rm.status, JSON.stringify(rm)).toBe('fail');
  const els = new Set(rm.details.violations.map((v) => v.element));
  expect(els.has('div#blob')).toBe(true);
  expect(els.has('div.card')).toBe(true);
});

test('drag: press, move, release; the hand-moved part is not counted, the snap after release is; reduced passes', () => {
  const m = motion(P.manifest, 'drag');
  expect(m.error).toBeUndefined();
  expect(m).toMatchObject({ trigger: 'drag', control: '#first', by: [-200, 0] });
  expect(m.pointerPath[0]).toMatch(/^press at /);
  expect(m.pointerPath[5]).toMatch(/^release at /);
  const rm = m.checks['reduced-motion'];
  expect(rm.status, JSON.stringify(rm)).toBe('pass');
  // The snap's transition is on token, but what the script moved under the hand was never compared (finding 13).
  expect(m.checks.tokens.status).toBe('not-checked');
  expect(m.checks.tokens.reason).toContain('checked in full (duration and easing) and on token');
  expect(m.deterministic).toBe(true);
});

test('drag, ignoring reduced motion: the snap still slides and the check fails on the track', () => {
  const rm = motion(P.manifest, 'drag-ignored').checks['reduced-motion'];
  expect(rm.status, JSON.stringify(rm)).toBe('fail');
  // The movement and the snap's transition, both on the track (described as it was when first seen, held).
  expect(rm.details.violations.map((v) => v.kind).sort()).toEqual(['animation', 'movement']);
  for (const v of rm.details.violations) expect(v.element).toMatch(/^div#track/);
});
