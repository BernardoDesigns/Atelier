// Motion mode, second review round: pass is decided from Animation objects and per-property coverage, not only
// from what the sampler saw. Replayed animations, curtains, stepping details, deadlines.
import { test, expect } from '@playwright/test';
import { renderMotion, cleanupTmp, fixtures } from './helpers.mjs';
import path from 'node:path';
import { writeFile } from 'node:fs/promises';

test.describe.configure({ mode: 'serial' });
test.afterAll(cleanupTmp);

const TOKENS = path.join(fixtures('motion-tokens'), 'atelier.motion.json');
const LIGHT_SM = [{ theme: 'light', bp: 'sm' }];
const load = (state, primary) => ({ state, url: `/${state}.html`, motion: { ...(primary ? { primary } : {}), shots: LIGHT_SM, transitions: [{ name: 't', trigger: 'load', windowMs: 800 }] } });
const motion = (m, state) => m.shots.find((s) => s.state === state && s.theme === 'light' && s.bp === 'sm').motion[0];
// Two frames differ: keep both in the test's output folder, so a CI failure uploads what it compared.
const same = async (r1, f1, r2, f2) => {
  const [a, b] = [await r1.file(f1), await r2.file(f2)];
  if (a.equals(b)) return true;
  for (const [f, buf] of [[f1, a], [f2, b]]) await writeFile(test.info().outputPath(f.replace(/[\\/]/g, '_')), buf);
  return false;
};

let S;
let T;
let U;
// One CLI run has a 120s limit in the helper, so the batches stay small enough to fit it on a slow CI runner
// too (15 states in one run did not). A run that produced no manifest fails here, with the CLI's own words.
const batch = async (slug, targets) => {
  const r = await renderMotion(slug, targets, { tokens: TOKENS });
  if (!r.manifest) throw new Error(`${slug}: no manifest (exit ${r.res.code})\n${r.res.stderr.slice(-2000)}`);
  return r;
};
test.beforeAll(async () => {
  test.setTimeout(560000);
  const parts = [
    await batch('motion-s1', [load('hero-mixed'), load('translate-pseudo'), load('left-pseudo'), load('shimmer'), load('translate-only')]),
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
  // Their own batch: each of these takes a second capture.
  U = await batch('motion-u', [load('media'), load('script-clip'), load('snap-clip'), load('script-fade'), load('bob')]);
});

test('an Animation on one property does not hide a script writing another on the same element', () => {
  const t = motion(S.manifest, 'hero-mixed');
  expect(t.checks.tokens.status).toBe('pass');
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

test('a page that stalls the browser in real time ends at the capture deadline, as a failed transition', async () => {
  test.setTimeout(120000);
  const r = await renderMotion('motion-spin', [load('spin')], { tokens: TOKENS, env: { ATELIER_RENDER_MOTION_CAPTURE_TIMEOUT_MS: '5000' } });
  expect(r.res.code, r.res.stdout + r.res.stderr).toBe(0);
  const shot = r.manifest.shots.find((s) => s.state === 'spin' && s.theme === 'light' && s.bp === 'sm');
  expect(shot.status).toBe('ok');
  const [t] = shot.motion;
  expect(t.error).toMatch(/^transition failed: capture exceeded the 5000ms deadline/);
  expect(t.deterministic).toBe(null);
  for (const c of ['tokens', 'reduced-motion', 'layout-shift', 'load-budget']) expect(t.checks[c].status).toBe('not-checked');
});

test('a load-budget result that depends on real time is not-checked, never pass', async () => {
  test.setTimeout(300000);
  // The page enables its button after a random 0.1 to 2.5 real seconds. Two runs agreeing by chance is
  // possible, so up to three attempts: what is asserted is that a disagreement is never reported as a result.
  let seen = null;
  for (let i = 0; i < 3 && !seen; i++) {
    const r = await renderMotion('motion-real', [load('late-real', '#cta')], { tokens: TOKENS });
    const t = motion(r.manifest, 'late-real');
    if (t.checks['load-budget'].status === 'not-checked') seen = t;
  }
  expect(seen, 'three runs in a row gave the same measured time').not.toBe(null);
  expect(seen.checks['load-budget'].reason).toContain("depends on real time, not on the page's clock");
  expect(seen.deterministic).toBe(false);
});
