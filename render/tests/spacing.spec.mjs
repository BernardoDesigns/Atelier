// Spacing you can audit (N6; src/spacing.mjs, src/host.mjs): the host file's scale and widths drive the render.
import { test, expect } from '@playwright/test';
import { mkdir, readFile, writeFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { renderMotion, cleanupTmp, mkTmp } from './helpers.mjs';

test.afterAll(cleanupTmp);
test.setTimeout(60_000); // 8 shots a state: three states come close to the default 30s

const here = path.dirname(fileURLToPath(import.meta.url));
const good = path.resolve(here, '../../guardrails/tests/fixtures/host-check/good-package.md');

// A host repo whose setup file passed the checker: the scale 0, 4, 8, 12, 16, 24, 32 px, from src/theme.ts.
async function hostRepo(edit = (s) => s) {
  const dir = await mkTmp();
  for (const d of ['docs', 'src/ui', 'src/old-forms']) await mkdir(path.join(dir, d), { recursive: true });
  await writeFile(path.join(dir, 'src/theme.ts'), 'export const space = [0, 4, 8, 12, 16, 24, 32];\n');
  await writeFile(path.join(dir, 'docs/atelier-host.md'), edit(await readFile(good, 'utf8')));
  return dir;
}
const render = async (slug, url, { host = true, edit } = {}) => {
  const cwd = await hostRepo(edit);
  return renderMotion(slug, [{ state: 'default', url }], { fixtureDir: 'spacing', host: host ? 'docs/atelier-host.md' : undefined, cwd });
};
const spacing = (m) => (m.warnings || []).filter((w) => /spacing scale|belong together/.test(w));

test('a planted 13px gap and a card padded wider than the gap between cards are both named', async () => {
  const { res, manifest } = await render('planted', '/planted.html');
  expect(res.code, res.stdout + res.stderr).toBe(0); // a warning, not a failure
  expect(manifest.shots).toHaveLength(8);
  for (const s of manifest.shots) {
    expect(s.status).toBe('ok');
    expect(s.spacing.offScale).toEqual([
      { element: 'div.head', property: 'row-gap', value: 13 },
      { element: 'div.head', property: 'column-gap', value: 13 },
    ]);
    expect(s.spacing.proximity.map((p) => `${p.element} ${p.what} ${p.inside} > ${p.outside}`).sort()).toEqual([
      'div#first.card padding 24 > 8',
      'div#second.card padding 24 > 8',
    ]);
  }
  const lines = spacing(manifest);
  expect(lines.find((w) => w.includes('column-gap'))).toContain(
    "default: div.head has column-gap 13px, off the host's spacing scale (0, 4, 8, 12, 16, 24, 32 px) at sm, tablet, md, lg (8 shots, first default.light.sm.png)");
  expect(lines.find((w) => w.includes('div#first.card'))).toContain(
    'default: div#first.card holds 24px of padding inside it, wider than the 8px between it and its neighbour at sm, tablet, md, lg');
  expect(res.stdout).toContain("WARNING default: div.head has row-gap 13px, off the host's spacing scale");
});

test('a page on the scale, with cards closer inside than apart and a joined list, gives no spacing finding', async () => {
  const { res, manifest } = await render('clean', '/clean.html');
  expect(res.code, res.stdout + res.stderr).toBe(0);
  for (const s of manifest.shots) expect(s).not.toHaveProperty('spacing');
  expect(spacing(manifest)).toHaveLength(0);
});

test('the host file sets the widths, says so in the manifest, and with no host file nothing is checked', async () => {
  const { res, manifest } = await render('widths', '/planted.html', {
    edit: (s) => s.replace('- sm = 375px', '- sm = 390px').replace('- lg = 1280px', '- lg = 1440px'),
  });
  expect(res.code, res.stdout + res.stderr).toBe(0);
  expect(manifest.host.widths).toEqual({ sm: 390, tablet: 744, md: 768, lg: 1440 });
  expect(manifest.host.spacing).toEqual({ scale: [0, 4, 8, 12, 16, 24, 32], unit: 'px', source: 'src/theme.ts' });

  const off = await render('no-host', '/planted.html', { host: false });
  expect(off.res.code, off.res.stdout + off.res.stderr).toBe(0);
  expect(off.manifest).not.toHaveProperty('host');
  for (const s of off.manifest.shots) expect(s).not.toHaveProperty('spacing');
  expect(spacing(off.manifest)).toHaveLength(0);
});

test('with a parts prefix, the design system\'s own parts are left out and the host\'s elements are still checked', async () => {
  const all = await render('parts-all', '/parts.html');
  expect(all.res.code, all.res.stdout + all.res.stderr).toBe(0);
  const named = (m) => m.shots[0].spacing.offScale.map((o) => o.element);
  expect(named(all.manifest)).toEqual(expect.arrayContaining(['div.head', 'div.cds--tile-group', 'div#first.cds--tile']));
  expect(all.manifest.shots[0].spacing.proximity.length).toBeGreaterThan(0);
  expect(all.manifest.shots[0].spacing.partsLeftOut).toBe(0);

  const { res, manifest } = await render('parts', '/parts.html', {
    edit: (s) => s.replace('- Scale: 0, 4, 8, 12, 16, 24, 32', '- Scale: 0, 4, 8, 12, 16, 24, 32\n- Parts prefix: cds--'),
  });
  expect(res.code, res.stdout + res.stderr).toBe(0);
  expect(manifest.host.spacing.partsPrefix).toBe('cds--');
  for (const s of manifest.shots) {
    expect(s.spacing.offScale).toEqual([
      { element: 'div.head', property: 'row-gap', value: 13 },
      { element: 'div.head', property: 'column-gap', value: 13 },
    ]);
    expect(s.spacing.proximity).toEqual([]);
    expect(s.spacing.partsLeftOut).toBeGreaterThan(0);
  }
  expect(spacing(manifest).join('\n')).not.toContain('cds--');
});

test('a host file the checker refuses stops the render with the checker\'s words', async () => {
  const { res, manifest } = await render('refused', '/planted.html', { edit: (s) => s.replace('- Unit: px', '- Unit: em') });
  expect(res.code).not.toBe(0);
  expect(res.stderr + res.stdout).toContain('was refused by host-check.py');
  expect(res.stderr + res.stdout).toContain('Spacing scale: Unit is px or rem, not em');
  expect(manifest).toBeNull();
});
