// Motion mode, review round: false passes, blind spots, load-budget semantics. One CLI run, many fixtures.
import { test, expect } from '@playwright/test';
import { renderMotion, cleanupTmp, fixtures } from './helpers.mjs';
import path from 'node:path';

test.describe.configure({ mode: 'serial' });
test.afterAll(cleanupTmp);

const TOKENS = path.join(fixtures('motion-tokens'), 'atelier.motion.json');
const LIGHT_SM = [{ theme: 'light', bp: 'sm' }];
const target = (state, { primary, url = `/${state}.html`, windowMs = 800 } = {}) => ({
  state, url, motion: { ...(primary ? { primary } : {}), shots: LIGHT_SM, transitions: [{ name: 't', trigger: 'load', windowMs }] },
});
const motion = (m, state) => m.shots.find((s) => s.state === state && s.theme === 'light' && s.bp === 'sm').motion[0];

let P;
test.beforeAll(async () => {
  test.setTimeout(400000);
  P = await renderMotion('motion-pages', [
    target('body-fade'),
    target('load-shift'),
    target('pseudo'),
    target('shadow'),
    target('iframes'),
    target('disabled-cta', { primary: '#cta' }),
    target('splash', { primary: '#cta' }),
    target('never', { primary: '#cta' }),
    target('covered', { primary: '#cta' }),
    target('no-content'),
    target('does-not-exist'),
    target('invalid-primary', { primary: '#cta[', url: '/clean.html' }),
  ], { tokens: TOKENS });
});

test('the run exits 0 and every check failure is data', () => {
  expect(P.res.code, P.res.stdout + P.res.stderr).toBe(0);
});

test('an animated body does not hide a rAF slide below it: tokens is not-checked and counts it, and the determinism re-run happens', () => {
  const t = motion(P.manifest, 'body-fade');
  expect(t.checks.tokens.status).toBe('not-checked');
  expect(t.checks.tokens.reason).toMatch(/^1 of 1 animation\(s\) checked in full \(duration and easing\) and on token; \d+ JS-driven element\(s\) not checked$/);
  expect(t.checks.tokens.details.unchecked.jsDriven.elements).toContain('div#hero');
  expect(t.jsDriven.count).toBeGreaterThan(0);
  expect(t.deterministic).toBe(true);
  expect(t.determinismNote).toContain('second run matched');
});

test('layout shift during load is kept: content pushed down right after first paint fails', () => {
  const c = motion(P.manifest, 'load-shift').checks['layout-shift'];
  expect(c.status).toBe('fail');
  expect(c.details.entries).toBeGreaterThan(0);
  expect(c.details.violations[0].element).toBe('div#article');
});

test('a still that failed leaves not-checked entries with the reason, never nothing', async () => {
  const shot = P.manifest.shots.find((s) => s.state === 'does-not-exist' && s.theme === 'light' && s.bp === 'sm');
  expect(shot.status).toBe('missing');
  const [t] = shot.motion;
  expect(t.frames).toEqual([]);
  for (const c of ['tokens', 'reduced-motion', 'layout-shift', 'load-budget']) {
    expect(t.checks[c].status).toBe('not-checked');
    expect(t.checks[c].reason).toMatch(/^still shot failed: missing \(HTTP 404\)/);
  }
  expect(await P.exists('does-not-exist.light.sm.motion-t.f0.png')).toBe(false);
});

test('a pseudo-element that keeps sliding fails reduced-motion', () => {
  const c = motion(P.manifest, 'pseudo').checks['reduced-motion'];
  expect(c.status).toBe('fail');
  expect(c.details.violations.map((v) => v.element)).toContain('div.card::before');
});

test('motion inside an open shadow root is stepped, token-checked and seen by reduced-motion', () => {
  const t = motion(P.manifest, 'shadow');
  expect(t.checks.tokens.status).toBe('pass');
  expect(t.checks.tokens.details.animations).toBe(1);
  expect(t.checks['reduced-motion'].status).toBe('fail');
  expect(t.checks['reduced-motion'].details.violations.map((v) => v.element)).toContain('div.b');
  expect(t.deterministic).toBe(true);
});

test('iframes are counted as unchecked in tokens and reduced-motion, and do not change the status', () => {
  const t = motion(P.manifest, 'iframes');
  expect(t.checks.tokens.status).toBe('pass');
  expect(t.checks.tokens.details.unchecked.iframes).toBe(1);
  expect(t.checks['reduced-motion'].status).toBe('pass');
  expect(t.checks['reduced-motion'].details.unchecked.iframes).toBe(1);
});

test('a primary that is disabled until later is not usable until then', () => {
  const c = motion(P.manifest, 'disabled-cta').checks['load-budget'];
  expect(c.status).toBe('fail');
  expect(c.details.measuredMs).toBeGreaterThanOrEqual(900);
  expect(c.details.measuredMs).toBeLessThanOrEqual(950);
  expect(c.details.measuredFrom).toBe('load event');
  expect(c.reason).toContain('after the load event');
});

test('an opaque pointer-events: none splash over the primary blocks it until it fades', () => {
  const c = motion(P.manifest, 'splash').checks['load-budget'];
  expect(c.status).toBe('fail');
  expect(c.details.measuredMs).toBeGreaterThanOrEqual(900);
  expect(c.details.measuredMs).toBeLessThanOrEqual(1100);
});

test('a primary that is never usable fails with the last blocker; a covered one names the cover', () => {
  const never = motion(P.manifest, 'never').checks['load-budget'];
  expect(never.status).toBe('fail');
  expect(never.details.measuredMs).toBe(null);
  expect(never.details.lastBlocker).toContain('visibility hidden');
  const covered = motion(P.manifest, 'covered').checks['load-budget'];
  expect(covered.status).toBe('fail');
  expect(covered.details.lastBlocker).toContain('covered by div#cover');
});

test('reduced-motion fails when the final content is missing at the end of the reduced run', () => {
  const c = motion(P.manifest, 'no-content').checks['reduced-motion'];
  expect(c.status).toBe('fail');
  expect(c.details.violations.every((v) => v.property === 'content')).toBe(true);
  expect(c.details.violations.map((v) => v.element)).toContain('text:Welcome back');
});

test('an invalid primary selector only makes load-budget not-checked; the other checks stand', () => {
  const t = motion(P.manifest, 'invalid-primary');
  expect(t.checks['load-budget'].status).toBe('not-checked');
  expect(t.checks['load-budget'].reason).toContain('primary is not a valid CSS selector');
  expect(t.error).toBeUndefined();
  expect(t.checks.tokens.status).toBe('pass');
  expect(t.checks['reduced-motion'].status).toBe('pass');
  expect(t.checks['layout-shift'].status).toBe('pass');
});
