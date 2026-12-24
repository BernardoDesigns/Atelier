// A part that only shows past the widest shot gets one more, so somebody looks at it (F134; src/wide.mjs).
import { test, expect } from '@playwright/test';
import { wideScript } from '../src/wide.mjs';
import { renderMotion, cleanupTmp } from './helpers.mjs';

test.afterAll(cleanupTmp);

test('a state that changes past 1280 gets one wide shot per theme, and one with only more room does not', async () => {
  const { res, manifest, file } = await renderMotion('wide', [
    { state: 'css', url: '/css.html' },
    { state: 'script', url: '/script.html' },
    { state: 'room', url: '/room.html' },
  ], { fixtureDir: 'wide' });
  expect(res.code, res.stdout + res.stderr).toBe(0);
  const wide = manifest.shots.filter((s) => s.bp === 'wide');
  expect(wide.map((s) => `${s.state} ${s.theme} ${s.status}`).sort())
    .toEqual(['css dark ok', 'css light ok', 'script dark ok', 'script light ok']);
  expect(manifest.shots).toHaveLength(3 * 8 + 4);
  // As wide as the furthest change asks for, so the 1500px one shows too.
  expect((await file('css.light.wide.png')).readUInt32BE(16)).toBe(1500);
});

test('a change just past 1280 is shot at 1440, a common laptop', async () => {
  const { res, manifest, file } = await renderMotion('wide-least', [{ state: 'script', url: '/script.html' }], { fixtureDir: 'wide' });
  expect(res.code, res.stdout + res.stderr).toBe(0);
  expect(manifest.shots.filter((s) => s.bp === 'wide')).toHaveLength(2);
  expect((await file('script.light.wide.png')).readUInt32BE(16)).toBe(1440);
});

// The ways a page can say it changes past 1280, and the ones that are left alone.
const css = {
  'shown from a width': ['@media (min-width: 1400px) { .r { display: block } }', [1400]],
  'hidden below one': ['@media (max-width: 1399px) { .r { display: none } }', [1400]],
  'hidden below one, as Tailwind 4 writes it': ['@media (width < 96rem) { .r { display: none } }', [1536]],
  'just past a width': ['@media (width > 1400px) { .r { opacity: 1 } }', [1401]],
  'read the other way round': ['@media (1400px <= width) { .r { display: block } }', [1400]],
  'nested in its rule': ['.r { @media (width >= 1400px) { display: block } }', [1400]],
  'nested under a parent': ['main { & .r { @media (width >= 1400px) { display: block } } }', [1400]],
  'slid in from the side': ['.r { left: -300px } @media (min-width: 1400px) { .r { left: 0 } }', [1400]],
  'a whole sheet': ['.r { display: block }', [1400], '(min-width: 1400px)'],
  'at the widest shot itself': ['@media (width < 1280px) { .r { display: none } }', []],
  'nothing on this page': ['@media (min-width: 1400px) { .gone { display: block } }', []],
  'only more room': ['@media (min-width: 1400px) { .r { width: 400px; padding: 40px } }', []],
  'past what anybody shoots': ['@media (min-width: 2400px) { .r { display: block } }', []],
};
test('every way a page says it changes further out is read, and more room is not', async ({ page }) => {
  for (const [name, [rules, want, media]] of Object.entries(css)) {
    await page.setContent(`<style${media ? ` media="${media}"` : ''}>${rules}</style><main><p class="r">x</p></main>`);
    expect(await page.evaluate(wideScript(1280)), name).toEqual(want);
  }
});
