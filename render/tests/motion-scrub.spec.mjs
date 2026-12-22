// Motion mode, scrub: scroll-linked motion filmed at scroll positions through a section, not over time.
import { test, expect } from '@playwright/test';
import { renderMotion, cleanupTmp, fixtures } from './helpers.mjs';
import { validatePlan, scrubPositions, positionsOf, PlanError, BREAKPOINTS } from '../src/plan.mjs';
import { installFixtureRoutes, BROWSER_ARGS } from '../src/run.mjs';
import path from 'node:path';

test.describe.configure({ mode: 'serial' });
// The plain browsers below are compared byte for byte with the harness's pictures, so they draw the way the
// harness does: partial raster off (see raster-history.spec.mjs). With it on, which corner pixels come out one
// anti-aliasing level apart depends on timing, and still-mid never matched on a busy runner (PR 208, run 50516265116).
test.use({ launchOptions: { args: BROWSER_ARGS } });
test.afterAll(cleanupTmp);

const TOKENS = path.join(fixtures('motion-tokens'), 'atelier.motion.json');
const LIGHT_SM = [{ theme: 'light', bp: 'sm' }];
const scrub = (state, section, { url = `/${state}.html`, range, frames, ranges } = {}) => ({
  state, url,
  motion: { shots: LIGHT_SM, transitions: [{ name: 's', trigger: { scrub: section, ...(range ? { range } : {}), ...(ranges ? { ranges } : {}) }, ...(frames ? { frames } : {}) }] },
});
// The five steps of the scrub-reduced-gap build-up, as its CSS has them.
const STEPS = [[0, 20], [20, 40], [40, 60], [60, 80], [80, 90]];
const GAP = '/scrub-reduced-gap.html';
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
    scrub('ranged', '#story', { url: GAP, range: 'contain', ranges: [...STEPS, [90, 100]] }),
    // Stills whose setup scrolls (finding 9): halfway through the pin, the same again, and the end of it.
    { state: 'still-mid', url: GAP, setup: [{ scroll: ['#story', 50] }] },
    { state: 'still-mid-again', url: GAP, setup: [{ scroll: ['#story', 50] }] },
    { state: 'still-end', url: GAP, setup: [{ scroll: ['#story', 100] }] },
    { state: 'still-into-view', url: GAP, setup: [{ scroll: '#story' }] },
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

// Motion-lab finding 10: five evenly spaced frames fell between the steps of a five-step build-up.
test('plan: scrub ranges give each range\'s start, middle and end, up to 16 positions, and refuse frames', () => {
  const plan = (trigger, extra = {}) => ({ baseUrl: 'http://x.test', slug: 's', targets: [{ state: 'a', url: '/', motion: { transitions: [{ name: 's', trigger, ...extra }] } }] });
  const t = validatePlan(plan({ scrub: '#w', range: 'contain', ranges: STEPS })).targets[0].motion.transitions[0];
  expect(positionsOf(t)).toEqual([0, 10, 20, 30, 40, 50, 60, 70, 80, 85, 90]);
  expect(t.frames).toBe(11);
  expect(validatePlan(validatePlan(plan({ scrub: '#w', ranges: STEPS })))).toBeTruthy();
  // No ranges: the five even positions, as before.
  expect(positionsOf(validatePlan(plan({ scrub: '#w' })).targets[0].motion.transitions[0])).toEqual([0, 25, 50, 75, 100]);
  for (const bad of [[], [[20, 10]], [[0, 50], [40, 60]], [[0, 101]], [[0, 10.5]], 'x', [[0]]]) {
    expect(() => validatePlan(plan({ scrub: '#w', ranges: bad })), JSON.stringify(bad)).toThrow(/ranges must be \[from, to\] pairs/);
  }
  const eight = Array.from({ length: 8 }, (_, i) => [i * 12, i * 12 + 12]);
  expect(() => validatePlan(plan({ scrub: '#w', ranges: eight }))).toThrow(/gives 17 positions to film .* the most is 16/);
  expect(() => validatePlan(plan({ scrub: '#w', ranges: STEPS }, { frames: 6 }))).toThrow(/frames does not apply to a scrub with ranges/);
  // Without ranges the cap stays 8.
  expect(() => validatePlan(plan({ scrub: '#w' }, { frames: 9 }))).toThrow(/frames must be a whole number between 5 and 8/);
});

test('a ranged scrub is filmed and checked at every range\'s start, middle and end', async () => {
  const t = motion(S.manifest, 'ranged');
  expect(t.positions).toEqual([0, 10, 20, 30, 40, 50, 60, 70, 80, 85, 90, 95, 100]);
  expect(t.frames).toHaveLength(13);
  expect(t.scrollY).toHaveLength(13);
  expect(await S.exists(t.contactSheet)).toBe(true);
  // Each range names its three frames. The five steps change the picture; 90 to 100 is the hold after the last one.
  expect(t.ranges.map((r) => r.frames)).toEqual([[0, 1, 2], [2, 3, 4], [4, 5, 6], [6, 7, 8], [8, 9, 10], [10, 11, 12]]);
  expect(t.ranges.map((r) => r.changed)).toEqual([true, true, true, true, true, false]);
  expect(t.ranges[5]).toMatchObject({ from: 90, to: 100 });
  // The reduced-motion check reads the same thirteen positions.
  expect(t.checks['reduced-motion'].status, JSON.stringify(t.checks['reduced-motion'])).toBe('pass');
});

// Motion-lab finding 9: a state that only exists at a scroll position can be a still.
test('a still\'s setup can scroll, the shot shows the page there, and two states with one picture are a warning', async () => {
  const shot = (state) => S.manifest.shots.find((s) => s.state === state && s.theme === 'light' && s.bp === 'sm');
  const [top, mid, end, into] = ['gap', 'still-mid', 'still-end', 'still-into-view'].map(shot);
  expect(top.scrollY).toBeUndefined();
  // The pin is 300vh after a 900px spacer: it runs from 900 to 2500 at an 800px viewport.
  expect([mid.scrollY, end.scrollY, into.scrollY]).toEqual([1700, 2500, 900]);
  const png = (s) => S.file(s.path);
  const [a, b, c, d] = await Promise.all([png(top), png(mid), png(end), png(into)]);
  // Not the settled end state everywhere: the scroll-linked build-up stays where the scroll put it.
  expect(a.equals(b) || b.equals(c) || a.equals(c) || d.equals(b)).toBe(false);
  const again = shot('still-mid-again');
  expect((await png(again)).equals(b)).toBe(true);
  expect(S.manifest.warnings).toContain(`${again.path} is pixel-identical to ${mid.path}: two states, one picture. Check that the setup of "still-mid-again" took effect.`);
  expect(S.res.stdout).toContain(`WARNING ${again.path} is pixel-identical to ${mid.path}`);
  expect(S.manifest.warnings.some((w) => w.includes(`${mid.path} is pixel-identical`) || w.includes(`${end.path} is`))).toBe(false);
});

test('plan: a still takes scroll as a selector or [selector, percent], a trigger only as a selector', () => {
  const plan = (setup, trigger) => ({ baseUrl: 'http://x.test', slug: 's', targets: [{ state: 'a', url: '/', setup, ...(trigger ? { motion: { transitions: [{ name: 's', trigger }] } } : {}) }] });
  expect(validatePlan(plan([{ scroll: '#w' }, { scroll: ['#w', 60] }]))).toBeTruthy();
  for (const bad of [['#w', 101], ['#w', 1.5], ['', 5], ['#w'], 5, '']) {
    expect(() => validatePlan(plan([{ scroll: bad }])), JSON.stringify(bad)).toThrow(/scroll needs a selector string, or \[selector, percent\]/);
  }
  expect(() => validatePlan(plan([], [{ scroll: ['#w', 60] }]))).toThrow(/scroll needs a selector string$/);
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

// A plain browser, scrolled to y, comes to show this picture. A scroll timeline is sampled a frame or more after
// the scroll, and on a busy CI runner two frames were not always enough (main run 50202427734), so this waits
// for the picture, up to 5 seconds, where it used to look once. It still has to match byte for byte.
async function shows(page, y, want, name) {
  await page.evaluate((top) => window.scrollTo({ top, behavior: 'instant' }), y);
  await expect.poll(async () => (await page.screenshot({ animations: 'allow' })).equals(want), { message: name, timeout: 5000 }).toBe(true);
}

// Opens the page and waits until the browser has drawn it, as the harness does before it scrolls. Chromium keeps
// drawing text at the sub-pixel offset it was first drawn at. page.goto can return before the first drawing, and a
// scroll that got in ahead of it gave the letters softer or sharper edges for as long as the page stayed open, so
// no amount of waiting in shows() ever matched (PR 230, run 50800667788). Measured on a busy machine:
// 15 of 466 loads came out different without this wait, none of 765 with it, and 10 of 10 when the scroll was
// made to come first.
async function openDrawn(context, url) {
  const page = await context.newPage();
  await page.goto(url);
  await page.screenshot();
  return page;
}

// The guard on the cause, not the check: the harness's reduced frames against a plain browser that has no hold,
// no fake clock and no stepping, under reduced motion, scrolled to the same place.
test('the reduced-motion frames of a scrub are what a fresh browser shows at the same scroll position', async ({ browser }) => {
  const t = motion(S.manifest, 'gap');
  const context = await browser.newContext({ viewport: { width: BREAKPOINTS.sm, height: 800 }, colorScheme: 'light', reducedMotion: 'reduce' });
  try {
    await installFixtureRoutes(context, 'http://fixture.test', fixtures('motion'));
    const page = await openDrawn(context, 'http://fixture.test/scrub-reduced-gap.html');
    await shows(page, t.scrollY[0], await S.file(t.reducedFrames.first), 'first position');
    await shows(page, t.scrollY[t.scrollY.length - 1], await S.file(t.reducedFrames.last), 'last position');
  } finally {
    await context.close();
  }
});

// Motion-lab finding 9, the re-check. A full-page screenshot resizes the viewport, which moves the scroll position,
// so a scrolled still showed the page somewhere else, its build-up half done. The still is the viewport, and it is
// what a plain browser shows at that scroll position.
test('a scrolled still is the viewport a fresh browser shows there, with the build-up as far as the scroll took it', async ({ browser }) => {
  const context = await browser.newContext({ viewport: { width: BREAKPOINTS.sm, height: 800 }, colorScheme: 'light' });
  try {
    await installFixtureRoutes(context, 'http://fixture.test', fixtures('motion'));
    const page = await openDrawn(context, `http://fixture.test${GAP}`);
    for (const state of ['still-mid', 'still-end']) {
      const shot = S.manifest.shots.find((s) => s.state === state && s.theme === 'light' && s.bp === 'sm');
      await shows(page, shot.scrollY, await S.file(shot.path), state);
    }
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
