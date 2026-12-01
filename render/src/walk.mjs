// Task walk core. One Chromium page, one prototype, one task. The agent acts through the methods of Walk
// and sees what a person at the screen would see: a viewport screenshot and a short outline of labels.
// There is no protocol code here (walk-mcp.mjs wraps this) and no server: a prototype is either reached at
// baseUrl (probed, never started) or served from a folder by route interception, like the render harness.
import { createHash } from 'node:crypto';
import { lstat, mkdir, readFile, readdir, rename, rm, stat, writeFile } from 'node:fs/promises';
import path from 'node:path';
import { chromium } from 'playwright';
import { PlanError, slugify } from './plan.mjs';
import { installFixtureRoutes, probe, UnreachableError } from './run.mjs';

export { PlanError, UnreachableError };

export const WALK_DEFAULTS = {
  maxSteps: 30,
  stepCeiling: 60,
  viewport: { width: 1280, height: 800 },
  out: '.atelier/walk',
  start: '/',
  plan: '.atelier/walk-plan.json',
};
export const KEYS = ['Tab', 'Shift+Tab', 'Enter', 'Escape', 'Space', 'ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight', 'Backspace'];
export const OUTLINE_CAP = 120;

const CLICK_TIMEOUT = 2000;
const TYPED_MAX = 500;
const WHY_MAX = 300;
const NOTE_MAX = 1000;
const PLAN_KEYS = ['slug', 'baseUrl', 'fixturesDir', 'start', 'task', 'doneWhen', 'maxSteps', 'viewport', 'out'];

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
  if (plan.fixturesDir !== undefined) {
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
  if (plan.doneWhen !== undefined) {
    const d = plan.doneWhen;
    if (!d || typeof d !== 'object' || Array.isArray(d)) throw bad('"doneWhen" must be an object like {"text":"Saved"}');
    const keys = Object.keys(d);
    if (keys.length === 0) throw bad('"doneWhen" needs at least one of text, selector, urlPath');
    for (const k of keys) {
      if (!['text', 'selector', 'urlPath'].includes(k)) throw bad(`"doneWhen" has an unknown key "${k}" (use text, selector or urlPath)`);
      if (typeof d[k] !== 'string' || !d[k]) throw bad(`"doneWhen.${k}" must be a non-empty string`);
    }
    if (d.urlPath !== undefined && !d.urlPath.startsWith('/')) throw bad('"doneWhen.urlPath" must begin with "/"');
    doneWhen = { ...d };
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
  return { slug: plan.slug, baseUrl: plan.baseUrl, fixturesDir, start, task, doneWhen, maxSteps, viewport, out };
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
// Each is passed to page.evaluate, so each must stay self-contained.

// What a person at the screen can see and act on, in document order. Hidden things (display none,
// visibility hidden, aria-hidden, inert, opacity 0, zero size, covered by something on top) and anything
// outside the viewport are left out. Elements are kept in a page-side list so a ref can find them again;
// nothing is written into the page's markup.
function extractOutline() {
  const vw = window.innerWidth;
  const vh = window.innerHeight;
  const squash = (s) => String(s == null ? '' : s).replace(/\s+/g, ' ').trim();
  const trunc = (s, n) => (s.length > n ? s.slice(0, n - 1) + '…' : s);
  const SKIP = new Set(['SCRIPT', 'STYLE', 'TEMPLATE', 'NOSCRIPT', 'HEAD', 'IFRAME', 'OBJECT', 'EMBED']);
  const WIDGETS = new Set([
    'link', 'button', 'checkbox', 'radio', 'switch', 'textbox', 'searchbox', 'combobox', 'listbox', 'slider',
    'spinbutton', 'tab', 'menuitem', 'menuitemcheckbox', 'menuitemradio', 'option', 'treeitem',
  ]);
  const OTHER = new Set(['heading', 'status', 'alert', 'log', 'dialog', 'alertdialog']);
  const INNER = 'a[href],button,input,select,textarea,summary,[role=button],[role=link],[role=checkbox],[role=switch],[role=tab],[role=menuitem],[tabindex]';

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
      } else if (n.tagName === 'INPUT' || n.tagName === 'SELECT' || n.tagName === 'TEXTAREA') part = '';
      else part = contentText(n);
      s += cs.display.startsWith('inline') ? part : ' ' + part + ' ';
    }
    return s;
  };

  const nameOf = (el) => {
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
      if (t === 'submit' || t === 'button' || t === 'reset') {
        const v = squash(el.value);
        if (v) return v;
        if (t === 'submit') return 'Submit';
        if (t === 'reset') return 'Reset';
      }
      if (t === 'image') {
        const alt = squash(el.getAttribute('alt'));
        if (alt) return alt;
      }
    }
    if (el.labels && el.labels.length) {
      const t = squash([...el.labels].map(contentText).join(' '));
      if (t) return t;
    }
    if (tag === 'INPUT' || tag === 'TEXTAREA' || tag === 'SELECT') {
      return squash(el.getAttribute('title')) || squash(el.getAttribute('placeholder'));
    }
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
    if (!el.checkVisibility({ checkOpacity: true, checkVisibilityCSS: true, opacityProperty: true, visibilityProperty: true })) return false;
    const r = el.getBoundingClientRect();
    if (r.width < 2 || r.height < 2) return false;
    if (r.bottom <= 0 || r.top >= vh || r.right <= 0 || r.left >= vw) return false;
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
        const name = nameOf(el);
        const level = Number(el.getAttribute('aria-level')) || (/^H[1-6]$/.test(el.tagName) ? Number(el.tagName[1]) : 2);
        if (name) items.push({ kind: 'heading', level, name: trunc(name, 100) });
      }
    } else if (role === 'status' || role === 'alert' || role === 'log') {
      if (el.getAttribute('aria-live') !== 'off' && onScreen(el)) {
        const text = squash(contentText(el));
        if (text) items.push({ kind: 'status', role, name: trunc(text, 200) });
      }
    } else if (role === 'dialog' || role === 'alertdialog') {
      if (onScreen(el)) items.push({ kind: 'dialog', role, name: trunc(nameOf(el), 100) });
    } else if (role && WIDGETS.has(role)) {
      if (!inside && onScreen(el)) {
        const { states, nativeDisabled } = statesOf(el, role);
        items.push({ kind: 'widget', role, name: trunc(nameOf(el), 100), states, nativeDisabled, idx: els.length });
        els.push(el);
      }
      childInside = true;
    } else if (!role && !inside && cs.cursor === 'pointer' && !['HTML', 'BODY', 'MAIN'].includes(el.tagName)) {
      const parent = el.parentElement;
      const parentPointer = parent && getComputedStyle(parent).cursor === 'pointer';
      if (!parentPointer && !el.querySelector(INNER) && onScreen(el)) {
        const { states, nativeDisabled } = statesOf(el, 'clickable');
        items.push({ kind: 'widget', role: 'clickable', name: trunc(nameOf(el), 100), states, nativeDisabled, idx: els.length });
        els.push(el);
        childInside = true;
      }
    }
    for (const c of el.children) visit(c, childInside);
  };

  if (document.body) visit(document.body, false);
  Object.defineProperty(window, '__atelierWalkEls', { value: els, configurable: true, writable: true, enumerable: false });
  return items;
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

// doneWhen text and selector, evaluated in the page. Visible means rendered text for text, a visible box for
// a selector. A bad selector throws, which the caller turns into an error.
function checkDoneInPage(arg) {
  const out = {};
  if (arg.text !== undefined) out.text = !!document.body && document.body.innerText.includes(arg.text);
  if (arg.selector !== undefined) {
    out.selector = [...document.querySelectorAll(arg.selector)].some((el) => {
      if (!el.checkVisibility({ checkOpacity: true, checkVisibilityCSS: true, opacityProperty: true, visibilityProperty: true })) return false;
      const r = el.getBoundingClientRect();
      return r.width > 0 && r.height > 0;
    });
  }
  return out;
}

// Links that would open a new tab stay in this one, and window.open does the same: the walk shows one tab.
const INIT_SCRIPT = `(() => {
  document.addEventListener('click', (e) => {
    const a = e.target && e.target.closest ? e.target.closest('a[target]') : null;
    if (a && a.target && a.target !== '_self') a.target = '_self';
  }, true);
  window.open = (u) => { if (u) window.location.href = String(u); return null; };
})();`;

// ---- helpers ----

const iso = () => new Date().toISOString();
const sha = (s) => createHash('sha1').update(s).digest('hex');
const oneLine = (s) => String(s).replace(/\s+/g, ' ').trim();
const pad = (n) => String(n).padStart(2, '0');
const ok = (text, png = null) => ({ isError: false, text, png });
const failed = (text, png = null) => ({ isError: true, text, png });
// A call turned away before anything happened: not a step, not in the log.
const rejected = (text) => ({ isError: true, rejected: true, text, png: null });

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

const pathOf = (url) => {
  try {
    const u = new URL(url);
    return u.pathname + u.search + u.hash;
  } catch {
    return String(url);
  }
};

// What the agent is told when an action fails. Playwright's own messages can quote markup, so they never
// pass through; the raw one goes to stderr when ATELIER_WALK_DEBUG is set.
function friendly(err, what) {
  if (process.env.ATELIER_WALK_DEBUG) process.stderr.write(`walk debug (${what}): ${String(err && err.message).split('\n')[0]}\n`);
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

// ---- the walk ----

export class Walk {
  #plan;
  #slugDir;
  #browser = null;
  #context = null;
  #page = null;
  #tail = Promise.resolve();
  #inflight = 0;
  #notes = [];
  #steps = [];
  #seen = new Set();
  #current = null; // the latest state
  #refs = new Map();
  #taskPending = true;
  #outcome = 'abandoned';
  #note = '';
  #met = null;
  #ended = false;
  #startedAt = iso();
  #blocked = [];

  constructor(plan, slugDir) {
    this.#plan = plan;
    this.#slugDir = slugDir;
  }

  get slugDir() { return this.#slugDir; }
  get logPath() { return path.join(this.#slugDir, 'log.json'); }
  get ended() { return this.#ended; }
  get outcome() { return this.#outcome; }
  get steps() { return this.#steps; }
  get blocked() { return this.#blocked; }
  get context() { return this.#context; }
  get refs() { return this.#refs; }

  // ---- start up ----

  async init() {
    const plan = this.#plan;
    this.#browser = await chromium.launch();
    this.#context = await this.#browser.newContext({ viewport: plan.viewport, serviceWorkers: 'block' });
    const context = this.#context;
    if (plan.fixturesDir) await installFixtureRoutes(context, plan.baseUrl, path.resolve(plan.fixturesDir));
    // Registered last, so it runs first: other origins are refused here and recorded, the rest goes on to the
    // fixture routes or to the network.
    const origin = new URL(plan.baseUrl).origin;
    await context.route('**/*', (route) => {
      const req = route.request();
      let u;
      try {
        u = new URL(req.url());
      } catch {
        return route.abort();
      }
      if (u.origin === origin) return route.fallback();
      let nav = false;
      try {
        nav = req.isNavigationRequest() && req.frame() === this.#page.mainFrame();
      } catch {}
      this.#blocked.push({ url: req.url(), nav });
      // A page navigation is answered with 204 No Content, which leaves the current page where it is (an
      // abort would replace it with a browser error page). Anything else is simply refused.
      return nav ? route.fulfill({ status: 204 }) : route.abort();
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
    context.on('request', () => { this.#inflight++; });
    context.on('requestfinished', () => { this.#inflight = Math.max(0, this.#inflight - 1); });
    context.on('requestfailed', () => { this.#inflight = Math.max(0, this.#inflight - 1); });

    this.#page = await context.newPage();
    // Any other tab is closed at once; the walk shows one page.
    context.on('page', (p) => { p.close().catch(() => {}); });
    this.#page.on('dialog', (d) => {
      this.#notes.push(`A browser ${d.type()} said "${oneLine(d.message()).slice(0, 200)}" and was accepted.`);
      d.accept().catch(() => {});
    });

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
    const state = await this.#capture();
    this.#seen.add(state.key);
    await writeFile(path.join(this.#slugDir, 'step-00.png'), state.png);
    this.#met = await this.#checkDone();
    await this.#writeLog();
  }

  // ---- public tools. Each returns { isError, text, png, rejected? } ----

  look() {
    return this.#queue(async () => {
      if (this.#ended) return this.#over();
      const state = await this.#capture();
      return ok(this.#stateText(state), state.png);
    });
  }

  click(args = {}) { return this.#queue(() => this.#act('click', args)); }
  type(args = {}) { return this.#queue(() => this.#act('type', args)); }
  press(args = {}) { return this.#queue(() => this.#act('press', args)); }
  scroll(args = {}) { return this.#queue(() => this.#act('scroll', args)); }
  back(args = {}) { return this.#queue(() => this.#act('back', args)); }

  finish(args = {}) {
    return this.#queue(async () => {
      if (this.#ended) return this.#over();
      if (args.outcome !== 'done' && args.outcome !== 'stuck') return rejected('finish needs outcome "done" or "stuck".');
      if (args.note !== undefined && typeof args.note !== 'string') return rejected('note must be a string.');
      this.#outcome = args.outcome;
      this.#note = oneLine(args.note || '').slice(0, NOTE_MAX);
      await this.#end();
      return ok(`The walk is over. You said: ${args.outcome}.`);
    });
  }

  // Process end with no finish call: the log stays "abandoned", with the steps so far and a fresh doneWhen check.
  close() {
    return this.#queue(async () => {
      if (!this.#ended) await this.#end();
    });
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

  #over() {
    return rejected(`The walk is over (outcome: ${this.#outcome}). No more actions are possible.`);
  }

  async #end() {
    this.#ended = true;
    try {
      this.#met = await this.#checkDone();
    } catch {}
    await this.#writeLog();
    const browser = this.#browser;
    this.#browser = null;
    if (browser) await browser.close().catch(() => {});
  }

  async #settle() {
    const page = this.#page;
    await page.waitForLoadState('load', { timeout: 2000 }).catch(() => {});
    const until = Date.now() + 1000;
    while (this.#inflight > 0 && Date.now() < until) await page.waitForTimeout(50);
    try {
      await page.evaluate(quietWindow);
    } catch {
      // The page navigated under us. Let the new one load, then try once more.
      await page.waitForLoadState('load', { timeout: 2000 }).catch(() => {});
      await page.evaluate(quietWindow).catch(() => {});
    }
  }

  async #evalRetry(fn, arg) {
    let last;
    for (let i = 0; i < 3; i++) {
      try {
        return await this.#page.evaluate(fn, arg);
      } catch (err) {
        last = err;
        await this.#page.waitForLoadState('load', { timeout: 2000 }).catch(() => {});
      }
    }
    throw last;
  }

  // Outline + screenshot of the page as it is now. Replaces the refs.
  async #capture() {
    const raw = await this.#evalRetry(extractOutline);
    const shown = raw.slice(0, OUTLINE_CAP);
    const cut = raw.length > OUTLINE_CAP;
    this.#refs = new Map();
    let n = 0;
    const lines = [];
    const plain = [];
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
        const name = it.name ? `"${it.name.replace(/"/g, "'")}"` : '(no name)';
        const body = `${it.role} ${name}${it.states.length ? ` (${it.states.join(', ')})` : ''}`;
        lines.push(`[${ref}] ${body}`);
        plain.push(body);
        this.#refs.set(ref, { idx: it.idx, role: it.role, name: it.name, states: it.states, nativeDisabled: it.nativeDisabled });
      }
    }
    const urlPath = pathOf(this.#page.url());
    const title = oneLine(await this.#page.title().catch(() => ''));
    const png = await this.#page.screenshot({ type: 'png', animations: 'disabled', caret: 'hide' });
    const state = { urlPath, title, lines, cut, png, key: `${urlPath}\n${sha(plain.join('\n'))}` };
    this.#current = state;
    return state;
  }

  #stateText(state, lead = []) {
    const used = this.#steps.length;
    const left = this.#plan.maxSteps - used;
    const out = [];
    if (this.#taskPending) {
      out.push(`Task: ${this.#plan.task}`, '');
      this.#taskPending = false;
    }
    for (const l of lead) out.push(l);
    if (lead.length) out.push('');
    out.push(`Page: ${state.urlPath}`, `Title: ${state.title || '(none)'}`, `Step ${used} of ${this.#plan.maxSteps}, ${left} left.`, '');
    out.push('On screen:');
    if (state.lines.length === 0) out.push('(nothing listed)');
    else out.push(...state.lines);
    if (state.cut) out.push('(The list stops here to stay short. There is more on screen; scroll to see it.)');
    return out.join('\n');
  }

  async #handleFor(entry) {
    try {
      const handle = await this.#page.evaluateHandle((i) => (window.__atelierWalkEls ? window.__atelierWalkEls[i] : undefined), entry.idx);
      const el = handle.asElement();
      if (el && (await el.evaluate((e) => e.isConnected))) return el;
    } catch {}
    return null;
  }

  async #act(tool, args) {
    if (this.#ended) return this.#over();
    // 1. The hesitation record. Required on every acting tool.
    if (typeof args.why !== 'string' || !args.why.trim()) return rejected(`${tool} needs "why": one short line on what you expect this to do for the task.`);
    if (args.sure !== 'yes' && args.sure !== 'unsure') return rejected(`${tool} needs "sure": "yes" or "unsure".`);
    const why = oneLine(args.why).slice(0, WHY_MAX);
    const sure = args.sure;

    // 2. Arguments and target. Nothing here costs a step.
    let entry = null;
    let handle = null;
    let target = null;
    const record = {};
    if (tool === 'click' || tool === 'type') {
      if (typeof args.ref !== 'string' || !args.ref) return rejected(`${tool} needs "ref", such as "e3", from the latest view.`);
      entry = this.#refs.get(args.ref);
      if (!entry) return rejected(`Unknown ref "${args.ref}". Refs only last until the next action. Call look to get the current ones.`);
      if (tool === 'type') {
        if (typeof args.text !== 'string') return rejected('type needs "text", a string.');
        if (args.text.length > TYPED_MAX) return rejected(`type text is over ${TYPED_MAX} characters.`);
        if (args.submit !== undefined && typeof args.submit !== 'boolean') return rejected('submit must be true or false.');
        record.text = args.text;
      }
      handle = await this.#handleFor(entry);
      if (!handle) return rejected(`The ref "${args.ref}" is stale: that element is gone from the page. Call look to get the current ones.`);
      target = { role: entry.role, name: entry.name };
    } else if (tool === 'press') {
      const key = KEYS.find((k) => typeof args.key === 'string' && k.toLowerCase() === args.key.toLowerCase());
      if (!key) return rejected(`press needs "key", one of: ${KEYS.join(', ')}.`);
      record.key = key;
    } else if (tool === 'scroll') {
      if (args.direction !== 'down' && args.direction !== 'up') return rejected('scroll needs "direction": "down" or "up".');
      record.direction = args.direction;
    }

    // 3. Do it. A failure here is a step with an error, because the agent really tried.
    const n = this.#steps.length + 1;
    const before = this.#current;
    const blockedMark = this.#blocked.length;
    this.#notes = [];
    let error = null;
    let lead = '';
    const page = this.#page;
    const label = target ? `${target.role} ${target.name ? `"${target.name}"` : '(no name)'}` : '';
    try {
      if (tool === 'click') {
        lead = `Clicked ${label}.`;
        if (entry.nativeDisabled) error = 'That control is disabled, so nothing happened.';
        else await handle.click({ timeout: CLICK_TIMEOUT });
      } else if (tool === 'type') {
        lead = `Typed into ${label}.`;
        const isSelect = (await handle.evaluate((e) => e.tagName)) === 'SELECT';
        if (isSelect) {
          await handle.selectOption({ label: args.text }, { timeout: CLICK_TIMEOUT });
          lead = `Chose "${args.text}" in ${label}.`;
        } else {
          await handle.fill(args.text, { timeout: CLICK_TIMEOUT });
          if (args.submit === true) await handle.press('Enter');
        }
      } else if (tool === 'press') {
        lead = `Pressed ${record.key}.`;
        await page.keyboard.press(record.key === 'Space' ? ' ' : record.key);
      } else if (tool === 'scroll') {
        lead = `Scrolled ${record.direction}.`;
        await page.evaluate((dir) => {
          const step = Math.max(100, window.innerHeight - 100);
          window.scrollBy({ top: dir === 'down' ? step : -step, left: 0, behavior: 'instant' });
        }, record.direction);
      } else if (tool === 'back') {
        lead = 'Went back.';
        await page.goBack({ waitUntil: 'load', timeout: 4000 });
      }
    } catch (err) {
      error = friendly(err, tool === 'type' ? 'type' : tool);
    }
    await this.#settle();
    let after;
    try {
      after = await this.#capture();
    } catch (err) {
      error = error || friendly(err, tool);
      after = before;
    }

    // 4. What happened.
    const newBlocked = this.#blocked.slice(blockedMark).filter((b) => b.nav).map((b) => b.url);
    if (newBlocked.length && !error) {
      error = `That tried to leave the prototype for another site (${newBlocked[0].slice(0, 120)}). This walk never visits other sites, so it was blocked and nothing loaded.`;
    }
    const changed = after.key !== before.key;
    const revisit = changed && this.#seen.has(after.key);
    this.#seen.add(after.key);
    const shot = `step-${pad(n)}.png`;
    await writeFile(path.join(this.#slugDir, shot), after.png);
    const step = {
      n,
      tool,
      target,
      ...(record.text !== undefined ? { text: record.text } : {}),
      ...(record.key ? { key: record.key } : {}),
      ...(record.direction ? { direction: record.direction } : {}),
      why,
      sure,
      urlBefore: before.urlPath,
      urlAfter: after.urlPath,
      changed,
      revisit,
      screenshot: shot,
      ...(error ? { error } : {}),
      ...(newBlocked.length ? { blocked: newBlocked } : {}),
      ...(this.#notes.length ? { notes: [...this.#notes] } : {}),
    };
    this.#steps.push(step);
    this.#met = await this.#checkDone();
    const capped = n >= this.#plan.maxSteps;
    if (capped) this.#outcome = 'step-cap';
    // The log is written before the result is returned, so a walk that dies right after still has it.
    await this.#writeLog();

    const leadLines = [lead];
    if (error) leadLines.push(`Problem: ${error}`);
    else if (!changed) leadLines.push('Nothing on the page seemed to change.');
    leadLines.push(...this.#notes);
    if (capped) leadLines.push('That was the last step you were allowed. The walk is over.');
    const text = this.#stateText(after, leadLines);
    if (capped) await this.#end();
    return error ? failed(text, after.png) : ok(text, after.png);
  }

  async #checkDone() {
    const d = this.#plan.doneWhen;
    if (!d) return null;
    if (!this.#page || this.#page.isClosed()) return this.#met;
    try {
      const inPage = await this.#evalRetry(checkDoneInPage, { text: d.text, selector: d.selector });
      if (d.text !== undefined && !inPage.text) return false;
      if (d.selector !== undefined && !inPage.selector) return false;
      if (d.urlPath !== undefined && new URL(this.#page.url()).pathname !== d.urlPath) return false;
      return true;
    } catch {
      return this.#met === null ? false : this.#met;
    }
  }

  #logObject() {
    const steps = this.#steps;
    return {
      slug: this.#plan.slug,
      task: this.#plan.task,
      baseUrl: this.#plan.baseUrl,
      start: this.#plan.start,
      startedAt: this.#startedAt,
      endedAt: iso(),
      outcome: this.#outcome,
      note: this.#note,
      doneWhen: { given: !!this.#plan.doneWhen, met: this.#plan.doneWhen ? this.#met : null },
      steps,
      summary: {
        steps: steps.length,
        unsure: steps.filter((s) => s.sure === 'unsure').length,
        backtracks: steps.filter((s) => s.tool === 'back' || s.revisit).length,
        deadEnds: steps.filter((s) => !s.changed || s.error).length,
        errors: steps.filter((s) => s.error).length,
      },
    };
  }

  // Written after every step and at the end: temp file, then rename, so a kill never leaves half a log.
  async #writeLog() {
    const tmp = path.join(this.#slugDir, 'log.json.tmp');
    await writeFile(tmp, JSON.stringify(this.#logObject(), null, 2) + '\n');
    await rename(tmp, this.logPath);
  }
}

// Validates the plan, reaches (or serves) the prototype, opens the browser, writes step-00 and the first log.
export async function startWalk(rawPlan, { allowOutside = false } = {}) {
  const plan = validateWalkPlan(rawPlan, { allowOutside });
  if (plan.fixturesDir) {
    let st = null;
    try {
      st = await stat(path.resolve(plan.fixturesDir));
    } catch {}
    if (!st || !st.isDirectory()) throw new PlanError(`Invalid walk plan: "fixturesDir" is not a folder: ${plan.fixturesDir}`);
  } else {
    await probe(plan.baseUrl);
  }
  const outDir = path.resolve(plan.out);
  const slugDir = path.join(outDir, plan.slug);
  await refuseSymlink(outDir);
  await refuseSymlink(slugDir);
  await mkdir(slugDir, { recursive: true });
  await cleanSlugDir(slugDir);
  const walk = new Walk(plan, slugDir);
  try {
    await walk.init();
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
    if (!['look', 'click', 'type', 'press', 'scroll', 'back', 'finish'].includes(tool)) throw new ScriptError(`${where}: unknown tool "${tool}"`);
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
