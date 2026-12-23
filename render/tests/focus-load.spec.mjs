// A focus ring nobody asked for, on page load (failures.md F93).
import { test, expect } from '@playwright/test';
import { renderMotion, cleanupTmp } from './helpers.mjs';

test.afterAll(cleanupTmp);

// renderMotion renders any target list; none of these has motion.
const render = (slug, targets) => renderMotion(slug, targets, { fixtureDir: 'focus-load' });
const ringWarnings = (m) => (m.warnings || []).filter((w) => w.includes('focus ring'));

test('a page that focuses a button as it loads is named on every shot and warned about once', async () => {
  const { res, manifest } = await render('ring', [{ state: 'default', url: '/ring.html' }]);
  expect(res.code, res.stdout + res.stderr).toBe(0); // a warning, not a failure
  expect(manifest.shots).toHaveLength(8);
  for (const s of manifest.shots) expect(s.focusOnLoad).toBe('button#save.primary');
  expect(ringWarnings(manifest)).toHaveLength(1);
  expect(ringWarnings(manifest)[0]).toContain('default loads with a focus ring on button#save.primary');
  expect(ringWarnings(manifest)[0]).toContain('(8 shots, first default.light.sm.png)');
  expect(res.stdout).toContain('WARNING default loads with a focus ring on button#save.primary');
});

test('a button inside a shadow root is found', async () => {
  const { manifest } = await render('shadow', [{ state: 'default', url: '/shadow.html' }]);
  expect(manifest.shots[0].focusOnLoad).toBe('button#inner');
});

test('no focus on load, a layer focused with no ring, and focus a setup step asked for are all quiet', async () => {
  test.setTimeout(60000); // 3 states x 8 shots
  const { res, manifest } = await render('quiet', [
    { state: 'quiet', url: '/quiet.html' },
    { state: 'layer', url: '/layer.html' },
    { state: 'tabbed', url: '/quiet.html', setup: [{ press: 'Tab' }] },
  ]);
  expect(res.code, res.stdout + res.stderr).toBe(0);
  expect(manifest.shots).toHaveLength(24);
  for (const s of manifest.shots) {
    expect(s.status).toBe('ok');
    expect('focusOnLoad' in s).toBe(false);
  }
  expect(ringWarnings(manifest)).toEqual([]);
});

test('a setup step does not hide focus the page took as it loaded', async () => {
  const { manifest } = await render('moved', [{ state: 'clicked', url: '/ring.html', setup: [{ click: '#more' }] }]);
  for (const s of manifest.shots) expect(s.focusOnLoad).toBe('button#save.primary');
});
