// Storybook frames, theme: the theme global in the URL, the class and attribute checks, and malformed
// parameters.harness.theme. Capture, hover and animation are in storybook-frame-capture.
import { test, expect } from '@playwright/test';
import { cleanupTmp } from './helpers.mjs';
import { storyUrl } from '../src/run.mjs';
import { render, story } from './storybook-frame-shared.mjs';

test.afterAll(cleanupTmp);

test('storyUrl sets the theme global, keeps other globals, replaces a theme already in the URL', () => {
  const base = 'http://x.test';
  const g = (u) => new URL(u).searchParams.get('globals');
  expect(g(storyUrl('/iframe.html?id=a--b&viewMode=story', base, 'dark'))).toBe('theme:dark');
  expect(g(storyUrl('/iframe.html?id=a--b&viewMode=story', base, 'light'))).toBe('theme:light');
  expect(g(storyUrl('/iframe.html?id=a--b&globals=locale:fr;theme:dark', base, 'light'))).toBe('locale:fr;theme:light');
  expect(new URL(storyUrl('/iframe.html?id=a--b&viewMode=story', base, 'dark')).searchParams.get('id')).toBe('a--b');
});

test('theme comes from the URL global: dark and light shots of a class-stripping frame are ok', async () => {
  const { res, manifest } = await render('theme', [story('plain', 'plain--story')]);
  expect(res.code, res.stdout + res.stderr).toBe(0);
  expect(manifest.shots.length).toBe(6);
  expect(manifest.shots.every((s) => s.status === 'ok'), JSON.stringify(manifest.shots)).toBe(true);
});

test('a story whose own globals override the theme fails the mismatching shots, loudly', async () => {
  const { res, manifest } = await render('override', [story('forced', 'forced-override--story')]);
  expect(res.code, res.stdout + res.stderr).toBe(0);
  const dark = manifest.shots.filter((s) => s.theme === 'dark');
  const light = manifest.shots.filter((s) => s.theme === 'light');
  expect(dark.length).toBe(3);
  for (const s of dark) {
    expect(s.status).toBe('error');
    expect(s.error).toMatch(/Theme mismatch: requested dark/);
  }
  expect(light.every((s) => s.status === 'ok')).toBe(true);
});

test('parameters.harness.theme attribute form passes on a host that only sets the attribute, never a dark class', async () => {
  const { res, manifest } = await render('mantine', [story('m', 'mantine--story')]);
  expect(res.code, res.stdout + res.stderr).toBe(0);
  expect(manifest.shots.length).toBe(6);
  expect(manifest.shots.every((s) => s.status === 'ok'), JSON.stringify(manifest.shots)).toBe(true);
});

test('attribute form fails with a message naming the attribute and the value found', async () => {
  const { manifest } = await render('mantinewrong', [story('w', 'mantinewrong--story')]);
  const dark = manifest.shots.filter((s) => s.theme === 'dark');
  expect(dark.length).toBe(3);
  for (const s of dark) {
    expect(s.status).toBe('error');
    expect(s.error).toMatch(/Theme mismatch: requested dark but <html> data-mantine-color-scheme is "light", expected "dark"/);
  }
  expect(manifest.shots.filter((s) => s.theme === 'light').every((s) => s.status === 'ok')).toBe(true);
});

test('attribute form maps theme names with values; a custom class name works', async () => {
  const { manifest } = await render('themeother', [story('n', 'nightday--story'), story('c', 'modeclass--story')]);
  expect(manifest.shots.length).toBe(12);
  expect(manifest.shots.every((s) => s.status === 'ok'), JSON.stringify(manifest.shots)).toBe(true);
});

test('attribute form also fails a light shot when the attribute still says dark', async () => {
  const { manifest } = await render('mantinedarkstuck', [story('s', 'mantinedarkstuck--story')]);
  const light = manifest.shots.filter((s) => s.theme === 'light');
  expect(light.length).toBe(3);
  for (const s of light) {
    expect(s.status).toBe('error');
    expect(s.error).toMatch(/requested light but <html> data-mantine-color-scheme is "dark", expected "light"/);
  }
  expect(manifest.shots.filter((s) => s.theme === 'dark').every((s) => s.status === 'ok')).toBe(true);
});

test('the default class check names the class it looked for', async () => {
  const { manifest } = await render('override2', [story('forced', 'forced-override--story')]);
  const dark = manifest.shots.filter((s) => s.theme === 'dark');
  for (const s of dark) expect(s.error).toMatch(/requested dark but <html> has no "dark" class.*set parameters\.harness\.theme/);
});

for (const id of ['badstring', 'badboth', 'badnone', 'badnonstr', 'badvalues', 'badpadded', 'badclassws', 'badunknown', 'badclassvalues', 'badsamevalues']) {
  test(`a malformed parameters.harness.theme (${id}) marks the shot error, naming the parameter`, async () => {
    const { manifest } = await render(id, [story('b', `${id}--story`)]);
    expect(manifest.shots.length, id).toBe(6);
    for (const s of manifest.shots) {
      expect(s.status, id).toBe('error');
      expect(s.error, id).toMatch(/^parameters\.harness\.theme is malformed: /);
      expect(s.error, id).not.toContain('\n');
    }
  });
}

test('attribute "data-theme" is rejected (case-insensitive) because the harness writes it itself', async () => {
  const { manifest } = await render('baddatatheme', [story('d', 'baddatatheme--story')]);
  expect(manifest.shots.length).toBe(6);
  for (const s of manifest.shots) {
    expect(s.status).toBe('error');
    expect(s.error).toMatch(/^parameters\.harness\.theme is malformed: the harness sets data-theme itself/);
  }
});
