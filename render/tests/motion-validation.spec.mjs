// Motion mode: plan and tokens validation, and a bad tokens file at the CLI. No render batch.
import { test, expect } from '@playwright/test';
import { runCli, mkTmp, cleanupTmp, fixtures } from './helpers.mjs';
import { writeFile } from 'node:fs/promises';
import path from 'node:path';
import { validatePlan, validateMotionTokens, loadMotionTokens, normalizeEasing, PlanError } from '../src/plan.mjs';

test.afterAll(cleanupTmp);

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
  bad({ transitions: ok, shots: [{ theme: 'light', bp: 'xl' }] }, /bp must be one of sm, tablet, md, lg/);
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
  await writeFile(planFile, JSON.stringify({ baseUrl: 'http://fixture.test', slug: 'x', targets: [{ state: 'clean', url: '/clean.html', motion: { transitions: [{ name: 'entrance', trigger: 'load', windowMs: 800 }] } }] }));
  const res = await runCli(['--plan', planFile, '--out', path.join(dir, 'renders'), '--fixtures-dir', fixtures('motion'), '--motion-tokens', tokens]);
  expect(res.code).toBe(2);
  expect(res.stderr).toContain('Invalid motion tokens file');
  expect(res.stderr.trim().split('\n')).toHaveLength(1);
  const res2 = await runCli(['--plan', planFile, '--out', path.join(dir, 'renders'), '--fixtures-dir', fixtures('motion'), '--motion-tokens', path.join(dir, 'nope.json')]);
  expect(res2.code).toBe(2);
  expect(res2.stderr).toContain('Cannot read motion tokens file');
});
