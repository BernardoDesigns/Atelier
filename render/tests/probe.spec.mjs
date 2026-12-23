// The click-through half of the reach check (src/probe.mjs, U47): dead controls, a removal a pointer loses,
// a strip with no way past its edge, and edit mode that drops the frame of the page it edits.
import { test, expect } from '@playwright/test';
import { renderMotion, cleanupTmp } from './helpers.mjs';

test.afterAll(cleanupTmp);

// reach: true adds no flag, so these renders also show the check is on by default.
const render = (slug, targets, reach = true) => renderMotion(slug, targets, { fixtureDir: 'reach', reach });
test.setTimeout(180_000);
const probe = (shot, key) => ((shot.probe || {})[key] || []).map((u) => u.element);
const at = (m, state, theme, bp) => m.shots.find((s) => s.state === state && s.theme === theme && s.bp === bp);

test('a button wired to nothing is named; one that changes the page or sends a write is not, nor is a slider', async () => {
  const { res, manifest } = await render('dead', [{ state: 'default', url: '/dead.html' }]);
  expect(res.code, res.stdout + res.stderr).toBe(0); // a warning, not a failure
  expect(probe(at(manifest, 'default', 'light', 'lg'), 'dead')).toEqual(['button#dead "Duplicate"']);
  // It clicks at the widest width only, in the light theme.
  for (const s of manifest.shots.filter((x) => x.bp !== 'lg' || x.theme !== 'light')) expect(probe(s, 'dead')).toEqual([]);
  const line = manifest.warnings.find((w) => w.includes('does nothing'));
  expect(line).toContain('default: button#dead "Duplicate" at lg: does nothing');
});

test('a covered pick that offers Delete from the keyboard, while a pointer lands in its text and gets none, is named', async () => {
  const { manifest } = await render('pick', [
    { state: 'broken', url: '/pick.html' },
    { state: 'fixed', url: '/pick.html?fixed' },
  ]);
  const lost = at(manifest, 'broken', 'light', 'lg').probe.lost;
  expect(lost).toHaveLength(1);
  expect(lost[0].element).toBe('button.pick "Text"');
  expect(lost[0].why).toContain('a pointer loses Delete');
  expect(probe(at(manifest, 'fixed', 'light', 'lg'), 'lost')).toEqual([]);
});

test('a strip with its scrollbar off and nothing to move it names what is past its edge; a chevron that moves it is a way', async () => {
  const { manifest } = await render('strip', [
    { state: 'hidden', url: '/strip-hidden.html' },
    { state: 'chevron', url: '/strip-chevron.html' },
    { state: 'swipe', url: '/bar-swipe.html' },
  ]);
  // 8 tools of 120px: 375 shows three, so five are past the edge; 1280 shows them all.
  expect(probe(at(manifest, 'hidden', 'light', 'sm'), 'strips')).toEqual(
    ['t4 "List"', 't5 "Quote"', 't6 "Code"', 't7 "Undo"', 't8 "Page"'].map((t) => `button#${t}`));
  expect(probe(at(manifest, 'hidden', 'light', 'lg'), 'strips')).toEqual([]);
  for (const s of manifest.shots.filter((x) => x.state !== 'hidden')) expect(probe(s, 'strips')).toEqual([]);
  expect(manifest.warnings.find((w) => w.includes('button#t8 "Page"'))).toContain('past the edge of div#tools.bar: its scrollbar is turned off');
});

test('edit mode that drops the site bar and footer of the page it edits is named; one that keeps them is quiet', async () => {
  const { manifest } = await render('twin', [
    { state: 'page', url: '/twin-page.html' },
    { state: 'stripped', url: '/twin-edit.html', twin: 'page' },
    { state: 'framed', url: '/twin-edit-framed.html', twin: 'page' },
  ]);
  for (const bp of ['sm', 'md', 'lg']) expect(at(manifest, 'stripped', 'light', bp).frameMissing).toEqual(['Name', 'Work', 'Photography']);
  for (const s of manifest.shots.filter((x) => x.state === 'framed')) expect(s).not.toHaveProperty('frameMissing');
  const line = manifest.warnings.find((w) => w.startsWith('stripped: drops'));
  expect(line).toContain('stripped: drops 3 controls of the page it edits, page, at sm, tablet, md, lg: Name, Work, Photography');
  expect(manifest.warnings.some((w) => w.startsWith('framed:'))).toBe(false);
});

test('a twin that is not a state of the plan is refused', async () => {
  const { res } = await render('twin-bad', [{ state: 'edit', url: '/twin-edit.html', twin: 'nowhere' }]);
  expect(res.code).toBe(2);
  expect(res.stderr).toContain('names twin "nowhere", which is not another state in this plan');
});

test('with --no-reach neither half runs', async () => {
  const { manifest } = await render('off2', [{ state: 'default', url: '/dead.html' }], false);
  for (const s of manifest.shots) expect(s).not.toHaveProperty('probe');
  expect((manifest.warnings || []).filter((w) => w.includes('does nothing'))).toEqual([]);
});
