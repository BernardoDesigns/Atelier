// Task walk core. One Chromium page, one prototype, one task. The agent acts through the methods of Walk
// and sees what a person at the screen would see: a viewport screenshot and a short outline of labels.
// There is no protocol code here (walk-mcp.mjs wraps this) and no server: a prototype is either reached at
// baseUrl (probed, never started) or served from a folder by route interception, like the render harness.
import { createHash } from 'node:crypto';
import { lstat, mkdir, readFile, readdir, rename, rm, stat, writeFile } from 'node:fs/promises';
import path from 'node:path';
import { chromium } from 'playwright';
import { goodBy, PlanError, PRESS_KEYS, slugify } from './plan.mjs';
import { BROWSER_ARGS, installFixtureRoutes, probe as probeBase, UnreachableError } from './run.mjs';
import { checkServer } from './worktree.mjs';
import { noteToolBug, PreflightError, preflightReason, watchResponses } from './preflight.mjs';

export { PlanError, UnreachableError, PreflightError };

export const WALK_DEFAULTS = {
  maxSteps: 30,
  stepCeiling: 60,
  viewport: { width: 1280, height: 800 },
  out: '.atelier/walk',
  start: '/',
  plan: '.atelier/walk-plan.json',
};
export const KEYS = PRESS_KEYS;
export const OUTLINE_CAP = 120;

const CLICK_TIMEOUT = 2000;
const NAV_WAIT = 8000; // a slow page load is waited for this long before the walk looks at what is there
const HANG_MS = 4000; // any single page call that takes longer than this means the page stopped responding
const REST_MS = 3000; // after a drag or a key, movement that has not come to rest by then is looked at as it is
// Rest is three pictures in a row, 100ms apart, that are the same. Two are not enough: a pulse looks the same just
// before and just after its peak. When time runs out on two alike, one more picture decides.
export async function comesToRest(shot, { ms = REST_MS, gap = 100 } = {}) {
  const until = Date.now() + ms;
  let last = await shot();
  let alike = 1;
  while (Date.now() < until || alike > 1) {
    await sleep(gap);
    const now = await shot();
    alike = now.equals(last) ? alike + 1 : 1;
    if (alike === 3) return true;
    last = now;
  }
  return false;
}
const CLOSE_WAIT = 3000; // shutdown waits this long for an action in flight
const TYPED_MAX = 500;
const WHY_MAX = 300;
const NOTE_MAX = 1000;
const REJECTED_KEEP = 500;
const PLAN_KEYS = ['slug', 'baseUrl', 'fixturesDir', 'start', 'task', 'doneWhen', 'maxSteps', 'viewport', 'out', 'preflight'];

// ---- plan ----

const bad = (msg) => new PlanError(`Invalid walk plan: ${msg}`);

// Returns a normalised copy. Throws PlanError with a single-line message, like validatePlan does for renders.
export function validateWalkPlan(plan, { allowOutside = false } = {}) {
  if (!plan || typeof plan !== 'object' || Array.isArray(plan)) throw bad('expected a JSON object');
  for (const k of Object.keys(plan)) {
    if (!PLAN_KEYS.includes(k)) throw bad(`unknown key "${k}" (use ${PLAN_KEYS.join(', ')})`);
  }
  for (const key of ['slug', 'baseUrl', 'task']) {
    if (plan[key] === undefined || plan[key] === null || plan[key] === '') throw bad(`missing "${key}"`);
  }
  if (typeof plan.baseUrl !== 'string') throw bad('"baseUrl" must be a string');
  let base;
  try {
    base = new URL(plan.baseUrl);
  } catch {
    throw bad(`"baseUrl" is not a URL: ${plan.baseUrl}`);
  }
  if (base.protocol === 'file:') throw bad('"baseUrl" must be http or https; file: URLs are not allowed');
  if (base.protocol !== 'http:' && base.protocol !== 'https:') throw bad('"baseUrl" must be http or https');
  if (typeof plan.slug !== 'string' || slugify(plan.slug) !== plan.slug) {
    throw bad('"slug" may only contain letters, digits, "-" and "_"');
  }
  if (typeof plan.task !== 'string' || !plan.task.trim()) throw bad('"task" must be a non-empty string');
  const task = plan.task.trim();
  if (task.length > 600) throw bad('"task" is too long; give one or two sentences (600 characters at most)');

  let fixturesDir = null;
  // null counts as absent, so a normalised plan validates again unchanged
  if (plan.fixturesDir !== undefined && plan.fixturesDir !== null) {
    if (typeof plan.fixturesDir !== 'string' || !plan.fixturesDir.trim()) throw bad('"fixturesDir" must be a folder path');
    fixturesDir = plan.fixturesDir;
  }
  let start = WALK_DEFAULTS.start;
  if (plan.start !== undefined) {
    if (typeof plan.start !== 'string' || !plan.start.startsWith('/') || plan.start.startsWith('//')) {
      throw bad('"start" must be a path on baseUrl that begins with "/", such as "/" or "/home"');
    }
    start = plan.start;
  }
  let doneWhen = null;
  if (plan.doneWhen !== undefined && plan.doneWhen !== null) {
    const d = plan.doneWhen;
    if (!d || typeof d !== 'object' || Array.isArray(d)) throw bad('"doneWhen" must be an object like {"text":"Saved"}');
    const keys = Object.keys(d);
    if (keys.length === 0) throw bad('"doneWhen" needs at least one of text, all, any, selector, urlPath');
    for (const k of keys) {
      if (!['text', 'all', 'any', 'selector', 'urlPath'].includes(k)) throw bad(`"doneWhen" has an unknown key "${k}" (use text, all, any, selector or urlPath)`);
      if (k === 'any') {
        // U56: one done text per fair route, when the task can end on more than one screen (Canon S1c)
        if (!Array.isArray(d.any) || d.any.length < 2 || !d.any.every((s) => typeof s === 'string' && s.trim())) {
          throw bad('"doneWhen.any" must list two or more non-empty strings, one per fair route, like ["Saved", "Sent for review"]');
        }
      } else if (k === 'all') {
        // every string must be on the page at once: the SPEC's Core task done when: "A" + "B"
        if (!Array.isArray(d.all) || d.all.length === 0 || !d.all.every((s) => typeof s === 'string' && s.trim())) {
          throw bad('"doneWhen.all" must be a non-empty list of non-empty strings, like ["Saved", "Email only"]');
        }
      } else if (typeof d[k] !== 'string' || !d[k]) throw bad(`"doneWhen.${k}" must be a non-empty string`);
    }
    if ([d.text, d.all, d.any].filter((v) => v !== undefined).length > 1) throw bad('"doneWhen" takes one of text, all or any');
    if (d.urlPath !== undefined && !d.urlPath.startsWith('/')) throw bad('"doneWhen.urlPath" must begin with "/"');
    doneWhen = { ...d, ...(d.all ? { all: [...d.all] } : {}), ...(d.any ? { any: [...d.any] } : {}) };
  }
  let maxSteps = WALK_DEFAULTS.maxSteps;
  if (plan.maxSteps !== undefined) {
    if (!Number.isInteger(plan.maxSteps) || plan.maxSteps < 1) throw bad('"maxSteps" must be a whole number of 1 or more');
    if (plan.maxSteps > WALK_DEFAULTS.stepCeiling) throw bad(`"maxSteps" is over the ceiling of ${WALK_DEFAULTS.stepCeiling}`);
    maxSteps = plan.maxSteps;
  }
  let viewport = { ...WALK_DEFAULTS.viewport };
  if (plan.viewport !== undefined) {
    const v = plan.viewport;
    const okSide = (n) => Number.isInteger(n) && n >= 240 && n <= 4000;
    if (!v || typeof v !== 'object' || Array.isArray(v) || !okSide(v.width) || !okSide(v.height) || Object.keys(v).some((k) => k !== 'width' && k !== 'height')) {
      throw bad('"viewport" must be {"width": n, "height": n} with whole numbers from 240 to 4000');
    }
    viewport = { width: v.width, height: v.height };
  }
  let out = WALK_DEFAULTS.out;
  if (plan.out !== undefined) {
    if (typeof plan.out !== 'string' || !plan.out.trim()) throw bad('"out" must be a folder path');
    out = plan.out;
  }
  if (!allowOutside && (path.isAbsolute(out) || out.split(/[\\/]/).includes('..'))) {
    throw bad(`"out" must be a relative path without ".." (got ${out}); pass --allow-outside to override`);
  }
  // U56: what the first page must ask for before the walk can measure the task, e.g. {"requests": ["/api/suggested"]}
  let preflight = null;
  if (plan.preflight !== undefined && plan.preflight !== null) {
    const f = plan.preflight;
    const okList = f && typeof f === 'object' && !Array.isArray(f) && Object.keys(f).every((k) => k === 'requests')
      && Array.isArray(f.requests) && f.requests.length > 0 && f.requests.every((r) => typeof r === 'string' && r.startsWith('/') && r.length > 1);
    if (!okList) throw bad('"preflight" must be {"requests": ["/path", ...]}, the paths the first page must ask for');
    preflight = { requests: [...f.requests] };
  }
  return { slug: plan.slug, baseUrl: plan.baseUrl, fixturesDir, start, task, doneWhen, maxSteps, viewport, out, preflight };
}

export async function loadWalkPlan(file = WALK_DEFAULTS.plan, opts) {
  let text;
  try {
    text = await readFile(file, 'utf8');
  } catch {
    throw new PlanError(`Cannot read walk plan file: ${file}`);
  }
  let json;
  try {
    json = JSON.parse(text);
  } catch {
    throw new PlanError(`Walk plan file is not valid JSON: ${file}`);
  }
  return validateWalkPlan(json, opts);
}

// ---- code that runs inside the page ----
// Passed to page.evaluate, so it must stay self-contained.
//
// mode "outline": what a person at the screen can see and act on, in document order. Hidden things (display
// none, visibility hidden, aria-hidden, inert, opacity 0, visually hidden "sr-only" patterns, zero size,
// covered by something on top) and anything outside the viewport are left out. A control's name is its
// VISIBLE text (or a visible label for a field); what is only announced (aria-label, title, hidden text,
// alt) is reported separately. Elements are kept in a page-side list so a ref can find them again; nothing
// is written into the page's markup.
// mode "done": the doneWhen text, every string in all, and selector, against what a person sees right now: inside
// the viewport and not cut away by a clipping ancestor (see seenIn). Text further down the page does not count
// until it is scrolled to (finding 11).
// Exported for render/src/freeze.mjs, which embeds this exact function in a frozen replay so "done" means the same.

// In the page: one scroll step. A full step is the screen less 100px. While a pinned section or a scroll-linked
// animation is in view the step is short, a quarter of the screen, so the stages of a scrub are each seen and not
// jumped past. `short` given (a frozen replay) repeats what the walk did; left out, the page decides.
export function scrollStep(arg) {
  const vh = window.innerHeight;
  const inView = (r) => r.height > 0 && r.bottom > 0 && r.top < vh;
  const staged = () => {
    for (const a of document.getAnimations()) {
      if (typeof ViewTimeline === 'undefined' || !(a.timeline instanceof ViewTimeline) || !a.effect || !a.effect.target) continue;
      const p = a.effect.getComputedTiming().progress;
      if (p > 0 && p < 1 && inView(a.effect.target.getBoundingClientRect())) return true;
    }
    // Pinned: a sticky element at least half the screen tall, in view, with a parent tall enough to hold it there.
    for (const el of document.querySelectorAll('*')) {
      if (!el.parentElement || getComputedStyle(el).position !== 'sticky') continue;
      const r = el.getBoundingClientRect();
      if (r.height >= vh / 2 && inView(r) && el.parentElement.getBoundingClientRect().height >= r.height + vh / 4) return true;
    }
    return false;
  };
  const short = arg.short === undefined ? staged() : arg.short;
  const step = short ? Math.max(50, Math.round(vh / 4)) : Math.max(100, vh - 100);
  const was = window.scrollY;
  window.scrollBy({ top: arg.direction === 'down' ? step : -step, left: 0, behavior: 'instant' });
  return { moved: window.scrollY !== was, short };
}

export function probe(arg) {
  const vw = window.innerWidth;
  const vh = window.innerHeight;
  const squash = (s) => String(s == null ? '' : s).replace(/\s+/g, ' ').trim();
  const trunc = (s, n) => (s.length > n ? s.slice(0, n - 1) + '…' : s);
  const CV = { checkOpacity: true, checkVisibilityCSS: true, opacityProperty: true, visibilityProperty: true };
  const SKIP = new Set(['SCRIPT', 'STYLE', 'TEMPLATE', 'NOSCRIPT', 'HEAD', 'IFRAME', 'OBJECT', 'EMBED']);
  const FIELD = new Set(['INPUT', 'SELECT', 'TEXTAREA']);
  const WIDGETS = new Set([
    'link', 'button', 'checkbox', 'radio', 'switch', 'textbox', 'searchbox', 'combobox', 'listbox', 'slider',
    'spinbutton', 'tab', 'menuitem', 'menuitemcheckbox', 'menuitemradio', 'option', 'treeitem',
  ]);
  const OTHER = new Set(['heading', 'status', 'alert', 'log', 'dialog', 'alertdialog']);
  const INNER = 'a[href],button,input,select,textarea,summary,[role=button],[role=link],[role=checkbox],[role=switch],[role=tab],[role=menuitem],[tabindex]';

  // ---- what is visible ----
  const ownHidden = (el, cs) => {
    if (cs.display === 'none' || parseFloat(cs.opacity) === 0 || el.getAttribute('aria-hidden') === 'true' || el.inert) return true;
    const r = el.getBoundingClientRect();
    if (cs.clip && /^rect\((0(px)?[,\s]*){4}\)$/.test(cs.clip)) return true;
    if (cs.clipPath && /^inset\((50|100)%/.test(cs.clipPath)) return true;
    if ((cs.overflowX !== 'visible' || cs.overflowY !== 'visible') && r.width <= 1 && r.height <= 1) return true;
    if ((cs.position === 'absolute' || cs.position === 'fixed') && (r.right + window.scrollX <= 0 || r.bottom + window.scrollY <= 0)) return true;
    return false;
  };
  const memo = new Map();
  const hiddenOf = (el) => {
    if (!el || el === document.documentElement) return false;
    if (memo.has(el)) return memo.get(el);
    const h = ownHidden(el, getComputedStyle(el)) || hiddenOf(el.parentElement);
    memo.set(el, h);
    return h;
  };
  const range = document.createRange();
  const textRects = (node) => {
    range.selectNodeContents(node);
    return [...range.getClientRects()].filter((r) => r.width >= 1 && r.height >= 1);
  };
  // Clipping: something inside an ancestor with overflow other than visible is only seen where it meets that
  // ancestor's box, so a collapsed accordion (max-height 0) or a slide outside its track is not visible.
  const meets = (a, b) => a.left < b.right && a.right > b.left && a.top < b.bottom && a.bottom > b.top;
  const clipMemo = new Map();
  const clipsAround = (el) => {
    // the clipping boxes that apply to the children of el
    if (clipMemo.has(el)) return clipMemo.get(el);
    let list = [];
    if (el !== document.documentElement) {
      list = el.parentElement ? clipsAround(el.parentElement) : [];
      if (el !== document.body) {
        const cs = getComputedStyle(el);
        const r = el.getBoundingClientRect();
        if (cs.display !== 'contents' && (cs.overflowX !== 'visible' || cs.overflowY !== 'visible')) list = [...list, r];
        // clip-path: inset(top right bottom left) is a box too. Other shapes are not read.
        const inset = /^inset\(([^)]*)\)/.exec(cs.clipPath || '');
        if (inset) {
          const v = inset[1].split(' round ')[0].trim().split(/\s+/);
          const px = (s, of) => (s.endsWith('%') ? (parseFloat(s) / 100) * of : parseFloat(s)) || 0;
          const [t, ri = t, b = t, l = ri] = v;
          list = [...list, { left: r.left + px(l, r.width), top: r.top + px(t, r.height), right: r.right - px(ri, r.width), bottom: r.bottom - px(b, r.height) }];
        }
      }
    }
    clipMemo.set(el, list);
    return list;
  };
  // Seen by a person at the screen: after the viewport and every clipping ancestor have cut it, at least half of
  // one of its boxes is left (half the viewport is enough for a box bigger than that). A line waiting behind a
  // clip edge, a slide pushed out of its track by a transform and anything off screen are not seen.
  const VIEW = { left: 0, top: 0, right: vw, bottom: vh };
  const cut = (r, c) => ({ left: Math.max(r.left, c.left), top: Math.max(r.top, c.top), right: Math.min(r.right, c.right), bottom: Math.min(r.bottom, c.bottom) });
  const seenIn = (rects, parent) => {
    const clips = [VIEW, ...clipsAround(parent)];
    return rects.some((r) => {
      const v = clips.reduce(cut, r);
      return v.right > v.left && v.bottom > v.top && (v.right - v.left) * (v.bottom - v.top) >= 0.5 * Math.min(r.width * r.height, vw * vh);
    });
  };
  const clippedIn = (rects, parent) => {
    const clips = clipsAround(parent);
    return rects.some((r) => clips.every((c) => meets(r, c)));
  };
  const textVisible = (node) => {
    const p = node.parentElement;
    if (!p || SKIP.has(p.tagName) || hiddenOf(p) || !p.checkVisibility(CV)) return false;
    const rects = textRects(node);
    return rects.length > 0 && clippedIn(rects, p);
  };
  const elVisible = (el) => {
    if (hiddenOf(el) || !el.checkVisibility(CV)) return false;
    const r = el.getBoundingClientRect();
    return r.width >= 1 && r.height >= 1 && (!el.parentElement || clippedIn([r], el.parentElement));
  };
  const textNodes = (fn) => {
    const w = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT);
    for (let n = w.nextNode(); n; n = w.nextNode()) if (n.nodeValue.trim()) fn(n);
  };

  // The text on screen right now as [position, text] pairs, for telling whether the page changed. The position
  // (child indexes from <body>) lets the walk follow one text node between samples.
  const placeOf = (node) => {
    const parts = [];
    for (let n = node; n && n !== document.body && n.parentNode; n = n.parentNode) parts.push(Array.prototype.indexOf.call(n.parentNode.childNodes, n));
    return parts.join('.');
  };
  const viewEntries = () => {
    const out = [];
    if (document.body) {
      textNodes((n) => {
        if (textVisible(n) && seenIn(textRects(n), n.parentElement)) out.push([placeOf(n), squash(n.nodeValue)]);
      });
    }
    return out;
  };
  if (arg.mode === 'text') return { viewText: viewEntries() };

  if (arg.mode === 'done') {
    const out = {};
    if (arg.text !== undefined || arg.all !== undefined) {
      let all = '';
      if (document.body) textNodes((n) => { if (textVisible(n) && seenIn(textRects(n), n.parentElement)) all += n.nodeValue + ' '; });
      all = squash(all);
      if (arg.text !== undefined) out.text = all.includes(squash(arg.text));
      if (arg.all !== undefined) out.all = arg.all.every((s) => all.includes(squash(s)));
    }
    if (arg.selector !== undefined) {
      out.selector = [...document.querySelectorAll(arg.selector)].some((el) => elVisible(el) && seenIn([el.getBoundingClientRect()], el.parentElement || el));
    }
    return out;
  }

  // ---- outline ----
  const roleOf = (el) => {
    const explicit = squash(el.getAttribute('role')).split(' ')[0].toLowerCase();
    if (explicit && (WIDGETS.has(explicit) || OTHER.has(explicit))) return explicit;
    const tag = el.tagName;
    if (tag === 'A') return el.hasAttribute('href') ? 'link' : null;
    if (tag === 'BUTTON' || tag === 'SUMMARY') return 'button';
    if (tag === 'SELECT') return el.multiple || el.size > 1 ? 'listbox' : 'combobox';
    if (tag === 'TEXTAREA') return 'textbox';
    if (tag === 'DIALOG') return 'dialog';
    if (/^H[1-6]$/.test(tag)) return 'heading';
    if (tag === 'INPUT') {
      const t = (el.getAttribute('type') || 'text').toLowerCase();
      if (t === 'hidden') return null;
      if (t === 'checkbox' || t === 'radio') return t;
      if (t === 'range') return 'slider';
      if (t === 'number') return 'spinbutton';
      if (t === 'search') return 'searchbox';
      if (t === 'button' || t === 'submit' || t === 'reset' || t === 'image') return 'button';
      return 'textbox';
    }
    const live = el.getAttribute('aria-live');
    if (live === 'polite' || live === 'assertive') return 'status';
    return null;
  };

  // The text a sighted person reads inside an element.
  const vtext = (el) => {
    let s = '';
    for (const n of el.childNodes) {
      if (n.nodeType === 3) {
        if (!n.nodeValue.trim()) s += ' ';
        else if (textVisible(n)) s += n.nodeValue;
      } else if (n.nodeType === 1) {
        if (SKIP.has(n.tagName) || FIELD.has(n.tagName)) continue;
        const cs = getComputedStyle(n);
        if (cs.display === 'none' || hiddenOf(n)) continue;
        const part = vtext(n);
        s += cs.display.startsWith('inline') ? part : ' ' + part + ' ';
      }
    }
    return s;
  };

  // What a sighted person reads as the control's label: its visible text, or a visible label for a field.
  const visibleName = (el) => {
    const tag = el.tagName;
    if (tag === 'INPUT') {
      const t = (el.getAttribute('type') || 'text').toLowerCase();
      if (t === 'submit' || t === 'button' || t === 'reset') return squash(el.value) || (t === 'submit' ? 'Submit' : t === 'reset' ? 'Reset' : '');
      if (t === 'image') return '';
    }
    if (FIELD.has(tag)) {
      let t = squash([...(el.labels || [])].filter((l) => !hiddenOf(l)).map(vtext).join(' '));
      const lb = el.getAttribute('aria-labelledby');
      if (!t && lb) {
        t = squash(lb.split(/\s+/).map((id) => document.getElementById(id)).filter((n) => n && !hiddenOf(n)).map(vtext).join(' '));
      }
      if (!t && el.value === '') t = squash(el.getAttribute('placeholder'));
      return t;
    }
    return squash(vtext(el));
  };

  // What a screen reader announces. Only used to say that a control has no visible label but is announced.
  const contentText = (el) => {
    let s = '';
    for (const n of el.childNodes) {
      if (n.nodeType === 3) {
        s += n.nodeValue;
        continue;
      }
      if (n.nodeType !== 1 || SKIP.has(n.tagName)) continue;
      const cs = getComputedStyle(n);
      if (cs.display === 'none' || cs.visibility === 'hidden' || n.getAttribute('aria-hidden') === 'true') continue;
      const lab = n.getAttribute('aria-label');
      let part;
      if (lab) part = lab;
      else if (n.tagName === 'IMG') part = n.getAttribute('alt') || '';
      else if (n.tagName.toLowerCase() === 'svg') {
        const t = n.querySelector(':scope > title');
        part = t ? t.textContent : '';
      } else if (FIELD.has(n.tagName)) part = '';
      else part = contentText(n);
      s += cs.display.startsWith('inline') ? part : ' ' + part + ' ';
    }
    return s;
  };
  const announcedName = (el) => {
    const lb = el.getAttribute('aria-labelledby');
    if (lb) {
      const t = squash(lb.split(/\s+/).map((id) => document.getElementById(id)).filter(Boolean).map((n) => n.textContent).join(' '));
      if (t) return t;
    }
    const al = squash(el.getAttribute('aria-label'));
    if (al) return al;
    const tag = el.tagName;
    if (tag === 'INPUT') {
      const t = (el.getAttribute('type') || 'text').toLowerCase();
      if (t === 'image') {
        const alt = squash(el.getAttribute('alt'));
        if (alt) return alt;
      }
    }
    if (el.labels && el.labels.length) {
      const t = squash([...el.labels].map(contentText).join(' '));
      if (t) return t;
    }
    if (FIELD.has(tag)) return squash(el.getAttribute('title')) || squash(el.getAttribute('placeholder'));
    return squash(contentText(el)) || squash(el.getAttribute('title'));
  };

  const statesOf = (el, role) => {
    const s = [];
    const nativeDisabled = !!el.matches(':disabled');
    if (nativeDisabled || el.getAttribute('aria-disabled') === 'true') s.push('disabled');
    if (role === 'checkbox' || role === 'radio' || role === 'switch' || role === 'menuitemcheckbox' || role === 'menuitemradio') {
      const native = el instanceof HTMLInputElement && (el.type === 'checkbox' || el.type === 'radio');
      const mixed = native ? el.indeterminate : el.getAttribute('aria-checked') === 'mixed';
      const checked = native ? el.checked : el.getAttribute('aria-checked') === 'true';
      s.push(mixed ? 'mixed' : checked ? 'checked' : 'unchecked');
    }
    const exp = el.getAttribute('aria-expanded');
    if (exp === 'true' || exp === 'false') s.push(exp === 'true' ? 'expanded' : 'collapsed');
    else if (el.tagName === 'SUMMARY' && el.parentElement && el.parentElement.tagName === 'DETAILS') s.push(el.parentElement.open ? 'expanded' : 'collapsed');
    const cur = el.getAttribute('aria-current');
    if (cur && cur !== 'false') s.push('current');
    if (el.getAttribute('aria-selected') === 'true') s.push('selected');
    const pr = el.getAttribute('aria-pressed');
    if (pr === 'true' || pr === 'mixed') s.push(pr === 'true' ? 'pressed' : 'mixed');
    if (el.required || el.getAttribute('aria-required') === 'true') s.push('required');
    if (el.getAttribute('aria-invalid') === 'true') s.push('invalid');
    if (el.readOnly) s.push('read-only');
    if (role === 'textbox' || role === 'searchbox' || role === 'spinbutton' || role === 'slider' || role === 'combobox') {
      let val = '';
      if (el.tagName === 'SELECT') val = [...el.selectedOptions].map((o) => squash(o.textContent)).join(', ');
      else if (typeof el.value === 'string') val = el.type === 'password' ? '•'.repeat(el.value.length) : el.value;
      val = squash(val);
      if (val) s.push('value "' + trunc(val, 60).replace(/"/g, "'") + '"');
    }
    return { states: s, nativeDisabled };
  };

  const items = [];
  const els = [];

  const onScreen = (el) => {
    if (hiddenOf(el) || !el.checkVisibility(CV)) return false;
    const r = el.getBoundingClientRect();
    if (r.width < 2 || r.height < 2) return false;
    if (r.bottom <= 0 || r.top >= vh || r.right <= 0 || r.left >= vw) return false;
    if (el.parentElement && !clippedIn([r], el.parentElement)) return false;
    const cx = (Math.max(r.left, 0) + Math.min(r.right, vw)) / 2;
    const cy = (Math.max(r.top, 0) + Math.min(r.bottom, vh)) / 2;
    const hit = document.elementFromPoint(cx, cy);
    return !!hit && (el.contains(hit) || hit.contains(el));
  };

  const visit = (el, inside) => {
    if (SKIP.has(el.tagName)) return;
    const cs = getComputedStyle(el);
    if (cs.display === 'none' || el.getAttribute('aria-hidden') === 'true' || el.inert || parseFloat(cs.opacity) === 0) return;
    let childInside = inside;
    const role = roleOf(el);
    if (role === 'heading') {
      if (onScreen(el)) {
        const name = squash(vtext(el));
        const level = Number(el.getAttribute('aria-level')) || (/^H[1-6]$/.test(el.tagName) ? Number(el.tagName[1]) : 2);
        if (name) items.push({ kind: 'heading', level, name: trunc(name, 100) });
      }
    } else if (role === 'status' || role === 'alert' || role === 'log') {
      if (el.getAttribute('aria-live') !== 'off' && onScreen(el)) {
        const text = squash(vtext(el));
        if (text) items.push({ kind: 'status', role, name: trunc(text, 200) });
      }
    } else if (role === 'dialog' || role === 'alertdialog') {
      if (onScreen(el)) items.push({ kind: 'dialog', role, name: '' });
    } else if (role && WIDGETS.has(role)) {
      if (!inside && onScreen(el)) {
        const { states, nativeDisabled } = statesOf(el, role);
        const name = trunc(visibleName(el), 100);
        const announced = name ? '' : trunc(announcedName(el), 100);
        items.push({ kind: 'widget', role, name, announced, states, nativeDisabled, idx: els.length });
        els.push(el);
      }
      childInside = true;
    } else if (!role && !inside && cs.cursor === 'pointer' && !['HTML', 'BODY', 'MAIN'].includes(el.tagName)) {
      const parent = el.parentElement;
      const parentPointer = parent && getComputedStyle(parent).cursor === 'pointer';
      if (!parentPointer && !el.querySelector(INNER) && onScreen(el)) {
        const { states, nativeDisabled } = statesOf(el, 'clickable');
        const name = trunc(squash(vtext(el)), 100);
        const announced = name ? '' : trunc(announcedName(el), 100);
        items.push({ kind: 'widget', role: 'clickable', name, announced, states, nativeDisabled, idx: els.length });
        els.push(el);
        childInside = true;
      }
    }
    for (const c of el.children) visit(c, childInside);
  };

  if (document.body) visit(document.body, false);

  const viewText = viewEntries();

  const ae = document.activeElement;
  const focusIdx = ae ? els.indexOf(ae) : -1;
  if (focusIdx >= 0) {
    const it = items.find((i) => i.idx === focusIdx);
    if (it) it.states.push('focused');
  }
  const focusNone = !ae || ae === document.body || ae === document.documentElement;
  Object.defineProperty(window, '__atelierWalkEls', { value: els, configurable: true, writable: true, enumerable: false });
  return { items, viewText, focusIdx, focusNone };
}

// Resolves once the page has had no DOM change for a short quiet window, or at the cap.
function quietWindow() {
  return new Promise((resolve) => {
    let t;
    let cap;
    let mo;
    const done = () => {
      mo.disconnect();
      clearTimeout(t);
      clearTimeout(cap);
      resolve();
    };
    mo = new MutationObserver(() => {
      clearTimeout(t);
      t = setTimeout(done, 150);
    });
    mo.observe(document, { subtree: true, childList: true, attributes: true, characterData: true });
    t = setTimeout(done, 150);
    cap = setTimeout(done, 1200);
  });
}

// Links and forms that would open a new tab stay in this one, and window.open does the same: the walk shows
// one tab.
const INIT_SCRIPT = `(() => {
  document.addEventListener('click', (e) => {
    const a = e.target && e.target.closest ? e.target.closest('a[target]') : null;
    if (a && a.target && a.target !== '_self') a.target = '_self';
  }, true);
  document.addEventListener('submit', (e) => {
    const f = e.target;
    if (f && f.target && f.target !== '_self') f.target = '_self';
    const s = e.submitter;
    if (s && s.formTarget && s.formTarget !== '_self') s.formTarget = '_self';
  }, true);
  window.open = (u) => { if (u) window.location.href = String(u); return null; };
})();`;

// ---- helpers ----

class HangError extends Error {}
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
function withTimeout(promise, ms) {
  let t;
  const timer = new Promise((_, reject) => {
    t = setTimeout(() => reject(new HangError('the page stopped responding')), ms);
  });
  return Promise.race([promise, timer]).finally(() => clearTimeout(t));
}

const iso = () => new Date().toISOString();
const sha = (s) => createHash('sha1').update(s).digest('hex');
const oneLine = (s) => String(s).replace(/\s+/g, ' ').trim();
const pad = (n) => String(n).padStart(2, '0');
const ok = (text, png = null) => ({ isError: false, text, png });
const failed = (text, png = null) => ({ isError: true, text, png });
const rejectedResult = (text) => ({ isError: true, rejected: true, text, png: null });
const diag = (msg) => process.stderr.write(`walk: ${msg}\n`);

// A same-origin response that redirects somewhere else. Returns the place it would go, or null.
export function redirectLeaves(status, location, from, origin) {
  if (!(status >= 300 && status < 400) || !location) return null;
  try {
    const to = new URL(location, from);
    return to.origin === origin ? null : to.href;
  } catch {
    return null;
  }
}

async function refuseSymlink(p) {
  let st;
  try {
    st = await lstat(p);
  } catch {
    return;
  }
  if (st.isSymbolicLink()) throw new UnreachableError(`Refusing to write through a symbolic link: ${p}`);
}

async function cleanSlugDir(slugDir) {
  let names = [];
  try {
    names = await readdir(slugDir);
  } catch {
    return;
  }
  for (const name of names) {
    if (/^step-\d+\.png$/.test(name) || name === 'log.json' || name === 'log.json.tmp') await rm(path.join(slugDir, name), { force: true });
  }
}

const pidAlive = (pid) => {
  if (!Number.isInteger(pid) || pid <= 0) return false;
  try {
    process.kill(pid, 0);
    return true;
  } catch (err) {
    return err.code === 'EPERM';
  }
};

// A lock that is empty or unreadable may have just been created and not written yet: look twice.
const readPid = async (file) => {
  for (let i = 0; i < 2; i++) {
    try {
      const n = Number((await readFile(file, 'utf8')).trim());
      if (Number.isInteger(n)) return n;
    } catch {}
    if (i === 0) await sleep(60);
  }
  return NaN;
};

// One walk per <out>/<slug> at a time. The lock holds the pid and is stale when that process is gone. Taking
// over a stale lock is done under a second exclusive file, with the pid read again inside it, so two processes
// starting together cannot both end up holding the lock.
async function acquireLock(slugDir) {
  const file = path.join(slugDir, 'walk.lock');
  const guard = `${file}.takeover`;
  for (let i = 0; i < 80; i++) {
    try {
      await writeFile(file, String(process.pid), { flag: 'wx' });
      return file;
    } catch (err) {
      if (err.code !== 'EEXIST') throw err;
    }
    const pid = await readPid(file);
    if (pidAlive(pid)) throw new UnreachableError(`Another walk is already using ${slugDir} (pid ${pid}). Wait for it to end or use another slug.`);
    try {
      await writeFile(guard, String(process.pid), { flag: 'wx' });
    } catch (err) {
      if (err.code !== 'EEXIST') throw err;
      // Someone else is taking it over. A guard left by a process that died is dropped after a few seconds.
      try {
        if (Date.now() - (await stat(guard)).mtimeMs > 5000) await rm(guard, { force: true });
      } catch {}
      await sleep(25);
      continue;
    }
    try {
      if (!pidAlive(await readPid(file))) await rm(file, { force: true });
    } finally {
      await rm(guard, { force: true });
    }
  }
  throw new UnreachableError(`Could not take the walk lock in ${slugDir}`);
}

const urlParts = (url) => {
  try {
    const u = new URL(url);
    // A hash that is a route (#/settings, #!/settings) is part of where the walk is; a plain anchor is not.
    const route = /^#[/!]/.test(u.hash) ? u.hash : '';
    return { urlPath: u.pathname + u.search + u.hash, urlPS: u.pathname + u.search + route };
  } catch {
    return { urlPath: String(url), urlPS: String(url) };
  }
};

// What the agent is told when an action fails. Playwright's own messages can quote markup, so they never
// pass through; the raw one goes to stderr when ATELIER_WALK_DEBUG is set.
function friendly(err, what) {
  if (process.env.ATELIER_WALK_DEBUG) diag(`debug (${what}): ${String(err && err.message).split('\n')[0]}`);
  const msg = String((err && err.message) || '');
  if (/closed|crash|Target page/i.test(msg)) return 'The browser page is gone, so nothing could be done.';
  if (what === 'type') {
    if (/cannot be filled|not an <input>|not editable|readonly|not a form control/i.test(msg)) return 'That element cannot be typed into. If it is a switch or a button, click it instead.';
    if (/Timeout/i.test(msg)) return 'Could not type there: the field did not accept input in time (it may be disabled or covered by something else).';
    return 'Could not type there.';
  }
  if (/Timeout/i.test(msg)) return 'The click did not land: the control did not become clickable in time (it may be disabled or covered by something else).';
  return 'The click did not work.';
}

const STOPPED = 'The page stopped responding after that action, so it was reloaded at the address it was on. Anything entered on the page was lost.';
const PRESS_MS = 4000; // a key press that the page does not acknowledge by then has frozen it
const SAMPLE_GAP = 300; // two looks at the on-screen text this far apart tell text that changes by itself

// ---- the walk ----

export class Walk {
  #plan;
  #slugDir;
  #lockFile;
  #origin;
  #onWarn;
  #browser = null;
  #context = null;
  #page = null;
  #openingPage = false;
  #tail = Promise.resolve();
  #startP = null;
  #inflight = 0;
  #navPending = new Set();
  #notes = [];
  #steps = [];
  #rejected = [];
  #seen = new Set();
  #visited = new Set();
  #current = null; // the latest state
  #lastGood = null; // the last same-origin URL the page was on
  #refs = new Map();
  #taskPending = true;
  #outcome = 'abandoned';
  #note = '';
  #done = { atStart: null, atStep: null, now: null, invalid: false };
  #ended = false;
  #closing = false;
  #startedAt = iso();
  #blocked = [];
  #net = { responses: [], limited: [] };
  #limitedSeen = 0;
  #toolFailures = [];
  #preflight = null;
  #live = new Set(); // text nodes seen changing by themselves, as "<address>|<position>"
  #lastSample = null; // the on-screen text of the last measurement: { urlPS, map }
  #inFlight = null; // the acting tool that is running now

  constructor(plan, slugDir, lockFile, { onWarn = diag } = {}) {
    this.#plan = plan;
    this.#slugDir = slugDir;
    this.#lockFile = lockFile;
    this.#origin = new URL(plan.baseUrl).origin;
    this.#onWarn = onWarn;
  }

  get slugDir() { return this.#slugDir; }
  get logPath() { return path.join(this.#slugDir, 'log.json'); }
  get ended() { return this.#ended; }
  get outcome() { return this.#outcome; }
  get steps() { return this.#steps; }
  get blocked() { return this.#blocked; }
  get context() { return this.#context; }
  get refs() { return this.#refs; }
  get rejectedCalls() { return this.#rejected; }

  // ---- start up ----

  // Opens the browser and the first page. Idempotent: the work is done once and the outcome is remembered.
  begin() {
    if (!this.#startP) this.#startP = this.#init().catch((err) => this.#preflightFailed(err));
    return this.#startP;
  }

  // A preflight stop ends the walk before its first step. The failure is the tool's: it goes to
  // .atelier/tool-bugs.md for the Atelier build thread, never to the owner as an owed check.
  async #preflightFailed(err) {
    if (!(err instanceof PreflightError)) throw err;
    this.#preflight = { ok: false, reason: err.reason };
    this.#outcome = 'preflight-failed';
    this.#note = `Preflight: ${err.reason}`;
    await noteToolBug({ tool: 'walk', slug: this.#plan.slug, reason: err.reason });
    await this.#end();
    throw err;
  }

  async #init() {
    const plan = this.#plan;
    if (plan.fixturesDir) {
      let st = null;
      try {
        st = await stat(path.resolve(plan.fixturesDir));
      } catch {}
      if (!st || !st.isDirectory()) throw new PlanError(`Invalid walk plan: "fixturesDir" is not a folder: ${plan.fixturesDir}`);
    } else {
      const unsure = await checkServer(plan.baseUrl);
      if (unsure) this.#onWarn(unsure);
      await probeBase(plan.baseUrl);
    }
    // The signals are the server's to handle (walk-mcp.mjs shuts down in order); Playwright's own handlers would
    // close the browser under an action in flight and exit at once.
    // BROWSER_ARGS: a pointer step compares two screenshots byte for byte, so a picture must not depend on how
    // the browser came to draw it (see run.mjs). Preventive: no walk has been seen to go wrong this way.
    this.#browser = await chromium.launch({ args: BROWSER_ARGS, handleSIGINT: false, handleSIGTERM: false, handleSIGHUP: false });
    this.#context = await this.#browser.newContext({ viewport: plan.viewport, serviceWorkers: 'block' });
    const context = this.#context;
    watchResponses(context, this.#net);
    if (plan.fixturesDir) await installFixtureRoutes(context, plan.baseUrl, path.resolve(plan.fixturesDir));
    // Registered after the fixture routes, so it runs first: other origins are refused here and recorded, the
    // rest goes on to the fixture routes or to the network.
    await context.route('**/*', async (route) => {
      const req = route.request();
      let u;
      try {
        u = new URL(req.url());
      } catch {
        return route.abort();
      }
      let nav = false;
      try {
        nav = req.isNavigationRequest() && req.frame() === this.#page.mainFrame();
      } catch {}
      const refuse = (url) => {
        this.#blocked.push({ url, nav });
        // A page navigation is answered with 204 No Content, which leaves the current page where it is (an
        // abort would replace it with a browser error page). Anything else is simply refused.
        return nav ? route.fulfill({ status: 204 }) : route.abort();
      };
      if (u.origin !== this.#origin) return refuse(req.url());
      if (!plan.fixturesDir && req.resourceType() === 'document') {
        // Live mode: fetch the document with redirects off, so a Location that leaves the origin is refused.
        let res;
        try {
          res = await route.fetch({ maxRedirects: 0 });
        } catch {
          return route.abort();
        }
        const leaves = redirectLeaves(res.status(), res.headers().location, req.url(), this.#origin);
        if (leaves) return refuse(leaves);
        return route.fulfill({ response: res });
      }
      return route.fallback();
    });
    const host = new URL(plan.baseUrl).host;
    await context.routeWebSocket(/.*/, (ws) => {
      let same = false;
      try {
        same = new URL(ws.url()).host === host;
      } catch {}
      if (same && !plan.fixturesDir) return ws.connectToServer();
      this.#blocked.push({ url: ws.url(), nav: false });
      return ws.close({ code: 1008 });
    });
    await context.addInitScript(INIT_SCRIPT);
    const isMainNav = (req) => {
      try {
        return req.isNavigationRequest() && req.frame() === this.#page.mainFrame();
      } catch {
        return false;
      }
    };
    context.on('request', (req) => {
      this.#inflight++;
      if (isMainNav(req)) this.#navPending.add(req);
    });
    const finished = (req) => {
      this.#inflight = Math.max(0, this.#inflight - 1);
      this.#navPending.delete(req);
    };
    context.on('requestfinished', finished);
    context.on('requestfailed', (req) => {
      if (isMainNav(req)) this.#lastFailedNav = req.url();
      finished(req);
    });
    // Any other tab is closed at once; the walk shows one page.
    context.on('page', (p) => {
      if (!this.#openingPage) p.close().catch(() => {});
    });

    await this.#openPage();
    const startUrl = new URL(plan.start, plan.baseUrl).href;
    let response;
    try {
      response = await this.#page.goto(startUrl, { waitUntil: 'load', timeout: 15000 });
    } catch (err) {
      throw new UnreachableError(`The start page did not load: ${oneLine(String(err.message).split('\n')[0])}`);
    }
    if (response && response.status() >= 400) throw new UnreachableError(`The start page answered HTTP ${response.status()}.`);
    if (plan.doneWhen && plan.doneWhen.selector !== undefined) {
      try {
        await this.#page.evaluate((s) => document.querySelector(s), plan.doneWhen.selector);
      } catch {
        throw new PlanError('Invalid walk plan: "doneWhen.selector" is not a valid CSS selector');
      }
    }
    await this.#settle();
    const why = preflightReason({ ...this.#net, blocked: this.#blocked, requests: plan.preflight ? plan.preflight.requests : [] });
    if (why) throw new PreflightError(why);
    this.#preflight = { ok: true, requests: plan.preflight ? plan.preflight.requests : [] };
    this.#limitedSeen = this.#net.limited.length;
    const state = await this.#capture();
    this.#seen.add(state.key);
    this.#visited.add(state.urlPS);
    await writeFile(path.join(this.#slugDir, 'step-00.png'), state.png);
    if (plan.doneWhen) {
      const d = await this.#checkDone();
      this.#done.atStart = d === true;
      this.#done.now = d;
      if (d === true) {
        this.#done.invalid = true;
        this.#onWarn('doneWhen already held before the first step, so it cannot measure this walk (met will be null). Pick a doneWhen that only becomes true when the task is done.');
      }
    }
    await this.#writeLog();
  }

  async #openPage() {
    this.#openingPage = true;
    try {
      this.#page = await this.#context.newPage();
    } finally {
      this.#openingPage = false;
    }
    this.#page.on('dialog', (d) => {
      this.#notes.push(`A browser ${d.type()} said "${oneLine(d.message()).slice(0, 200)}" and was accepted.`);
      d.accept().catch(() => {});
    });
    this.#inflight = 0;
    this.#navPending.clear();
  }

  // A page that stopped responding is replaced by a fresh one at the last same-origin address.
  async #recoverPage() {
    const old = this.#page;
    try {
      await withTimeout(old.close({ runBeforeUnload: false }), 3000);
    } catch {}
    await withTimeout(this.#openPage(), 5000);
    await this.#page.goto(this.#lastGood || new URL(this.#plan.start, this.#plan.baseUrl).href, { waitUntil: 'load', timeout: 10000 });
    await this.#settle().catch(() => {});
  }

  // ---- public tools. Each returns { isError, text, png, rejected? } ----

  look() {
    return this.#queue(async () => {
      if (this.#ended) return this.#reject('look', this.#overText());
      const gate = await this.#ready();
      if (gate) return gate;
      let state;
      let recovered = false;
      try {
        ({ state, recovered } = await this.#captureOrRecover({ drift: true }));
      } catch {
        return this.#fatal();
      }
      if (this.#closing) return failed('The walk was closed.');
      return recovered ? failed(this.#stateText(state, [STOPPED]), state.png) : ok(this.#stateText(state), state.png);
    });
  }

  click(args = {}) { return this.#queue(() => this.#act('click', args)); }
  type(args = {}) { return this.#queue(() => this.#act('type', args)); }
  press(args = {}) { return this.#queue(() => this.#act('press', args)); }
  scroll(args = {}) { return this.#queue(() => this.#act('scroll', args)); }
  pointer(args = {}) { return this.#queue(() => this.#act('pointer', args)); }
  drag(args = {}) { return this.#queue(() => this.#act('drag', args)); }
  back(args = {}) { return this.#queue(() => this.#act('back', args)); }

  finish(args = {}) {
    return this.#queue(async () => {
      if (this.#ended) return this.#reject('finish', this.#overText());
      if (args.outcome !== 'done' && args.outcome !== 'stuck') return this.#reject('finish', 'finish needs outcome "done" or "stuck".');
      if (args.note !== undefined && typeof args.note !== 'string') return this.#reject('finish', 'note must be a string.');
      this.#outcome = args.outcome;
      this.#note = oneLine(args.note || '').slice(0, NOTE_MAX);
      await this.#end();
      return ok(`The walk is over. You said: ${args.outcome}.`);
    });
  }

  // Process end with no finish call: the log stays "abandoned", with the steps so far and a fresh doneWhen
  // check. An action still in flight gets a few seconds, then the browser is closed under it.
  async close() {
    await Promise.race([this.#tail.catch(() => {}), sleep(CLOSE_WAIT)]);
    this.#closing = true;
    if (this.#inFlight && !this.#ended) {
      // The action is dropped, so it never becomes a step. The log says so.
      const lost = `An action was still in flight when the walk was closed (${this.#inFlight}); it is not in the steps.`;
      this.#note = this.#note ? `${this.#note} ${lost}` : lost;
    }
    if (!this.#ended) await this.#end();
  }

  // For scripted walks: the first listed control matching { name, role? } (case-insensitive, whole name).
  find({ name, role } = {}) {
    const want = String(name || '').trim().toLowerCase();
    for (const [ref, e] of this.#refs) {
      if (role && e.role !== role) continue;
      if (e.name.toLowerCase() === want) return { ref, ...e };
    }
    return null;
  }

  // ---- internals ----

  #queue(fn) {
    const run = this.#tail.then(() => fn());
    this.#tail = run.catch(() => {});
    return run;
  }

  #overText() {
    return `The walk is over (outcome: ${this.#outcome}). No more actions are possible.`;
  }

  // The browser starts on first use. A failure is reported to the agent in plain words; the cause goes to stderr.
  async #ready() {
    try {
      await this.begin();
      return null;
    } catch (err) {
      if (!this.#startFailureShown) {
        this.#startFailureShown = true;
        diag(`could not start: ${String((err && err.message) || err).split('\n')[0]}`);
      }
      if (err instanceof PreflightError) {
        return failed(`The walk tool stopped before the first step: ${err.reason}. This is the tool's failure, not the design's. The walk is over: do not try again.`);
      }
      return failed('The prototype could not be opened, so there is nothing to walk.');
    }
  }
  #startFailureShown = false;
  #lastFailedNav = null;

  // A call turned away before anything happened: not a step, but it is logged and it counts toward the cap.
  async #reject(tool, reason) {
    const afterEnd = this.#ended;
    if (this.#rejected.length < REJECTED_KEEP) this.#rejected.push({ afterStep: this.#steps.length, tool, reason, ...(afterEnd ? { afterEnd: true } : {}) });
    let text = reason;
    const counted = this.#rejected.filter((r) => !r.afterEnd).length;
    if (!afterEnd && counted >= this.#plan.maxSteps) {
      this.#outcome = 'step-cap';
      this.#note = `The cap was reached by rejected calls: ${counted} rejected, ${this.#steps.length} steps taken.`;
      text += '\nThat was the last call allowed. The walk is over.';
      await this.#end();
    } else {
      await this.#writeLog();
    }
    return rejectedResult(text);
  }

  async #fatal() {
    if (!this.#ended) {
      this.#outcome = 'stuck';
      this.#note = 'The page stopped responding and could not be brought back.';
      await this.#end();
    }
    return failed('The page stopped responding and could not be brought back. The walk is over.');
  }

  async #end() {
    this.#ended = true;
    if (this.#plan.doneWhen && this.#page) {
      const d = await this.#checkDone();
      if (d !== null) this.#done.now = d;
    }
    await this.#writeLog();
    const browser = this.#browser;
    this.#browser = null;
    if (browser) await Promise.race([browser.close().catch(() => {}), sleep(CLOSE_WAIT)]);
    if (this.#lockFile) {
      const f = this.#lockFile;
      this.#lockFile = null;
      try {
        if ((await readFile(f, 'utf8')).trim() === String(process.pid)) await rm(f, { force: true });
      } catch {}
    }
  }

  // Every call into the page races a timer, so a page stuck in a script cannot freeze the walk.
  #g(fn, ms = HANG_MS) {
    return withTimeout(Promise.resolve().then(fn), ms);
  }

  async #settle() {
    const page = this.#page;
    const until = Date.now() + NAV_WAIT;
    // Give a navigation the click started a moment to be seen, then wait for it here, not inside the click.
    await sleep(150);
    while (this.#navPending.size > 0 && Date.now() < until) await sleep(50);
    await page.waitForLoadState('load', { timeout: 3000 }).catch(() => {});
    const idle = Date.now() + 1000;
    while (this.#inflight > 0 && Date.now() < idle) await sleep(50);
    try {
      await this.#g(() => page.evaluate(quietWindow), 3000);
    } catch (err) {
      if (err instanceof HangError) throw err;
      // The page navigated under us. Let the new one load, then try once more.
      await page.waitForLoadState('load', { timeout: 2000 }).catch(() => {});
      await this.#g(() => page.evaluate(quietWindow), 3000).catch((e) => {
        if (e instanceof HangError) throw e;
      });
    }
  }

  // After a drag's release or a key: wait for what it started to come to rest, so the next look is not taken
  // mid-glide. The screenshot itself finishes CSS transitions and animations, so this is for a glide a script runs
  // (a fling, a spring), which changes no text and which nothing else waits for. A page that never stops redrawing
  // is looked at as it is after REST_MS, and the step says so in its notes, so a page that never settles cannot
  // pass quietly. Returns whether it came to rest.
  #rest() {
    return comesToRest(() => this.#shot());
  }

  async #evalRetry(fn, arg) {
    let last;
    for (let i = 0; i < 3; i++) {
      try {
        return await this.#g(() => this.#page.evaluate(fn, arg), 3000);
      } catch (err) {
        if (err instanceof HangError) throw err;
        last = err;
        await this.#page.waitForLoadState('load', { timeout: 2000 }).catch(() => {});
      }
    }
    throw last;
  }

  // The outline and the state key of the page as it is now, with no screenshot. Replaces the refs. The on-screen
  // text is read twice, SAMPLE_GAP apart; text that differs between the two reads (a clock, a countdown) is
  // text that changes by itself, and it is left out of the key. `drift` is for a measurement with no action
  // since the last one: text that moved on in the meantime is then live as well.
  async #measure({ drift = false } = {}) {
    const raw = await this.#evalRetry(probe, { mode: 'outline' });
    const shown = raw.items.slice(0, OUTLINE_CAP);
    const cut = raw.items.length > OUTLINE_CAP;
    this.#refs = new Map();
    let n = 0;
    const lines = [];
    const plain = [];
    let focusLine = raw.focusNone ? 'Focus: nowhere in particular.' : 'Focus: on something that is not listed.';
    let focusSig = 'none';
    for (const it of shown) {
      if (it.kind === 'heading') {
        lines.push(`heading level ${it.level} "${it.name.replace(/"/g, "'")}"`);
        plain.push(lines[lines.length - 1]);
      } else if (it.kind === 'status' || it.kind === 'dialog') {
        const label = it.role === 'alertdialog' ? 'dialog' : it.role;
        lines.push(it.name ? `${label} "${it.name.replace(/"/g, "'")}"` : label);
        plain.push(lines[lines.length - 1]);
      } else {
        const ref = `e${++n}`;
        const shownName = it.name
          ? `"${it.name.replace(/"/g, "'")}"`
          : it.announced
            ? `(no visible label) announced as "${it.announced.replace(/"/g, "'")}"`
            : '(no name)';
        const body = (states) => `${it.role} ${shownName}${states.length ? ` (${states.join(', ')})` : ''}`;
        lines.push(`[${ref}] ${body(it.states)}`);
        plain.push(body(it.states.filter((s) => s !== 'focused')));
        this.#refs.set(ref, {
          idx: it.idx,
          role: it.role,
          name: it.name || it.announced,
          visible: !!it.name,
          states: it.states,
          nativeDisabled: it.nativeDisabled,
        });
        if (it.states.includes('focused')) {
          focusLine = `Focus: [${ref}] ${body(it.states.filter((s) => s !== 'focused'))}`;
          focusSig = ref;
        }
      }
    }
    await sleep(SAMPLE_GAP);
    const second = await this.#evalRetry(probe, { mode: 'text' });
    const { urlPath, urlPS } = urlParts(this.#page.url());
    const first = new Map(raw.viewText);
    const later = new Map(second.viewText);
    const mark = (p) => this.#live.add(`${urlPS}|${p}`);
    if (drift && this.#lastSample && this.#lastSample.urlPS === urlPS) {
      for (const [p, t] of first) if (this.#lastSample.map.has(p) && this.#lastSample.map.get(p) !== t) mark(p);
    }
    for (const [p, t] of first) if (later.has(p) && later.get(p) !== t) mark(p);
    const stable = [];
    let live = false;
    for (const [p, t] of later) {
      if (this.#live.has(`${urlPS}|${p}`)) live = true;
      else stable.push(t);
    }
    this.#lastSample = { urlPS, map: later };
    // The key says whether the state is the same one: address, outline and the text on screen that is not
    // changing by itself. Focus is not in it.
    const key = `${urlPath}\n${sha(plain.join('\n'))}\n${sha(stable.join('\n'))}`;
    return { urlPath, urlPS, lines, cut, key, focusLine, focusSig, live };
  }

  // The measurement plus the screenshot and title: the state the agent is shown.
  async #capture(opts) {
    const m = await this.#measure(opts);
    const title = oneLine(await this.#g(() => this.#page.title(), 3000));
    // animations: 'disabled' resets a scroll-linked animation for a moment: the shot showed a pinned build-up as
    // finished after one scroll, and a done check right after it saw text that was still behind its clip
    // (finding 11). A page with one is shot as it stands.
    const png = await this.#shot();
    try {
      if (new URL(this.#page.url()).origin === this.#origin) this.#lastGood = this.#page.url();
    } catch {}
    const state = { ...m, title, png };
    this.#current = state;
    return state;
  }

  async #shot() {
    const linked = await this.#g(() => this.#page.evaluate(() => document.getAnimations().some((a) => a.timeline && !(a.timeline instanceof DocumentTimeline))), 3000).catch(() => false);
    return this.#g(() => this.#page.screenshot({ type: 'png', animations: linked ? 'allow' : 'disabled', caret: 'hide' }), 5000);
  }

  async #captureOrRecover(opts) {
    try {
      return { state: await this.#capture(opts), recovered: false };
    } catch {}
    await this.#recoverPage();
    return { state: await this.#capture(), recovered: true };
  }

  // Steps counted against the cap: a short scroll is half a step, so a pinned section does not eat the walk.
  #spent() {
    return this.#steps.length - this.#steps.filter((s) => s.short).length / 2;
  }

  #stateText(state, lead = []) {
    const used = this.#spent();
    const left = this.#plan.maxSteps - used;
    const out = [];
    if (this.#taskPending) {
      out.push(`Task: ${this.#plan.task}`, '');
      this.#taskPending = false;
    }
    for (const l of lead) out.push(l);
    if (lead.length) out.push('');
    const turnedAway = this.#rejected.filter((r) => !r.afterEnd).length;
    out.push(
      `Page: ${state.urlPath}`,
      `Title: ${state.title || '(none)'}`,
      `Step ${used} of ${this.#plan.maxSteps}, ${left} left.`,
      `Rejected calls: ${turnedAway} of ${this.#plan.maxSteps} (they count toward the cap).`,
      state.focusLine,
      '',
    );
    out.push('On screen:');
    if (state.lines.length === 0) out.push('(nothing listed)');
    else out.push(...state.lines);
    if (state.cut) out.push('(The list stops here to stay short. There is more on screen; scroll to see it.)');
    return out.join('\n');
  }

  async #handleFor(entry) {
    try {
      const handle = await this.#g(() => this.#page.evaluateHandle((i) => (window.__atelierWalkEls ? window.__atelierWalkEls[i] : undefined), entry.idx), 3000);
      const el = handle.asElement();
      if (el && (await this.#g(() => el.evaluate((e) => e.isConnected), 3000))) return el;
    } catch {}
    return null;
  }

  // A navigation that left the origin (a redirect that got past the route, say) is undone.
  async #ensureOrigin() {
    let url = '';
    try {
      url = this.#page.url();
      if (new URL(url).origin === this.#origin) return null;
    } catch {}
    // A page the browser could not load (a redirect that went off to another origin) shows as chrome-error:
    // say where it was trying to go.
    const where = /^chrome-error:/.test(url) && this.#lastFailedNav ? this.#lastFailedNav : url;
    this.#blocked.push({ url: where || '(unknown)', nav: true });
    if (this.#lastGood) await this.#page.goto(this.#lastGood, { waitUntil: 'load', timeout: 10000 }).catch(() => {});
    return url;
  }

  // Notes which acting tool is running, so a shutdown that drops it can say so in the log.
  async #act(tool, args) {
    this.#inFlight = tool;
    try {
      return await this.#actInner(tool, args);
    } finally {
      this.#inFlight = null;
    }
  }

  async #actInner(tool, args) {
    if (this.#ended) return this.#reject(tool, this.#overText());
    // 1. The hesitation record. Required on every acting tool.
    if (typeof args.why !== 'string' || !args.why.trim()) return this.#reject(tool, `${tool} needs "why": one short line on what you expect this to do for the task.`);
    if (args.sure !== 'yes' && args.sure !== 'unsure') return this.#reject(tool, `${tool} needs "sure": "yes" or "unsure".`);
    const why = oneLine(args.why).slice(0, WHY_MAX);
    const sure = args.sure;
    const gate = await this.#ready();
    if (gate) return gate;

    // 2. Arguments and target. Nothing here costs a step.
    let entry = null;
    let handle = null;
    let target = null;
    const record = {};
    // A pointer goes to a listed control, or to a point given in percent of the screen, across then down.
    // A drag starts the same way, on a control or a point, and moves by [dx, dy] pixels: the shape of the render
    // plan's drag step.
    const aims = tool === 'pointer' || tool === 'drag';
    if (aims && args.ref === undefined) {
      const pct = (v) => typeof v === 'number' && v >= 0 && v <= 100;
      if (!pct(args.x) || !pct(args.y)) return this.#reject(tool, `${tool} needs "ref" from the latest view, or "x" and "y": numbers from 0 to 100, percent of the screen across and down.`);
      record.at = { x: args.x, y: args.y };
    } else if (aims && (args.x !== undefined || args.y !== undefined)) {
      return this.#reject(tool, `${tool} takes "ref", or "x" and "y", not both.`);
    }
    if (tool === 'drag') {
      if (!goodBy(args.by)) return this.#reject(tool, 'drag needs "by": [dx, dy], whole pixels across and down, up to 2000 each, not both 0.');
      record.by = [...args.by];
    }
    if (tool === 'click' || tool === 'type' || (aims && !record.at)) {
      if (typeof args.ref !== 'string' || !args.ref) return this.#reject(tool, `${tool} needs "ref", such as "e3", from the latest view.`);
      entry = this.#refs.get(args.ref);
      if (!entry) return this.#reject(tool, `Unknown ref "${args.ref}". Refs only last until the next action. Call look to get the current ones.`);
      if (tool === 'type') {
        if (typeof args.text !== 'string') return this.#reject(tool, 'type needs "text", a string.');
        if (args.text.length > TYPED_MAX) return this.#reject(tool, `type text is over ${TYPED_MAX} characters.`);
        if (args.submit !== undefined && typeof args.submit !== 'boolean') return this.#reject(tool, 'submit must be true or false.');
        record.text = args.text;
        if (args.submit === true) record.submit = true;
      }
      handle = await this.#handleFor(entry);
      if (!handle) return this.#reject(tool, `The ref "${args.ref}" is stale: that element is gone from the page. Call look to get the current ones.`);
      target = { role: entry.role, name: entry.name, visibleLabel: entry.visible };
    } else if (tool === 'press') {
      const key = KEYS.find((k) => typeof args.key === 'string' && k.toLowerCase() === args.key.toLowerCase());
      if (!key) return this.#reject(tool, `press needs "key", one of: ${KEYS.join(', ')}.`);
      record.key = key;
    } else if (tool === 'scroll') {
      if (args.direction !== 'down' && args.direction !== 'up') return this.#reject(tool, 'scroll needs "direction": "down" or "up".');
      record.direction = args.direction;
    }

    // 3. Do it. A failure here is a step with an error, because the agent really tried.
    const n = this.#steps.length + 1;
    // "Before" is measured right now, not taken from the last state shown, which for a real agent is old.
    const shownBefore = this.#current;
    let before;
    try {
      before = await this.#measure({ drift: true });
    } catch {
      before = shownBefore;
    }
    const blockedMark = this.#blocked.length;
    this.#notes = [];
    let error = null;
    let lead = '';
    let shotBefore = null;
    const page = this.#page;
    // The lead line says only what a person could see: a control with no visible label is not named by what is
    // only announced.
    const label = target
      ? `${target.role} ${target.visibleLabel ? `"${target.name}"` : target.name ? '(no visible label)' : '(no name)'}`
      : '';
    try {
      if (tool === 'click') {
        lead = `Clicked ${label}.`;
        if (entry.nativeDisabled) error = 'That control is disabled, so nothing happened.';
        // No waiting for a navigation here: the settle step below does that, however slow the page is.
        else await handle.click({ timeout: CLICK_TIMEOUT, noWaitAfter: true });
      } else if (tool === 'type') {
        lead = `Typed into ${label}.`;
        const isSelect = (await this.#g(() => handle.evaluate((e) => e.tagName), 3000)) === 'SELECT';
        if (isSelect) {
          await handle.selectOption({ label: args.text }, { timeout: CLICK_TIMEOUT });
          lead = `Chose "${args.text}" in ${label}.`;
        } else {
          await handle.fill(args.text, { timeout: CLICK_TIMEOUT });
          if (args.submit === true) await this.#g(() => handle.press('Enter', { noWaitAfter: true }), PRESS_MS);
        }
      } else if (tool === 'press') {
        lead = `Pressed ${record.key}.`;
        await this.#g(() => page.keyboard.press(record.key === 'Space' ? ' ' : record.key), PRESS_MS);
      } else if (tool === 'scroll') {
        lead = `Scrolled ${record.direction}.`;
        const { moved, short } = await this.#g(() => page.evaluate(scrollStep, { direction: record.direction }), 3000);
        if (!moved) this.#notes.push(`The page cannot scroll any further ${record.direction}.`);
        else if (short) {
          record.short = true;
          this.#notes.push('That was a short scroll, a quarter of the screen: this part of the page changes as it scrolls. It cost half a step.');
        }
      } else if (tool === 'pointer') {
        // What a pointer changes is often only a look (a hover colour, a follower), which the text key cannot
        // see, so this one tool also compares the screen before and after.
        shotBefore = await this.#shot();
        if (handle) {
          lead = `Moved the pointer over ${label}.`;
          await handle.hover({ timeout: CLICK_TIMEOUT });
        } else {
          lead = `Moved the pointer to ${record.at.x} across, ${record.at.y} down (percent of the screen).`;
          const v = page.viewportSize();
          // In steps, so the page gets pointer moves along the way, as it does from a hand.
          await this.#g(() => page.mouse.move((v.width * record.at.x) / 100, (v.height * record.at.y) / 100, { steps: 8 }), 3000);
        }
      } else if (tool === 'drag') {
        // Like a pointer, a drag may change only a look, so the screen is compared too.
        shotBefore = await this.#shot();
        const v = page.viewportSize();
        let from = record.at ? { x: (v.width * record.at.x) / 100, y: (v.height * record.at.y) / 100 } : null;
        if (handle) {
          await handle.scrollIntoViewIfNeeded({ timeout: CLICK_TIMEOUT });
          const box = await handle.boundingBox();
          if (!box) throw new Error('That control has no box on screen, so it cannot be dragged.');
          from = { x: box.x + box.width / 2, y: box.y + box.height / 2 };
        }
        const [dx, dy] = record.by;
        lead = `Dragged ${handle ? label : `from ${record.at.x} across, ${record.at.y} down (percent of the screen)`} by ${dx}px across, ${dy}px down.`;
        await this.#g(async () => {
          await page.mouse.move(from.x, from.y);
          await page.mouse.down();
          // In 8 moves, as a hand makes them, then the release.
          await page.mouse.move(from.x + dx, from.y + dy, { steps: 8 });
          await page.mouse.up();
        }, 5000);
      } else if (tool === 'back') {
        lead = 'Went back.';
        await page.goBack({ waitUntil: 'load', timeout: 4000 });
      }
    } catch (err) {
      error = friendly(err, tool === 'type' ? 'type' : tool);
    }
    let after = null;
    let recovered = false;
    try {
      await this.#settle();
      const left = await this.#ensureOrigin();
      if (left !== null) await this.#settle();
      if ((tool === 'drag' || tool === 'press') && !(await this.#rest())) {
        this.#notes.push(`The page did not settle after the ${tool === 'drag' ? 'drag' : 'key press'}, ${REST_MS / 1000} s: it was still changing when this was taken.`);
      }
      after = await this.#capture();
    } catch {
      try {
        ({ state: after } = await this.#captureOrRecover());
        recovered = true;
        error = STOPPED;
      } catch {
        // The page could not be brought back. The step is logged with the last good screenshot, then the walk ends.
        error = 'The page stopped responding and could not be brought back.';
        after = { ...before, png: shownBefore.png, title: shownBefore.title };
        this.#outcome = 'stuck';
        this.#note = error;
      }
    }
    if (this.#closing) return failed('The walk was closed.');

    // 4. What happened.
    const newBlocked = this.#blocked.slice(blockedMark).filter((b) => b.nav).map((b) => b.url);
    if (newBlocked.length && !error) {
      error = `That tried to leave the prototype for another site (${newBlocked[0].slice(0, 120)}). This walk never visits other sites, so it was blocked and nothing loaded.`;
    }
    // Focus moving is a change only for a key press; a click that does nothing else is not one.
    // A short scroll that moved the page changed what is on screen, even when no line of text came or went.
    const looksNew = !!shotBefore && !!after.png && !after.png.equals(shotBefore);
    const changed = after.key !== before.key || (tool === 'press' && after.focusSig !== before.focusSig) || !!record.short || looksNew;
    // A pointer that changed nothing, with page left below: say how much. A long page can show the same thing
    // twice and answer the pointer only lower down, and a walk that stops at the first one never gets there
    // (the re-test of motion-lab finding 18).
    if (tool === 'pointer' && !changed && !error) {
      const screens = await this.#g(() => page.evaluate(() => (document.documentElement.scrollHeight - window.scrollY - window.innerHeight) / window.innerHeight), 3000).catch(() => 0);
      if (screens >= 0.25) {
        const n = Math.max(1, Math.round(screens));
        this.#notes.push(`There is more of this page below: about ${n} more screen${n === 1 ? '' : 's'}. What answers to the pointer may be further down. Scroll on and try it there.`);
      }
    }
    const revisit = after.key !== before.key && this.#seen.has(after.key);
    const backtrack = tool === 'back' || (after.urlPS !== before.urlPS && this.#visited.has(after.urlPS));
    this.#seen.add(after.key);
    this.#visited.add(after.urlPS);
    const shot = `step-${pad(n)}.png`;
    await writeFile(path.join(this.#slugDir, shot), after.png);
    const step = {
      n,
      tool,
      target,
      ...(record.text !== undefined ? { text: record.text } : {}),
      ...(record.submit ? { submit: true } : {}),
      ...(record.key ? { key: record.key } : {}),
      ...(record.direction ? { direction: record.direction } : {}),
      ...(record.short ? { short: true } : {}),
      ...(record.at ? { at: record.at } : {}),
      ...(record.by ? { by: record.by } : {}),
      why,
      sure,
      urlBefore: before.urlPath,
      urlAfter: after.urlPath,
      changed,
      revisit,
      backtrack,
      ...(before.live || after.live ? { liveText: true } : {}),
      screenshot: shot,
      ...(error ? { error } : {}),
      ...(newBlocked.length ? { blocked: newBlocked } : {}),
      ...(this.#notes.length ? { notes: [...this.#notes] } : {}),
    };
    this.#steps.push(step);
    if (this.#plan.doneWhen && !this.#ended && this.#outcome !== 'stuck') {
      const d = await this.#checkDone();
      if (d !== null) {
        this.#done.now = d;
        if (d && this.#done.atStep === null) this.#done.atStep = n;
      }
    }
    const fatalEnd = this.#outcome === 'stuck';
    const capped = !fatalEnd && this.#spent() >= this.#plan.maxSteps;
    if (capped) this.#outcome = 'step-cap';
    // The log is written before the result is returned, so a walk that dies right after still has it.
    await this.#writeLog();

    const leadLines = [lead];
    if (error) leadLines.push(`Problem: ${error}`);
    else if (!changed) leadLines.push('Nothing on the page seemed to change.');
    leadLines.push(...this.#notes);
    if (capped) leadLines.push('That was the last step you were allowed. The walk is over.');
    if (fatalEnd) leadLines.push('The walk is over.');
    const text = this.#stateText(after, leadLines);
    if (capped || fatalEnd) await this.#end();
    return error ? failed(text, after.png) : ok(text, after.png);
  }

  // true or false, or null when the page could not be asked.
  async #checkDone() {
    const d = this.#plan.doneWhen;
    if (!d) return null;
    if (!this.#page || this.#page.isClosed()) return null;
    try {
      const inPage = await this.#evalRetry(probe, { mode: 'done', text: d.text, all: d.all, selector: d.selector });
      if (d.text !== undefined && !inPage.text) return false;
      if (d.any !== undefined) {
        let one = false;
        for (const t of d.any) {
          if ((await this.#evalRetry(probe, { mode: 'done', text: t })).text) {
            one = true;
            break;
          }
        }
        if (!one) return false;
      }
      if (d.all !== undefined && !inPage.all) return false;
      if (d.selector !== undefined && !inPage.selector) return false;
      if (d.urlPath !== undefined && new URL(this.#page.url()).pathname !== d.urlPath) return false;
      return true;
    } catch {
      return null;
    }
  }

  #doneWhenLog() {
    if (!this.#plan.doneWhen) return { given: false, metAtStart: null, metAtStep: null, metAtEnd: null, met: null };
    const started = this.#done.atStart !== null;
    const invalid = this.#done.invalid;
    return {
      given: true,
      metAtStart: this.#done.atStart,
      metAtStep: started ? this.#done.atStep : null,
      metAtEnd: this.#done.now,
      met: !started || invalid ? null : this.#done.atStep !== null,
      ...(invalid ? { invalid: 'held before the first step' } : {}),
    };
  }

  #logObject() {
    const steps = this.#steps;
    return {
      slug: this.#plan.slug,
      task: this.#plan.task,
      baseUrl: this.#plan.baseUrl,
      start: this.#plan.start,
      // What a frozen replay needs to repeat this walk: the condition doneWhen checked, the viewport, the folder.
      doneWhenCondition: this.#plan.doneWhen,
      viewport: this.#plan.viewport,
      fixturesDir: this.#plan.fixturesDir,
      startedAt: this.#startedAt,
      endedAt: iso(),
      outcome: this.#outcome,
      note: this.#note,
      preflight: this.#preflight,
      toolFailures: this.#toolFailures,
      doneWhen: this.#doneWhenLog(),
      steps,
      rejected: this.#rejected,
      summary: {
        steps: steps.length,
        unsure: steps.filter((s) => s.sure === 'unsure').length,
        backtracks: steps.filter((s) => s.backtrack).length,
        deadEnds: steps.filter((s) => !s.changed || s.error).length,
        errors: steps.filter((s) => s.error).length,
        rejected: this.#rejected.filter((r) => !r.afterEnd).length,
        rejectedAfterEnd: this.#rejected.filter((r) => r.afterEnd).length,
      },
    };
  }

  // Written after every step and at the end: temp file, then rename, so a kill never leaves half a log.
  async #writeLog() {
    // U56: a 429 after the first step means later steps measure the rate limit. Logged as the tool's failure.
    if (this.#net.limited.length > this.#limitedSeen && this.#preflight && this.#preflight.ok) {
      const first = this.#net.limited[this.#limitedSeen];
      this.#limitedSeen = this.#net.limited.length;
      const reason = `the app answered 429 (rate limited) at ${first.path || first.url} after step ${this.#steps.length}; later steps measure the limit, not the design`;
      this.#toolFailures.push({ afterStep: this.#steps.length, reason });
      this.#onWarn(reason);
      await noteToolBug({ tool: 'walk', slug: this.#plan.slug, reason });
    }
    const tmp = path.join(this.#slugDir, 'log.json.tmp');
    await writeFile(tmp, JSON.stringify(this.#logObject(), null, 2) + '\n');
    await rename(tmp, this.logPath);
  }

  async writeInitialLog() {
    await this.#writeLog();
  }
}

// Validates the plan, takes the lock for <out>/<slug>, clears that folder's old outputs and writes the first log
// (abandoned, no steps). The browser is not opened yet: that happens on first use, or with walk.begin().
export async function prepareWalk(rawPlan, { allowOutside = false, onWarn } = {}) {
  const plan = validateWalkPlan(rawPlan, { allowOutside });
  const outDir = path.resolve(plan.out);
  const slugDir = path.join(outDir, plan.slug);
  await refuseSymlink(outDir);
  await refuseSymlink(slugDir);
  await mkdir(slugDir, { recursive: true });
  const lock = await acquireLock(slugDir);
  const walk = new Walk(plan, slugDir, lock, { onWarn });
  try {
    await cleanSlugDir(slugDir);
    await walk.writeInitialLog();
  } catch (err) {
    await walk.close().catch(() => {});
    throw err;
  }
  return walk;
}

// prepareWalk, then open the browser and write step-00 now.
export async function startWalk(rawPlan, opts = {}) {
  const walk = await prepareWalk(rawPlan, opts);
  try {
    await walk.begin();
  } catch (err) {
    await walk.close().catch(() => {});
    throw err;
  }
  return walk;
}

// ---- scripted walks ----

export class ScriptError extends Error {}

// A script is a JSON list of actions: { tool, ...arguments }. For click and type, "find": { name, role? }
// picks the control from the latest view instead of a ref, so a script does not depend on ref numbering.
export async function runScript(walk, actions) {
  if (!Array.isArray(actions)) throw new ScriptError('A walk script must be a JSON list of actions');
  const results = [];
  for (const [i, action] of actions.entries()) {
    const where = `script action ${i + 1}`;
    if (!action || typeof action !== 'object') throw new ScriptError(`${where} must be an object`);
    const { tool, find, ...args } = action;
    if (!['look', 'click', 'type', 'press', 'scroll', 'pointer', 'drag', 'back', 'finish'].includes(tool)) throw new ScriptError(`${where}: unknown tool "${tool}"`);
    if (find) {
      const hit = walk.find(find);
      if (!hit) throw new ScriptError(`${where}: nothing on screen matches ${JSON.stringify(find)}`);
      args.ref = hit.ref;
    }
    const result = await walk[tool](args);
    results.push({ tool, ...result });
    if (result.rejected) throw new ScriptError(`${where} (${tool}) was rejected: ${result.text}`);
  }
  return results;
}
