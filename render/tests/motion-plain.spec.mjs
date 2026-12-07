// Motion mode, batch plain: a plan with no motion target is untouched by a tokens file.
import { test, expect } from '@playwright/test';
import { runCli, mkTmp, cleanupTmp, fixtures } from './helpers.mjs';
import { writeFile, readFile } from 'node:fs/promises';
import path from 'node:path';

test.afterAll(cleanupTmp);

test('a target with no motion key gives the manifest it always did', async () => {
  const dir = await mkTmp();
  const planFile = path.join(dir, 'plan.json');
  await writeFile(planFile, JSON.stringify({ baseUrl: 'http://fixture.test', slug: 'plain', targets: [{ state: 'index', url: '/' }] }));
  const out = path.join(dir, 'renders');
  // A tokens file on its own changes nothing for a plan without motion targets.
  const tokens = path.join(fixtures('motion-tokens'), 'atelier.motion.json');
  const res = await runCli(['--plan', planFile, '--out', out, '--fixtures-dir', fixtures('ok'), '--motion-tokens', tokens]);
  expect(res.code, res.stdout + res.stderr).toBe(0);
  const manifest = JSON.parse(await readFile(path.join(out, 'plain', 'manifest.json'), 'utf8'));
  expect(Object.keys(manifest)).toEqual(['slug', 'baseUrl', 'generatedAt', 'shots', 'axe', 'overflow', 'crossState']);
  expect(manifest.shots).toHaveLength(6);
  for (const s of manifest.shots) expect('motion' in s).toBe(false);
});
