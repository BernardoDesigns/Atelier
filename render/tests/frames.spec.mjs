// A host that started in Figma (U52; src/frames.mjs): each part is compared with its frame's still.
// The still is made here from clean.html at 2x, as a Figma export would be, so no picture sits in the repo.
import { test, expect, chromium } from '@playwright/test';
import { mkdir, readFile, writeFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { fixtures, renderMotion, cleanupTmp, mkTmp } from './helpers.mjs';

test.afterAll(cleanupTmp);

const here = path.dirname(fileURLToPath(import.meta.url));
const good = path.resolve(here, '../../guardrails/tests/fixtures/host-check/good-package.md');
const FRAME = { name: 'card', node: '12:34', still: 'card.png', width: 320, height: 240, theme: 'light', bp: 'lg' };
const LINES = '- Source of truth: figma AbCdEf123456\n- Frames: docs/figma/frames.json\n';

let still;
test.beforeAll(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage({ deviceScaleFactor: 2 });
  await page.goto(`file://${path.join(fixtures('frames'), 'clean.html')}`);
  still = await page.locator('#card').screenshot();
  await browser.close();
});

async function render(slug, page, { figma = true, frames = [{ name: 'card', selector: '#card' }], limit = 1 } = {}) {
  const cwd = await mkTmp();
  for (const d of ['docs/figma', 'src/ui', 'src/old-forms']) await mkdir(path.join(cwd, d), { recursive: true });
  await writeFile(path.join(cwd, 'src/theme.ts'), 'export const space = [0, 4, 8];\n');
  const host = await readFile(good, 'utf8');
  await writeFile(path.join(cwd, 'docs/atelier-host.md'), figma ? host.replace('- Wrappers:', `${LINES}- Wrappers:`) : host);
  await writeFile(path.join(cwd, 'docs/figma/frames.json'), JSON.stringify({ limit, frames: [FRAME] }));
  await writeFile(path.join(cwd, 'docs/figma/card.png'), still);
  return renderMotion(slug, [{ state: 'default', url: `/${page}.html`, ...(frames ? { frames } : {}) }], { fixtureDir: 'frames', host: 'docs/atelier-host.md', cwd });
}
const drift = (m) => (m.warnings || []).filter((w) => /Figma frame/.test(w));
const compared = (m) => m.shots.flatMap((s) => (s.frames || []).map((f) => ({ shot: `${s.theme}.${s.bp}`, ...f })));

test('a clean build shows no drift, and only the theme and width the frame was drawn for is compared', async () => {
  const { res, manifest } = await render('clean', 'clean');
  expect(res.code, res.stdout + res.stderr).toBe(0);
  expect(compared(manifest)).toEqual([{ shot: 'light.lg', name: 'card', node: '12:34', selector: '#card', limit: 1, drift: 0 }]);
  expect(drift(manifest)).toEqual([]);
  expect(manifest.host.figma).toEqual({ file: 'AbCdEf123456', list: 'docs/figma/frames.json', limit: 1 });
});

for (const [name, page, area] of [['a swapped image', 'swapped', 30], ['a wrong layer order', 'layers', 2]]) {
  test(`${name} is a warning with its place and a picture, never a failure`, async () => {
    const { res, manifest, exists } = await render(page, page);
    expect(res.code, res.stdout + res.stderr).toBe(0);
    const [f] = compared(manifest);
    expect(f.drift).toBeGreaterThan(area);
    expect(await exists(f.picture)).toBe(true);
    expect(drift(manifest)).toHaveLength(1);
    expect(drift(manifest)[0]).toContain('Figma frame card (12:34) in default at light lg: ');
    expect(drift(manifest)[0]).toContain("over the host's 1%");
    expect(res.stdout).toContain('WARNING Figma frame card (12:34)');
    // The layers case moves only the badge's upper half, and the warning says where.
    if (page === 'layers') expect(f.where).toEqual({ x: 16, y: 120, right: 112, bottom: 144 });
  });
}

test('a part of another size says both sizes', async () => {
  const { manifest } = await render('taller', 'taller');
  expect(drift(manifest)[0]).toContain('it is 320 by 280px and the frame is 320 by 240px');
});

test('text that sets a little differently stays under the limit', async () => {
  const { manifest } = await render('type', 'type');
  expect(compared(manifest)[0].drift).toBeLessThanOrEqual(1);
  expect(drift(manifest)).toEqual([]);
});

test('a part that is not on the page, and a render that compares nothing, both say so', async () => {
  const gone = await render('gone', 'clean', { frames: [{ name: 'card', selector: '#nope' }] });
  expect(gone.res.code).toBe(0);
  expect(drift(gone.manifest)[0]).toContain('was not compared: nothing on the page matches #nope');
  const none = await render('none', 'clean', { frames: null });
  expect(drift(none.manifest)[0]).toContain('No Figma frame was compared');
});

test('a host without the line runs no diff, and a plan that names frames there, or an unknown frame, is refused', async () => {
  const { res, manifest } = await render('off', 'swapped', { figma: false, frames: null });
  expect(res.code, res.stdout + res.stderr).toBe(0);
  expect(manifest.host).not.toHaveProperty('figma');
  expect(compared(manifest)).toEqual([]);
  expect(drift(manifest)).toEqual([]);
  const wrong = await render('off-named', 'clean', { figma: false });
  expect(wrong.res.code).toBe(2);
  expect(wrong.res.stderr).toContain('no host file with a "Source of truth: figma" line');
  const typo = await render('typo', 'clean', { frames: [{ name: 'crad', selector: '#card' }] });
  expect(typo.res.code).toBe(2);
  expect(typo.res.stderr).toContain('names frame "crad"');
});
