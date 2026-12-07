import { test, expect } from '@playwright/test';
import { runCli, mkTmp, cleanupTmp, fixtures } from './helpers.mjs';
import { writeFile, readFile, access } from 'node:fs/promises';
import path from 'node:path';
import { validatePlan, validateMotionTokens, loadMotionTokens, normalizeEasing, PlanError } from '../src/plan.mjs';

test.describe.configure({ mode: 'serial' });
test.afterAll(cleanupTmp);

const TOKENS = path.join(fixtures('motion-tokens'), 'atelier.motion.json');
const LIGHT_SM = [{ theme: 'light', bp: 'sm' }];
const CHECKS = ['tokens', 'reduced-motion', 'layout-shift', 'load-budget'];

async function render(slug, targets, { tokens, fixtureDir = 'motion', env } = {}) {
  const dir = await mkTmp();
  const planFile = path.join(dir, `plan-${slug}.json`);
  await writeFile(planFile, JSON.stringify({ baseUrl: 'http://fixture.test', slug, targets }));
  const out = path.join(dir, 'renders');
  const args = ['--plan', planFile, '--out', out, '--fixtures-dir', fixtures(fixtureDir)];
  if (tokens) args.push('--motion-tokens', tokens);
  const res = await runCli(args, { env });
  const read = async (f) => JSON.parse(await readFile(path.join(out, slug, f), 'utf8').catch(() => 'null'));
  return { res, dir, out, manifest: await read('manifest.json'), file: (f) => readFile(path.join(out, slug, f)), exists: (f) => access(path.join(out, slug, f)).then(() => true, () => false) };
}

const load = (name = 'entrance', extra = {}) => ({ name, trigger: 'load', windowMs: 800, ...extra });
const page = (state, motion) => ({ state, url: `/${state}.html`, motion });
const motionOf = (manifest, state, theme = 'light', bp = 'sm') => manifest.shots.find((s) => s.state === state && s.theme === theme && s.bp === bp).motion;
const checksOf = (manifest, state) => motionOf(manifest, state)[0].checks;

let A; // the main run: every fixture with tokens
let B; // clean again: no tokens, no primary, default shots

test.beforeAll(async () => {
  test.setTimeout(280000);
  const withPrimary = { primary: '#cta', shots: LIGHT_SM, transitions: [load()] };
  const noPrimary = { shots: LIGHT_SM, transitions: [load()] };
  A = await render(
    'motion-a',
    [
      page('clean', withPrimary),
      page('bad-easing', withPrimary),
      page('bad-duration', withPrimary),
      page('no-reduced', withPrimary),
      page('shift', { ...withPrimary, transitions: [load('entrance', { windowMs: 1000 })] }),
      page('late', withPrimary),
      page('raf', { shots: LIGHT_SM, transitions: [load('tween')] }),
      page('raf-realtime', { shots: LIGHT_SM, transitions: [load('tween')] }),
      page('click', { shots: LIGHT_SM, transitions: [{ name: 'open', trigger: [{ click: '#open' }], windowMs: 600 }] }),
    ],
    { tokens: TOKENS },
  );
  // Same clean transition, no tokens file, no primary, no `shots` key (so the default light sm + light lg apply).
  // 'clean' here has the same primary as in run A (frames only compare like with like: the primary's usability
  // probe runs in the page, and a capture without it can differ in the last bit of anti-aliasing). 'clean-np'
  // has no primary.
  B = await render('motion-b', [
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

test('determinism: the clean fixture rendered twice gives byte-identical frames and contact sheet', async () => {
  const a = motionOf(A.manifest, 'clean')[0];
  const b = motionOf(B.manifest, 'clean')[0];
  expect(b.frames).toEqual(a.frames);
  for (const f of [...a.frames, a.contactSheet, a.reducedFrames.first, a.reducedFrames.last]) {
    expect((await A.file(f)).equals(await B.file(f)), f).toBe(true);
  }
});

test('a target with no motion key gives the manifest it always did', async () => {
  const dir = await mkTmp();
  const planFile = path.join(dir, 'plan.json');
  await writeFile(planFile, JSON.stringify({ baseUrl: 'http://fixture.test', slug: 'plain', targets: [{ state: 'index', url: '/' }] }));
  const out = path.join(dir, 'renders');
  // A tokens file on its own changes nothing for a plan without motion targets.
  const res = await runCli(['--plan', planFile, '--out', out, '--fixtures-dir', fixtures('ok'), '--motion-tokens', TOKENS]);
  expect(res.code, res.stdout + res.stderr).toBe(0);
  const manifest = JSON.parse(await readFile(path.join(out, 'plain', 'manifest.json'), 'utf8'));
  expect(Object.keys(manifest)).toEqual(['slug', 'baseUrl', 'generatedAt', 'shots', 'axe', 'overflow', 'crossState']);
  expect(manifest.shots).toHaveLength(6);
  for (const s of manifest.shots) expect('motion' in s).toBe(false);
});

test('Storybook targets: every motion check is not-checked with the reason, no strip is written', async () => {
  const story = { state: 'plain', url: '/iframe.html?id=plain--story&viewMode=story', motion: { shots: LIGHT_SM, transitions: [load()] } };
  const r = await render('motion-story', [story], { tokens: TOKENS, fixtureDir: 'storybook' });
  expect(r.res.code, r.res.stdout + r.res.stderr).toBe(0);
  const [t] = motionOf(r.manifest, 'plain');
  expect(t.frames).toEqual([]);
  expect(t.contactSheet).toBe(null);
  for (const c of CHECKS) {
    expect(t.checks[c].status).toBe('not-checked');
    expect(t.checks[c].reason).toBe('motion mode does not support Storybook targets yet');
  }
  expect(await r.exists('plain.light.sm.motion-entrance.sheet.png')).toBe(false);
  expect(r.manifest.motion.checks.tokens['not-checked']).toBe(1);
});

// ---- Validation ----

const target = (motion) => ({ baseUrl: 'http://x.test', slug: 's', targets: [{ state: 'a', url: '/a', motion }] });
const bad = (motion, re) => expect(() => validatePlan(target(motion))).toThrow(re);

test('plan validation: a good motion block gets its defaults', () => {
  const plan = validatePlan(target({ transitions: [{ name: 'in', trigger: 'load' }, { name: 'open', trigger: [{ click: '#o' }, { hover: '#p' }], windowMs: 500, frames: 8 }] }));
  const m = plan.targets[0].motion;
  expect(m.shots).toEqual([{ theme: 'light', bp: 'sm' }, { theme: 'light', bp: 'lg' }]);
  expect(m.transitions[0]).toEqual({ name: 'in', trigger: 'load', windowMs: 1000, frames: 6 });
  expect(m.transitions[1].windowMs).toBe(500);
  expect(m.transitions[1].frames).toBe(8);
  expect('motion' in validatePlan({ baseUrl: 'http://x.test', slug: 's', targets: [{ state: 'a', url: '/a' }] }).targets[0]).toBe(false);
});

test('plan validation: a malformed motion block is a clear PlanError', () => {
  const ok = [{ name: 'in', trigger: 'load' }];
  bad('fast', /motion must be an object/);
  bad({ transitions: ok, extra: 1 }, /unknown key "extra"/);
  bad({}, /transitions must be a non-empty array/);
  bad({ transitions: [] }, /transitions must be a non-empty array/);
  bad({ transitions: ok, primary: '' }, /primary must be a non-empty CSS selector/);
  bad({ transitions: ok, primary: 3 }, /primary must be a non-empty CSS selector/);
  bad({ transitions: ok, shots: [] }, /shots must be a non-empty array/);
  bad({ transitions: ok, shots: [{ theme: 'blue', bp: 'sm' }] }, /theme must be one of light, dark/);
  bad({ transitions: ok, shots: [{ theme: 'light', bp: 'xl' }] }, /bp must be one of sm, md, lg/);
  bad({ transitions: ok, shots: [{ theme: 'light', bp: 'sm' }, { theme: 'light', bp: 'sm' }] }, /repeats light\.sm/);
  bad({ transitions: [{ trigger: 'load' }] }, /name must be letters, digits/);
  bad({ transitions: [{ name: 'a b', trigger: 'load' }] }, /name must be letters, digits/);
  bad({ transitions: [{ name: 'in', trigger: 'load' }, { name: 'IN', trigger: 'load' }] }, /duplicate transition name "IN"/);
  bad({ transitions: [{ name: 'in' }] }, /trigger must be "load" or a non-empty array/);
  bad({ transitions: [{ name: 'in', trigger: 'scroll' }] }, /trigger must be "load"/);
  bad({ transitions: [{ name: 'in', trigger: [] }] }, /trigger must be "load"/);
  bad({ transitions: [{ name: 'in', trigger: [{ click: '' }] }] }, /click needs a selector/);
  bad({ transitions: [{ name: 'in', trigger: [{ wait: 100 }] }] }, /wait is not allowed in a trigger/);
  bad({ transitions: [{ name: 'in', trigger: 'load', windowMs: 50 }] }, /windowMs must be a whole number of milliseconds between 100 and 3000/);
  bad({ transitions: [{ name: 'in', trigger: 'load', windowMs: 3001 }] }, /windowMs must be/);
  bad({ transitions: [{ name: 'in', trigger: 'load', frames: 4 }] }, /frames must be a whole number between 5 and 8/);
  bad({ transitions: [{ name: 'in', trigger: 'load', frames: 9 }] }, /frames must be/);
  bad({ transitions: [{ name: 'in', trigger: 'load', speed: 2 }] }, /unknown key "speed"/);
});

test('tokens validation: a good file gets its defaults and 0 is always allowed', () => {
  const t = validateMotionTokens({ durations: [250, 150], easings: ['ease-out', 'cubic-bezier(.4,0,.2,1)'] });
  expect(t).toEqual({
    durations: [0, 150, 250],
    easings: ['cubic-bezier(0,0,0.58,1)', 'cubic-bezier(0.4,0,0.2,1)'],
    loadBudgetMs: 600,
    layoutShiftMax: 0.05,
  });
});

test('tokens validation: easings compare after normalising keywords and number formatting', () => {
  expect(normalizeEasing('ease-out')).toBe(normalizeEasing('cubic-bezier(0, 0, .58, 1)'));
  expect(normalizeEasing('EASE-IN-OUT')).toBe(normalizeEasing('cubic-bezier(0.42,0,0.58,1.0)'));
  expect(normalizeEasing('cubic-bezier(0.40, 0, 0.2, 1)')).toBe(normalizeEasing('cubic-bezier(.4,0,.2,1)'));
  expect(normalizeEasing('ease-in')).not.toBe(normalizeEasing('ease-out'));
  expect(normalizeEasing('bounce')).toBe(null);
  expect(normalizeEasing('cubic-bezier(2, 0, 0, 1)')).toBe(null);
});

test('tokens validation: a malformed tokens file is a clear PlanError', async () => {
  const e = (json, re) => expect(() => validateMotionTokens(json)).toThrow(re);
  e([], /expected a JSON object/);
  e({ easings: ['ease'] }, /"durations" must be a non-empty array/);
  e({ durations: [], easings: ['ease'] }, /"durations" must be a non-empty array/);
  e({ durations: [-1], easings: ['ease'] }, /"durations" must be a non-empty array/);
  e({ durations: ['150'], easings: ['ease'] }, /"durations" must be a non-empty array/);
  e({ durations: [150] }, /"easings" must be a non-empty array/);
  e({ durations: [150], easings: ['bounce'] }, /"easings" has a value I cannot read: "bounce"/);
  e({ durations: [150], easings: ['ease'], loadBudgetMs: 0 }, /"loadBudgetMs" must be/);
  e({ durations: [150], easings: ['ease'], layoutShiftMax: 2 }, /"layoutShiftMax" must be a number between 0 and 1/);
  e({ durations: [150], easings: ['ease'], colours: [] }, /unknown key "colours"/);

  const dir = await mkTmp();
  await expect(loadMotionTokens(path.join(dir, 'missing.json'))).rejects.toThrow(PlanError);
  await writeFile(path.join(dir, 'broken.json'), '{ nope');
  await expect(loadMotionTokens(path.join(dir, 'broken.json'))).rejects.toThrow(/not valid JSON/);
});

test('CLI: a bad tokens file is a harness error (exit 2, one stderr line), not a check failure', async () => {
  const dir = await mkTmp();
  const tokens = path.join(dir, 'atelier.motion.json');
  await writeFile(tokens, JSON.stringify({ durations: [150], easings: ['bounce'] }));
  const planFile = path.join(dir, 'plan.json');
  await writeFile(planFile, JSON.stringify({ baseUrl: 'http://fixture.test', slug: 'x', targets: [page('clean', { transitions: [load()] })] }));
  const res = await runCli(['--plan', planFile, '--out', path.join(dir, 'renders'), '--fixtures-dir', fixtures('motion'), '--motion-tokens', tokens]);
  expect(res.code).toBe(2);
  expect(res.stderr).toContain('Invalid motion tokens file');
  expect(res.stderr.trim().split('\n')).toHaveLength(1);
  const res2 = await runCli(['--plan', planFile, '--out', path.join(dir, 'renders'), '--fixtures-dir', fixtures('motion'), '--motion-tokens', path.join(dir, 'nope.json')]);
  expect(res2.code).toBe(2);
  expect(res2.stderr).toContain('Cannot read motion tokens file');
});

test('CLI: check failures are data, the exit code stays 0', () => {
  expect(A.res.code).toBe(0);
  expect(A.manifest.motion.checks.tokens.fail).toBeGreaterThan(0);
});
