// Motion round 2, batch motion-s1: pass is decided from Animation objects and per-property coverage, not only
// from what the sampler saw.
import { test, expect } from '@playwright/test';
import { cleanupTmp } from './helpers.mjs';
import { batch, load, motion } from './motion-round2-shared.mjs';

test.describe.configure({ mode: 'serial' });
test.afterAll(cleanupTmp);

let S;
test.beforeAll(async () => {
  test.setTimeout(560000);
  S = await batch('motion-s1', [load('hero-mixed'), load('translate-pseudo'), load('left-pseudo'), load('shimmer'), load('translate-only')]);
});

test('an Animation on one property does not hide a script writing another on the same element', () => {
  const t = motion(S.manifest, 'hero-mixed');
  // The Animation is on token, but the script-moved element was never compared: not a pass (finding 13).
  expect(t.checks.tokens.status).toBe('not-checked');
  expect(t.checks.tokens.reason).toContain('JS-driven element(s) not checked');
  expect(t.checks.tokens.details.unchecked.jsDriven.elements).toContain('div#hero');
  // Flagged, so the capture was repeated and the flag is measured, not assumed.
  expect(t.deterministic).toBe(true);
  expect(t.determinismNote).toContain('a second run matched');
});

test('reduced motion: a translate keyframe on a pseudo-element, with no reduced rule, fails by Animation object', () => {
  const c = motion(S.manifest, 'translate-pseudo').checks['reduced-motion'];
  expect(c.status).toBe('fail');
  expect(c.details.violations).toContainEqual(expect.objectContaining({ kind: 'animation', element: 'div.card::before', property: 'translate', value: '250ms' }));
});

test('reduced motion: left on a positioned ::after fails (::after, not just ::before)', () => {
  const c = motion(S.manifest, 'left-pseudo').checks['reduced-motion'];
  expect(c.status).toBe('fail');
  expect(c.details.violations).toContainEqual(expect.objectContaining({ kind: 'animation', element: 'div.card::after', property: 'left' }));
});

test('reduced motion: a background-position shimmer fails, though no box moves', () => {
  const c = motion(S.manifest, 'shimmer').checks['reduced-motion'];
  expect(c.status).toBe('fail');
  // Chromium reports the shorthand's longhands as the animated properties.
  expect(c.details.violations).toContainEqual(expect.objectContaining({ kind: 'animation', element: 'div.skeleton', property: 'background-position-x' }));
});

test('reduced motion: a page whose only motion is a translate keyframe is checked, and an opacity-only alternative passes', () => {
  const c = motion(S.manifest, 'translate-only').checks['reduced-motion'];
  expect(c.status, JSON.stringify(c)).toBe('pass');
  expect(c.details.normalMovingElements).toBeGreaterThan(0);
});
