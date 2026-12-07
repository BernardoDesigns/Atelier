// Motion mode, batch motion-story: Storybook targets are not filmed yet, and say so.
import { test, expect } from '@playwright/test';
import { renderMotion, cleanupTmp, fixtures } from './helpers.mjs';
import path from 'node:path';

test.afterAll(cleanupTmp);

test('Storybook targets: every motion check is not-checked with the reason, no strip is written', async () => {
  const tokens = path.join(fixtures('motion-tokens'), 'atelier.motion.json');
  const story = { state: 'plain', url: '/iframe.html?id=plain--story&viewMode=story', motion: { shots: [{ theme: 'light', bp: 'sm' }], transitions: [{ name: 'entrance', trigger: 'load', windowMs: 800 }] } };
  const r = await renderMotion('motion-story', [story], { tokens, fixtureDir: 'storybook' });
  expect(r.res.code, r.res.stdout + r.res.stderr).toBe(0);
  const [t] = r.manifest.shots.find((s) => s.state === 'plain' && s.theme === 'light' && s.bp === 'sm').motion;
  expect(t.frames).toEqual([]);
  expect(t.contactSheet).toBe(null);
  for (const c of ['tokens', 'reduced-motion', 'layout-shift', 'load-budget']) {
    expect(t.checks[c].status).toBe('not-checked');
    expect(t.checks[c].reason).toBe('motion mode does not support Storybook targets yet');
  }
  expect(await r.exists('plain.light.sm.motion-entrance.sheet.png')).toBe(false);
  expect(r.manifest.motion.checks.tokens['not-checked']).toBe(1);
});
