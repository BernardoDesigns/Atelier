// Render runner. Never starts a server: it probes baseUrl, and in test mode
// answers baseUrl requests from disk through context.route.
import { mkdir, readFile, readdir, rm, lstat } from 'node:fs/promises';
import path from 'node:path';
import { createHash } from 'node:crypto';
import { chromium } from 'playwright';
import { THEMES, BREAKPOINTS, TABLET, screen, validatePlan } from './plan.mjs';
import { WIDE, NOTE_QUERIES, wideScript } from './wide.mjs';
import { buildManifest, writeManifest } from './manifest.mjs';
import { noteToolBug, watchResponses } from './preflight.mjs';
import { analyze, buildAxe, writeAxe } from './axe.mjs';
import { DESCRIBE_SRC } from './describe.mjs';
import { runMotion, motionSkipped, motionUnsupported, scrollTo, hoverStep, pressStep, dragStep } from './motion.mjs';
import { MEASURE_ELEMENTS, writeCrossState } from './elements.mjs';
import { applyExceptions } from './exceptions.mjs';
import { checkServer } from './worktree.mjs';
import { UNREACHABLE, reachWarnings } from './reach.mjs';
import { FRAME_CONTROLS, probeShot, probeWarnings, frameWarnings } from './probe.mjs';
import { spacingScript, spacingWarnings } from './spacing.mjs';
import { NARROW, OFF_CENTER, centeringWarnings } from './centering.mjs';
import { checkFrames, compareFrames, frameDriftWarnings } from './frames.mjs';

export class UnreachableError extends Error {}

const NAV_TIMEOUT = 15000;
const STEP_TIMEOUT = Number(process.env.ATELIER_RENDER_STEP_TIMEOUT_MS) || 5000;

const MIME = {
  '.html': 'text/html; charset=utf-8',
  '.htm': 'text/html; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.mjs': 'text/javascript; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.svg': 'image/svg+xml',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.woff2': 'font/woff2',
};

export async function probe(baseUrl) {
  try {
    await fetch(baseUrl, { method: 'GET', signal: AbortSignal.timeout(5000), redirect: 'manual' });
  } catch (err) {
    const code = err?.cause?.code || err?.name || 'error';
    throw new UnreachableError(`Nothing answering at ${baseUrl} (${code}). Start your server first; this harness never does.`);
  }
}

// Serve baseUrl from a folder via route interception (no port is opened).
// Anything outside baseUrl's origin is blocked so runs stay hermetic.
export async function installFixtureRoutes(context, baseUrl, fixturesDir) {
  const origin = new URL(baseUrl).origin;
  const root = path.resolve(fixturesDir);
  // Optional test aid: <fixturesDir>/_headers.json maps a pathname to response headers.
  let extraHeaders = {};
  try {
    extraHeaders = JSON.parse(await readFile(path.join(root, '_headers.json'), 'utf8'));
  } catch {}
  // Optional test aid: <fixturesDir>/_status.json maps a pathname to the status it answers with (e.g. 429).
  let statuses = {};
  try {
    statuses = JSON.parse(await readFile(path.join(root, '_status.json'), 'utf8'));
  } catch {}
  await context.route('**/*', async (route) => {
    const url = new URL(route.request().url());
    if (url.origin !== origin) return route.abort();
    if (statuses[url.pathname]) return route.fulfill({ status: statuses[url.pathname], contentType: 'text/plain', body: 'status from _status.json' });
    let rel = decodeURIComponent(url.pathname);
    if (rel.endsWith('/')) rel += 'index.html';
    const file = path.resolve(root, '.' + rel);
    if (file !== root && !file.startsWith(root + path.sep)) {
      return route.fulfill({ status: 403, body: 'forbidden' });
    }
    try {
      const body = await readFile(file);
      return route.fulfill({
        status: 200,
        headers: extraHeaders[url.pathname] || {},
        body,
        contentType: MIME[path.extname(file).toLowerCase()] || 'application/octet-stream',
      });
    } catch {
      return route.fulfill({ status: 404, contentType: 'text/plain', body: 'not found' });
    }
  });
}

// Partial raster off. When Chromium can reuse its last drawing of a tile it redraws only the area that changed,
// and when it cannot it redraws the whole tile. The two give the same page with anti-aliased corner pixels one
// level apart, and which one happens depends on what was drawn before and on timing. So one page could give two
// pictures: twice on CI the same film ended on frames 6 pixels apart (the motion-a-b determinism test, #131 and
// #142). With this switch every drawing is a whole tile, so a picture no longer depends on how it was reached.
export const BROWSER_ARGS = ['--disable-partial-raster'];

// "<frame css> >>> <css>" reaches inside an iframe (a canvas editor draws its page in one); anything else is the page.
function locate(page, selector) {
  const [outer, inner] = selector.split(' >>> ');
  return inner === undefined ? page.locator(selector).first() : page.frameLocator(outer).first().locator(inner).first();
}

async function applySetup(page, steps = []) {
  for (const step of steps) {
    if ('click' in step) await locate(page, step.click).click({ timeout: STEP_TIMEOUT });
    else if ('fill' in step) await locate(page, step.fill[0]).fill(step.fill[1], { timeout: STEP_TIMEOUT });
    else if ('hover' in step) await hoverStep(page, step.hover);
    else if ('press' in step) await pressStep(page, step.press);
    else if ('drag' in step) await dragStep(page, step.drag);
    else if ('wait' in step) await page.waitForTimeout(step.wait);
    else if ('scroll' in step) {
      // Scroll, then two frames so scroll listeners, scroll timelines and observers have seen it. The mark tells
      // SETTLE_MOTION to leave scroll-linked animations where the scroll put them.
      await scrollTo(page, step.scroll);
      await page.evaluate(() => new Promise((r) => { window.__atelierScrolled = true; requestAnimationFrame(() => requestAnimationFrame(r)); }));
    }
  }
}

// Theme markers on <html>: a "dark" class and a data-theme attribute. On a Storybook frame (iframe.html)
// the class is left to Storybook (theme addon, selected by the URL global) because it strips an externally
// set class on mount, story switch and theme change; only data-theme, which Storybook ignores, is set there.
const applyBody = (theme) => `
  const el = document.documentElement;
  if (!location.pathname.endsWith('iframe.html')) el.classList.toggle('dark', ${theme === 'dark'});
  el.setAttribute('data-theme', '${theme}');`;

// Storybook reports some play and render errors only on its addons channel, with no error display (for
// example `parameters.throwPlayFunctionExceptions: false` logs the error and the render still ends on
// "finished"). The channel is created with a plain assignment to window.__STORYBOOK_ADDONS_CHANNEL__, so a
// setter on that name hooks it the moment it exists, before any render. Errors land in
// window.__atelierStoryErrors. Events and payloads checked against Storybook 10.6.7 (see waitUntilReady).
const CHANNEL_HOOK = `(() => {
  const errors = (window.__atelierStoryErrors = []);
  const hooked = new WeakSet();
  const hook = (ch) => {
    if (!ch || typeof ch.on !== 'function' || hooked.has(ch)) return;
    hooked.add(ch);
    const msg = (p) => (p && (p.message || p.title || p.name)) || '';
    ch.on('playFunctionThrewException', (p) => errors.push('play function threw: ' + msg(p)));
    ch.on('storyThrewException', (p) => errors.push('story threw: ' + msg(p)));
    ch.on('storyErrored', (p) => errors.push('story errored: ' + msg(p)));
    ch.on('unhandledErrorsWhilePlaying', (p) => errors.push('unhandled errors while playing: ' + msg(Array.isArray(p) ? p[0] : p)));
    ch.on('storyFinished', (p) => { if (p && p.status === 'error') errors.push('storyFinished reported status "error"'); });
  };
  try {
    let value = window.__STORYBOOK_ADDONS_CHANNEL__;
    Object.defineProperty(window, '__STORYBOOK_ADDONS_CHANNEL__', {
      configurable: true,
      get: () => value,
      set: (v) => { value = v; hook(v); },
    });
    hook(value);
  } catch {}
})();`;

// Installed with addInitScript. An init script can run before <html> exists, so
// when it is missing we watch the document and apply the markers the moment the
// element is created, which is before the page's own scripts run.
function initScript(theme) {
  return `${CHANNEL_HOOK}
  (() => {
    const apply = () => {${applyBody(theme)}};
    if (document.documentElement) { apply(); return; }
    const mo = new MutationObserver(() => {
      if (document.documentElement) { mo.disconnect(); apply(); }
    });
    mo.observe(document, { childList: true });
  })();`;
}

// Re-applied after load and setup, in case the page or a setup step changed them.
const reapplyScript = (theme) => `(() => {${applyBody(theme)}})();`;

// Motion is settled, not removed: removing a CSS animation reverts the element to its base style, which is
// not the end state (a sheet that slides in with `forwards` would be shot off-screen). So, in the page:
//   - finite animations and transitions are finished (jump to their end state; a fill-forwards animation
//     keeps holding it),
//   - infinite animations (skeleton pulse, spinner) cannot finish; they are paused at currentTime 0, i.e.
//     their first keyframe, and that frame is what is shot.
// Then transitions are switched off so nothing starts moving again. Animations are not killed with
// `animation: none`, and the screenshot is taken with animations 'allow' so Playwright does not cancel the
// held frame.
const SETTLE_MOTION = `(() => {
  for (const a of document.getAnimations()) {
    const t = a.effect && a.effect.getComputedTiming ? a.effect.getComputedTiming() : null;
    if (t && t.endTime === Infinity) { a.pause(); a.currentTime = 0; }
    else if (window.__atelierScrolled && a.timeline && !(a.timeline instanceof DocumentTimeline)) continue;
    else { try { a.finish(); } catch { a.pause(); } }
  }
})();`;

// Measured right before the shot, after setup, hover and motion settling. Returns the document's scroll
// width and height and, when the page is wider than the viewport, a description of the element that pushes
// it out: the one whose right edge goes furthest past the viewport (first in document order on a tie, so
// the outermost). Elements inside a clipping or scrolling ancestor (overflow other than visible) do not
// widen the document and are skipped, so a table in its own scroll wrapper is not blamed.
const MEASURE_PAGE = `((vw) => {
  const describe = ${DESCRIBE_SRC};
  const se = document.scrollingElement || document.documentElement;
  const de = document.documentElement;
  const scrollWidth = Math.ceil(se.scrollWidth);
  let culprit = null;
  if (scrollWidth > vw + 1) {
    // Skipped: fixed elements and their descendants, and anything inside a clipping or scrolling ancestor.
    const skipped = (el) => {
      for (let p = el; p && p !== de; p = p.parentElement) {
        const cs = getComputedStyle(p);
        if (cs.position === 'fixed') return true;
        if (p !== el && cs.overflowX !== 'visible') return true;
      }
      return false;
    };
    const sx = window.scrollX || 0;
    let best = null, bestRight = vw + 1;
    for (const el of document.querySelectorAll('body, body *')) {
      const r = el.getBoundingClientRect();
      const right = r.right + sx;
      if (r.width === 0 || right <= bestRight) continue;
      if (skipped(el)) continue;
      best = el; bestRight = right;
    }
    if (best) culprit = describe(best);
  }
  return { scrollWidth, culprit };
})`;
// Read once the page is ready and before any setup step, so only the page itself can have moved focus: names
// the element that shows as focused (:focus-visible) though nobody has touched the page (failures.md F93), else
// null. A layer that takes focus with tabindex="-1" and draws no outline is the fix F93 asks for, so it is left
// out. Looks inside open shadow roots.
const FOCUS_ON_LOAD = `(() => {
  const describe = ${DESCRIBE_SRC};
  let el = document.activeElement;
  while (el && el.shadowRoot && el.shadowRoot.activeElement) el = el.shadowRoot.activeElement;
  if (!el || el === document.body || el === document.documentElement || !el.matches(':focus-visible')) return null;
  if (el.getAttribute('tabindex') === '-1' && getComputedStyle(el).outlineStyle === 'none') return null;
  return describe(el);
})()`;
// Height is read on its own so a failed overflow measurement still gives a full-height shot.
const PAGE_HEIGHT = `(() => {
  const de = document.documentElement, b = document.body;
  return Math.max(de.scrollHeight, b ? b.scrollHeight : 0, de.clientHeight);
})()`;
const NO_TRANSITIONS = '*,*::before,*::after{transition:none!important}';
const STORY_TIMEOUT = Number(process.env.ATELIER_RENDER_STORY_TIMEOUT_MS) || 10000;

const isStoryFrame = (url, baseUrl) => new URL(url, baseUrl).pathname.endsWith('iframe.html');

// Storybook targets pick the theme through the URL global (?globals=theme:dark). Any other globals the
// plan URL already carries are kept; only the theme entry is replaced.
export function storyUrl(url, baseUrl, theme) {
  const u = new URL(url, baseUrl);
  const kept = (u.searchParams.get('globals') || '').split(';').filter((g) => g && !g.startsWith('theme:'));
  u.searchParams.set('globals', [...kept, `theme:${theme}`].join(';'));
  return u.href;
}

const targetUrl = (target, baseUrl, theme) =>
  isStoryFrame(target.url, baseUrl) ? storyUrl(target.url, baseUrl, theme) : new URL(target.url, baseUrl).href;

// The story's parameters.harness object (hover, theme), or null when there is none. One reader for every
// harness parameter, evaluated inside the story frame.
const readHarness = (page) =>
  page.evaluate(() => {
    try {
      const h = window.__STORYBOOK_PREVIEW__.currentRender.story.parameters.harness;
      // Only the keys the harness reads cross the page boundary.
      return h ? { hover: h.hover, theme: h.theme } : null;
    } catch {
      return null;
    }
  });

// A usable name or value: a string, not empty, no leading or trailing whitespace (the raw string is used).
const isName = (v) => typeof v === 'string' && v !== '' && v === v.trim();

// parameters.harness.theme says how <html> shows the theme. Absent: the "dark" class. {class} or {attribute}
// (optional values map) otherwise. There is no off switch, and a malformed value is an error, so a wrong-theme
// shot can never pass silently.
export function resolveThemeCheck(h) {
  const t = h && h.theme;
  if (t === undefined || t === null) return { kind: 'class', name: 'dark', fallback: true };
  const bad = (why) =>
    new Error(`parameters.harness.theme is malformed: ${why}. Use { "class": "<name>" } or { "attribute": "<name>", "values": { "light": "<v>", "dark": "<v>" } }`);
  if (typeof t !== 'object' || Array.isArray(t)) throw bad('it must be an object');
  const hasClass = 'class' in t;
  const hasAttr = 'attribute' in t;
  if (hasClass && hasAttr) throw bad('set "class" or "attribute", not both');
  if (!hasClass && !hasAttr) throw bad('it needs a "class" or an "attribute" key');
  const extra = Object.keys(t).filter((k) => !['class', 'attribute', 'values'].includes(k));
  if (extra.length) throw bad(`unknown key "${extra[0]}"`);
  if (hasClass) {
    if (!isName(t.class) || /\s/.test(t.class)) throw bad('"class" must be one class name: a non-empty string with no whitespace');
    if ('values' in t) throw bad('"values" only applies to "attribute"');
    return { kind: 'class', name: t.class };
  }
  if (!isName(t.attribute)) throw bad('"attribute" must be a non-empty string with no leading or trailing whitespace');
  if (t.attribute.toLowerCase() === 'data-theme') {
    throw bad('the harness sets data-theme itself, so checking it proves nothing; point "attribute" at the one your own theme code sets');
  }
  let values = { light: 'light', dark: 'dark' };
  if ('values' in t) {
    const v = t.values;
    if (!v || typeof v !== 'object' || Array.isArray(v) || !isName(v.light) || !isName(v.dark) || Object.keys(v).some((k) => k !== 'light' && k !== 'dark')) {
      throw bad('"values" must be { "light": "<v>", "dark": "<v>" } with non-empty strings and no leading or trailing whitespace');
    }
    if (v.light === v.dark) throw bad('"values" light and dark are the same, so every shot would pass');
    values = { light: v.light, dark: v.dark };
  }
  return { kind: 'attribute', name: t.attribute, values };
}

// Fails the shot when <html> does not carry the requested theme, as the host's parameters.harness.theme
// describes it (default: the "dark" class). Storybook story-level globals override the URL global, so a
// mismatch is a failed capture, never a silent wrong-theme shot.
async function assertStoryTheme(page, theme, settleMs) {
  const check = resolveThemeCheck(await readHarness(page));
  const dark = theme === 'dark';
  const expected = check.kind === 'attribute' ? check.values[theme] : null;
  const matches = ([c, wantDark, wantValue]) => {
    const el = document.documentElement;
    return c.kind === 'class' ? el.classList.contains(c.name) === wantDark : el.getAttribute(c.name) === wantValue;
  };
  const arg = [check, dark, expected];
  try {
    if (settleMs) await page.waitForFunction(matches, arg, { timeout: settleMs });
  } catch {}
  if (await page.evaluate(matches, arg)) return;
  const why = `a story-level globals override or the theme decorator's mapping may be forcing it`;
  if (check.kind === 'class') {
    throw new Error(
      `Theme mismatch: requested ${theme} but <html> ${dark ? 'has no' : 'still has the'} "${check.name}" class after the story rendered (${why})${check.fallback ? '. If your host marks its theme another way, set parameters.harness.theme' : ''}`,
    );
  }
  const found = await page.evaluate((n) => document.documentElement.getAttribute(n), check.name);
  throw new Error(
    `Theme mismatch: requested ${theme} but <html> ${check.name} is ${found === null ? 'not set' : `"${found}"`}, expected "${expected}" (${why})`,
  );
}

const FIRST_INTERACTIVE = [
  'a[href]', 'button:not([disabled])', 'input:not([disabled]):not([type=hidden])', 'select:not([disabled])',
  'textarea:not([disabled])', 'summary', '[role=button]', '[role=link]', '[role=tab]', '[role=menuitem]',
  '[tabindex]:not([tabindex="-1"])',
].join(',');
const HOVER_STATE = /(^|[-_])hover(ed)?($|[-_])/i;

// Real pointer hover (mouse move, never a click or mouse-down) so CSS :hover applies. Skipped when the plan
// has its own {"hover"} setup step. Selector comes from the story's parameters.harness.hover, else the first
// interactive element for a state named like "hover".
async function applyHover(page, target, isStory) {
  if ((target.setup || []).some((s) => 'hover' in s)) return;
  let want = null;
  if (isStory) {
    const h = await readHarness(page);
    want = h && h.hover !== undefined ? h.hover : null;
  }
  // parameters.harness.hover: a selector, true (first interactive), false (no hover at all, name fallback
  // included) or "" (a mistake, reported).
  if (want === false) return;
  if (want === '') throw new Error('parameters.harness.hover is an empty string: use a selector, true or false');
  let selector = typeof want === 'string' && want ? want : null;
  if (!selector && (want === true || HOVER_STATE.test(target.state))) selector = FIRST_INTERACTIVE;
  if (!selector) return;
  const inRoot = page.locator('#storybook-root').locator(selector);
  const anywhere = page.locator(selector);
  const loc = (await inRoot.count()) > 0 ? inRoot.first() : (await anywhere.count()) > 0 ? anywhere.first() : null;
  const none = () =>
    new Error(`Hover requested but no hoverable element matched ${selector === FIRST_INTERACTIVE ? 'the first-interactive fallback' : selector}`);
  if (!loc) throw none();
  try {
    await loc.hover({ timeout: STEP_TIMEOUT });
  } catch (err) {
    throw new Error(`Hover on ${selector === FIRST_INTERACTIVE ? 'the first-interactive fallback' : selector} failed: ${String(err.message).split('\n')[0]}`);
  }
}

// Waits until the page is worth photographing. Throws a one-line Error to mark the shot "error".
async function waitUntilReady(page, target, baseUrl) {
  // Short cap; hitting it is fine (pages with long polling never go idle).
  await page.waitForLoadState('networkidle', { timeout: 2000 }).catch(() => {});
  if (!isStoryFrame(target.url, baseUrl)) return;
  // Rendered = #storybook-root has a child element, OR body has a direct child that is a portal-style
  // node (not root/docs, script/style/link/noscript, or a Storybook "sb-" wrapper by id or class).
  const hasContent = () => {
    const body = document.body;
    if (!body) return false;
    const root = document.querySelector('#storybook-root');
    if (root && root.children.length > 0) return true;
    const skipTags = ['SCRIPT', 'STYLE', 'LINK', 'NOSCRIPT'];
    for (const el of body.children) {
      if (skipTags.includes(el.tagName)) continue;
      if (el.id === 'storybook-root' || el.id === 'storybook-docs') continue;
      if (el.id.startsWith('sb-') || [...el.classList].some((c) => c.startsWith('sb-'))) continue;
      return true;
    }
    return false;
  };
  try {
    await page.waitForFunction(hasContent, null, { timeout: STORY_TIMEOUT });
  } catch {
    throw new Error(`Storybook story did not render: no story content appeared within ${STORY_TIMEOUT}ms`);
  }
  try {
    await page.waitForFunction(
      () => !document.body.classList.contains('sb-show-preparing-story') && !document.body.classList.contains('sb-show-preparing-docs'),
      null,
      { timeout: STORY_TIMEOUT },
    );
  } catch {
    throw new Error(`Storybook story did not render: still preparing after ${STORY_TIMEOUT}ms`);
  }
  if (await page.evaluate(() => document.body.classList.contains('sb-show-errordisplay'))) {
    throw new Error('Storybook story did not render: error display is showing');
  }
  // Finished phase. Checked against Storybook 10.6.7 (StoryRender.render, storybook/dist/_browser-chunks/
  // chunk-M6YZR3ZW.js ~1650-1715): a story runs
  //   preparing, loading, beforeEach, rendering, playing, played, completing, completed, afterEach, finished
  // and "finished" is the resting phase. "completed" and "errored" last microseconds, but Storybook 8 stops at
  // "completed", so any of finished, aborted, errored or completed ends the wait; after a completed or errored
  // we give "finished" up to 500ms more (best effort, never fails the shot). A phase alone cannot tell a play
  // or render error any more (a thrown play goes errored then finished), so errors are read from the
  // error display (renderException calls view.showErrorDisplay -> body.sb-show-errordisplay) and from the
  // channel hook (see CHANNEL_HOOK). If the preview global is absent (not a real Storybook frame) the content
  // checks above are all there is.
  const phase = () => {
    const r = window.__STORYBOOK_PREVIEW__ && window.__STORYBOOK_PREVIEW__.currentRender;
    return r ? r.phase : null;
  };
  if ((await page.evaluate(() => !!window.__STORYBOOK_PREVIEW__)) === false) return;
  try {
    await page.waitForFunction(
      () => {
        const r = window.__STORYBOOK_PREVIEW__ && window.__STORYBOOK_PREVIEW__.currentRender;
        return !!r && ['finished', 'aborted', 'errored', 'completed'].includes(r.phase);
      },
      null,
      { timeout: STORY_TIMEOUT },
    );
  } catch {
    throw new Error(`Storybook story did not finish: render phase is "${await page.evaluate(phase)}" after ${STORY_TIMEOUT}ms (play function still running?)`);
  }
  await page
    .waitForFunction(() => ['finished', 'aborted'].includes(window.__STORYBOOK_PREVIEW__.currentRender.phase), null, { timeout: 500 })
    .catch(() => {});
  const final = await page.evaluate(phase);
  if (final === 'aborted') throw new Error('Storybook story aborted: the render was cancelled before it finished (render phase "aborted")');
  if (await page.evaluate(() => document.body.classList.contains('sb-show-errordisplay'))) {
    throw new Error('Storybook story errored: error display is showing');
  }
  const reported = await page.evaluate(() => (window.__atelierStoryErrors || [])[0] || null);
  if (reported) throw new Error(`Storybook story errored: ${reported}`);
  if (final === 'errored') throw new Error('Storybook story errored: render phase ended on "errored"');
}

// Refuses symbolic links for the out dir and the slug folder (a missing path is fine).
async function refuseSymlink(p) {
  let st;
  try {
    st = await lstat(p);
  } catch {
    return;
  }
  if (st.isSymbolicLink()) throw new UnreachableError(`Refusing to write through a symbolic link: ${p}`);
}

// Removes the previous run's outputs from one slug folder, and nothing else.
async function cleanSlugDir(outDir, slugDir) {
  const root = path.resolve(outDir);
  if (!slugDir.startsWith(root + path.sep)) {
    throw new UnreachableError(`Refusing to clean ${slugDir}: not inside ${root}`);
  }
  let names = [];
  try {
    names = await readdir(slugDir);
  } catch {
    return;
  }
  for (const name of names) {
    if (name.endsWith('.png') || ['manifest.json', 'axe.json', 'elements.json', 'cross-state.md'].includes(name)) {
      await rm(path.join(slugDir, name), { force: true });
    }
  }
}

// What a still covers. Normally the full page, clipped to the viewport width. A still whose setup scrolled is the
// viewport where the scroll left it: Chromium resizes the viewport to take a full-page shot, which moves the
// scroll position (2080 became 1309 on a pinned page), so the PNG showed the page at another place than the one
// the setup asked for, with its scroll-linked build-up half done (motion-lab finding 9).
// A still whose setup hovers is the viewport too: the same resize makes the page see the pointer leave, so
// anything that hides on pointerleave was gone from the picture and the shot showed the default state
// (motion-lab finding 20). The hover step has already scrolled its element into view.
const viewportStill = (target) => (target.setup || []).some((s) => 'scroll' in s || 'hover' in s);
const shotArea = (target, width, height) => (viewportStill(target) ? {} : { fullPage: true, clip: { x: 0, y: 0, width, height } });

// Opt-in 2x still for a target with "scale": 2: the same state, set up the same way, shot again at
// deviceScaleFactor 2 in a context of its own, for judging icon and label alignment by eye (failures.md
// F41). The 1x shot stays the one every check reads; a 2x that fails only adds error2x, never changes status.
async function shoot2x(browser, { plan, target, theme, bp, width, fixturesDir, slugDir }) {
  const file = `${target.state}.${theme}.${bp}@2x.png`;
  const context = await browser.newContext({
    ...screen(bp, width), deviceScaleFactor: 2, colorScheme: theme, bypassCSP: true,
  });
  try {
    if (fixturesDir) await installFixtureRoutes(context, plan.baseUrl, fixturesDir);
    await context.addInitScript(initScript(theme));
    const page = await context.newPage();
    page.setDefaultNavigationTimeout(NAV_TIMEOUT);
    const response = await page.goto(targetUrl(target, plan.baseUrl, theme), { waitUntil: 'load' });
    if (response && response.status() >= 400) throw new Error(`HTTP ${response.status()}`);
    const isStory = isStoryFrame(target.url, plan.baseUrl);
    await waitUntilReady(page, target, plan.baseUrl);
    if (isStory) await assertStoryTheme(page, theme, 3000);
    await applySetup(page, target.setup);
    await applyHover(page, target, isStory);
    await page.evaluate(SETTLE_MOTION);
    await page.addStyleTag({ content: NO_TRANSITIONS });
    await page.evaluate(reapplyScript(theme));
    if (isStory) await assertStoryTheme(page, theme, 0);
    let { height } = screen(bp, width).viewport;
    try {
      height = Math.max(Number(await page.evaluate(PAGE_HEIGHT)) || 0, height);
    } catch {}
    await page.screenshot({ path: path.join(slugDir, file), ...shotArea(target, width, height), animations: 'allow' });
    return { path2x: file };
  } catch (err) {
    return { error2x: String(err.message).split('\n')[0] };
  } finally {
    await context.close();
  }
}

export async function run(rawPlan, { outDir = '.atelier/renders', fixturesDir, motionTokens = null, exceptions = [], reach: reachOn = true, host = null } = {}) {
  const plan = validatePlan(rawPlan);
  // N6: a host file sets sm, md, lg and the spacing scale; with none, Atelier's widths and no spacing checks.
  // The upright tablet is shot either way.
  const widths = host ? { ...host.widths, tablet: TABLET.width } : { ...BREAKPOINTS };
  const spacing = host ? host.spacing : null;
  const figma = (host && host.figma) || null;
  checkFrames(plan, figma);
  // Before the probe: a server from another checkout is refused without asking it for anything.
  const unsureServer = fixturesDir ? null : await checkServer(plan.baseUrl);
  if (!fixturesDir) await probe(plan.baseUrl);

  const slugDir = path.resolve(outDir, plan.slug);
  await refuseSymlink(path.resolve(outDir));
  await refuseSymlink(slugDir);
  await mkdir(slugDir, { recursive: true });
  await cleanSlugDir(outDir, slugDir);

  const browser = await chromium.launch({ args: BROWSER_ARGS });
  // U56: every context this render opens, films included, watches for 429. A rate-limited shot or film shows the
  // limit, not the design, so it is the tool's failure: a warning, the manifest's toolFailures and a bug note.
  const net = { responses: [], limited: [] };
  const newContext = browser.newContext.bind(browser);
  browser.newContext = async (opts) => {
    const c = await newContext(opts);
    watchResponses(c, net);
    return c;
  };
  const shots = [];
  const axeShots = [];
  const elementShots = [];
  // The reach check's frame comparison (probe.mjs): controls outside <main>, per state, theme and width.
  const frameOf = new Map();
  const inOrder = Object.entries(widths).sort((a, b) => a[1] - b[1]);
  const [widest, widestPx] = inOrder.at(-1);
  // F134: the states that change past the widest shot, and where. They get one more shot per theme.
  const wider = new Map();
  try {
    for (const theme of THEMES) {
      for (const bp of [...inOrder.map(([name]) => name), WIDE.bp]) {
        if (bp === WIDE.bp) {
          if (!wider.size) continue;
          widths.wide = Math.max(widths.wide || WIDE.least, ...[...wider.values()].flat());
        }
        const width = widths[bp];
        const context = await browser.newContext({
          ...screen(bp, width),
          colorScheme: theme,
          // The animation-kill style is injected inline; a strict page CSP would block it.
          bypassCSP: true,
        });
        if (fixturesDir) await installFixtureRoutes(context, plan.baseUrl, fixturesDir);
        await context.addInitScript(initScript(theme));
        if (bp === widest) await context.addInitScript(NOTE_QUERIES);
        for (const target of plan.targets) {
          if (bp === WIDE.bp && !wider.has(target.state)) continue;
          const file = `${target.state}.${theme}.${bp}.png`;
          const shot = { state: target.state, theme, bp, path: file, status: 'ok' };
          const page = await context.newPage();
          page.setDefaultNavigationTimeout(NAV_TIMEOUT);
          try {
            let response;
            try {
              response = await page.goto(targetUrl(target, plan.baseUrl, theme), { waitUntil: 'load' });
            } catch (err) {
              shot.status = 'missing';
              shot.error = `navigation failed: ${String(err.message).split('\n')[0]}`;
            }
            if (shot.status === 'ok' && response && response.status() >= 400) {
              shot.status = 'missing';
              shot.error = `HTTP ${response.status()}`;
            }
            if (shot.status === 'ok') {
              try {
                const isStory = isStoryFrame(target.url, plan.baseUrl);
                await waitUntilReady(page, target, plan.baseUrl);
                if (isStory) await assertStoryTheme(page, theme, 3000);
                // Not for a story: its play function may focus a control on purpose.
                const focused = isStory ? null : await page.evaluate(FOCUS_ON_LOAD).catch(() => null);
                if (focused) shot.focusOnLoad = focused;
                await applySetup(page, target.setup);
                await applyHover(page, target, isStory);
                // Motion is settled only now, after the finished phase (and after hover, which can start transitions).
                await page.evaluate(SETTLE_MOTION);
                await page.addStyleTag({ content: NO_TRANSITIONS });
                await page.evaluate(reapplyScript(theme));
                if (isStory) await assertStoryTheme(page, theme, 0);
                // Full page, but clipped to the viewport width: with fullPage alone Chromium makes the PNG as wide
                // as the document's scroll width when the page overflows horizontally. Playwright applies the
                // clip in document coordinates and trims it to the full page size.
                // A measurement that throws (a page that patches getComputedStyle, say) leaves overflowX unset and
                // the shot is still taken.
                let { height } = screen(bp, width).viewport;
                try {
                  height = Math.max(Number(await page.evaluate(PAGE_HEIGHT)) || 0, height);
                } catch {}
                try {
                  const m = await page.evaluate(`${MEASURE_PAGE}(${width})`);
                  const over = m.scrollWidth - width;
                  shot.overflowX = over > 1 ? over : 0;
                  // A setup that scrolled: where the page stands in this shot, so the reader knows where to look.
                  if (viewportStill(target)) shot.scrollY = Math.round(await page.evaluate('window.scrollY'));
                  if (shot.overflowX > 0 && m.culprit) shot.overflowBy = m.culprit;
                } catch {}
                await page.screenshot({ path: path.join(slugDir, file), ...shotArea(target, width, height), animations: 'allow' });
              } catch (err) {
                shot.status = 'error';
                shot.error = String(err.message).split('\n')[0];
              }
              if (bp === widest && shot.status === 'ok') {
                const at = await page.evaluate(wideScript(widestPx)).catch(() => []);
                if (at.length) wider.set(target.state, [...(wider.get(target.state) || []), ...at]);
              }
              // Named elements for the cross-state table, measured in the state the PNG shows. A page that
              // breaks the measurement gets an empty list, never a failed shot.
              if (shot.status === 'ok') {
                const elements = await page.evaluate(MEASURE_ELEMENTS).catch(() => []);
                elementShots.push({ state: target.state, theme, bp, elements });
              }
              // Axe only for shots that have a PNG, so a FAIL line always points at a file.
              if (shot.status === 'ok') {
                try {
                  axeShots.push({ state: target.state, theme, bp, violations: await analyze(page) });
                } catch (err) {
                  shot.status = 'error';
                  shot.error = `axe failed: ${String(err.message).split('\n')[0]}`;
                }
              }
              // N6: gaps off the host's scale, and groups looser inside than outside (spacing.mjs). A warning only.
              if (spacing && shot.status === 'ok') {
                const found = await page.evaluate(spacingScript(spacing)).catch(() => null);
                if (found && (found.offScale.length || found.proximity.length || found.partsLeftOut)) shot.spacing = found;
              }
              // C106: a part that stands alone off center on a narrow window (centering.mjs). A warning only.
              if (width < NARROW && shot.status === 'ok') {
                const room = await page.evaluate(OFF_CENTER).catch(() => null);
                if (room && room.list.length) {
                  shot.offCenter = room.list;
                  if (room.more) shot.offCenterMore = room.more;
                }
              }
              // U52: the parts this target draws, against their Figma frames (frames.mjs). A warning only.
              if (figma && target.frames && bp !== WIDE.bp && shot.status === 'ok') {
                const found = await compareFrames({ page, browser, target, theme, bp, figma, slugDir });
                if (found.length) shot.frames = found;
              }
              // Controls that are drawn and cannot be reached (reach.mjs), then the click-through probe (probe.mjs).
              // Last, because they scroll and click. Warnings only: a page that breaks them gets no list, never a
              // failed shot. On by default since U47 (it caught all four replayed portfolio bugs); --no-reach skips it.
              if (reachOn && shot.status === 'ok') {
                const reach = await page.evaluate(UNREACHABLE).catch(() => null);
                if (reach && reach.list.length) {
                  shot.unreachable = reach.list;
                  if (reach.more) shot.unreachableMore = reach.more;
                }
                const frame = [];
                for (const f of page.frames()) frame.push(...((await f.evaluate(FRAME_CONTROLS).catch(() => null)) || []));
                frameOf.set(`${target.state}|${theme}|${bp}`, frame);
                // It clicks, so once per width (light theme), and the deep part (every control, covered ones) at the
                // widest width only: the strip check is the one that needs a phone. Never deep on a Storybook story:
                // a story is a mock whose buttons are meant to do nothing, so only a real page can show a dead one.
                if (theme === 'light') {
                  const reload = async () => {
                    await page.goto(targetUrl(target, plan.baseUrl, theme), { waitUntil: 'load' });
                    await waitUntilReady(page, target, plan.baseUrl);
                    await applySetup(page, target.setup);
                    await page.evaluate(SETTLE_MOTION).catch(() => {});
                  };
                  const deep = bp === widest && !isStoryFrame(target.url, plan.baseUrl);
                  const found = await probeShot(page, { reload, deep }).catch(() => null);
                  if (found && (found.dead.length || found.lost.length || found.strips.length)) shot.probe = found;
                }
              }
            }
          } finally {
            await page.close();
          }
          if (target.scale === 2 && shot.status === 'ok') {
            Object.assign(shot, await shoot2x(browser, { plan, target, theme, bp, width, fixturesDir, slugDir }));
          }
          // Opt-in motion mode: only for a target with a `motion` key and only for the theme and breakpoint
          // combinations it lists. A shot whose still failed gets not-checked entries saying so, never nothing.
          if (target.motion && target.motion.shots.some((s) => s.theme === theme && s.bp === bp)) {
            if (shot.status !== 'ok') {
              shot.motion = motionSkipped(target.motion, `still shot failed: ${shot.status}${shot.error ? ` (${shot.error})` : ''}`);
            } else if (isStoryFrame(target.url, plan.baseUrl)) {
              shot.motion = motionUnsupported(target.motion);
            } else {
              // Each motion capture gets its own context: the fake clock it installs belongs to the context
              // and would freeze the page timers (axe, the next target) of any page that shares it.
              const makeContext = async (extra = {}) => {
                const c = await browser.newContext({ ...screen(bp, width), colorScheme: theme, bypassCSP: true, ...extra });
                try {
                  if (fixturesDir) await installFixtureRoutes(c, plan.baseUrl, fixturesDir);
                  await c.addInitScript(initScript(theme));
                } catch (err) {
                  await c.close().catch(() => {});
                  throw err;
                }
                return c;
              };
              shot.motion = await runMotion({
                browser, makeContext, target, theme, bp, tokens: motionTokens, slugDir,
                reapply: reapplyScript(theme), targetUrl: targetUrl(target, plan.baseUrl, theme),
              });
            }
          }
          shots.push(shot);
        }
        await context.close();
      }
    }
  } finally {
    await browser.close();
  }

  const axe = buildAxe(plan.slug, axeShots);
  const axePath = await writeAxe(slugDir, axe);
  const crossStatePath = await writeCrossState(slugDir, plan.slug, elementShots);
  // Two states, one picture: a setup that did not take effect (a scroll that changed nothing, a click that
  // missed) gives the same PNG as another state. Said as a warning, since two states can honestly look alike.
  // Not on the tablet: a touch screen has no hover, so a hover state looks like the default there.
  const warnings = unsureServer ? [unsureServer] : [];
  const seenPng = new Map();
  for (const s of shots.filter((x) => x.status === 'ok' && x.bp !== 'tablet')) {
    const key = `${s.theme}.${s.bp}.${createHash('sha256').update(await readFile(path.join(slugDir, s.path))).digest('hex')}`;
    if (seenPng.has(key)) warnings.push(`${s.path} is pixel-identical to ${seenPng.get(key)}: two states, one picture. Check that the setup of "${s.state}" took effect.`);
    else seenPng.set(key, s.path);
  }
  // One line per state and element, not one per shot: the same page shows it in every theme and width.
  const focusedShots = new Map();
  for (const s of shots.filter((x) => x.status === 'ok' && x.focusOnLoad)) {
    const key = JSON.stringify([s.state, s.focusOnLoad]);
    focusedShots.set(key, [...(focusedShots.get(key) || []), s.path]);
  }
  for (const [key, paths] of focusedShots) {
    const [state, el] = JSON.parse(key);
    warnings.push(`${state} loads with a focus ring on ${el}, before anyone touched the page (${paths.length} shots, first ${paths[0]}). Don't move focus on page load, unless the SPEC asks for it (failures.md F93).`);
  }
  warnings.push(...reachWarnings(shots));
  warnings.push(...probeWarnings(shots));
  warnings.push(...frameWarnings(shots, frameOf, plan.targets.filter((t) => t.twin).map((t) => [t.state, t.twin])));
  warnings.push(...spacingWarnings(shots, spacing));
  warnings.push(...centeringWarnings(shots));
  warnings.push(...frameDriftWarnings(shots, figma));
  // A failed motion check the SPEC's G11 line excepts stays "fail" and carries the SPEC's reason beside it.
  const excepted = applyExceptions(shots, exceptions);
  const toolFailures = [];
  if (net.limited.length) {
    const paths = [...new Set(net.limited.map((r) => r.path || r.url))];
    const reason = `the app answered 429 (rate limited) ${net.limited.length} times during the render (${paths.slice(0, 3).join(', ')}); shots and films taken after it show the limit, not the design. Wait for the limit to reset or raise it for local runs, then render again`;
    toolFailures.push({ reason });
    warnings.push(`Tool failure: ${reason}. This is the render tool's failure, not the design's: it goes to .atelier/tool-bugs.md, never to Owed.`);
    await noteToolBug({ tool: 'render', slug: plan.slug, reason });
  }
  const manifest = buildManifest({ plan, shots, axe: axe.totals, crossState: path.basename(crossStatePath), warnings });
  if (toolFailures.length) manifest.toolFailures = toolFailures;
  if (host) manifest.host = { file: host.file, widths, spacing, ...(figma ? { figma: { file: figma.file, list: figma.list, limit: figma.limit } } : {}) };
  const manifestPath = await writeManifest(slugDir, manifest);
  return { plan, slugDir, shots, manifest, manifestPath, axe, axePath, crossStatePath, excepted, widths };
}
