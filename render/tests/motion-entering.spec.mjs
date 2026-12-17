// U27, taste T45: what enters eases out. The plant is an ease-in the host's own token list allows.
import { test, expect } from '@playwright/test';
import path from 'node:path';
import { cleanupTmp, fixtures, renderMotion } from './helpers.mjs';
import { easesIn } from '../src/motion.mjs';

test.afterAll(cleanupTmp);

const TOKENS = path.join(fixtures('motion-tokens'), 'with-ease-in.json');
const targets = (cases) => cases.map((state) => ({
  state,
  url: `/index.html?case=${state}`,
  motion: { shots: [{ theme: 'light', bp: 'sm' }], transitions: [{ name: 'card', trigger: 'load', windowMs: 400 }] },
}));
const tokensOf = (r, state) => r.manifest.shots.find((s) => s.state === state && s.theme === 'light' && s.bp === 'sm').motion[0].checks.tokens;

test('an ease-in on an entering element fails, on the fade or the slide beside it, and an exit may ease in', async () => {
  test.setTimeout(240000);
  const r = await renderMotion('entering', targets(['enter-in', 'slide-in', 'enter-out', 'leave-in', 'reversed', 'move-in']), { tokens: TOKENS, fixtureDir: 'motion-entering' });
  expect(r.manifest, r.res.stderr).not.toBe(null);
  for (const [state, property] of [['enter-in', 'rise'], ['slide-in', 'slide']]) {
    const c = tokensOf(r, state);
    expect(c.status, state).toBe('fail');
    expect(c.reason, state).toBe('1 animation(s) ease in on an element that is entering (T45)');
    expect(c.details.violations, state).toEqual([{ key: `#card|${property}|entering ease-in`, kind: 'entering', element: 'div#card', path: '#card', property, value: 'ease-in' }]);
  }
  // A thing that leaves, the same keyframes played backwards, and a move with no fade are not entries.
  for (const state of ['enter-out', 'leave-in', 'reversed', 'move-in']) expect(tokensOf(r, state).status, state).toBe('pass');
});

test('with no tokens file the check stays not-checked, and still names the ease-in', async () => {
  test.setTimeout(120000);
  const r = await renderMotion('entering-bare', targets(['enter-in']), { fixtureDir: 'motion-entering' });
  const c = tokensOf(r, 'enter-in');
  expect(c.status).toBe('not-checked');
  expect(c.reason).toContain('1 animation(s) ease in on an element that is entering (T45)');
});

test('easing in is read from the curve, not from its name', () => {
  for (const e of ['ease-in', 'cubic-bezier(0.42, 0, 1, 1)', 'cubic-bezier(0.55, 0.06, 0.68, 0.19)', 'cubic-bezier(0.6, -0.28, 0.74, 0.05)']) expect(easesIn(e), e).toBe(true);
  for (const e of ['ease', 'ease-out', 'ease-in-out', 'linear', 'cubic-bezier(0.4, 0, 0.2, 1)', 'cubic-bezier(0.77, 0, 0.175, 1)', 'steps(4)', 'nonsense']) expect(easesIn(e), e).toBe(false);
});
