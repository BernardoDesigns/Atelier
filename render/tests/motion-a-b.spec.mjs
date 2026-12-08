// Motion mode, batches motion-a (every fixture with tokens) and motion-b (clean again: no tokens, no primary,
// default shots). One file, because the determinism test compares their frames byte for byte.
import { test, expect } from '@playwright/test';
import { renderMotion, cleanupTmp, fixtures } from './helpers.mjs';
import path from 'node:path';
import { writeFile } from 'node:fs/promises';

test.describe.configure({ mode: 'serial' });
test.afterAll(cleanupTmp);

const TOKENS = path.join(fixtures('motion-tokens'), 'atelier.motion.json');
const LIGHT_SM = [{ theme: 'light', bp: 'sm' }];
const CHECKS = ['tokens', 'reduced-motion', 'layout-shift', 'load-budget'];
const load = (name = 'entrance', extra = {}) => ({ name, trigger: 'load', windowMs: 800, ...extra });
const page = (state, motion) => ({ state, url: `/${state}.html`, motion });
const motionOf = (manifest, state, theme = 'light', bp = 'sm') => manifest.shots.find((s) => s.state === state && s.theme === theme && s.bp === bp).motion;
const checksOf = (manifest, state) => motionOf(manifest, state)[0].checks;

let A;
let B;
test.beforeAll(async () => {
  test.setTimeout(280000);
  const withPrimary = { primary: '#cta', shots: LIGHT_SM, transitions: [load()] };
  A = await renderMotion('motion-a', [
    page('clean', withPrimary),
    page('bad-easing', withPrimary),
    page('bad-duration', withPrimary),
    page('no-reduced', withPrimary),
    page('shift', { ...withPrimary, transitions: [load('entrance', { windowMs: 1000 })] }),
    page('late', withPrimary),
    page('raf', { shots: LIGHT_SM, transitions: [load('tween')] }),
    page('raf-realtime', { shots: LIGHT_SM, transitions: [load('tween')] }),
    page('click', { shots: LIGHT_SM, transitions: [{ name: 'open', trigger: [{ click: '#open' }], windowMs: 600 }] }),
  ], { tokens: TOKENS });
  // Same clean transition, no tokens file, no primary, no `shots` key (so the default light sm + light lg apply).
  // 'clean' here has the same primary as in run A (frames only compare like with like: the primary's usability
  // probe runs in the page, and a capture without it can differ in the last bit of anti-aliasing). 'clean-np'
  // has no primary.
  B = await renderMotion('motion-b', [
    page('clean', { primary: '#cta', transitions: [load()] }),
    { state: 'clean-np', url: '/clean.html', motion: { transitions: [load()] } },
  ]);
});

test('clean fixture: all four checks pass, strip and contact sheet are written, 6 frames', async () => {
  const { res, manifest, exists } = A;
  expect(res.code, res.stdout + res.stderr).toBe(0);
  const [t] = motionOf(manifest, 'clean');
  expect(t.name).toBe('entrance');
  expect(t.trigger).toBe('load');
  expect(t.windowMs).toBe(800);
  expect(t.frameTimes).toEqual([0, 160, 320, 480, 640, 800]);
  expect(t.frames).toHaveLength(6);
  for (const f of [...t.frames, t.contactSheet, t.reducedFrames.first, t.reducedFrames.last]) expect(await exists(f), f).toBe(true);
  expect(t.deterministic).toBe(true);
  // This one has a primary, so a second capture confirmed the load budget and measured the flag.
  expect(t.determinismNote).toContain('confirm the load budget');
  for (const c of CHECKS) expect(t.checks[c].status, `${c}: ${JSON.stringify(t.checks[c])}`).toBe('pass');
  expect(t.checks['load-budget'].details.measuredMs).toBeLessThanOrEqual(600);
  expect(t.checks['reduced-motion'].details.normalMovingElements).toBeGreaterThan(0);
  expect(t.checks['layout-shift'].details.total).toBe(0);
  // The frames really show an arc: the first frame is not the last.
  expect((await A.file(t.frames[0])).equals(await A.file(t.frames[5]))).toBe(false);
});

test('motion summary counts pass, fail and not-checked per check', () => {
  const { motion } = A.manifest;
  expect(motion.transitions).toBe(9);
  for (const c of CHECKS) {
    const n = motion.checks[c];
    expect(n.pass + n.fail + n['not-checked']).toBe(9);
  }
  expect(motion.checks.tokens.fail).toBe(2);
  expect(motion.checks['reduced-motion'].fail).toBeGreaterThanOrEqual(1);
});

test('only the shots the plan lists get a motion list', () => {
  const withMotion = A.manifest.shots.filter((s) => s.motion);
  expect(withMotion).toHaveLength(9);
  expect(withMotion.every((s) => s.theme === 'light' && s.bp === 'sm')).toBe(true);
});

test('off-token easing: tokens fail, the violation names the element and the value', () => {
  const c = checksOf(A.manifest, 'bad-easing').tokens;
  expect(c.status).toBe('fail');
  const v = c.details.violations;
  expect(v).toHaveLength(1);
  expect(v[0]).toMatchObject({ kind: 'easing', element: 'div.card', property: 'rise', value: 'ease-in' });
  // The key is built from the element's path, not its short description, so two like-named elements differ.
  expect(v[0].path).toBe('body>main>div');
  expect(v[0].key).toBe('body>main>div|rise|easing ease-in');
});

test('off-token duration: tokens fail, the violation names the element and the value', () => {
  const c = checksOf(A.manifest, 'bad-duration').tokens;
  expect(c.status).toBe('fail');
  expect(c.details.violations).toHaveLength(1);
  expect(c.details.violations[0]).toMatchObject({ kind: 'duration', element: 'div.card', property: 'rise', value: '333ms' });
});

test('no reduced-motion rule: reduced-motion fails, the moving elements are named', () => {
  const c = checksOf(A.manifest, 'no-reduced')['reduced-motion'];
  expect(c.status).toBe('fail');
  expect(c.details.violations.map((v) => v.element)).toContain('div.card');
  // Both nets see it: the Animation object (transform, 250ms) and the moving boxes.
  expect(c.details.violations).toContainEqual(expect.objectContaining({ kind: 'animation', element: 'div.card', property: 'transform', value: '250ms' }));
  expect(c.details.violations.some((v) => v.kind === 'movement')).toBe(true);
});

test('an entrance that pushes content down as it finishes: layout-shift fails', () => {
  const c = checksOf(A.manifest, 'shift')['layout-shift'];
  expect(c.status).toBe('fail');
  expect(c.details.total).toBeGreaterThan(c.details.ceiling);
  expect(c.details.violations.length).toBeGreaterThan(0);
  expect(c.details.violations[0].property).toBe('layout-shift');
  // The same page is on token, so only the shift check fails.
  expect(checksOf(A.manifest, 'shift').tokens.status).toBe('pass');
});

test('content blocked past the budget: load-budget fails with the measured time', () => {
  const c = checksOf(A.manifest, 'late')['load-budget'];
  expect(c.status).toBe('fail');
  expect(c.details.budgetMs).toBe(600);
  expect(c.details.measuredMs).toBeGreaterThanOrEqual(900);
  expect(c.details.measuredMs).toBeLessThanOrEqual(1100);
  expect(c.reason).toContain(`${c.details.measuredMs}ms`);
});

test('a requestAnimationFrame tween: strip captured, tokens not-checked and lists the JS-driven motion, frames deterministic', async () => {
  const [t] = motionOf(A.manifest, 'raf');
  expect(t.frames).toHaveLength(6);
  expect(t.checks.tokens.status).toBe('not-checked');
  expect(t.checks.tokens.details.unchecked.jsDriven.count).toBeGreaterThan(0);
  expect(t.checks.tokens.details.unchecked.jsDriven.elements).toContain('div#ball');
  expect(t.jsDriven.count).toBeGreaterThan(0);
  expect(t.deterministic).toBe(true);
  expect(t.determinismNote).toContain('second run matched');
  // The ball really moves across the strip, and a reduced-motion run shows the page's own (unchanged) motion.
  expect((await A.file(t.frames[0])).equals(await A.file(t.frames[5]))).toBe(false);
  expect(t.checks['reduced-motion'].status).toBe('fail'); // it moves a box and ignores prefers-reduced-motion
});

test('JS motion that reads real time cannot be repeated: the manifest says deterministic false', () => {
  const [t] = motionOf(A.manifest, 'raf-realtime');
  expect(t.frames).toHaveLength(6);
  expect(t.deterministic).toBe(false);
  expect(t.determinismNote).toContain('best effort');
  expect(t.checks.tokens.status).toBe('not-checked');
});

test('a click-triggered transition captures a strip', async () => {
  const [t] = motionOf(A.manifest, 'click');
  expect(t.trigger).toBe('steps');
  expect(t.frames).toHaveLength(6);
  expect(await A.exists(t.contactSheet)).toBe(true);
  expect((await A.file(t.frames[0])).equals(await A.file(t.frames[5]))).toBe(false);
  expect(t.checks.tokens.status).toBe('pass');
  expect(t.checks['reduced-motion'].status).toBe('pass');
  expect(t.checks['load-budget'].status).toBe('not-checked');
});

test('no tokens file: tokens not-checked, never pass. No primary: load-budget not-checked', () => {
  for (const bp of ['sm', 'lg']) {
    const [t] = motionOf(B.manifest, 'clean-np', 'light', bp);
    expect(t.checks.tokens.status).toBe('not-checked');
    expect(t.checks.tokens.reason).toContain('--motion-tokens');
    expect(t.checks['load-budget'].status).toBe('not-checked');
    // With a primary but no tokens file the default budget (600ms) is used and the check runs.
    expect(motionOf(B.manifest, 'clean', 'light', bp)[0].checks['load-budget'].status).toBe('pass');
    expect(t.checks['load-budget'].reason).toContain('primary');
    // The other checks still run.
    expect(t.checks['reduced-motion'].status).toBe('pass');
    expect(t.checks['layout-shift'].status).toBe('pass');
  }
});

test('default shots are light at sm and light at lg', () => {
  const got = B.manifest.shots.filter((s) => s.motion && s.state === 'clean-np').map((s) => `${s.theme}.${s.bp}`).sort();
  expect(got).toEqual(['light.lg', 'light.sm']);
});

// Evidence only: both PNGs and a diff (red where a pixel differs) go in the test's output folder, which CI uploads.
async function keepDiff(browser, testInfo, name, a, b) {
  for (const [kind, buf] of [['expected', a], ['actual', b]]) await writeFile(testInfo.outputPath(`${kind}-${name}`), buf);
  const page = await browser.newPage();
  const [count, png] = await page.evaluate(async (srcs) => {
    const [[canvas, ctx, x], [, , y]] = await Promise.all(srcs.map(async (s) => {
      const img = Object.assign(new Image(), { src: `data:image/png;base64,${s}` });
      await img.decode();
      const c = Object.assign(document.createElement('canvas'), { width: img.width, height: img.height });
      const g = c.getContext('2d');
      g.drawImage(img, 0, 0);
      return [c, g, g.getImageData(0, 0, c.width, c.height)];
    }));
    let n = 0;
    for (let i = 0; i < x.data.length; i += 4) {
      if ([0, 1, 2, 3].every((k) => x.data[i + k] === y.data[i + k])) x.data[i + 3] = 60;
      else { n++; x.data.set([255, 0, 0, 255], i); }
    }
    ctx.putImageData(x, 0, 0);
    return [n, canvas.toDataURL().split(',')[1]];
  }, [a.toString('base64'), b.toString('base64')]);
  await writeFile(testInfo.outputPath(`diff-${count}px-${name}`), Buffer.from(png, 'base64'));
}

test('determinism: the clean fixture rendered twice gives byte-identical frames and contact sheet', async ({ browser }, testInfo) => {
  const a = motionOf(A.manifest, 'clean')[0];
  const b = motionOf(B.manifest, 'clean')[0];
  expect(b.frames).toEqual(a.frames);
  for (const f of [...a.frames, a.contactSheet, a.reducedFrames.first, a.reducedFrames.last]) {
    const [x, y] = [await A.file(f), await B.file(f)];
    if (!x.equals(y)) await keepDiff(browser, testInfo, f, x, y).catch(() => {});
    expect(x.equals(y), f).toBe(true);
  }
});

test('CLI: check failures are data, the exit code stays 0', () => {
  expect(A.res.code).toBe(0);
  expect(A.manifest.motion.checks.tokens.fail).toBeGreaterThan(0);
});
