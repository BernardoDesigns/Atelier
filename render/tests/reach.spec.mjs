// Controls that are drawn but cannot be reached (conventions.md C98, the render half; src/reach.mjs).
import { test, expect } from '@playwright/test';
import { renderMotion, cleanupTmp } from './helpers.mjs';

test.afterAll(cleanupTmp);
test.setTimeout(120_000);

// renderMotion renders any target list; none of these has motion.
// The check is on by default (U47), so only the first case turns it off, with --no-reach.
const render = (slug, targets, reach = true) => renderMotion(slug, targets, { fixtureDir: 'reach', reach });
const reach = (m) => (m.warnings || []).filter((w) => w.includes('cannot be reached'));
const named = (shot) => (shot.unreachable || []).map((u) => `${u.element}: ${u.why}`);

test('with --no-reach the check does not run: no unreachable key, no reach warning', async () => {
  const { res, manifest } = await render('off', [{ state: 'default', url: '/covered.html' }], false);
  expect(res.code, res.stdout + res.stderr).toBe(0);
  expect(manifest.shots).toHaveLength(8);
  for (const s of manifest.shots) expect(s).not.toHaveProperty('unreachable');
  expect(reach(manifest)).toHaveLength(0);
  expect(res.stdout).not.toContain('cannot be reached');
});

test('a button under a see-through sheet is named, and one with a badge on its corner is not', async () => {
  const { res, manifest } = await render('covered', [{ state: 'default', url: '/covered.html' }]);
  expect(res.code, res.stdout + res.stderr).toBe(0); // a warning, not a failure
  expect(manifest.shots).toHaveLength(8);
  for (const s of manifest.shots) {
    expect(s.status).toBe('ok');
    expect(named(s)).toEqual(['button#save: covered by div.sheet']);
  }
  expect(reach(manifest)).toHaveLength(1);
  expect(reach(manifest)[0]).toContain('default: button#save is drawn but cannot be reached at sm, tablet, md, lg: covered by div.sheet');
  expect(reach(manifest)[0]).toContain('(8 shots, first default.light.sm.png)');
  expect(res.stdout).toContain('WARNING default: button#save is drawn but cannot be reached');
});

test('no size and off screen are named, and a skip link that shows itself on focus is not', async () => {
  const { res, manifest } = await render('lost', [{ state: 'default', url: '/lost.html' }]);
  expect(res.code, res.stdout + res.stderr).toBe(0);
  for (const s of manifest.shots) {
    expect(named(s).sort()).toEqual([
      'a#ghost: no size',
      'a#parked: off screen',
      'button#above: off screen',
      'button#flat: no size',
    ]);
  }
  expect(reach(manifest)).toHaveLength(4);
});

test('a bar that hides what does not fit loses tools on a phone only, and says at which widths', async () => {
  const { res, manifest } = await render('bar', [{ state: 'default', url: '/bar.html' }]);
  expect(res.code, res.stdout + res.stderr).toBe(0);
  const at = (bp) => manifest.shots.filter((s) => s.bp === bp);
  // 8 tools of 120px: 375 shows three and a sliver of the fourth, 768 shows six and part of the seventh.
  for (const s of at('sm')) expect(named(s)).toEqual(['t5', 't6', 't7', 't8'].map((id) => `button#${id}: cut off by div#tools.bar`));
  for (const s of at('md')) expect(named(s)).toEqual(['button#t8: cut off by div#tools.bar']);
  for (const s of at('lg')) expect('unreachable' in s).toBe(false);
  const last = reach(manifest).find((w) => w.includes('button#t8'));
  expect(last).toContain('cannot be reached at sm, tablet, md: cut off by div#tools.bar (6 shots');
  expect(reach(manifest).find((w) => w.includes('button#t5'))).toContain('cannot be reached at sm: cut off');
});

test('the same bar reached by swipe, hidden and disabled controls, a labelled checkbox and a control below the fold are all quiet', async () => {
  const { res, manifest } = await render('quiet', [
    { state: 'swipe', url: '/bar-swipe.html' },
    { state: 'quiet', url: '/quiet.html' },
  ]);
  expect(res.code, res.stdout + res.stderr).toBe(0);
  expect(manifest.shots).toHaveLength(16);
  for (const s of manifest.shots) {
    expect(s.status).toBe('ok');
    expect('unreachable' in s).toBe(false);
  }
  expect(reach(manifest)).toEqual([]);
});

test('with a modal dialog open, only the controls in the dialog are tried', async () => {
  const { manifest } = await render('dialog', [{ state: 'confirm', url: '/dialog.html' }]);
  for (const s of manifest.shots) {
    expect(s.status).toBe('ok');
    expect('unreachable' in s).toBe(false);
  }
});
