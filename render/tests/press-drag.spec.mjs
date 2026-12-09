// press and drag setup steps, for stills and as a film's trigger (motion-lab findings 26 and 27).
//   26: a state that only a key or a drag reaches can be shot.
//   27: a transition that a key starts can be filmed, and a drag step films the glide after the release.
import { test, expect } from '@playwright/test';
import { validatePlan, PRESS_KEYS } from '../src/plan.mjs';
import { KEYS } from '../src/walk.mjs';
import { renderMotion, cleanupTmp } from './helpers.mjs';

test.describe.configure({ mode: 'serial' });
test.afterAll(cleanupTmp);

const RIGHT = { press: ['#strip', 'ArrowRight'] };
const DRAG = { drag: ['#strip', [-120, 0]] };
const still = (state, setup) => ({ state, url: '/strip.html', ...(setup ? { setup } : {}) });

test('the plan takes press and drag steps, and refuses the wrong shapes', () => {
  const plan = (step, where = 'setup') => ({
    baseUrl: 'http://localhost:3000', slug: 'p',
    targets: [where === 'setup' ? { state: 's', url: '/', setup: [step] } : { state: 's', url: '/', motion: { transitions: [{ name: 't', trigger: [step] }] } }],
  });
  for (const ok of [{ press: 'Tab' }, { press: 'Shift+Tab' }, RIGHT, DRAG, { drag: ['#strip', [0, 2000]] }]) {
    expect(() => validatePlan(plan(ok))).not.toThrow();
    expect(() => validatePlan(plan(ok, 'trigger'))).not.toThrow();
  }
  for (const bad of [{ press: 'F5' }, { press: 'a' }, { press: ['#strip'] }, { press: ['', 'Tab'] }, { press: ['#strip', 'Home'] }]) {
    expect(() => validatePlan(plan(bad))).toThrow(/press needs a key, or \[selector, key\], with the key one of Tab, /);
  }
  for (const bad of [{ drag: '#strip' }, { drag: ['#strip'] }, { drag: ['#strip', [0, 0]] }, { drag: ['#strip', [1.5, 0]] }, { drag: ['#strip', [2001, 0]] }, { drag: ['', [10, 0]] }]) {
    expect(() => validatePlan(plan(bad))).toThrow(/drag needs \[selector, \[dx, dy\]\], whole pixels up to 2000 each, not both 0/);
  }
  expect(() => validatePlan(plan({ tap: '#x' }))).toThrow(/use click, fill, hover, press, drag, scroll or wait/);
  // One list of keys for the plan and for the walker's press tool.
  expect(PRESS_KEYS).toEqual(KEYS);
});

let S;
const png = (state) => S.file(`${state}.light.sm.png`);
const same = async (a, b) => (await png(a)).equals(await png(b));
const film = (name) => S.manifest.shots.find((s) => s.state === 'default' && s.motion).motion.find((m) => m.name === name);

test.beforeAll(async () => {
  test.setTimeout(300000);
  S = await renderMotion('press-drag', [
    {
      ...still('default'),
      motion: {
        shots: [{ theme: 'light', bp: 'sm' }],
        transitions: [{ name: 'key-step', trigger: [RIGHT], windowMs: 400 }, { name: 'drag-snap', trigger: [DRAG], windowMs: 400 }],
      },
    },
    still('focus', [{ press: 'Tab' }]),
    still('second-key', [RIGHT]), still('last-key', [RIGHT, RIGHT]), still('past-key', [RIGHT, RIGHT, RIGHT]),
    still('back-key', [RIGHT, { press: 'ArrowLeft' }]),
    still('second-drag', [DRAG]), still('last-drag', [DRAG, DRAG]),
    // The same drag film on a page that keeps the glide under reduced motion.
    {
      state: 'glide-reduced', url: '/strip.html?glide-reduced',
      motion: { shots: [{ theme: 'light', bp: 'sm' }], transitions: [{ name: 'drag-snap', trigger: [DRAG], windowMs: 400 }] },
    },
  ], { fixtureDir: 'press-drag' });
});

test('the run exits 0 and every shot is ok', () => {
  expect(S.res.code, S.res.stdout + S.res.stderr).toBe(0);
  expect(S.manifest.shots.filter((s) => s.status !== 'ok')).toEqual([]);
});

test('finding 26: Tab shows the focus outline in the still', async () => {
  expect(await same('focus', 'default')).toBe(false);
});

test('finding 26: arrow keys reach the second card, then the last, and stop there', async () => {
  expect(await same('second-key', 'default')).toBe(false);
  expect(await same('last-key', 'second-key')).toBe(false);
  // A third press has nowhere to go: the same picture as two, so "last" really is the far end.
  expect(await same('past-key', 'last-key')).toBe(true);
  // Right then left is the first card again, with the focus a key leaves: the picture Tab alone gives.
  expect(await same('back-key', 'focus')).toBe(true);
});

test('finding 26: a drag reaches the second card, and a second drag the last', async () => {
  expect(await same('second-drag', 'default')).toBe(false);
  expect(await same('last-drag', 'second-drag')).toBe(false);
  expect(await same('last-drag', 'default')).toBe(false);
});

test('finding 27: a key press starts a film, and the glide is in the frames', async () => {
  const m = film('key-step');
  expect(m.error).toBeUndefined();
  expect(m.trigger).toBe('steps');
  expect(m.frames).toHaveLength(6);
  const f = await Promise.all(m.frames.map((x) => S.file(x)));
  expect(f[0].equals(f[5])).toBe(false);
  // Midway the track is between two cards: neither the start nor the end.
  expect(f[2].equals(f[0]) || f[2].equals(f[5])).toBe(false);
  // The 320ms transition is seen by the checks. Reduced motion drops it, so that check passes.
  expect(m.checks['reduced-motion'].status, JSON.stringify(m.checks['reduced-motion'])).toBe('pass');
  expect(m.checks['reduced-motion'].details.normalMovingElements).toBeGreaterThanOrEqual(1);
});

test('finding 27: a drag step films what follows the release', async () => {
  const m = film('drag-snap');
  expect(m.error).toBeUndefined();
  expect(m.frames).toHaveLength(6);
  const f = await Promise.all(m.frames.map((x) => S.file(x)));
  expect(f[0].equals(f[5])).toBe(false);
  expect(f[2].equals(f[0]) || f[2].equals(f[5])).toBe(false);
});

test('reduced motion on a drag step: what follows the hand is not counted, what moves after the release is', () => {
  // The track moves 120px with the hand while pressed, in both pages. The film starts at the release, so that
  // part is never sampled: the page that then jumps to its card passes.
  const ok = film('drag-snap').checks['reduced-motion'];
  expect(ok.status, JSON.stringify(ok)).toBe('pass');
  expect(ok.details.normalMovingElements).toBeGreaterThanOrEqual(1);
  // The page that still glides for 320ms after the release fails, on the transition and on the movement.
  const bad = S.manifest.shots.find((s) => s.state === 'glide-reduced' && s.motion).motion[0].checks['reduced-motion'];
  expect(bad.status, JSON.stringify(bad)).toBe('fail');
  const track = bad.details.violations.filter((v) => v.element.startsWith('div#track'));
  expect([...new Set(track.map((v) => v.kind))].sort()).toEqual(['animation', 'movement']);
  expect(track.find((v) => v.kind === 'animation')).toMatchObject({ property: 'transform', value: '320ms' });
});
