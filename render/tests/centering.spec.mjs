// The upright tablet and the room beside each main part (C106; src/centering.mjs, plan.mjs TABLET).
import { test, expect } from '@playwright/test';
import { renderMotion, cleanupTmp } from './helpers.mjs';

test.afterAll(cleanupTmp);

const render = (slug, targets) => renderMotion(slug, targets, { fixtureDir: 'centering' });
const lines = (m) => (m.warnings || []).filter((w) => / (is|are) off center at /.test(w));

test('a button parked at 63%, a shape hidden from screen readers and text off center only between two breakpoints are named, and nothing fails', async () => {
  const { res, manifest, file } = await render('off', [{ state: 'default', url: '/off.html' }]);
  expect(res.code, res.stdout + res.stderr).toBe(0);
  const found = Object.fromEntries(manifest.shots.filter((s) => s.theme === 'light').map((s) => [s.bp, (s.offCenter || []).map((o) => o.element)]));
  // The text is wrong at 744 alone: 375 and 768 look fine, which is why the tablet has a shot of its own.
  // 1280 has the same button and is left alone, since off center is a choice there.
  expect(found).toEqual({ sm: ['div.ring'], tablet: ['div.text', 'button.dot', 'div.ring'], md: ['button.dot', 'div.ring'], lg: [] });
  expect(lines(manifest)).toHaveLength(6);
  const line = (part, bp) => lines(manifest).find((w) => w.includes(`${part} is off center at ${bp}`)) || '';
  expect(line('div.text', 'tablet')).toContain('default: div.text is off center at tablet, with 53px of room on the left and 166px on the right (2 shots, first default.light.tablet.png)');
  expect(line('div.ring', 'sm')).toContain('default.light.sm.png');
  expect(res.stdout).toContain('WARNING default: div.text is off center');
  const png = await file('default.light.tablet.png');
  expect([png.readUInt32BE(16), png.readUInt32BE(20)]).toEqual([744, 1133]);
});

test('parts that are centered, flush with an edge, in a row or in a corner give no line', async () => {
  const { res, manifest } = await render('even', [{ state: 'default', url: '/even.html' }]);
  expect(res.code, res.stdout + res.stderr).toBe(0);
  expect(manifest.shots).toHaveLength(8);
  expect(lines(manifest)).toEqual([]);
});
