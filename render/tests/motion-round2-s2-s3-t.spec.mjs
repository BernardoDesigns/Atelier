// Motion round 2, batches motion-s2, motion-s3 and motion-t, kept in one file because tests compare frames
// across them: shadow (s3) and declarative (s2) against motion-t, and reverse against forward inside s3.
// Replayed animations, curtains, stepping details.
import { test, expect } from '@playwright/test';
import { cleanupTmp } from './helpers.mjs';
import { batch, load, motion, same, LIGHT_SM } from './motion-round2-shared.mjs';

test.describe.configure({ mode: 'serial' });
test.afterAll(cleanupTmp);

let S;
let T;
test.beforeAll(async () => {
  test.setTimeout(560000);
  const parts = [
    await batch('motion-s2', [
      { state: 'replay', url: '/replay.html', motion: { shots: LIGHT_SM, transitions: [{ name: 't', trigger: [{ click: '#open' }], windowMs: 800 }] } },
      load('modal', '#cta'),
      load('curtain', '#cta'),
      load('declarative'),
    ]),
    // reverse and forward share a run: their frames are compared byte for byte, which holds only within one browser.
    await batch('motion-s3', [load('reverse'), load('forward'), load('pause-mid'), load('paused-later'), load('multi'), load('shadow')]),
  ];
  S = {
    manifest: { shots: parts.flatMap((p) => p.manifest.shots) },
    file: async (f) => {
      for (const p of parts) if (await p.exists(f)) return p.file(f);
      throw new Error(`no batch of motion-s has ${f}`);
    },
  };
  T = await batch('motion-t', [load('shadow'), load('declarative')]);
});

test('an animation the page made and paused, played by the trigger, is part of the transition: 700ms ease-in fails tokens', () => {
  const c = motion(S.manifest, 'replay').checks.tokens;
  expect(c.status).toBe('fail');
  const v = c.details.violations;
  expect(v).toContainEqual(expect.objectContaining({ kind: 'duration', element: 'div#menu', value: '700ms' }));
  expect(v).toContainEqual(expect.objectContaining({ kind: 'easing', element: 'div#menu', value: 'ease-in' }));
});

test('load-budget measures the last unbroken usable run: usable at load, then covered by a modal, fails', () => {
  const c = motion(S.manifest, 'modal').checks['load-budget'];
  expect(c.status).toBe('fail');
  expect(c.details.firstUsableMs).toBe(0);
  expect(c.details.measuredMs).toBe(null);
  expect(c.details.flipFlops).toBeGreaterThanOrEqual(1);
  expect(c.reason).toContain('then lost again');
});

test('load-budget sees a curtain painted by a pseudo-element (body::after, pointer-events: none)', () => {
  const c = motion(S.manifest, 'curtain').checks['load-budget'];
  expect(c.status).toBe('fail');
  expect(c.details.measuredMs).toBeGreaterThanOrEqual(900);
  expect(c.details.measuredMs).toBeLessThanOrEqual(1050);
});

test('declarative and attachShadow roots are both stepped: frame 0 is the start, the end state is held, runs are identical', async () => {
  for (const state of ['shadow', 'declarative']) {
    const a = motion(S.manifest, state);
    const b = motion(T.manifest, state);
    expect(a.checks.tokens.details.animations, state).toBe(1);
    expect(a.checks['reduced-motion'].details.violations.map((v) => v.element), state).toContain('div.b');
    // The box is see-through on purpose: Chromium draws a solid one differently mid-slide (render/README.md, Frames).
    // 250ms animation: frames at 0 and 160 differ, then from 320 on the end state does not change.
    expect(await same(S, a.frames[0], S, a.frames[2]), `${state} f0 vs f2`).toBe(false);
    expect(await same(S, a.frames[2], S, a.frames[4]), `${state} f2 vs f4`).toBe(true);
    expect(await same(S, a.frames[3], S, a.frames[5]), `${state} f3 vs f5`).toBe(true);
    for (const f of [...a.frames, a.contactSheet]) expect(await same(S, f, T, f), `${state} ${f}`).toBe(true);
  }
});

test('playbackRate is honoured: a reversed animation starts where the forward one ends, and ends where it starts', async () => {
  const rev = motion(S.manifest, 'reverse');
  const fwd = motion(S.manifest, 'forward');
  expect(await same(S, rev.frames[0], S, fwd.frames[5])).toBe(true);
  expect(await same(S, rev.frames[5], S, fwd.frames[0])).toBe(true);
});

test('an animation the page pauses mid-window stops moving (where it was last stepped, up to one sample early)', async () => {
  const t = motion(S.manifest, 'pause-mid');
  // The page pauses at 200ms, the animation lasts 400ms: it moves until the pause and is then held.
  expect(await same(S, t.frames[0], S, t.frames[1])).toBe(false);
  for (const i of [2, 3, 4, 5]) expect(await same(S, t.frames[1], S, t.frames[i]), `f1 vs f${i}`).toBe(true);
});

test('an animation the page keeps paused and starts 300ms in begins stepping then', () => {
  const t = motion(S.manifest, 'paused-later');
  expect(t.pagePaused).toBeUndefined();
  expect(t.checks.tokens.details.animations).toBe(2);
  // The card and the revealed block both move. The card's heading rides along and is carried, not listed.
  expect(t.checks['reduced-motion'].details.normalMovingElements).toBe(2);
});

test('several animation names on one element: the paused one is matched by name, not position', () => {
  const t = motion(S.manifest, 'multi');
  expect(t.pagePaused).toEqual([{ element: 'div.box', property: 'b' }]);
  expect(t.checks.tokens.details.animations).toBe(3);
});
