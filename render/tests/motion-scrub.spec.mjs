// Motion mode, scrub: scroll-linked motion filmed at scroll positions through a section, not over time.
import { test, expect } from '@playwright/test';
import { renderMotion, cleanupTmp, fixtures } from './helpers.mjs';
import { validatePlan, scrubPositions, PlanError, BREAKPOINTS } from '../src/plan.mjs';
import { installFixtureRoutes } from '../src/run.mjs';
import path from 'node:path';

test.describe.configure({ mode: 'serial' });
test.afterAll(cleanupTmp);

const TOKENS = path.join(fixtures('motion-tokens'), 'atelier.motion.json');
const LIGHT_SM = [{ theme: 'light', bp: 'sm' }];
const scrub = (state, section, { url = `/${state}.html`, range, frames } = {}) => ({
  state, url,
  motion: { shots: LIGHT_SM, transitions: [{ name: 's', trigger: { scrub: section, ...(range ? { range } : {}) }, ...(frames ? { frames } : {}) }] },
});
const motion = (m, state) => m.shots.find((s) => s.state === state && s.theme === 'light' && s.bp === 'sm').motion[0];

let S;
test.beforeAll(async () => {
  test.setTimeout(300000);
  S = await renderMotion('motion-scrub', [
    scrub('scrub-css', '#work'),
    scrub('scrub-ignored', '#work'),
    scrub('scrub-js', '#story', { range: 'contain' }),
    scrub('scrub-js-ignored', '#story', { url: '/scrub-js.html?ignore-reduced', range: 'contain', frames: 6 }),
    scrub('scrub-js-cover', '#story', { url: '/scrub-js.html' }),
    scrub('scrub-missing', '#nope', { url: '/scrub-css.html' }),
    scrub('gap', '#story', { url: '/scrub-reduced-gap.html', range: 'contain' }),
    scrub('gap-late', '#story', { url: '/scrub-reduced-gap.html?late', range: 'contain' }),
    scrub('gap-never', '#story', { url: '/scrub-reduced-gap.html?never', range: 'contain' }),
  ], { tokens: TOKENS });
});

test('the run exits 0', () => {
  expect(S.res.code, S.res.stdout + S.res.stderr).toBe(0);
});

test('plan: a scrub takes frames as positions, refuses windowMs and an unknown range', () => {
  const plan = (tr) => ({ baseUrl: 'http://x.test', slug: 's', targets: [{ state: 'a', url: '/', motion: { transitions: [{ name: 's', ...tr }] } }] });
  const t = validatePlan(plan({ trigger: { scrub: '#work' } })).targets[0].motion.transitions[0];
  expect(t).toEqual({ name: 's', trigger: { scrub: '#work', range: 'cover' }, frames: 5 });
  expect(scrubPositions(t.frames)).toEqual([0, 25, 50, 75, 100]);
  expect(scrubPositions(6)).toEqual([0, 20, 40, 60, 80, 100]);
  // A normalised plan validates again unchanged (run() re-validates what the CLI loaded).
  expect(validatePlan(validatePlan(plan({ trigger: { scrub: '#w', range: 'contain' } })))).toBeTruthy();
  expect(() => validatePlan(plan({ trigger: { scrub: '#w' }, windowMs: 500 }))).toThrow(/windowMs does not apply to a scrub/);
  expect(() => validatePlan(plan({ trigger: { scrub: '#w', range: 'sticky' } }))).toThrow(/range must be "cover" or "contain"/);
  expect(() => validatePlan(plan({ trigger: { scrub: '' } }))).toThrow(PlanError);
  expect(() => validatePlan(plan({ trigger: { scrub: '#w', by: 1 } }))).toThrow(/unknown key "by"/);
});

test('a CSS view() timeline is freed from the hold and filmed at 0, 25, 50, 75 and 100 percent', async () => {
  const t = motion(S.manifest, 'scrub-css');
  expect(t.error).toBeUndefined();
  expect(t.trigger).toBe('scrub');
  expect(t).toMatchObject({ section: '#work', range: 'cover', positions: [0, 25, 50, 75, 100] });
  expect(t.frames).toHaveLength(5);
  expect(t.contactSheet).toBe('scrub-css.light.sm.motion-s.sheet.png');
  // Scroll positions climb: the strip walks through the section.
  for (let i = 1; i < t.scrollY.length; i++) expect(t.scrollY[i]).toBeGreaterThan(t.scrollY[i - 1]);
  // The frames inside the section differ, so the animation tracked the scroll instead of sitting on its held
  // first frame. At 0% and 100% of the full pass the section is just off screen, so those two show the same page.
  const bufs = (await Promise.all(t.frames.map((f) => S.file(f)))).map((b) => b.toString('base64'));
  expect(new Set(bufs.slice(1, 4)).size).toBe(3);
  expect(bufs[0]).toBe(bufs[4]);
  // It moved, the fixed header and the plain scrolling did not count as movement, and reduced motion stops it.
  const rm = t.checks['reduced-motion'];
  expect(rm.status, JSON.stringify(rm)).toBe('pass');
  expect(rm.details.normalMovingElements).toBe(1);
  expect(rm.details.unchecked?.scrollDriven).toBeUndefined();
  // Tokens: the easing is checked, the 1s duration is not (scroll is not time). So it is never a pass: the
  // status is not-checked, and the reason counts what was compared (finding 13).
  expect(t.checks.tokens.status).toBe('not-checked');
  expect(t.checks.tokens.reason).toBe('0 of 1 animation(s) checked in full (duration and easing) and on token; 1 scroll-driven: easing on token, duration not applicable');
  expect(t.checks.tokens.details).toMatchObject({ animations: 1, checkedInFull: 0, easingOnly: 1 });
  expect(t.checks.tokens.details.unchecked.scrollDriven.join(' ')).toContain('div.panel');
  expect(t.checks['layout-shift'].status).toBe('pass');
  expect(t.checks['load-budget'].status).toBe('not-checked');
  expect(t.deterministic).toBe(true);
  expect(t.reducedFrames).toBeDefined();
});

test('a view() timeline that ignores reduced motion fails, naming the element, and its off-token easing fails tokens', () => {
  const t = motion(S.manifest, 'scrub-ignored');
  const rm = t.checks['reduced-motion'];
  expect(rm.status, JSON.stringify(rm)).toBe('fail');
  expect(rm.details.violations.map((v) => v.element)).toEqual(['div.panel']);
  expect(rm.details.violations[0].value).toContain('transform');
  const tk = t.checks.tokens;
  expect(tk.status).toBe('fail');
  expect(tk.details.violations.map((v) => v.kind)).toEqual(['easing']);
});

test('JS scroll-linked motion in a pinned section: contain range, the sticky stage holds still, reduced motion passes', () => {
  const t = motion(S.manifest, 'scrub-js');
  expect(t.range).toBe('contain');
  const rm = t.checks['reduced-motion'];
  expect(rm.status, JSON.stringify(rm)).toBe('pass');
  expect(rm.details.normalMovingElements).toBe(1);
  expect(t.jsDriven.elements).toContain('div#dot');
  expect(t.deterministic).toBe(true);
  // contain on a section taller than the viewport: from its top at the top of the viewport to its bottom at the bottom.
  const [first] = t.scrollY;
  const last = t.scrollY[t.scrollY.length - 1];
  const cover = motion(S.manifest, 'scrub-js-cover');
  expect(cover.scrollY[0]).toBeLessThan(first);
  expect(cover.scrollY[cover.scrollY.length - 1]).toBeGreaterThan(last);
  // contain spans height - viewport, cover spans height + viewport: together twice the 2400px section.
  const coverSpan = cover.scrollY[cover.scrollY.length - 1] - cover.scrollY[0];
  expect(Math.abs(last - first + coverSpan - 4800)).toBeLessThanOrEqual(2);
});

test('JS scroll-linked motion that ignores reduced motion fails on the moved element', () => {
  const t = motion(S.manifest, 'scrub-js-ignored');
  expect(t.positions).toEqual([0, 20, 40, 60, 80, 100]);
  expect(t.frames).toHaveLength(6);
  const rm = t.checks['reduced-motion'];
  expect(rm.status, JSON.stringify(rm)).toBe('fail');
  expect(rm.details.violations.map((v) => v.element)).toEqual(['div#dot']);
});

// Motion-lab finding 12. The page shows all five pieces under reduced motion (a stepped opacity per range). The
// harness used to film three of them as missing, because switching its hold off and on left a stale frame.
test('a stepped-opacity reduced override is filmed as the page shows it: the reduced strip ends with all five pieces', async () => {
  const t = motion(S.manifest, 'gap');
  const rm = t.checks['reduced-motion'];
  expect(rm.status, JSON.stringify(rm)).toBe('pass');
  expect(rm.reason).toContain('at each position the normal run has it finished');
  // ?late ends with all five showing and no animation in force, ?never with two. The stale frame matched neither.
  const end = (state) => S.file(motion(S.manifest, state).reducedFrames.last);
  const [gap, late, never] = await Promise.all([end('gap'), end('gap-late'), end('gap-never')]);
  expect(gap.equals(late)).toBe(true);
  expect(gap.equals(never)).toBe(false);
});

// The guard on the cause, not the check: the harness's reduced frames against a plain browser that has no hold,
// no fake clock and no stepping, under reduced motion, scrolled to the same place.
test('the reduced-motion frames of a scrub are what a fresh browser shows at the same scroll position', async ({ browser }) => {
  const t = motion(S.manifest, 'gap');
  const context = await browser.newContext({ viewport: { width: BREAKPOINTS.sm, height: 800 }, colorScheme: 'light', reducedMotion: 'reduce' });
  try {
    await installFixtureRoutes(context, 'http://fixture.test', fixtures('motion'));
    const page = await context.newPage();
    await page.goto('http://fixture.test/scrub-reduced-gap.html');
    const fresh = async (y) => {
      await page.evaluate((top) => window.scrollTo({ top, behavior: 'instant' }), y);
      await page.evaluate(() => new Promise((r) => requestAnimationFrame(() => requestAnimationFrame(r))));
      return page.screenshot({ animations: 'allow' });
    };
    expect((await fresh(t.scrollY[0])).equals(await S.file(t.reducedFrames.first)), 'first position').toBe(true);
    expect((await fresh(t.scrollY[t.scrollY.length - 1])).equals(await S.file(t.reducedFrames.last)), 'last position').toBe(true);
  } finally {
    await context.close();
  }
});

test('reduced motion fails when a piece is missing at a position where the normal run has finished it, or never shows', () => {
  // Hidden until 95% of the pin: all five are there at the end, and four are owed earlier.
  const late = motion(S.manifest, 'gap-late').checks['reduced-motion'];
  expect(late.status, JSON.stringify(late)).toBe('fail');
  expect(late.details.violations.map((v) => `${v.element} ${v.value.split(',')[0]}`)).toEqual([
    'text:Line one missing at 25% of the reduced run',
    'text:Line two missing at 50% of the reduced run',
    'text:Line three missing at 75% of the reduced run',
  ]);
  expect(late.reason).toContain('Line one is missing at 25% of the reduced run');
  const never = motion(S.manifest, 'gap-never').checks['reduced-motion'];
  expect(never.status, JSON.stringify(never)).toBe('fail');
  expect(never.details.violations.map((v) => v.element)).toEqual(['text:Line four', 'text:Line three', 'text:Line two']);
  expect(never.details.violations[0].value).toBe('missing at the end of the reduced run');
});

test('a scrub section that matches nothing is a failed transition with the reason, not a pass', () => {
  const t = motion(S.manifest, 'scrub-missing');
  expect(t.error).toContain('scrub section #nope: no element matches');
  expect(t.checks['reduced-motion'].status).toBe('not-checked');
  expect(t.frames).toEqual([]);
});
