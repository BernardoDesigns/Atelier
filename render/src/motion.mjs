// Motion mode: a frame strip per transition and four mechanical checks. Opt-in per target (plan `motion` key).
//
// How time is controlled (checked by experiment on Chromium under Playwright 1.65.1):
//   - CSS animations, CSS transitions and Web Animations: every Animation object is paused and stepped by
//     setting `currentTime`. A page-level `animation-play-state: paused !important` rule (the hold) keeps CSS
//     animations on their first frame from the very start, because a short animation finishes in real time
//     before the first step otherwise. A `transitionrun` listener pauses CSS transitions the moment they exist
//     and `Element.prototype.animate` is wrapped so a script-created animation starts paused. The hold is not
//     the page's intent: when an animation is first seen, the hold is switched off for one style read to get
//     the page's own `animation-play-state` for it (scroll-reveal pages keep animations paused on purpose).
//     Animations the page keeps paused are token-checked but not stepped.
//   - When a stepped animation reaches its end it is finished, so `finish` and `animationend` events fire and
//     `.finished` promises resolve (a paused animation never does), then the page's chained next stage runs.
//   - JavaScript-driven motion (setTimeout, setInterval, requestAnimationFrame, Date.now, performance.now):
//     Playwright's `page.clock` is installed before navigation and paused at once, then advanced with
//     `runFor` between frames. The clock does not control `document.timeline`, CSS or Web Animation playback,
//     video, workers or the network, which is why CSS and Web Animations are stepped by hand.
//   - Layout-shift entries do fire under this stepping, as long as a frame is rendered after each step. A
//     1x1 screenshot between strip frames forces that.
// A transition with anything flagged as JS-driven is captured a second time and the two runs are compared, so
// the `deterministic` flag in the manifest is measured for those, not assumed.
import { writeFile, rm } from 'node:fs/promises';
import { createHash } from 'node:crypto';
import path from 'node:path';
import { DESCRIBE_SRC } from './describe.mjs';
import { normalizeEasing, TOKEN_DEFAULTS } from './plan.mjs';

const CLOCK_START = Date.UTC(2024, 0, 1);
const NAV_TIMEOUT = 15000;
const STEP_TIMEOUT = Number(process.env.ATELIER_RENDER_STEP_TIMEOUT_MS) || 5000;
const TAIL_MS = 500; // sampled after the window, to catch a late shift or late movement
const MOVE_EPSILON = 0.5; // px
const USABLE_OPACITY = 0.9;
// Elements sampled per page (pseudo-elements count). Overridable so a test can reach the cap cheaply.
const ELEMENT_CAP = Number(process.env.ATELIER_RENDER_MOTION_ELEMENT_CAP) || 2000;
export const CHECKS = ['tokens', 'reduced-motion', 'layout-shift', 'load-budget'];

// ---------------------------------------------------------------------------------------------------------
// Page side. String.raw keeps the backslashes of the regular expressions as written.
const PAGE_INIT = String.raw`(() => {
  // Init scripts also run in child frames; only the top frame is measured.
  if (window !== window.top) return;
  if (window.__atelierMotion) return;
  const describe = ${DESCRIBE_SRC};
  // The fake clock's Date is exact, but its tick count starts 0 or 1ms off from run to run (the real
  // milliseconds between install and pause leak into it). performance.now() and the fake
  // requestAnimationFrame follow the ticks, so a tween would start up to 1ms apart between two runs.
  // So: performance.now() is rebased on the fake Date, and requestAnimationFrame is rebuilt on the fake
  // setTimeout, firing on 16ms boundaries of that same Date. cancelAnimationFrame follows.
  const dateBase = Date.now();
  const fakeNow = () => Date.now() - dateBase;
  try { performance.now = fakeNow; } catch {}
  let rafSeq = 0;
  const rafTimers = new Map();
  window.requestAnimationFrame = (cb) => {
    const id = ++rafSeq;
    rafTimers.set(id, setTimeout(() => { rafTimers.delete(id); cb(fakeNow()); }, 16 - (fakeNow() % 16)));
    return id;
  };
  window.cancelAnimationFrame = (id) => {
    if (rafTimers.has(id)) { clearTimeout(rafTimers.get(id)); rafTimers.delete(id); }
  };
  const SKIP = new Set(['SCRIPT', 'STYLE', 'LINK', 'META', 'NOSCRIPT', 'TEMPLATE', 'HEAD', 'TITLE']);
  const CAP = ${ELEMENT_CAP};
  const M = (window.__atelierMotion = {
    ids: new WeakMap(), ords: new WeakMap(), nextId: 1, nextOrd: 1,
    pre: new WeakSet(), born: new WeakMap(), done: new WeakSet(), skip: new WeakSet(),
    held: new WeakSet(), recs: new WeakMap(), pageState: new WeakMap(),
    animatedIds: new Set(), observed: [], scrollDriven: [], stepErrors: 0,
    descs: {}, newDescs: {}, shifts: [], drained: 0, cur: 0, shiftSupported: false, obs: null,
  });
  const idOf = (el) => {
    let id = M.ids.get(el);
    if (!id) { id = M.nextId++; M.ids.set(el, id); M.ords.set(el, M.nextOrd++); }
    return id;
  };
  const descOf = (el, suffix = '', key) => {
    const id = key || String(idOf(el));
    if (!(id in M.descs)) { M.descs[id] = describe(el) + suffix; M.newDescs[id] = M.descs[id]; }
    return M.descs[id];
  };
  const round = (n) => Math.round(n * 100) / 100;
  const parentOf = (el) => el.parentElement || (el.getRootNode && el.getRootNode().host) || null;
  // Every element under root, open shadow roots included.
  const allIn = (root, out) => {
    for (const el of root.querySelectorAll('*')) {
      out.push(el);
      if (el.shadowRoot) allIn(el.shadowRoot, out);
    }
    return out;
  };

  const nativePause = Animation.prototype.pause;
  const nativePlay = Animation.prototype.play;
  const nativeAnimate = Element.prototype.animate;
  // What the page itself asked for through the Animation API (not our own holds).
  Animation.prototype.pause = function () { M.pageState.set(this, 'paused'); return nativePause.call(this); };
  Animation.prototype.play = function () { M.pageState.set(this, 'running'); return nativePlay.call(this); };

  // Layout-shift entries (transforms do not count, which is right).
  const pushShift = (e) => {
    const sources = (e.sources || []).map((s) => {
      const n = s.node && s.node.nodeType === 1 ? s.node : s.node && s.node.parentElement;
      return n ? describe(n) : '(removed element)';
    });
    M.shifts.push({ t: M.cur, value: e.value, sources });
  };
  try {
    M.shiftSupported = (PerformanceObserver.supportedEntryTypes || []).includes('layout-shift');
    if (M.shiftSupported) {
      M.obs = new PerformanceObserver((list) => { for (const e of list.getEntries()) pushShift(e); });
      M.obs.observe({ type: 'layout-shift', buffered: true });
    }
  } catch {}

  // The hold: CSS animations stay on their first frame from the start.
  const hold = document.createElement('style');
  hold.textContent = '*,*::before,*::after{animation-play-state:paused!important}';
  const add = () => document.documentElement.appendChild(hold);
  if (document.documentElement) add();
  else new MutationObserver((m, mo) => { if (document.documentElement) { mo.disconnect(); add(); } }).observe(document, { childList: true });

  // Shadow roots (open or closed) are seen as they are attached: document.getAnimations() does not return
  // what runs inside them, a page rule does not reach into them, and transition events do not leave them. Each
  // root gets its own hold (an adopted sheet, so a component that rewrites its innerHTML keeps it) and its own
  // transitionrun listener.
  M.roots = new Set();
  M.holdSheets = [];
  const holdTransitions = () => {
    for (const a of allAnims()) if (a instanceof CSSTransition && a.playState === 'running') { try { nativePause.call(a); } catch {} }
  };
  const allAnims = () => {
    const out = new Set(document.getAnimations());
    for (const r of M.roots) { try { for (const a of r.getAnimations()) out.add(a); } catch {} }
    return [...out];
  };
  const nativeAttachShadow = Element.prototype.attachShadow;
  Element.prototype.attachShadow = function (init) {
    const root = nativeAttachShadow.call(this, init);
    try {
      const sheet = new CSSStyleSheet();
      sheet.replaceSync('*,*::before,*::after{animation-play-state:paused!important}');
      root.adoptedStyleSheets = [...root.adoptedStyleSheets, sheet];
      M.holdSheets.push(sheet);
      root.addEventListener('transitionrun', holdTransitions, true);
      M.roots.add(root);
    } catch {}
    return root;
  };
  // Hold CSS transitions the moment they exist, and script-created animations at creation.
  document.addEventListener('transitionrun', holdTransitions, true);
  Element.prototype.animate = function (...args) {
    const a = nativeAnimate.apply(this, args);
    try { nativePause.call(a); } catch {}
    return a;
  };

  // Does the page itself want this animation running? A CSS animation: the page's own animation-play-state,
  // read with the hold switched off for one style read. Anything the page paused or played through the
  // Animation API: what it last asked for. Everything else: yes.
  const wantsRunning = (a) => {
    const asked = M.pageState.get(a);
    if (asked) return asked === 'running';
    if (!(a instanceof CSSAnimation)) return true;
    const el = a.effect && a.effect.target;
    if (!el) return true;
    const pseudo = (a.effect && a.effect.pseudoElement) || null;
    const sheets = [hold.sheet, ...M.holdSheets].filter(Boolean);
    let names = [], states = [];
    try {
      for (const s of sheets) s.disabled = true;
      const cs = getComputedStyle(el, pseudo);
      names = cs.animationName.split(',').map((s) => s.trim());
      states = cs.animationPlayState.split(',').map((s) => s.trim());
    } finally {
      for (const s of sheets) s.disabled = false;
      try { getComputedStyle(el, pseudo).animationPlayState; } catch {}
    }
    const i = names.indexOf(a.animationName);
    if (i < 0 || !states.length) return true;
    return states[i % states.length] !== 'paused';
  };

  // Jump every animation to its end state; infinite ones to their first frame (as the still shots do).
  M.settle = () => {
    for (const a of allAnims()) {
      const t = a.effect && a.effect.getComputedTiming ? a.effect.getComputedTiming() : null;
      if (t && t.endTime === Infinity) { nativePause.call(a); a.currentTime = 0; }
      else { try { a.finish(); } catch { nativePause.call(a); } }
    }
  };
  // Start of a transition. markPre: animations that exist now are not part of it, and shifts so far are
  // dropped (a step-triggered transition). A load transition keeps every shift from the first paint on.
  M.begin = (markPre) => {
    if (!markPre) return;
    for (const a of allAnims()) M.pre.add(a);
    if (M.obs) M.obs.takeRecords();
    M.shifts = []; M.drained = 0;
  };
  const pseudoKey = (p) => (p === '::before' ? 'b' : p === '::after' ? 'a' : '');
  const record = (a) => {
    const eff = a.effect;
    const timing = eff && eff.getTiming ? eff.getTiming() : {};
    const target = eff && eff.target ? eff.target : null;
    const pseudo = (eff && eff.pseudoElement) || '';
    const type = a instanceof CSSTransition ? 'transition' : a instanceof CSSAnimation ? 'animation' : 'web-animation';
    let property = '';
    if (type === 'transition') property = a.transitionProperty;
    else if (type === 'animation') property = a.animationName;
    else {
      try {
        const keys = new Set();
        for (const k of eff.getKeyframes()) for (const p of Object.keys(k)) if (!['offset', 'easing', 'composite', 'computedOffset'].includes(p)) keys.add(p);
        property = [...keys].join('+') || a.id || 'animation';
      } catch { property = a.id || 'animation'; }
    }
    if (target) M.animatedIds.add(String(idOf(target)) + pseudoKey(pseudo));
    // Where the easing lives: a CSS animation's animation-timing-function is applied to each keyframe (the
    // effect's own easing stays linear); a transition's timing function is the effect easing; a script
    // animation can use either. Keyframe easings count except on the last keyframe, which is never used. An
    // explicit linear only counts when nothing else is set (linear is the default, so it cannot be told apart).
    const easings = new Set();
    const effEasing = String(timing.easing || 'linear');
    if (effEasing !== 'linear') easings.add(effEasing);
    try {
      for (const k of eff.getKeyframes().slice(0, -1)) {
        const e = String(k.easing || 'linear');
        if (e !== 'linear') easings.add(e);
      }
    } catch {}
    if (!easings.size) easings.add('linear');
    const rec = {
      type, property,
      element: target ? descOf(target) + pseudo : '(no target)',
      duration: typeof timing.duration === 'number' ? timing.duration : 0,
      easings: [...easings],
      infinite: timing.iterations === Infinity,
      pagePaused: false,
    };
    M.observed.push(rec);
    M.recs.set(a, rec);
    return rec;
  };
  // Returns true when an animation was finished this pass (its events need a frame, then a second pass).
  M.step = (t) => {
    M.cur = t;
    let finishedAny = false;
    for (const a of allAnims()) {
      if (M.pre.has(a) || !a.effect) continue;
      let b = M.born.get(a);
      if (b === undefined) {
        b = t;
        M.born.set(a, t);
        const rec = record(a);
        if (!(a.timeline instanceof DocumentTimeline)) {
          // Scroll-driven and other timelines have no time we control.
          M.skip.add(a);
          M.scrollDriven.push(rec.element + ' ' + rec.property);
        } else if (!wantsRunning(a)) {
          M.held.add(a);
          rec.pagePaused = true;
        }
      } else if (M.held.has(a) && wantsRunning(a)) {
        // The page started it (a scroll-reveal class, play()): it begins now.
        M.held.delete(a);
        M.born.set(a, t);
        b = t;
        const rec = M.recs.get(a);
        if (rec) rec.pagePaused = false;
      }
      if (M.skip.has(a) || M.held.has(a) || M.done.has(a)) continue;
      try {
        if (a.playState === 'running') nativePause.call(a);
        const end = a.effect.getComputedTiming().endTime;
        if (end !== Infinity && t - b >= end) { a.finish(); M.done.add(a); finishedAny = true; }
        else a.currentTime = t - b;
      } catch { M.stepErrors++; }
    }
    return finishedAny;
  };

  // Is the primary element usable right now: in the viewport, not visibility:hidden, effective opacity at
  // least 0.9, not disabled, pointer-events not none, nothing painted above its centre, and a hit test at the
  // centre of its visible part returns it.
  const opacityOf = (el) => {
    let op = 1;
    for (let p = el; p; p = parentOf(p)) op *= parseFloat(getComputedStyle(p).opacity);
    return op;
  };
  const insideOrHost = (hit, el) => {
    if (!hit) return false;
    if (hit === el || el.contains(hit)) return true;
    for (let n = el; n; n = n.parentNode && n.parentNode.host ? n.parentNode.host : null) if (n === hit) return true;
    return false;
  };
  M.usable = (sel) => {
    let el;
    try { el = document.querySelector(sel); } catch (e) { return { ok: false, invalid: true, why: String(e.message).split('\n')[0] }; }
    if (!el) return { ok: false, why: 'no element matches' };
    const r = el.getBoundingClientRect();
    const vw = innerWidth, vh = innerHeight;
    if (r.width <= 0 || r.height <= 0) return { ok: false, why: 'has no size' };
    if (r.right <= 0 || r.bottom <= 0 || r.left >= vw || r.top >= vh) return { ok: false, why: 'outside the viewport' };
    const cs = getComputedStyle(el);
    if (cs.visibility !== 'visible') return { ok: false, why: 'visibility ' + cs.visibility };
    const op = opacityOf(el);
    if (op < ${USABLE_OPACITY}) return { ok: false, why: 'effective opacity ' + op.toFixed(2) };
    let off = false;
    try { off = !!el.closest('[disabled],[aria-disabled="true"],[inert]') || el.matches(':disabled'); } catch {}
    if (off) return { ok: false, why: 'disabled (disabled, aria-disabled or inert)' };
    if (cs.pointerEvents === 'none') return { ok: false, why: 'pointer-events none' };
    const x = (Math.max(r.left, 0) + Math.min(r.right, vw)) / 2, y = (Math.max(r.top, 0) + Math.min(r.bottom, vh)) / 2;
    const hit = document.elementFromPoint(x, y);
    if (!insideOrHost(hit, el)) return { ok: false, why: 'covered by ' + (hit ? describe(hit) : 'nothing') };
    // A layer that paints over the centre but ignores the pointer (an opaque splash with pointer-events: none)
    // is invisible to the hit test above. Look at the stack with pointer-events forced on.
    const forced = document.createElement('style');
    forced.textContent = '*,*::before,*::after{pointer-events:auto!important}';
    document.documentElement.appendChild(forced);
    let stack = [];
    try { stack = document.elementsFromPoint(x, y); } finally { forced.remove(); }
    const idx = stack.findIndex((n) => insideOrHost(n, el));
    for (const n of stack.slice(0, idx < 0 ? 0 : idx)) {
      if (insideOrHost(n, el) || n.contains(el)) continue;
      const ncs = getComputedStyle(n);
      if (ncs.visibility !== 'visible' || opacityOf(n) < 0.5) continue;
      const bg = ncs.backgroundColor;
      const clear = bg === 'rgba(0, 0, 0, 0)' || /,\s*0\)$/.test(bg);
      const media = ['IMG', 'SVG', 'VIDEO', 'CANVAS', 'PICTURE'].includes(n.tagName.toUpperCase());
      if (clear && ncs.backgroundImage === 'none' && !media) continue;
      return { ok: false, why: 'covered by ' + describe(n) + (ncs.pointerEvents === 'none' ? ' (pointer-events: none)' : '') };
    }
    return { ok: true, why: '' };
  };

  // One sample of the page: per-element box and style (pseudo-elements and open shadow roots included, up to
  // CAP), new layout-shift entries, the primary's usability.
  M.sample = (primary) => {
    if (M.obs) for (const e of M.obs.takeRecords()) pushShift(e);
    const snap = {};
    let count = 0, truncated = false;
    const list = document.body ? [document.body, ...allIn(document.body, [])] : [];
    for (const el of list) {
      if (SKIP.has(el.tagName)) continue;
      if (count >= CAP) { truncated = true; break; }
      count++;
      const id = idOf(el);
      descOf(el);
      const pid = parentOf(el) ? idOf(parentOf(el)) : 0;
      const cs = getComputedStyle(el), r = el.getBoundingClientRect();
      snap[id] = [round(r.x), round(r.y), round(r.width), round(r.height), cs.opacity, cs.transform, cs.visibility, cs.color,
        cs.backgroundColor, el.getAttribute('style') || '', pid, M.ords.get(el)];
      for (const ps of ['::before', '::after']) {
        const pcs = getComputedStyle(el, ps);
        if (pcs.content === 'none' || pcs.content === 'normal') continue;
        if (count >= CAP) { truncated = true; break; }
        count++;
        const key = id + pseudoKey(ps);
        descOf(el, ps, key);
        snap[key] = [0, 0, 0, 0, pcs.opacity, pcs.transform, pcs.visibility, pcs.color, pcs.backgroundColor, '', id, M.ords.get(el)];
      }
    }
    const out = {
      snap, newDescs: M.newDescs, animated: [...M.animatedIds], shifts: M.shifts.slice(M.drained),
      usable: primary ? M.usable(primary) : null, truncated, iframes: document.querySelectorAll('iframe,frame').length,
    };
    M.newDescs = {};
    M.drained = M.shifts.length;
    return out;
  };

  // The content on the page right now: visible text and visible media/controls, as stable strings.
  M.content = () => {
    const out = new Set();
    const list = document.body ? allIn(document.body, []) : [];
    for (const el of list) {
      if (SKIP.has(el.tagName)) continue;
      let text = '';
      for (const n of el.childNodes) if (n.nodeType === 3) text += n.nodeValue;
      text = text.replace(/\s+/g, ' ').trim();
      const media = ['IMG', 'SVG', 'VIDEO', 'CANVAS', 'INPUT', 'TEXTAREA', 'SELECT', 'BUTTON'].includes(el.tagName.toUpperCase());
      if (!text && !media) continue;
      const r = el.getBoundingClientRect();
      if (r.width <= 0 || r.height <= 0 || r.right <= 0 || r.left >= innerWidth) continue;
      if (getComputedStyle(el).visibility !== 'visible') continue;
      if (opacityOf(el) < ${USABLE_OPACITY}) continue;
      out.add(text ? 'text:' + text : 'el:' + describe(el));
    }
    return [...out].sort();
  };
})();`;

// ---------------------------------------------------------------------------------------------------------
// Pure analysis (node side), over the samples a capture returns.

const sha = (...parts) => {
  const h = createHash('sha256');
  for (const p of parts) h.update(p);
  return h.digest('hex');
};

function mergeDescs(samples) {
  const d = {};
  for (const s of samples) Object.assign(d, s.newDescs);
  return d;
}

const zeroBox = (v) => !v[0] && !v[1] && !v[2] && !v[3];

// Elements whose box moved, scaled or rotated (opacity and colour do not count). Each sample is compared with
// the one before it and with the first one, so a slow layout-property animation, whose steps are each under
// the threshold, is still seen. Pseudo-elements have no box here; their transform is compared.
export function findMovement(samples) {
  const descs = mergeDescs(samples);
  const moved = new Map(); // element description -> Set of kinds
  const cmp = (a, b) => {
    for (const id of Object.keys(b)) {
      const p = a[id];
      const c = b[id];
      if (!p) continue;
      const kinds = [];
      if (!zeroBox(p) && !zeroBox(c)) {
        if (Math.abs(c[0] - p[0]) > MOVE_EPSILON || Math.abs(c[1] - p[1]) > MOVE_EPSILON) kinds.push('position');
        if (Math.abs(c[2] - p[2]) > MOVE_EPSILON || Math.abs(c[3] - p[3]) > MOVE_EPSILON) kinds.push('size');
      }
      if (c[5] !== p[5]) kinds.push('transform');
      if (!kinds.length) continue;
      const name = descs[id] || `#${id}`;
      const set = moved.get(name) || new Set();
      kinds.forEach((k) => set.add(k));
      moved.set(name, set);
    }
  };
  for (let i = 1; i < samples.length; i++) {
    cmp(samples[i - 1].snap, samples[i].snap);
    if (i > 1) cmp(samples[0].snap, samples[i].snap);
  }
  return [...moved].map(([element, set]) => ({ element, kinds: [...set].sort() }));
}

// Elements that changed with no Animation to explain it: JS-driven motion, or something possibly so.
// Per property: opacity, transform, background colour and the style attribute count only an Animation on the
// element itself (an ancestor's fade says nothing about what a script does below it). Colour and visibility
// inherit, so an Animation on an ancestor covers them. A box change counts unless an Animation is on the
// element or an ancestor, or an animated element earlier in the document changed size in the same step (a
// height animation pushing what follows it).
export function findJsDriven(samples) {
  if (samples.length < 2) return [];
  const descs = mergeDescs(samples);
  const animated = new Set(samples.flatMap((s) => s.animated));
  const parents = {};
  for (const s of samples) for (const id of Object.keys(s.snap)) parents[id] = String(s.snap[id][10]);
  const coveredByAncestor = (id) => {
    for (let p = String(id), n = 0; p && p !== '0' && n < 200; p = parents[p], n++) if (animated.has(p)) return true;
    return false;
  };
  // Elements with an animated element inside: their box follows it (a height animation grows the parents).
  const hasAnimatedInside = new Set();
  for (const id of animated) {
    for (let p = parents[id], n = 0; p && p !== '0' && n < 200; p = parents[p], n++) hasAnimatedInside.add(p);
  }
  const changed = new Set();
  for (let i = 1; i < samples.length; i++) {
    const a = samples[i - 1].snap;
    const b = samples[i].snap;
    // The earliest animated element that changed size in this step: what comes after it may be pushed.
    let pushFrom = Infinity;
    for (const id of Object.keys(b)) {
      const p = a[id];
      if (!p || !animated.has(id)) continue;
      const c = b[id];
      if (!zeroBox(p) && !zeroBox(c) && (Math.abs(c[2] - p[2]) > MOVE_EPSILON || Math.abs(c[3] - p[3]) > MOVE_EPSILON)) pushFrom = Math.min(pushFrom, c[11]);
    }
    for (const id of Object.keys(b)) {
      const p = a[id];
      if (!p) continue;
      const c = b[id];
      const own = animated.has(id);
      let flag = false;
      for (const k of [4, 5, 8, 9]) if (c[k] !== p[k] && !own) flag = true;
      for (const k of [6, 7]) if (c[k] !== p[k] && !own && !coveredByAncestor(id)) flag = true;
      if (!zeroBox(p) && !zeroBox(c) && !own && !coveredByAncestor(id) && !hasAnimatedInside.has(id) && c[11] <= pushFrom) {
        if (['0', '1', '2', '3'].some((k) => Math.abs(c[k] - p[k]) > MOVE_EPSILON)) flag = true;
      }
      if (flag) changed.add(id);
    }
  }
  return [...changed].map((id) => descs[id] || `#${id}`);
}

const stableKey = (element, property, value) => `${element}|${property}|${value}`;

// What the run could not look at, for the details of the checks it affects.
function uncheckedOf(cap) {
  const u = {};
  if (cap.jsDriven.length) u.jsDriven = { count: cap.jsDriven.length, elements: cap.jsDriven.slice(0, 10) };
  if (cap.scrollDriven.length) u.scrollDriven = cap.scrollDriven.slice(0, 10);
  if (cap.iframes > 0) u.iframes = cap.iframes;
  if (cap.truncated) u.truncated = { elementCap: ELEMENT_CAP, note: 'more elements than the cap, so JS-driven and movement coverage is partial' };
  return u;
}
const withUnchecked = (result, cap, keys) => {
  const u = uncheckedOf(cap);
  const picked = Object.fromEntries(Object.entries(u).filter(([k]) => keys.includes(k)));
  if (!Object.keys(picked).length) return result;
  return { ...result, details: { ...(result.details || {}), unchecked: { ...((result.details || {}).unchecked || {}), ...picked } } };
};

export function checkTokens(tokens, cap) {
  if (!tokens) return { status: 'not-checked', reason: 'no motion tokens file given (pass --motion-tokens <file>)' };
  const observed = cap.observed;
  const js = cap.jsDriven;
  const keys = ['jsDriven', 'scrollDriven', 'iframes', 'truncated'];
  if (observed.length === 0) {
    if (js.length > 0 || cap.pixelsDiffer) {
      return withUnchecked({
        status: 'not-checked',
        reason: `only JS-driven motion was seen (${js.length ? `${js.length} element(s) changed with no Animation object` : 'frames differ with no Animation object'}), and that cannot be checked against tokens`,
      }, cap, keys);
    }
    return withUnchecked({ status: 'not-checked', reason: 'no animation or transition was observed in the window' }, cap, keys);
  }
  const allowedEasings = new Set(tokens.easings);
  const violations = [];
  const seen = new Set();
  const push = (v) => {
    if (seen.has(v.key)) return;
    seen.add(v.key);
    violations.push(v);
  };
  for (const o of cap.observed) {
    if (!tokens.durations.some((d) => Math.abs(d - o.duration) < 0.01)) {
      const value = `${o.duration}ms`;
      push({ key: stableKey(o.element, o.property, `duration ${value}`), kind: 'duration', element: o.element, property: o.property, value });
    }
    for (const easing of o.easings) {
      const norm = normalizeEasing(easing);
      if (!norm || !allowedEasings.has(norm)) {
        push({ key: stableKey(o.element, o.property, `easing ${easing}`), kind: 'easing', element: o.element, property: o.property, value: easing });
      }
    }
  }
  const extra = js.length ? `; ${js.length} JS-driven element(s) not checked` : '';
  const result = violations.length
    ? { status: 'fail', reason: `${violations.length} off-token value(s) in ${observed.length} animation(s)`, details: { animations: observed.length, violations } }
    : { status: 'pass', reason: `${observed.length} animation(s), all durations and easings on token${extra}`, details: { animations: observed.length, violations } };
  return withUnchecked(result, cap, keys);
}

export function checkReducedMotion(normal, reduced) {
  const keys = ['scrollDriven', 'iframes'];
  if (!reduced) return { status: 'not-checked', reason: `the reduced-motion run did not complete${normal.reducedError ? `: ${normal.reducedError}` : ''}` };
  if (normal.truncated || reduced.truncated) {
    return withUnchecked({ status: 'not-checked', reason: `more than ${ELEMENT_CAP} elements on the page: movement coverage would be incomplete, so it is not judged` }, normal, [...keys, 'truncated']);
  }
  if (normal.movement.length === 0) {
    return withUnchecked({ status: 'not-checked', reason: 'the normal run has no movement (only opacity or colour changes), so there is nothing to remove under reduced motion' }, normal, keys);
  }
  if (reduced.movement.length > 0) {
    const violations = reduced.movement.map((m) => ({ key: stableKey(m.element, 'movement', m.kinds.join('+')), element: m.element, property: 'movement', value: m.kinds.join('+') }));
    return withUnchecked({
      status: 'fail',
      reason: `${violations.length} element(s) still move with prefers-reduced-motion: reduce`,
      details: { normalMovingElements: normal.movement.length, violations },
    }, normal, keys);
  }
  const have = new Set(reduced.content);
  const missing = normal.content.filter((c) => !have.has(c));
  if (missing.length) {
    const violations = missing.map((c) => ({ key: stableKey(c, 'content', 'missing at the end of the reduced run'), element: c, property: 'content', value: 'missing at the end of the reduced run' }));
    return withUnchecked({
      status: 'fail',
      reason: `${missing.length} piece(s) of the final content are missing at the end of the reduced-motion run`,
      details: { normalMovingElements: normal.movement.length, violations },
    }, normal, keys);
  }
  return withUnchecked({ status: 'pass', reason: `${normal.movement.length} element(s) move normally, none move under reduced motion, and the final content is present`, details: { normalMovingElements: normal.movement.length } }, normal, keys);
}

export function checkLayoutShift(tokens, transition, cap) {
  const ceiling = tokens ? tokens.layoutShiftMax : TOKEN_DEFAULTS.layoutShiftMax;
  if (!cap.shiftSupported) return { status: 'not-checked', reason: 'this browser does not report layout-shift entries' };
  // From the start of the window to 500ms after its end, whatever the scan length.
  const until = transition.windowMs + TAIL_MS;
  const shifts = cap.shifts.filter((s) => s.t <= until);
  const total = Math.round(shifts.reduce((a, s) => a + s.value, 0) * 100000) / 100000;
  const byElement = new Map();
  for (const s of shifts) {
    for (const el of s.sources.length ? s.sources : ['(unknown element)']) byElement.set(el, (byElement.get(el) || 0) + s.value);
  }
  const violations = [...byElement].map(([element, v]) => {
    const value = (Math.round(v * 10000) / 10000).toFixed(4);
    return { key: stableKey(element, 'layout-shift', value), element, property: 'layout-shift', value };
  });
  const details = { total, ceiling, entries: shifts.length };
  if (total > ceiling) {
    return { status: 'fail', reason: `layout shift ${total} is above the ceiling ${ceiling}`, details: { ...details, violations } };
  }
  return { status: 'pass', reason: `layout shift ${total} is at or under the ceiling ${ceiling}`, details };
}

// Time from the load event (on the fake clock) until the primary action is usable. Network, parsing and
// anything before the load event are not counted, and neither is real-time work after it (a scheduler on
// MessageChannel, say): the fake clock does not run those.
export function checkLoadBudget(tokens, transition, primary, cap) {
  if (transition.trigger !== 'load') return { status: 'not-checked', reason: 'only a load-triggered transition has a load budget' };
  if (!primary) return { status: 'not-checked', reason: 'no motion.primary selector in the plan' };
  const budget = tokens ? tokens.loadBudgetMs : TOKEN_DEFAULTS.loadBudgetMs;
  const bad = cap.samples.find((s) => s.usable && s.usable.invalid);
  if (bad) return { status: 'not-checked', reason: `primary is not a valid CSS selector: ${bad.usable.why}`, details: { primary } };
  const first = cap.samples.find((s) => s.usable && s.usable.ok);
  const last = cap.samples[cap.samples.length - 1];
  if (!first) {
    const why = last && last.usable ? last.usable.why : 'unknown';
    return {
      status: 'fail',
      reason: `${primary} was never usable in the ${last ? last.t : 0}ms after the load event that were scanned (last blocker: ${why}), budget ${budget}ms`,
      details: { primary, budgetMs: budget, measuredMs: null, measuredFrom: 'load event', scannedMs: last ? last.t : 0, lastBlocker: why },
    };
  }
  const measuredMs = first.t;
  const details = { primary, budgetMs: budget, measuredMs, measuredFrom: 'load event', resolutionMs: 25 };
  return measuredMs <= budget
    ? { status: 'pass', reason: `${primary} was usable ${measuredMs}ms after the load event, budget ${budget}ms`, details }
    : { status: 'fail', reason: `${primary} was usable ${measuredMs}ms after the load event, over the ${budget}ms budget`, details };
}

// ---------------------------------------------------------------------------------------------------------
// Capture: one run of one transition in a fresh page. Returns samples, frames and what the page observed.

const range = (from, to, step) => {
  const out = [];
  for (let t = from; t <= to; t += step) out.push(t);
  return out;
};

async function applySteps(page, steps) {
  for (const step of steps) {
    if ('click' in step) await page.click(step.click, { timeout: STEP_TIMEOUT });
    else if ('fill' in step) await page.fill(step.fill[0], step.fill[1], { timeout: STEP_TIMEOUT });
    else if ('hover' in step) await page.hover(step.hover, { timeout: STEP_TIMEOUT });
    // A wait advances the page's fake clock, never real time.
    else if ('wait' in step) await page.clock.runFor(step.wait);
  }
}

// The page's fake clock belongs to its browser context, so every capture gets a context of its own.
export async function capture({ makeContext, url, target, transition, primary, tokens, reduced, reapply }) {
  const context = await makeContext(reduced ? { reducedMotion: 'reduce' } : {});
  try {
    return await captureIn(context, { url, target, transition, primary, tokens, reduced, reapply });
  } finally {
    await context.close();
  }
}

const TINY = { animations: 'allow', clip: { x: 0, y: 0, width: 1, height: 1 } };

async function captureIn(context, { url, target, transition, primary, tokens, reduced, reapply }) {
  const page = await context.newPage();
  page.setDefaultNavigationTimeout(NAV_TIMEOUT);
  try {
    // Order matters: the clock's own init script goes first, PAGE_INIT builds on the fake Date it sets up.
    await page.clock.install({ time: CLOCK_START });
    await page.clock.pauseAt(CLOCK_START + 100);
    await page.addInitScript(PAGE_INIT);
    const response = await page.goto(url, { waitUntil: 'load' });
    if (response && response.status() >= 400) throw new Error(`HTTP ${response.status()}`);
    await page.evaluate(reapply);
    const isLoad = transition.trigger === 'load';
    if (isLoad) {
      await page.evaluate('window.__atelierMotion.begin(false)');
    } else {
      // Let load-time script run on the fake clock, put the page in the target's own state with all motion
      // settled, then start the transition with the trigger steps.
      await page.clock.runFor(1000);
      await page.evaluate('window.__atelierMotion.settle()');
      await applySteps(page, target.setup || []);
      await page.clock.runFor(500);
      await page.evaluate('window.__atelierMotion.settle()');
      await page.evaluate(reapply);
      await page.evaluate('window.__atelierMotion.begin(true)');
      await applySteps(page, transition.trigger);
    }

    const { windowMs, frames: n } = transition;
    const frameTimes = Array.from({ length: n }, (_, i) => Math.round((i * windowMs) / (n - 1)));
    const scanLoad = isLoad && primary && !reduced;
    const stepMs = scanLoad ? 25 : 50;
    const scanEnd = scanLoad ? Math.max(windowMs, (tokens ? tokens.loadBudgetMs : TOKEN_DEFAULTS.loadBudgetMs) + 500) : windowMs;
    const times = [...new Set([...range(0, scanEnd + TAIL_MS, stepMs), ...frameTimes])].sort((a, b) => a - b);
    const wantFrame = (t) => (reduced ? t === 0 || t === windowMs : frameTimes.includes(t));

    const samples = [];
    const frames = [];
    let prev = 0;
    for (const t of times) {
      if (t > prev) await page.clock.runFor(t - prev);
      prev = t;
      // Step every animation. One that reached its end is finished, which fires its events at the next frame;
      // so render a frame and step again, so a chained next stage (animationend, .finished.then) starts now.
      let fin = await page.evaluate(`window.__atelierMotion.step(${t})`);
      for (let k = 0; k < 3 && fin; k++) {
        await page.screenshot(TINY);
        fin = await page.evaluate(`window.__atelierMotion.step(${t})`);
      }
      // A real frame after the last step: it gives layout-shift entries a frame to be computed in. Frames the
      // strip needs are full viewport shots, the rest are 1x1 clips.
      const buf = wantFrame(t) ? await page.screenshot({ animations: 'allow' }) : await page.screenshot(TINY);
      const s = await page.evaluate(`window.__atelierMotion.sample(${JSON.stringify(primary || null)})`);
      samples.push({ t, ...s });
      if (wantFrame(t)) frames.push({ t, buf });
    }
    const content = await page.evaluate('window.__atelierMotion.content()');
    const observed = await page.evaluate('window.__atelierMotion.observed');
    const scrollDriven = await page.evaluate('window.__atelierMotion.scrollDriven');
    const stepErrors = await page.evaluate('window.__atelierMotion.stepErrors');
    const shiftSupported = await page.evaluate('window.__atelierMotion.shiftSupported');
    const shifts = samples.flatMap((s) => s.shifts);
    const hashes = frames.map((f) => sha(f.buf));
    const pixelsDiffer = new Set(hashes).size > 1;
    // Every sample (box and style of each element, shifts, usability) plus the strip frames: two runs that
    // did the same thing give the same fingerprint.
    const fingerprint = sha(JSON.stringify(samples), ...frames.map((f) => f.buf));
    return {
      samples, frames, frameTimes, content, observed, scrollDriven, stepErrors, shiftSupported, shifts, pixelsDiffer, fingerprint,
      truncated: samples.some((s) => s.truncated),
      iframes: Math.max(0, ...samples.map((s) => s.iframes)),
      movement: findMovement(samples),
      jsDriven: findJsDriven(samples),
    };
  } finally {
    await page.close();
  }
}

// ---------------------------------------------------------------------------------------------------------
// Contact sheet: the frames side by side with the time under each, composed in a blank browser page.

const esc = (s) => String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/"/g, '&quot;');

async function writeContactSheet(browser, file, caption, frames) {
  const context = await browser.newContext({ viewport: { width: 1200, height: 800 }, deviceScaleFactor: 1 });
  try {
    const page = await context.newPage();
    const figures = frames
      .map((f) => `<figure><img src="data:image/png;base64,${f.buf.toString('base64')}"><figcaption>${f.t} ms</figcaption></figure>`)
      .join('');
    await page.setContent(
      `<!doctype html><meta charset="utf-8"><style>
html,body{margin:0;background:#fff;color:#111;font:12px/1.4 ui-monospace,Menlo,Consolas,monospace}
body{padding:16px;width:max-content}
h1{font-size:13px;margin:0 0 12px;font-weight:600}
.row{display:flex;gap:12px;align-items:flex-start}
figure{margin:0;width:300px}
img{display:block;width:300px;height:auto;border:1px solid #bbb}
figcaption{margin-top:6px;text-align:center}
</style><h1>${esc(caption)}</h1><div class="row">${figures}</div>`,
    );
    await page.evaluate(() => Promise.all([...document.images].map((i) => i.decode())));
    await page.screenshot({ path: file, fullPage: true });
  } finally {
    await context.close();
  }
}

// ---------------------------------------------------------------------------------------------------------

const notChecked = (reason) => Object.fromEntries(CHECKS.map((c) => [c, { status: 'not-checked', reason }]));
const triggerName = (t) => (t.trigger === 'load' ? 'load' : 'steps');

// Every motion check not-checked with one reason, and no strip written: a Storybook target, or a shot whose
// still did not work. Never a silent pass.
export function motionSkipped(motion, reason) {
  return motion.transitions.map((t) => ({
    name: t.name, trigger: triggerName(t), windowMs: t.windowMs, frameTimes: [], frames: [], contactSheet: null, deterministic: null,
    checks: notChecked(reason),
  }));
}
export const motionUnsupported = (motion) => motionSkipped(motion, 'motion mode does not support Storybook targets yet');

const oneLine = (err) => String(err && err.message ? err.message : err).split('\n')[0];

export async function runMotion({ browser, makeContext, target, theme, bp, tokens, slugDir, reapply, targetUrl }) {
  const results = [];
  const primary = target.motion.primary || null;
  for (const transition of target.motion.transitions) {
    const base = `${target.state}.${theme}.${bp}.motion-${transition.name}`;
    const entry = { name: transition.name, trigger: triggerName(transition), windowMs: transition.windowMs };
    const written = [];
    try {
      const args = { makeContext, url: targetUrl, target, transition, primary, tokens, reapply };
      const normal = await capture({ ...args, reduced: false });
      let reduced = null;
      try {
        reduced = await capture({ ...args, reduced: true });
      } catch (err) {
        normal.reducedError = oneLine(err);
      }

      // The four checks come from the normal capture and the reduced one, before anything that can fail
      // later (the determinism re-run, the contact sheet).
      Object.assign(entry, {
        frameTimes: normal.frameTimes,
        frames: [],
        contactSheet: null,
        deterministic: null,
        ...(normal.jsDriven.length ? { jsDriven: { count: normal.jsDriven.length, elements: normal.jsDriven.slice(0, 10) } } : {}),
        ...(normal.observed.some((o) => o.pagePaused)
          ? { pagePaused: normal.observed.filter((o) => o.pagePaused).map((o) => ({ element: o.element, property: o.property })) }
          : {}),
        ...(normal.scrollDriven.length ? { scrollDriven: normal.scrollDriven.slice(0, 10) } : {}),
        ...(normal.stepErrors ? { stepErrors: normal.stepErrors } : {}),
        checks: {
          tokens: checkTokens(tokens, normal),
          'reduced-motion': checkReducedMotion(normal, reduced),
          'layout-shift': checkLayoutShift(tokens, transition, normal),
          'load-budget': checkLoadBudget(tokens, transition, primary, normal),
        },
      });

      // Determinism: CSS and Web Animation stepping is exact by construction, and the suite asserts it. When
      // anything was flagged as JS-driven, capture again and compare, so the flag is measured.
      const jsDriven = normal.jsDriven.length > 0 || (normal.observed.length === 0 && normal.pixelsDiffer);
      if (!jsDriven) {
        entry.deterministic = true;
      } else {
        try {
          const again = await capture({ ...args, reduced: false });
          entry.deterministic = again.fingerprint === normal.fingerprint;
          entry.determinismNote = entry.deterministic
            ? 'JS-driven motion, driven by the fake clock; a second run matched exactly'
            : 'JS-driven motion; a second run differed, so the page reads real time (document.timeline, network or workers) and these frames are best effort';
        } catch (err) {
          entry.deterministic = null;
          entry.determinismNote = `the verification run failed: ${oneLine(err)}`;
        }
      }

      try {
        for (let i = 0; i < normal.frames.length; i++) {
          const name = `${base}.f${i}.png`;
          await writeFile(path.join(slugDir, name), normal.frames[i].buf);
          written.push(name);
        }
        entry.frames = [...written];
        const sheet = `${base}.sheet.png`;
        try {
          await writeContactSheet(browser, path.join(slugDir, sheet), `${target.state} / ${transition.name} / ${theme} ${bp} (${transition.windowMs} ms window)`, normal.frames);
          written.push(sheet);
          entry.contactSheet = sheet;
        } catch (err) {
          entry.contactSheetNote = `the contact sheet could not be made: ${oneLine(err)}`;
        }
        if (reduced && reduced.frames.length) {
          const first = `${base}.reduced-first.png`;
          const last = `${base}.reduced-last.png`;
          await writeFile(path.join(slugDir, first), reduced.frames[0].buf);
          written.push(first);
          await writeFile(path.join(slugDir, last), reduced.frames[reduced.frames.length - 1].buf);
          written.push(last);
          entry.reducedFrames = { first, last };
        }
      } catch (err) {
        // No orphan files: when the manifest says no frames, none are left on disk.
        for (const f of written) await rm(path.join(slugDir, f), { force: true });
        Object.assign(entry, { frames: [], contactSheet: null });
        delete entry.reducedFrames;
        entry.framesNote = `the frames could not be written: ${oneLine(err)}`;
      }
    } catch (err) {
      const reason = `transition failed: ${oneLine(err)}`;
      for (const f of written) await rm(path.join(slugDir, f), { force: true });
      Object.assign(entry, { frameTimes: [], frames: [], contactSheet: null, deterministic: null, error: reason, checks: notChecked(reason) });
    }
    results.push(entry);
  }
  return results;
}

// Counts of pass, fail and not-checked per check over every transition of every shot.
export function summarizeMotion(shots) {
  const checks = Object.fromEntries(CHECKS.map((c) => [c, { pass: 0, fail: 0, 'not-checked': 0 }]));
  let transitions = 0;
  for (const shot of shots) {
    for (const tr of shot.motion || []) {
      transitions++;
      for (const c of CHECKS) checks[c][tr.checks[c].status]++;
    }
  }
  return { transitions, checks };
}
