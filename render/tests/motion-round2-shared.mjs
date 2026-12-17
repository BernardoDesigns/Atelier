// Shared by the motion-round2-* spec files. Each file renders its own CLI batch, so the batches can run on
// different shards (#110). Not a spec file itself.
import { test } from '@playwright/test';
import { writeFile } from 'node:fs/promises';
import path from 'node:path';
import { renderMotion, fixtures } from './helpers.mjs';

export const TOKENS = path.join(fixtures('motion-tokens'), 'atelier.motion.json');
export const LIGHT_SM = [{ theme: 'light', bp: 'sm' }];
export const load = (state, primary) => ({ state, url: `/${state}.html`, motion: { ...(primary ? { primary } : {}), shots: LIGHT_SM, transitions: [{ name: 't', trigger: 'load', windowMs: 800 }] } });
export const motion = (m, state) => m.shots.find((s) => s.state === state && s.theme === 'light' && s.bp === 'sm').motion[0];

// Two frames differ: keep both in the test's output folder, so a CI failure uploads what it compared.
export const same = async (r1, f1, r2, f2) => {
  const [a, b] = [await r1.file(f1), await r2.file(f2)];
  if (a.equals(b)) return true;
  for (const [side, f, buf] of [['a', f1, a], ['b', f2, b]]) await writeFile(test.info().outputPath(`${side}-${f.replace(/[\\/]/g, '_')}`), buf);
  return false;
};

// A run that produced no manifest fails here, with the CLI's own words.
export const batch = async (slug, targets) => {
  const r = await renderMotion(slug, targets, { tokens: TOKENS });
  if (!r.manifest) throw new Error(`${slug}: no manifest (exit ${r.res.code})\n${r.res.stderr.slice(-2000)}`);
  return r;
};
