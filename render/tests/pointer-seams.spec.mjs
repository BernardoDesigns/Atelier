// A marker that steps to the nearest seam under the pointer (motion-lab findings 20, 21 and 23).
//   20: a hover still is the viewport, so the pointer is still where the setup put it when the shot is taken.
//   23: a pointer film rests at each point until the follower's transition has finished, so it is filmed arriving.
//   21: under reduced motion, movement while the pointer moves is the hand's; what still moves after it stops fails.
import { test, expect } from '@playwright/test';
import { renderMotion, cleanupTmp } from './helpers.mjs';

test.describe.configure({ mode: 'serial' });
test.afterAll(cleanupTmp);

const LIGHT_SM = [{ theme: 'light', bp: 'sm' }];
const film = (state, query = '') => ({ state, url: `/pointer-seams.html${query}`, motion: { shots: LIGHT_SM, transitions: [{ name: 'follow', trigger: { pointer: '#area' } }] } });
const hover = (state, x) => ({ state, url: '/pointer-seams.html', setup: [{ hover: ['#area', { x, y: 50 }] }] });
const motion = (m, state) => m.shots.find((s) => s.state === state && s.theme === 'light' && s.bp === 'sm').motion[0];
const size = (buf) => ({ w: buf.readUInt32BE(16), h: buf.readUInt32BE(20) });

let S;
test.beforeAll(async () => {
  test.setTimeout(300000);
  S = await renderMotion('pointer-seams', [
    film('jump'), film('ease-reduced', '?ease-reduced'), film('lerp-reduced', '?lerp-reduced'),
    hover('hover-left', 20), hover('hover-right', 100), { state: 'rest', url: '/pointer-seams.html' },
  ], { fixtureDir: 'pointer-seams' });
});

test('the run exits 0', () => {
  expect(S.res.code, S.res.stdout + S.res.stderr).toBe(0);
});

test('finding 23: each frame shows the marker arrived on its seam, not held where it started', async () => {
  const m = motion(S.manifest, 'jump');
  expect(m.error).toBeUndefined();
  expect(m.frames).toHaveLength(6);
  const f = await Promise.all(m.frames.map((x) => S.file(x)));
  const same = (a, b) => f[a].equals(f[b]);
  // Six points on the diagonal: outside, two over the left half, two over the right half, outside.
  expect(same(1, 0), 'the marker shows once the pointer is in').toBe(false);
  expect(same(2, 1), 'two points over one seam: the marker has settled there in both').toBe(true);
  expect(same(3, 2), 'the marker stepped to the other seam').toBe(false);
  expect(same(4, 3), 'and settled there').toBe(true);
  expect(same(5, 0), 'the pointer left, the marker hid').toBe(true);
  // The 320ms transition was seen and stepped, and the film says how long it rests.
  expect(m.pointerRest).toEqual({ stepMs: 50, minMs: 150, maxMs: 1000 });
  expect(m.deterministic).toBe(true);
});

test('finding 21: a marker that jumps with the pointer passes reduced motion, and the kept frames show it', async () => {
  const m = motion(S.manifest, 'jump');
  const rm = m.checks['reduced-motion'];
  expect(rm.status, JSON.stringify(rm)).toBe('pass');
  expect(rm.details.normalMovingElements).toBeGreaterThanOrEqual(1);
  // The two reduced frames are the first and last points inside the area: the marker on one seam, then the other.
  const first = await S.file(m.reducedFrames.first);
  const last = await S.file(m.reducedFrames.last);
  expect(first.equals(last)).toBe(false);
  const outside = await S.file(m.frames[0]);
  expect(first.equals(outside)).toBe(false);
  expect(last.equals(outside)).toBe(false);
});

test('finding 21, the other way: a CSS ease that finishes after the pointer stops still fails', () => {
  const rm = motion(S.manifest, 'ease-reduced').checks['reduced-motion'];
  expect(rm.status, JSON.stringify(rm)).toBe('fail');
  const marker = rm.details.violations.filter((v) => v.element.startsWith('div#marker'));
  // The transition (once per seam it travels to) and the travel itself.
  expect([...new Set(marker.map((v) => v.kind))].sort()).toEqual(['animation', 'movement']);
  expect(marker.find((v) => v.kind === 'animation')).toMatchObject({ property: 'left', value: '320ms' });
});

test('finding 21, the other way: a script that keeps easing after the pointer stops still fails, on movement alone', () => {
  const rm = motion(S.manifest, 'lerp-reduced').checks['reduced-motion'];
  expect(rm.status, JSON.stringify(rm)).toBe('fail');
  expect(rm.details.violations.map((v) => v.kind)).toEqual(['movement']);
  expect(rm.details.violations[0].element).toMatch(/^div#marker/);
});

test('finding 20: a hover still is one viewport, with the pointer still there when it is shot', async () => {
  const shot = (state) => S.manifest.shots.find((s) => s.state === state && s.theme === 'light' && s.bp === 'sm');
  const left = await S.file('hover-left.light.sm.png');
  const right = await S.file('hover-right.light.sm.png');
  expect(size(left)).toEqual({ w: 375, h: 800 });
  expect(size(right)).toEqual({ w: 375, h: 800 });
  expect(shot('hover-right').scrollY).toBe(0);
  // The marker is on a different seam in each, so the two pictures differ. A full-page shot made the pointer
  // leave and gave the same picture twice.
  expect(left.equals(right)).toBe(false);
  // The film targets and the rest still share one resting picture and are warned about. The hover stills are not.
  expect((S.manifest.warnings || []).filter((w) => w.includes('hover-'))).toEqual([]);
  // A still with no hover step is the full page, as before.
  expect(size(await S.file('rest.light.sm.png')).h).toBe(1720);
  expect(shot('rest').scrollY).toBeUndefined();
});
