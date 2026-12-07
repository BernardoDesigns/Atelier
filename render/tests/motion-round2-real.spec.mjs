// Motion round 2, batch motion-real: a load budget that depends on real time.
import { test, expect } from '@playwright/test';
import { renderMotion, cleanupTmp } from './helpers.mjs';
import { TOKENS, load, motion } from './motion-round2-shared.mjs';

test.afterAll(cleanupTmp);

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
