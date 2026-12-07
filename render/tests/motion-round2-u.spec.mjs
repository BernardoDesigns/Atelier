// Motion round 2, batch motion-u: pages that each take a second capture (canvas and video, scripted motion).
import { test, expect } from '@playwright/test';
import { cleanupTmp } from './helpers.mjs';
import { batch, load, motion } from './motion-round2-shared.mjs';

test.describe.configure({ mode: 'serial' });
test.afterAll(cleanupTmp);

let U;
test.beforeAll(async () => {
  test.setTimeout(560000);
  U = await batch('motion-u', [load('media'), load('script-clip'), load('snap-clip'), load('script-fade'), load('bob')]);
});

test('reduced motion: canvas, video and a closed shadow root are counted as unchecked', () => {
  const c = motion(U.manifest, 'media').checks['reduced-motion'];
  expect(c.status).toBe('pass');
  expect(c.details.unchecked.media).toMatchObject({ canvas: 1, video: 1 });
  expect(c.details.unchecked.closedShadowRoots).toBe(1);
});

test('tokens also says a canvas, a video and a closed shadow root were not inspected, and determinism is measured', () => {
  const m = motion(U.manifest, 'media');
  expect(m.checks.tokens.details.unchecked.media).toMatchObject({ canvas: 1, video: 1 });
  expect(m.checks.tokens.details.unchecked.closedShadowRoots).toBe(1);
  // Not assumed: a second capture ran, and it ran because of the canvas and video, not for another reason.
  expect(m.determinismNote).toContain('a canvas or video on the page');
  expect(m.deterministic).not.toBeNull();
});

test('reduced motion: a reveal that snaps in one step (the 0.01ms reset) is a state change, not movement, and passes', () => {
  const m = motion(U.manifest, 'snap-clip');
  const c = m.checks['reduced-motion'];
  // The normal run does tween clip-path, blur and transform, so the check is made, not skipped.
  expect(c.status, JSON.stringify(c)).toBe('pass');
  expect(c.details.normalMovingElements).toBeGreaterThan(0);
});

test('reduced motion: a cue that keeps flipping between two states is movement, though it only ever has two values', () => {
  const c = motion(U.manifest, 'bob').checks['reduced-motion'];
  // Each flip is a 0.01ms transition, which the Animation rule ignores. Only the change count catches it.
  expect(c.status, JSON.stringify(c)).toBe('fail');
  // The box moves with the transform, so both kinds are named.
  expect(c.details.violations).toContainEqual(expect.objectContaining({ kind: 'movement', element: 'div#cue', value: expect.stringContaining('transform') }));
  expect(c.details.violations.filter((v) => v.kind === 'animation')).toEqual([]);
});

test('reduced motion: a pass names what still changed with no Animation, when a script fades and does not move', () => {
  const c = motion(U.manifest, 'script-fade').checks['reduced-motion'];
  expect(c.status, JSON.stringify(c)).toBe('pass');
  expect(c.reason).toContain('still changed under reduced motion with no Animation to explain it');
  expect(c.details.unchecked.jsDriven.elements).toContain('div#card');
});

test('reduced motion: a scripted clip-path reveal that ignores reduced motion fails, though no box or transform moves', () => {
  const c = motion(U.manifest, 'script-clip').checks['reduced-motion'];
  expect(c.status, JSON.stringify(c)).toBe('fail');
  expect(c.details.violations).toContainEqual(expect.objectContaining({ kind: 'movement', element: 'div#img', value: 'paint' }));
  // The CSS entrance did switch to a fade, so nothing else is blamed.
  expect(c.details.violations.filter((v) => v.kind === 'animation')).toEqual([]);
});
