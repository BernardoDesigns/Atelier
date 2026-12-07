// Motion round 2, batch motion-spin: the capture deadline.
import { test, expect } from '@playwright/test';
import { renderMotion, cleanupTmp } from './helpers.mjs';
import { TOKENS, load } from './motion-round2-shared.mjs';

test.afterAll(cleanupTmp);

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
