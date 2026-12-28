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
import { normalizeEasing, positionsOf, TOKEN_DEFAULTS } from './plan.mjs';

const CLOCK_START = Date.UTC(2024, 0, 1);
const NAV_TIMEOUT = 15000;
const STEP_TIMEOUT = Number(process.env.ATELIER_RENDER_STEP_TIMEOUT_MS) || 5000;
const TAIL_MS = 500; // sampled after the window, to catch a late shift or late movement
const MOVE_EPSILON = 0.5; // px
const USABLE_OPACITY = 0.9;
// Elements sampled per page (pseudo-elements count). Overridable so a test can reach the cap cheaply.
const ELEMENT_CAP = Number(process.env.ATELIER_RENDER_MOTION_ELEMENT_CAP) || 2000;
export const CHECKS = ['tokens', 'reduced-motion', 'layout-shift', 'load-budget'];
// The hold, one rule per selector so a pseudo-element a browser does not know only drops its own rule.
// Chromium accepts all of these (checked): ::backdrop, ::marker and the ::view-transition family.
// An element a scrub has freed (FREE, set in M.step) is outside the hold for good. Switching the hold off and on
// around it at every step (readIntents) left Chromium painting a stale frame of its scroll-linked opacity while
// its computed style was right, so the reduced frames showed text as missing that the page shows (finding 12).
const FREE = 'data-atelier-free';
const HOLD_CSS = [
  `*:not([${FREE}]),*:not([${FREE}])::before,*:not([${FREE}])::after`, '*::backdrop', '*::marker', '*::view-transition', '*::view-transition-group(*)',
  '*::view-transition-image-pair(*)', '*::view-transition-old(*)', '*::view-transition-new(*)',
].map((s) => `${s}{animation-play-state:paused!important}`).join('\n');
// Allowed to animate under prefers-reduced-motion: opacity, colours that cannot change geometry, visibility.
// box-shadow is not allowed (its spread changes geometry), nor is anything unknown.
export const REDUCED_ALLOWED = new Set([
  'opacity', 'visibility', 'color', 'background-color', 'border-color', 'border-top-color', 'border-right-color',
  'border-bottom-color', 'border-left-color', 'outline-color', 'text-decoration-color', 'fill', 'stroke',
]);
// Durations at or under this are the reduced-motion reset idiom (animation-duration: 0.01ms) and count as none.
const NEGLIGIBLE_MS = 1;
const CAPTURE_TIMEOUT = Number(process.env.ATELIER_RENDER_MOTION_CAPTURE_TIMEOUT_MS) || 60000;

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
  const HOLD_CSS = ${JSON.stringify(HOLD_CSS)};
  const M = (window.__atelierMotion = {
    ids: new WeakMap(), ords: new WeakMap(), nextId: 1, nextOrd: 1,
    pre: new WeakSet(), born: new WeakMap(), done: new WeakSet(), skip: new WeakSet(),
    held: new WeakSet(), recs: new WeakMap(), pageState: new WeakMap(),
    animatedIds: new Set(), animProps: {}, observed: [], scrollDriven: [], stepErrors: 0,
    preLeft: new WeakSet(), pos: new WeakMap(), lastT: new WeakMap(), errored: new WeakSet(),
    descs: {}, newDescs: {}, paths: {}, newPaths: {}, shifts: [], drained: 0, cur: 0, shiftSupported: false, obs: null,
    scrub: false,
  });
  const scrollLinked = (a) => !!a.timeline && !(a.timeline instanceof DocumentTimeline);
  const idOf = (el) => {
    let id = M.ids.get(el);
    if (!id) { id = M.nextId++; M.ids.set(el, id); M.ords.set(el, M.nextOrd++); }
    return id;
  };
  // Where an element sits, for violation keys. describe() gives "div" for every plain div, so two of them
  // would share a key and an old violation on one could hide a new one on the other. The path runs from the
  // nearest ancestor with an id (or from body) down to the element, with a position among same-tag siblings
  // only where there is more than one: "#app>main>div[2]>p". It changes when the structure above the element
  // changes, which makes an old violation look new. That errs toward blocking.
  // An id roots a path only when it can be trusted to name one element for good: it must be the only element
  // with that id in its document or shadow root (copy-pasted markup repeats ids), and it must not look
  // generated at run time (React useId ":r1:", Radix, Headless UI), since those shift when a component is
  // added. Otherwise the walk goes on. "#shadow" marks a shadow boundary, so a host's light child and its
  // shadow child differ. A path that had to be cut keeps its LEAF end, where two siblings differ, and starts
  // with "…>".
  const rootId = (n) => {
    const id = typeof n.id === 'string' ? n.id : '';
    if (!id || /[:]|^radix-|^headlessui-/.test(id)) return '';
    try {
      const root = n.getRootNode();
      if (root.querySelectorAll('#' + CSS.escape(id)).length !== 1) return '';
    } catch { return ''; }
    return '#' + id.replace(/[>|]/g, '_');
  };
  const pathOf = (el) => {
    const parts = [];
    let cut = false;
    for (let n = el, depth = 0; n && n.nodeType === 1; n = parentOf(n), depth++) {
      if (depth >= 40) { cut = true; break; }
      const rid = rootId(n);
      if (rid) { parts.unshift(rid); break; }
      const tag = String(n.localName || 'el');
      if (tag === 'body' || tag === 'html') { parts.unshift(tag); break; }
      const kids = n.parentNode && n.parentNode.children ? n.parentNode.children : [];
      let same = 0, at = 0;
      for (const k of kids) { if (k.localName === n.localName) { same++; if (k === n) at = same; } }
      parts.unshift(same > 1 ? tag + '[' + at + ']' : tag);
      if (n.parentNode && n.parentNode.host) parts.unshift('#shadow');
    }
    let p = parts.join('>');
    if (cut) p = '…>' + p;
    return p.length > 240 ? '…>' + p.slice(-238) : p;
  };
  const descOf = (el, suffix = '', key) => {
    const id = key || String(idOf(el));
    if (!(id in M.descs)) {
      M.descs[id] = describe(el) + suffix; M.newDescs[id] = M.descs[id];
      M.paths[id] = pathOf(el) + suffix; M.newPaths[id] = M.paths[id];
    }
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
  hold.textContent = HOLD_CSS;
  const add = () => document.documentElement.appendChild(hold);
  if (document.documentElement) add();
  else new MutationObserver((m, mo) => { if (document.documentElement) { mo.disconnect(); add(); } }).observe(document, { childList: true });

  // Shadow roots (open or closed) are seen as they are attached: document.getAnimations() does not return
  // what runs inside them, a page rule does not reach into them, and transition events do not leave them. Each
  // root gets its own hold (an adopted sheet, so a component that rewrites its innerHTML keeps it) and its own
  // transitionrun listener.
  // Roots made with attachShadow are caught there (closed ones too). Declarative ones (<template
  // shadowrootmode>) have no call to wrap, so open roots are also found by walking for el.shadowRoot: from a
  // mutation observer (early, before their animations get going) and again at every step.
  M.roots = new Set();
  M.holdSheets = [];
  M.closedRoots = 0;
  // A transition has run in real time since the frame that made it, a few milliseconds that differ from run to
  // run. One never stepped yet goes back to 0, where step() starts it anyway: otherwise the frame painted next
  // shows that sliver, and a transition on left or top reports it as a layout shift of a different size each run.
  const holdTransitions = () => {
    for (const a of allAnims()) {
      if (!(a instanceof CSSTransition) || a.playState !== 'running') continue;
      try { nativePause.call(a); if (!M.born.has(a)) a.currentTime = 0; } catch {}
    }
  };
  const adoptRoot = (root, mode) => {
    if (M.roots.has(root)) return;
    try {
      const sheet = new CSSStyleSheet();
      sheet.replaceSync(HOLD_CSS);
      root.adoptedStyleSheets = [...root.adoptedStyleSheets, sheet];
      M.holdSheets.push(sheet);
      root.addEventListener('transitionrun', holdTransitions, true);
      M.roots.add(root);
      if (mode === 'closed') M.closedRoots++;
    } catch {}
  };
  const refreshRoots = () => {
    const walk = (scope) => {
      for (const el of scope.querySelectorAll('*')) {
        if (el.shadowRoot) { adoptRoot(el.shadowRoot, 'open'); walk(el.shadowRoot); }
      }
    };
    try { walk(document); } catch {}
  };
  const allAnims = () => {
    refreshRoots();
    const out = new Set(document.getAnimations());
    for (const r of M.roots) { try { for (const a of r.getAnimations()) out.add(a); } catch {} }
    return [...out];
  };
  const nativeAttachShadow = Element.prototype.attachShadow;
  Element.prototype.attachShadow = function (init) {
    const root = nativeAttachShadow.call(this, init);
    adoptRoot(root, init && init.mode);
    return root;
  };
  new MutationObserver(() => refreshRoots()).observe(document, { childList: true, subtree: true });
  // Hold CSS transitions the moment they exist, and script-created animations at creation.
  document.addEventListener('transitionrun', holdTransitions, true);
  Element.prototype.animate = function (...args) {
    const a = nativeAnimate.apply(this, args);
    try { nativePause.call(a); } catch {}
    return a;
  };
  // reverse() plays the animation through the browser's own play, not the wrapped one, so without this it runs
  // backwards in real time until it is first stepped, and its frame 0 is no longer its end on a slow machine.
  // Stepping honours the negative playbackRate, so it is held at its new start and marked as running.
  const nativeReverse = Animation.prototype.reverse;
  Animation.prototype.reverse = function () {
    const r = nativeReverse.call(this);
    M.pageState.set(this, 'running');
    if (this.timeline instanceof DocumentTimeline) { try { nativePause.call(this); } catch {} }
    return r;
  };

  // Does the page itself want this animation running? A CSS animation: the page's own animation-play-state,
  // read with the hold switched off for one style read. Anything the page paused or played through the
  // Animation API: what it last asked for. Everything else: yes.
  // One switch-off of the hold reads the intent of every CSS animation in the list at once.
  const readIntents = (list) => {
    const out = new Map();
    const css = list.filter((a) => a instanceof CSSAnimation && a.effect && a.effect.target);
    if (!css.length) return out;
    const sheets = [hold.sheet, ...M.holdSheets].filter(Boolean);
    try {
      for (const s of sheets) s.disabled = true;
      for (const a of css) {
        const cs = getComputedStyle(a.effect.target, a.effect.pseudoElement || null);
        const names = cs.animationName.split(',').map((s) => s.trim());
        const states = cs.animationPlayState.split(',').map((s) => s.trim());
        const i = names.indexOf(a.animationName);
        out.set(a, i < 0 || !states.length ? true : states[i % states.length] !== 'paused');
      }
    } finally {
      for (const s of sheets) s.disabled = false;
      // Flush style so the hold is back in force before anything else looks.
      try { getComputedStyle(document.documentElement).animationPlayState; } catch {}
    }
    return out;
  };
  const wantsRunning = (a, intents) => {
    const asked = M.pageState.get(a);
    if (asked) return asked === 'running';
    return intents ? intents.get(a) !== false : true;
  };

  // Jump every animation to its end state; infinite ones to their first frame (as the still shots do).
  // An animation the page itself keeps paused (CSS play-state or Animation.pause()) is left alone: it is not
  // finished, and M.preLeft remembers it so that a later play() by the transition's trigger is noticed.
  M.settle = () => {
    const list = allAnims();
    const intents = readIntents(list);
    for (const a of list) {
      if (!a.effect) continue;
      // A scroll timeline has no end to jump to: its frame is the scroll position.
      if (scrollLinked(a)) continue;
      if (!wantsRunning(a, intents)) { M.preLeft.add(a); continue; }
      const t = a.effect.getComputedTiming ? a.effect.getComputedTiming() : null;
      if (t && t.endTime === Infinity) { nativePause.call(a); a.currentTime = 0; }
      else { try { a.finish(); } catch { nativePause.call(a); } }
    }
  };
  // Start of a transition. markPre: animations that exist now are not part of it, and shifts so far are
  // dropped (a step-triggered transition). A load transition keeps every shift from the first paint on.
  // scrub: scroll-linked animations that exist now are the subject, not the "before" (see M.step).
  M.begin = (markPre, scrub) => {
    M.scrub = !!scrub;
    if (!markPre) return;
    for (const a of allAnims()) if (!(scrub && scrollLinked(a))) M.pre.add(a);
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
    // The properties this animation animates, in hyphenated form ("translate", "background-color").
    const props = new Set();
    if (type === 'transition') props.add(String(a.transitionProperty));
    else {
      try {
        for (const k of eff.getKeyframes()) for (const p of Object.keys(k)) {
          if (!['offset', 'easing', 'composite', 'computedOffset'].includes(p)) props.add(p === 'cssFloat' ? 'float' : p.replace(/[A-Z]/g, (c) => '-' + c.toLowerCase()));
        }
      } catch {}
    }
    if (target) {
      const key = String(idOf(target)) + pseudoKey(pseudo);
      M.animatedIds.add(key);
      const have = M.animProps[key] || (M.animProps[key] = []);
      for (const p of props) if (!have.includes(p)) have.push(p);
    }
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
    // Coming in or going out, read from opacity: from nothing to something, or back. A run played backwards swaps.
    let fades = null;
    try {
      const ks = eff.getKeyframes();
      const ends = [ks[0].opacity, ks[ks.length - 1].opacity].map(Number);
      const backwards = /^(alternate-)?reverse$/.test(timing.direction || '') !== (a.playbackRate < 0);
      if (backwards) ends.reverse();
      if (ends[0] < 0.01 && ends[1] > 0.01) fades = 'in';
      else if (ends[0] > 0.01 && ends[1] < 0.01) fades = 'out';
    } catch {}
    const rec = {
      type, property, fades, scrollLinked: scrollLinked(a),
      element: target ? descOf(target) + pseudo : '(no target)',
      path: target ? M.paths[String(idOf(target))] + pseudo : '(no target)',
      // A scroll-linked animation's duration is not time (null: not token-checked, its easing still is).
      duration: scrollLinked(a) ? null : typeof timing.duration === 'number' ? timing.duration : 0,
      easings: [...easings],
      props: [...props],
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
    const list = allAnims();
    const intents = readIntents(list);
    const plain = (a) => a instanceof CSSAnimation || a instanceof CSSTransition;
    for (const a of list) {
      if (!a.effect) continue;
      if (M.pre.has(a)) {
        // Left alone at settle because the page keeps it paused: the trigger may start it (play(), a class).
        if (!M.preLeft.has(a) || !wantsRunning(a, intents)) continue;
        M.pre.delete(a);
        M.preLeft.delete(a);
      }
      if (!M.born.has(a)) {
        M.born.set(a, t);
        const rec = record(a);
        M.lastT.set(a, t);
        M.pos.set(a, plain(a) ? 0 : Number(a.currentTime) || 0);
        if (!(a.timeline instanceof DocumentTimeline)) {
          // Scroll-driven and other timelines have no time we control. In a scrub the scroll position is the
          // time: its element leaves the hold (see FREE), so the page's own animation-play-state rules from
          // here on, unless the page itself keeps it paused now.
          M.skip.add(a);
          M.scrollDriven.push(rec.element + ' ' + rec.property);
          if (M.scrub && wantsRunning(a, intents)) {
            try { if (a.effect.target) a.effect.target.setAttribute('${FREE}', ''); nativePlay.call(a); } catch {}
          }
        } else if (!wantsRunning(a, intents)) {
          M.held.add(a);
          rec.pagePaused = true;
        }
      } else if (M.held.has(a) && wantsRunning(a, intents)) {
        // The page started it (a scroll-reveal class, play()): it begins now, from where the page left it.
        M.held.delete(a);
        M.lastT.set(a, t);
        if (!plain(a)) M.pos.set(a, Number(a.currentTime) || 0);
        const rec = M.recs.get(a);
        if (rec) rec.pagePaused = false;
      } else if (!M.skip.has(a) && !M.held.has(a) && !M.done.has(a) && !wantsRunning(a, intents)) {
        // The page paused it mid-window: it stays where it was last stepped.
        M.held.add(a);
      }
      if (M.skip.has(a) || M.held.has(a) || M.done.has(a)) continue;
      try {
        // Time moves by the animation's own playbackRate (a reverse() runs backwards).
        const rate = a.playbackRate || 1;
        const pos = (M.pos.get(a) || 0) + (t - M.lastT.get(a)) * rate;
        M.pos.set(a, pos);
        M.lastT.set(a, t);
        // Seeking an animation that is not paused (running, or finished) would restart it in real time.
        if (a.playState !== 'paused') nativePause.call(a);
        const end = a.effect.getComputedTiming().endTime;
        if (end !== Infinity && ((rate > 0 && pos >= end) || (rate < 0 && pos <= 0))) { a.finish(); M.done.add(a); finishedAny = true; }
        else a.currentTime = pos;
      } catch {
        if (!M.errored.has(a)) { M.errored.add(a); M.stepErrors++; }
      }
    }
    return finishedAny;
  };
  // Is a stepped animation with an end still on its way there? A pointer film rests at a point until none is.
  M.live = () => allAnims().some((a) => {
    try {
      return a.effect && M.born.has(a) && !M.skip.has(a) && !M.held.has(a) && !M.done.has(a) && a.effect.getComputedTiming().endTime !== Infinity;
    } catch { return false; }
  });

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
    // Five points are probed, not one: the centre and four points a quarter of the way in from each corner of
    // the visible part. A layer painted over part of the primary (the left half of a button, say) misses the
    // centre and is still a cover. The hit test above stays at the centre.
    const vl = Math.max(r.left, 0), vr = Math.min(r.right, vw), vt = Math.max(r.top, 0), vb = Math.min(r.bottom, vh);
    const pts = [[x, y]];
    for (const fx of [0.25, 0.75]) for (const fy of [0.25, 0.75]) pts.push([vl + (vr - vl) * fx, vt + (vb - vt) * fy]);
    const forced = document.createElement('style');
    forced.textContent = '*,*::before,*::after{pointer-events:auto!important}';
    document.documentElement.appendChild(forced);
    let stacks = [];
    try { stacks = pts.map((p) => document.elementsFromPoint(p[0], p[1])); } finally { forced.remove(); }
    const stack = stacks[0] || [];
    const idx = stack.findIndex((n) => insideOrHost(n, el));
    // What counts as painted at this point. A box with a background or a background image is. An image or a
    // video fills its box. An <svg> root and a <canvas> do NOT: a full-page <svg> or <canvas> that draws one
    // small thing (a custom cursor, a glow) is an empty box everywhere else, and counting the box made the
    // primary "covered" for ever on a real site. So:
    //   - an <svg> root with no background is skipped; what it draws is in the stack as its own shapes, because
    //     with pointer-events forced to auto an SVG shape is hit only where its fill or stroke is painted;
    //   - an SVG shape counts when that fill or stroke is at least half opaque;
    //   - an SVG <image> or <use> counts by its box, like an <img>: fill and stroke say nothing about what it
    //     draws, and under an inherited fill="none" it would otherwise read as empty;
    //   - a <canvas> counts when the pixel under the point can be read and is at least half opaque. When it
    //     reads as less than that, or cannot be read (a WebGL buffer already cleared, a tainted canvas), it is
    //     NOT treated as a cover, and the result says a canvas above was not counted.
    const alphaOf = (c) => {
      if (!c || c === 'none') return 0;
      if (c === 'transparent') return 0;
      // A gradient or a pattern: something is drawn, whatever fallback colour follows the url().
      if (/url\(/.test(c)) return 1;
      const m = /rgba?\(([^)]*)\)/.exec(c);
      if (!m) return 1; // a named paint or a colour syntax not parsed here: treat as drawn
      const p = m[1].split(/[,\/ ]+/).filter(Boolean);
      return p.length >= 4 ? parseFloat(p[3]) : 1;
    };
    const shapePainted = (ncs) =>
      alphaOf(ncs.fill) * parseFloat(ncs.fillOpacity || '1') >= 0.5 ||
      (ncs.stroke !== 'none' && parseFloat(ncs.strokeWidth || '0') > 0 && alphaOf(ncs.stroke) * parseFloat(ncs.strokeOpacity || '1') >= 0.5);
    const canvasAlphaAt = (cv, px, py) => {
      try {
        const cr = cv.getBoundingClientRect();
        if (!(cr.width > 0 && cr.height > 0 && cv.width > 0 && cv.height > 0)) return 0;
        const sx = Math.floor((px - cr.left) * (cv.width / cr.width)), sy = Math.floor((py - cr.top) * (cv.height / cr.height));
        // Read through a 1x1 scratch canvas. Calling getContext on the page's own canvas could create a context
        // of the wrong kind and break the page.
        const tmp = document.createElement('canvas');
        tmp.width = 1; tmp.height = 1;
        const ctx = tmp.getContext('2d');
        ctx.drawImage(cv, sx, sy, 1, 1, 0, 0, 1, 1);
        return ctx.getImageData(0, 0, 1, 1).data[3];
      } catch { return null; }
    };
    const dimCanvases = new Set(); // canvases above the primary that were not counted as a cover
    const byBox = (n) => (typeof SVGImageElement !== 'undefined' && n instanceof SVGImageElement) || (typeof SVGUseElement !== 'undefined' && n instanceof SVGUseElement);
    for (let k = 0; k < pts.length; k++) {
      const st = stacks[k] || [];
      const at = st.findIndex((n) => insideOrHost(n, el));
      for (const n of st.slice(0, at < 0 ? 0 : at)) {
        if (insideOrHost(n, el) || n.contains(el)) continue;
        const ncs = getComputedStyle(n);
        if (ncs.visibility !== 'visible' || opacityOf(n) < 0.5) continue;
        const bg = ncs.backgroundColor;
        const clear = bg === 'rgba(0, 0, 0, 0)' || /,\s*0\)$/.test(bg);
        const tag = n.tagName.toUpperCase();
        let painted = !(clear && ncs.backgroundImage === 'none');
        if (!painted) {
          if (tag === 'IMG' || tag === 'VIDEO' || byBox(n)) painted = true;
          else if (tag === 'CANVAS') {
            const a = canvasAlphaAt(n, pts[k][0], pts[k][1]);
            if (a === null || a < 128) dimCanvases.add(n);
            else painted = true;
          } else if (tag !== 'SVG' && typeof SVGGraphicsElement !== 'undefined' && n instanceof SVGGraphicsElement) painted = shapePainted(ncs);
        }
        if (!painted) continue;
        return { ok: false, why: 'covered by ' + describe(n) + (k === 0 ? '' : ' over part of it') + (ncs.pointerEvents === 'none' ? ' (pointer-events: none)' : '') };
      }
    }
    const canvasAbove = dimCanvases.size;
    // A curtain painted by a pseudo-element (body::after { position: fixed; inset: 0; ... }): the stack above
    // names only the element that owns it, so the ::before and ::after of the primary, its ancestors and
    // every layer above it are read too. Only fixed or absolute ones are layers; a box is rebuilt from the
    // computed offsets and size (an approximation). Those of the primary and its ancestors must cover all of the
    // primary, so decoration inside the button does not count.
    const chain = [];
    for (let p = el; p; p = parentOf(p)) chain.push(p);
    const above = stack.slice(0, idx < 0 ? 0 : idx);
    const vis = { left: Math.max(r.left, 0), top: Math.max(r.top, 0), right: Math.min(r.right, vw), bottom: Math.min(r.bottom, vh) };
    for (const n of new Set([...above, ...chain])) {
      for (const ps of ['::before', '::after']) {
        let pcs;
        try { pcs = getComputedStyle(n, ps); } catch { continue; }
        if (pcs.content === 'none' || pcs.content === 'normal') continue;
        if (pcs.position !== 'fixed' && pcs.position !== 'absolute') continue;
        if (pcs.visibility !== 'visible') continue;
        const z = parseInt(pcs.zIndex, 10);
        if (!Number.isNaN(z) && z < 0) continue;
        if (opacityOf(n) * parseFloat(pcs.opacity) < 0.5) continue;
        const bg = pcs.backgroundColor;
        if ((bg === 'rgba(0, 0, 0, 0)' || /,\s*0\)$/.test(bg)) && pcs.backgroundImage === 'none') continue;
        const w = parseFloat(pcs.width), h = parseFloat(pcs.height);
        if (!(w > 0 && h > 0)) continue;
        let x0, y0;
        if (pcs.position === 'fixed') { x0 = parseFloat(pcs.left); y0 = parseFloat(pcs.top); }
        else {
          let cb = n;
          while (cb && getComputedStyle(cb).position === 'static') cb = cb.parentElement;
          const base = cb ? cb.getBoundingClientRect() : { left: -scrollX, top: -scrollY };
          x0 = base.left + parseFloat(pcs.left);
          y0 = base.top + parseFloat(pcs.top);
        }
        if (!Number.isFinite(x0) || !Number.isFinite(y0)) continue;
        const box = { left: x0, top: y0, right: x0 + w, bottom: y0 + h };
        if (x < box.left || x > box.right || y < box.top || y > box.bottom) continue;
        if (chain.includes(n) && (box.left > vis.left || box.top > vis.top || box.right < vis.right || box.bottom < vis.bottom)) continue;
        return { ok: false, why: 'covered by ' + describe(n) + ps + (pcs.pointerEvents === 'none' ? ' (pointer-events: none)' : '') };
      }
    }
    return canvasAbove ? { ok: true, why: '', canvasAbove } : { ok: true, why: '' };
  };

  // Motion that moves no box and no transform: a clip-path reveal, a blur, a background or mask slide, an SVG
  // stroke being drawn, an offset-path. One string, so a script that tweens any of them is seen as movement.
  // From filter only what changes geometry is kept (blur, drop-shadow): the colour-only functions are colour,
  // which reduced motion allows.
  const COLOUR_FILTERS = /(brightness|contrast|grayscale|saturate|sepia|invert|hue-rotate|opacity)\([^)]*\)/g;
  const paintOf = (cs) => [cs.clipPath, String(cs.filter || '').replace(COLOUR_FILTERS, '').trim(), cs.backgroundPosition, cs.maskPosition, cs.strokeDashoffset, cs.offsetDistance].join('|');

  // One sample of the page: per-element box and style (pseudo-elements and open shadow roots included, up to
  // CAP), new layout-shift entries, the primary's usability.
  M.sample = (primary) => {
    if (M.obs) for (const e of M.obs.takeRecords()) pushShift(e);
    const snap = {};
    let count = 0, truncated = false;
    const media = { canvas: 0, video: 0 };
    const list = document.body ? [document.body, ...allIn(document.body, [])] : [];
    // In a scrub the page scrolls between samples, so a box is read in page coordinates, except inside a fixed
    // or sticky element, which holds still on screen. A sticky element that unpins mid-section reads as moving.
    const pinnedMemo = new Map();
    const pinned = (el) => {
      if (!el) return false;
      if (pinnedMemo.has(el)) return pinnedMemo.get(el);
      const p = getComputedStyle(el).position;
      const v = p === 'fixed' || p === 'sticky' || pinned(parentOf(el));
      pinnedMemo.set(el, v);
      return v;
    };
    for (const el of list) {
      if (SKIP.has(el.tagName)) continue;
      if (count >= CAP) { truncated = true; break; }
      count++;
      const id = idOf(el);
      descOf(el);
      const pid = parentOf(el) ? idOf(parentOf(el)) : 0;
      const cs = getComputedStyle(el), vr = el.getBoundingClientRect();
      const r = M.scrub && !pinned(el) ? { x: vr.x + scrollX, y: vr.y + scrollY, width: vr.width, height: vr.height } : vr;
      if (el.tagName === 'CANVAS') media.canvas++;
      else if (el.tagName === 'VIDEO') media.video++;
      snap[id] = [round(r.x), round(r.y), round(r.width), round(r.height), cs.opacity, cs.transform, cs.visibility, cs.color,
        cs.backgroundColor, el.getAttribute('style') || '', pid, M.ords.get(el), cs.translate, cs.rotate, cs.scale, paintOf(cs)];
      for (const ps of ['::before', '::after']) {
        const pcs = getComputedStyle(el, ps);
        if (pcs.content === 'none' || pcs.content === 'normal') continue;
        if (count >= CAP) { truncated = true; break; }
        count++;
        const key = id + pseudoKey(ps);
        descOf(el, ps, key);
        snap[key] = [0, 0, 0, 0, pcs.opacity, pcs.transform, pcs.visibility, pcs.color, pcs.backgroundColor, '', id, M.ords.get(el), pcs.translate, pcs.rotate, pcs.scale, paintOf(pcs)];
      }
    }
    const out = {
      snap, newDescs: M.newDescs, newPaths: M.newPaths, animProps: M.animProps, shifts: M.shifts.slice(M.drained),
      usable: primary ? M.usable(primary) : null, truncated, iframes: document.querySelectorAll('iframe,frame').length,
      media, closedRoots: M.closedRoots,
    };
    M.newDescs = {};
    M.newPaths = {};
    M.drained = M.shifts.length;
    return out;
  };

  // The content under root right now: visible text and visible media/controls, as stable strings, each with
  // where it sits and how opaque it is. across: leave out what sits wholly left or right of the viewport. What
  // is above or below it stays in: a reveal left hidden below the fold is content that is missing. down: leave
  // that out too.
  const pieces = (root, across, down) => {
    const state = {};
    for (const el of root ? allIn(root, []) : []) {
      if (SKIP.has(el.tagName)) continue;
      let text = '';
      for (const n of el.childNodes) if (n.nodeType === 3) text += n.nodeValue;
      text = text.replace(/\s+/g, ' ').trim();
      const media = ['IMG', 'SVG', 'VIDEO', 'CANVAS', 'INPUT', 'TEXTAREA', 'SELECT', 'BUTTON'].includes(el.tagName.toUpperCase());
      if (!text && !media) continue;
      const r = el.getBoundingClientRect();
      if (r.width <= 0 || r.height <= 0) continue;
      if (across && (r.right <= 0 || r.left >= innerWidth)) continue;
      if (down && (r.bottom <= 0 || r.top >= innerHeight)) continue;
      if (getComputedStyle(el).visibility !== 'visible') continue;
      const op = opacityOf(el);
      if (op < ${USABLE_OPACITY}) continue;
      state[text ? 'text:' + text : 'el:' + describe(el)] = [Math.round(r.x), Math.round(r.y), Math.round(r.width), Math.round(r.height), op.toFixed(2)].join(' ');
    }
    return state;
  };
  // The film's subject: the section the trigger's target sits in, its nearest sectioning or landmark ancestor,
  // itself included. With no target (a load film, a scrub) or no such ancestor, the whole page.
  const SECTION = 'section,article,main,nav,aside,header,footer,form,dialog,[role=region],[role=main],[role=navigation],[role=complementary],[role=banner],[role=contentinfo],[role=form],[role=search],[role=dialog]';
  const subjectOf = (selector) => {
    let el = null;
    try { el = selector ? document.querySelector(selector) : null; } catch {}
    return (el && el.closest(SECTION)) || document.body;
  };
  M.subject = (selector) => (subjectOf(selector) === document.body ? 'page' : describe(subjectOf(selector)));
  // The content right now, on the whole page or, with a target, in its section, off screen parts included.
  // Another section's content is not this film's: a scroll-linked line two sections up is held at its start
  // in a film that is not its scrub, and proves nothing (finding 28).
  // withState: [content, state] pairs, for a scrub to tell a piece that has reached its end state from one
  // still on its way.
  M.content = (withState, target) => {
    const state = pieces(subjectOf(target), true);
    const keys = Object.keys(state).sort();
    return withState ? keys.map((k) => [k, state[k]]) : keys;
  };
  // Layers: dialogs, menus, lists and popovers, which a page often puts in a portal at the end of body, outside
  // the section of the control that opens them. A layer the trigger opened is this film's content wherever it
  // sits (issue 148). One that was already showing is not: only its own section's film compares it. A layer is
  // read inside the viewport only, so a sheet left parked below the screen is missing, as one parked beside it is.
  const LAYER = 'dialog,[role=dialog],[role=alertdialog],[aria-modal=true],[role=menu],[role=listbox],[popover]';
  const showing = () => (document.body ? allIn(document.body, []) : []).filter((el) => el.matches(LAYER))
    .map((el) => [el, Object.keys(pieces(el, true, true))]).filter(([, keys]) => keys.length);
  let before = new Set();
  M.markLayers = () => { before = new Set(showing().map(([el]) => el)); };
  M.opened = () => {
    const now = showing().filter(([el]) => !before.has(el));
    return { layers: now.map(([el]) => describe(el)), content: [...new Set(now.flatMap(([, keys]) => keys))].sort() };
  };
  // After a drag: everything still there in the dragged control's container, in view or not. The container is
  // the nearest box that clips or scrolls, the control itself included, or else the control's parent.
  M.reachable = (selector) => {
    const el = document.querySelector(selector);
    if (!el) return [];
    let c = el;
    while (c && c !== document.body && !/auto|scroll|hidden|clip/.test(getComputedStyle(c).overflowX + getComputedStyle(c).overflowY)) c = c.parentElement;
    return Object.keys(pieces(!c || c === document.body ? el.parentElement || el : c, false)).sort();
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
function mergePaths(samples) {
  const d = {};
  for (const s of samples) Object.assign(d, s.newPaths || {});
  return d;
}

const zeroBox = (v) => !v[0] && !v[1] && !v[2] && !v[3];

// Elements whose box moved, scaled or rotated, or whose paint geometry changed (opacity and colour do not
// count). Pseudo-elements have no box here; their transform and paint geometry are compared.
//
// Movement is counted in changes, per element and per kind. Walking the samples in order, an anchor holds the
// last value that counted; a sample that differs from the anchor (by more than MOVE_EPSILON for a box, by
// string inequality for transform and paint) is one change, and becomes the anchor. Because the anchor only
// moves on a real difference, a slow drift whose steps are each under the threshold still adds up to a change.
//
// One change is a step, not movement: a class toggled with the transition reset to 0.01ms, an image swapping
// its blur for the loaded state, a hover. That is what lets a reduced-motion alternative snap to its end
// state and pass. MIN_CHANGES or more is movement: a tween, and also something that flips between two states
// and back (a bobbing cue, a two-frame shake), which has only two values but keeps moving.
const MIN_CHANGES = 2;
// from: count changes only from that sample on (a drag, from its release); descriptions come from all of them.
// moves: sample indexes where the pointer has just moved (a pointer film under reduced motion). What changed
// with the move is the hand's and is not counted: each of those samples starts a new count, from the values it
// has. Something that changes MIN_CHANGES times or more inside one rest is still moving after the pointer
// stopped, and that is movement. One change in a rest is a step (a jump applied a frame late).
export function findMovement(all, from = 0, moves = null) {
  const descs = mergeDescs(all);
  const paths = mergePaths(all);
  const samples = all.slice(from);
  const anchors = new Map(); // `${id}|${kind}` -> last value that counted
  const changes = new Map(); // `${id}|${kind}` -> number of changes
  const total = new Map(); // the most changes seen in one stretch
  const fold = () => {
    for (const [k, n] of changes) total.set(k, Math.max(total.get(k) || 0, n));
    changes.clear();
  };
  const starts = new Set((moves || []).map((i) => i - from));
  const boxDiffers = (a, b) => Math.abs(a[0] - b[0]) > MOVE_EPSILON || Math.abs(a[1] - b[1]) > MOVE_EPSILON;
  const see = (id, kind, value, differs) => {
    const k = `${id}|${kind}`;
    if (!anchors.has(k)) { anchors.set(k, value); return; }
    if (!differs(anchors.get(k), value)) return;
    anchors.set(k, value);
    changes.set(k, (changes.get(k) || 0) + 1);
  };
  const strDiffers = (a, b) => a !== b;
  for (const [i, s] of samples.entries()) {
    if (starts.has(i)) { fold(); anchors.clear(); }
    for (const id of Object.keys(s.snap)) {
      const v = s.snap[id];
      // A sample where the box is all zero (hidden, or a pseudo-element) says nothing about position or size.
      if (!zeroBox(v)) {
        see(id, 'position', [v[0], v[1]], boxDiffers);
        see(id, 'size', [v[2], v[3]], boxDiffers);
      }
      // transform and the individual transform properties (translate, rotate, scale: Tailwind v4 emits them)
      see(id, 'transform', [v[5], v[12], v[13], v[14]].join('|'), strDiffers);
      // clip-path, filter, background-position, mask-position, stroke-dashoffset, offset-distance (see paintOf)
      see(id, 'paint', v[15], strDiffers);
    }
  }
  // One entry per element, not per description: two plain divs are two entries, told apart by their path.
  const moved = new Map(); // element id -> Set of kinds
  fold();
  for (const [k, n] of total) {
    if (n < MIN_CHANGES) continue;
    const cut = k.lastIndexOf('|');
    const id = k.slice(0, cut);
    const set = moved.get(id) || new Set();
    set.add(k.slice(cut + 1));
    moved.set(id, set);
  }
  // An element that only rides along with a moving ancestor is a consequence, not a cause: when a card
  // slides, every node inside it has a new position too. Listing them all buries the cause (a real page gave
  // 450 entries for one sliding column) and makes the manifest too big to read. So an element whose ONLY
  // kind is position, and whose offset from its nearest moving ancestor stays the same in every sample, is
  // counted as carried and left out. It is safe for a later comparison between runs: such an element has no
  // motion of its own, so anything new about it is new on the ancestor, which is listed. An element that
  // changes size, transform or paint, or that drifts against its ancestor, is always listed.
  const parentId = {};
  for (const s of samples) for (const id of Object.keys(s.snap)) parentId[id] = String(s.snap[id][10]);
  const movesPosition = (id) => moved.has(id) && moved.get(id).has('position');
  const rigidWith = (id, anc) => {
    let base = null;
    for (const s of samples) {
      const c = s.snap[id];
      const a = s.snap[anc];
      if (!c || !a || zeroBox(c) || zeroBox(a)) continue;
      const off = [c[0] - a[0], c[1] - a[1]];
      if (!base) { base = off; continue; }
      if (Math.abs(off[0] - base[0]) > MOVE_EPSILON || Math.abs(off[1] - base[1]) > MOVE_EPSILON) return false;
    }
    return base !== null;
  };
  let carried = 0;
  const out = [];
  for (const [id, set] of moved) {
    let rides = false;
    if (set.size === 1 && set.has('position')) {
      for (let p = parentId[id], n = 0; p && p !== '0' && n < 200; p = parentId[p], n++) {
        if (movesPosition(p)) { rides = rigidWith(id, p); break; }
      }
    }
    if (rides) { carried++; continue; }
    out.push({ element: descs[id] || `#${id}`, path: paths[id] || descs[id] || `#${id}`, kinds: [...set].sort() });
  }
  out.carried = carried;
  return out;
}

// Elements that changed with no Animation to explain it: JS-driven motion, or something possibly so.
// Each change is exempt only for a property an Animation on that element animates (the keyframe properties,
// or the transition property): a fade on #hero says nothing about a script writing #hero's transform.
// opacity, transform, translate, rotate, scale and background colour need an Animation on the element itself
// for that property. Colour and visibility inherit, so an Animation on an ancestor covers them. The style
// attribute is always flagged: Animations never write it, so any change to it is script. A box change is
// exempt when an Animation of a non-paint property is on the element or an ancestor, an element inside it is
// animated that way, or an animated element earlier in the document changed size in the same step (a height
// animation pushing what follows it).
const PAINT_ONLY = new Set([...REDUCED_ALLOWED, 'background', 'background-image', 'background-position', 'background-size', 'filter', 'box-shadow', 'text-shadow', 'clip-path', 'mask']);
export function findJsDriven(samples) {
  if (samples.length < 2) return [];
  const descs = mergeDescs(samples);
  const props = {};
  for (const s of samples) {
    for (const [k, list] of Object.entries(s.animProps || {})) {
      const set = props[k] || (props[k] = new Set());
      for (const p of list) set.add(p);
    }
  }
  const parents = {};
  for (const s of samples) for (const id of Object.keys(s.snap)) parents[id] = String(s.snap[id][10]);
  const animates = (id, names) => !!props[id] && (props[id].has('all') || names.some((n) => props[id].has(n)));
  const up = (id, test) => {
    for (let p = parents[String(id)], n = 0; p && p !== '0' && n < 200; p = parents[p], n++) if (test(p)) return true;
    return false;
  };
  const boxAnimated = (id) => !!props[id] && [...props[id]].some((p) => !PAINT_ONLY.has(p));
  // Elements with a box-animated element inside: their box follows it (a height animation grows the parents).
  const hasBoxInside = new Set();
  for (const id of Object.keys(props)) {
    if (boxAnimated(id)) for (let p = parents[id], n = 0; p && p !== '0' && n < 200; p = parents[p], n++) hasBoxInside.add(p);
  }
  const OWN = [[4, ['opacity']], [5, ['transform']], [12, ['translate']], [13, ['rotate']], [14, ['scale']], [8, ['background-color', 'background']]];
  const INHERITED = [[6, ['visibility']], [7, ['color']]];
  const changed = new Set();
  for (let i = 1; i < samples.length; i++) {
    const a = samples[i - 1].snap;
    const b = samples[i].snap;
    // The earliest box-animated element that changed size in this step: what comes after it may be pushed.
    let pushFrom = Infinity;
    for (const id of Object.keys(b)) {
      const p = a[id];
      if (!p || !boxAnimated(id)) continue;
      const c = b[id];
      if (!zeroBox(p) && !zeroBox(c) && (Math.abs(c[2] - p[2]) > MOVE_EPSILON || Math.abs(c[3] - p[3]) > MOVE_EPSILON)) pushFrom = Math.min(pushFrom, c[11]);
    }
    for (const id of Object.keys(b)) {
      const p = a[id];
      if (!p) continue;
      const c = b[id];
      let flag = c[9] !== p[9];
      for (const [k, names] of OWN) if (c[k] !== p[k] && !animates(id, names)) flag = true;
      for (const [k, names] of INHERITED) if (c[k] !== p[k] && !animates(id, names) && !up(id, (x) => animates(x, names))) flag = true;
      if (!zeroBox(p) && !zeroBox(c) && !boxAnimated(id) && !up(id, boxAnimated) && !hasBoxInside.has(id) && c[11] <= pushFrom) {
        if ([0, 1, 2, 3].some((k) => Math.abs(c[k] - p[k]) > MOVE_EPSILON)) flag = true;
      }
      if (flag) changed.add(id);
    }
  }
  return [...changed].map((id) => descs[id] || `#${id}`);
}

// A violation's key is what a later gate compares between two runs. For tokens and reduced-motion it is built
// from the element's PATH (see pathOf in the page script), not from its short description: every plain div
// is "div", and a shared key would let an old violation on one hide a new one on another. `element` stays
// the short description, for people; `path` is in the violation too.
const stableKey = (element, property, value) => `${element}|${property}|${value}`;

// What the run could not look at, for the details of the checks it affects.
function uncheckedOf(cap) {
  const u = {};
  if (cap.jsDriven.length) u.jsDriven = { count: cap.jsDriven.length, elements: cap.jsDriven.slice(0, 10) };
  if (cap.scrollDriven.length) u.scrollDriven = cap.scrollDriven.slice(0, 10);
  if (cap.iframes > 0) u.iframes = cap.iframes;
  if (cap.media.canvas + cap.media.video > 0) u.media = { canvas: cap.media.canvas, video: cap.media.video, note: 'pixels are not inspected' };
  if (cap.closedRoots > 0) u.closedShadowRoots = cap.closedRoots;
  if (cap.truncated) u.truncated = { elementCap: ELEMENT_CAP, note: 'more elements than the cap, so JS-driven and movement coverage is partial' };
  return u;
}
const withUnchecked = (result, cap, keys) => {
  const u = uncheckedOf(cap);
  const picked = Object.fromEntries(Object.entries(u).filter(([k]) => keys.includes(k)));
  if (!Object.keys(picked).length) return result;
  return { ...result, details: { ...(result.details || {}), unchecked: { ...((result.details || {}).unchecked || {}), ...picked } } };
};

// A curve eases in when it is clearly behind at half time: ease-in is at 0.32 there, linear and ease-in-out at 0.5.
export function easesIn(easing) {
  const m = /^cubic-bezier\((.+)\)$/.exec(normalizeEasing(easing) || '');
  if (!m) return false;
  const [x1, y1, x2, y2] = m[1].split(',').map(Number);
  const at = (p1, p2, t) => 3 * p1 * t * (1 - t) ** 2 + 3 * p2 * t * t * (1 - t) + t ** 3;
  let lo = 0;
  let hi = 1;
  for (let i = 0; i < 30; i++) { const mid = (lo + hi) / 2; if (at(x1, x2, mid) < 0.5) lo = mid; else hi = mid; }
  return at(y1, y2, lo) < 0.45;
}
// Taste T45: what enters eases out. An element enters when it fades in from nothing, and its other animations
// (the slide beside the fade) count too, unless it also leaves in the same film. Loops and scrubs are not entries.
export function enteringEaseIn(observed) {
  const at = (o) => o.path || o.element;
  const paths = (way) => new Set(observed.filter((o) => o.fades === way).map(at));
  const ins = paths('in');
  const outs = paths('out');
  return observed
    .filter((o) => !o.infinite && !o.scrollLinked && (o.fades === 'in' || (!o.fades && ins.has(at(o)) && !outs.has(at(o)))))
    .flatMap((o) => o.easings.filter(easesIn).map((value) => (
      { key: stableKey(at(o), o.property, `entering ${value}`), kind: 'entering', element: o.element, path: at(o), property: o.property, value })));
}

export function checkTokens(tokens, cap) {
  const entering = enteringEaseIn(cap.observed);
  const said = `${entering.length} animation(s) ease in on an element that is entering (T45)`;
  if (!tokens) {
    const reason = 'no motion tokens file given (pass --motion-tokens <file>)';
    return entering.length ? { status: 'not-checked', reason: `${reason}; ${said}`, details: { violations: entering } } : { status: 'not-checked', reason };
  }
  const observed = cap.observed;
  const js = cap.jsDriven;
  // Canvas, video and closed shadow roots can hold motion no Animation object describes, so tokens says so too.
  const keys = ['jsDriven', 'scrollDriven', 'iframes', 'truncated', 'media', 'closedShadowRoots'];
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
    // duration null: scroll-linked, so there is no time to compare (listed under unchecked.scrollDriven).
    if (o.duration !== null && !tokens.durations.some((d) => Math.abs(d - o.duration) < 0.01)) {
      const value = `${o.duration}ms`;
      push({ key: stableKey(o.path || o.element, o.property, `duration ${value}`), kind: 'duration', element: o.element, path: o.path || o.element, property: o.property, value });
    }
    for (const easing of o.easings) {
      const norm = normalizeEasing(easing);
      if (!norm || !allowedEasings.has(norm)) {
        push({ key: stableKey(o.path || o.element, o.property, `easing ${easing}`), kind: 'easing', element: o.element, path: o.path || o.element, property: o.property, value: easing });
      }
    }
  }
  // An ease-in the tokens file allows (for exits, say) is still wrong on an entry. One that is off token is listed already.
  const offToken = violations.length;
  for (const v of entering) if (allowedEasings.has(normalizeEasing(v.value))) push(v);
  // pass means every animation was compared in full, duration and easing, and is on token. A scroll-linked one
  // has no duration to compare and a JS-driven element has nothing to compare at all, so with either in the
  // window the status is not-checked and the reason counts what was and was not compared (finding 13).
  const partial = observed.filter((o) => o.duration === null).length;
  const full = observed.length - partial;
  const details = { animations: observed.length, checkedInFull: full, easingOnly: partial, violations };
  let result;
  if (violations.length) {
    const why = [];
    if (offToken) why.push(`${offToken} off-token value(s) in ${observed.length} animation(s)`);
    if (entering.length) why.push(said);
    result = { status: 'fail', reason: why.join('; '), details };
  }
  else if (!partial && !js.length) result = { status: 'pass', reason: `${observed.length} animation(s), all durations and easings on token`, details };
  else {
    const parts = [`${full} of ${observed.length} animation(s) checked in full (duration and easing) and on token`];
    if (partial) parts.push(`${partial} scroll-driven: easing on token, duration not applicable`);
    if (js.length) parts.push(`${js.length} JS-driven element(s) not checked`);
    result = { status: 'not-checked', reason: parts.join('; '), details };
  }
  return withUnchecked(result, cap, keys);
}

// Animation objects first: an Animation (CSS animation, transition, Web Animation; element or pseudo-element)
// that animates anything outside REDUCED_ALLOWED, for longer than NEGLIGIBLE_MS, is motion. The samples are the
// second net, for what has no Animation object.
function animatedMotion(cap) {
  const out = [];
  for (const o of cap.observed) {
    if (!(o.duration > NEGLIGIBLE_MS)) continue;
    const bad = (o.props.length ? o.props : ['(unknown)']).filter((p) => !REDUCED_ALLOWED.has(p));
    for (const property of bad) out.push({ element: o.element, path: o.path || o.element, property, value: `${o.duration}ms` });
  }
  return out;
}

export function checkReducedMotion(normal, reduced) {
  // A scrub films its scroll-linked animations at each position, so the samples see them: not unchecked there.
  const keys = [...(normal.scrub ? [] : ['scrollDriven']), 'iframes', 'media', 'closedShadowRoots'];
  if (!reduced) return { status: 'not-checked', reason: `the reduced-motion run did not complete${normal.reducedError ? `: ${normal.reducedError}` : ''}` };
  if (normal.truncated || reduced.truncated) {
    return withUnchecked({ status: 'not-checked', reason: `more than ${ELEMENT_CAP} elements on the page: movement coverage would be incomplete, so it is not judged` }, normal, [...keys, 'truncated']);
  }
  const normalAnimated = animatedMotion(normal);
  if (normal.movement.length === 0 && normalAnimated.length === 0) {
    return withUnchecked({ status: 'not-checked', reason: 'the normal run has no movement (only opacity or colour changes), so there is nothing to remove under reduced motion' }, normal, keys);
  }
  const violations = [
    ...animatedMotion(reduced).map((m) => ({ key: stableKey(m.path, m.property, m.value), kind: 'animation', ...m })),
    ...reduced.movement.map((m) => ({ key: stableKey(m.path || m.element, 'movement', m.kinds.join('+')), kind: 'movement', element: m.element, path: m.path || m.element, property: 'movement', value: m.kinds.join('+') })),
  ];
  if (violations.length > 0) {
    return withUnchecked({
      status: 'fail',
      reason: `${violations.length} animation(s) or moving element(s) remain with prefers-reduced-motion: reduce`,
      details: { normalMovingElements: normal.movement.length, normalAnimations: normalAnimated.length, carriedElements: reduced.movement.carried || 0, violations },
    }, normal, keys);
  }
  // The rule is that reduced motion must not hide content, not that both runs end on the same frame. After a
  // drag the reduced run may rest somewhere else (a strip that stops where it is released, with no glide), so
  // a piece that is still there in the dragged control's container counts, in view or not (finding 29). A
  // piece that is gone, hidden or transparent there is still missing.
  const have = new Set([...reduced.content, ...(reduced.reachable || [])]);
  const missing = normal.content.filter((c) => !have.has(c)).map((c) => [c, 'missing at the end of the reduced run']);
  // A layer the trigger opened (a dialog in a portal) is compared with the layers of the reduced run alone: its
  // title is often the same words as the button that opened it, and the button must not stand in for it.
  const haveOpened = new Set([...reduced.opened.content, ...(reduced.reachable || [])]);
  const listed = new Set(missing.map(([c]) => c));
  for (const c of normal.opened.content) {
    if (!haveOpened.has(c) && !listed.has(c)) missing.push([c, 'missing from what the trigger opened at the end of the reduced run']);
  }
  const scope = { contentScope: normal.contentScope, ...(normal.opened.layers.length ? { openedLayers: normal.opened.layers } : {}) };
  // A scrub, position by position: a piece the normal run has brought to its end state (the box and opacity it
  // ends with) must be showing at that position in the reduced run too. A piece that only turns up later, or
  // never, fails at the first position it is owed (finding 12).
  if (normal.scrub && normal.contentAt.length && reduced.contentAt.length === normal.contentAt.length) {
    const end = new Map(lastOf(normal.contentAt));
    const flagged = new Set(missing.map(([c]) => c));
    normal.contentAt.forEach((items, i) => {
      const there = new Set(reduced.contentAt[i].map(([c]) => c));
      for (const [c, state] of items) {
        if (end.get(c) !== state || there.has(c) || flagged.has(c)) continue;
        flagged.add(c);
        missing.push([c, `missing at ${normal.positions[i]}% of the reduced run, where the normal run already shows it in its end state`]);
      }
    });
  }
  if (missing.length) {
    const violations = missing.map(([c, value]) => ({ key: stableKey(c, 'content', value), element: c, property: 'content', value }));
    return withUnchecked({
      status: 'fail',
      reason: `${missing.length} piece(s) of content the normal run ends with are missing from the reduced-motion run: ${violations[0].element.replace(/^(text|el):/, '')} is ${violations[0].value}`,
      details: { normalMovingElements: normal.movement.length, ...scope, violations },
    }, normal, keys);
  }
  // Styles still changed in the reduced run with no Animation to explain it (most often a script). Their box,
  // transforms and paint geometry were compared and did not tween, but an SVG attribute, a canvas or another
  // property changed that way was not looked at: say so on the pass.
  const scripted = reduced.jsDriven.length;
  const reason = `${normal.movement.length} element(s) move normally, none move under reduced motion, and the final content is present${normal.scrub ? ' at each position the normal run has it finished' : ''}`
    + (scripted ? `; ${scripted} element(s) still changed under reduced motion with no Animation to explain it (box, transform and paint geometry compared, nothing else)` : '');
  return withUnchecked({ status: 'pass', reason, details: { normalMovingElements: normal.movement.length, ...scope } }, { ...normal, jsDriven: reduced.jsDriven }, [...keys, 'jsDriven']);
}

export function checkLayoutShift(tokens, transition, cap) {
  const ceiling = tokens ? tokens.layoutShiftMax : TOKEN_DEFAULTS.layoutShiftMax;
  if (!cap.shiftSupported) return { status: 'not-checked', reason: 'this browser does not report layout-shift entries' };
  // From the start of the window to 500ms after its end, whatever the scan length.
  const until = cap.positional ? Infinity : transition.windowMs + TAIL_MS;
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
  // The moment that counts is the start of the last unbroken run of usable samples that lasts to the end of the
  // scan, not the first usable sample: a primary that is usable at load and then covered (a modal, a late
  // overlay) is not usable. Flip-flops are reported.
  const rows = cap.samples.filter((s) => s.usable);
  const last = rows[rows.length - 1];
  const firstOk = rows.find((s) => s.usable.ok);
  let flipFlops = 0;
  for (let i = 1; i < rows.length; i++) if (rows[i - 1].usable.ok && !rows[i].usable.ok) flipFlops++;
  const base = { primary, budgetMs: budget, measuredFrom: 'load event', resolutionMs: 25, firstUsableMs: firstOk ? firstOk.t : null, flipFlops };
  if (!last || !last.usable.ok) {
    const why = last ? last.usable.why : 'unknown';
    const earlier = firstOk ? ` (usable at ${firstOk.t}ms, then lost again)` : '';
    return {
      status: 'fail',
      reason: `${primary} was not usable at the end of the ${last ? last.t : 0}ms after the load event that were scanned${earlier}; last blocker: ${why}; budget ${budget}ms`,
      details: { ...base, measuredMs: null, scannedMs: last ? last.t : 0, lastBlocker: why },
    };
  }
  let i = rows.length - 1;
  while (i > 0 && rows[i - 1].usable.ok) i--;
  const measuredMs = rows[i].t;
  // A <canvas> above the primary whose pixels there read as under half opaque, or could not be read, is not
  // counted as a cover (see M.usable). Say so, so a pass is not read as "nothing was above it".
  const canvasAbove = Math.max(0, ...rows.map((s) => s.usable.canvasAbove || 0));
  const details = { ...base, measuredMs, ...(canvasAbove ? { unchecked: { canvasAbove: { count: canvasAbove, note: 'a canvas sits above the primary; its pixels there read as under half opaque, or could not be read, so it was not counted as a cover' } } } : {}) };
  const flips = flipFlops ? `; it flipped between usable and not ${flipFlops} time(s) before then` : '';
  const cnote = canvasAbove ? `; ${canvasAbove} canvas layer(s) above it not counted as a cover` : '';
  return measuredMs <= budget
    ? { status: 'pass', reason: `${primary} was usable ${measuredMs}ms after the load event and stayed usable, budget ${budget}ms${flips}${cnote}`, details }
    : { status: 'fail', reason: `${primary} was usable ${measuredMs}ms after the load event, over the ${budget}ms budget${flips}${cnote}`, details };
}

// A load-budget result is only trusted when a second capture measures the same moment. Real-time work after
// the load event (a fetch resolving, a MessageChannel callback) lands at an arbitrary sample of the fake clock.
export function confirmLoadBudget(result, tokens, transition, primary, again) {
  if (result.status === 'not-checked') return result;
  const second = checkLoadBudget(tokens, transition, primary, again);
  if (second.status !== 'not-checked' && second.details.measuredMs === result.details.measuredMs) return result;
  return {
    status: 'not-checked',
    reason: "the moment the primary became usable depends on real time, not on the page's clock",
    details: { ...result.details, measuredMs: null, runs: [result.details.measuredMs, second.details ? second.details.measuredMs : null] },
  };
}

// ---------------------------------------------------------------------------------------------------------
// Capture: one run of one transition in a fresh page. Returns samples, frames and what the page observed.

const lastOf = (a) => a[a.length - 1];
const range = (from, to, step) => {
  const out = [];
  for (let t = from; t <= to; t += step) out.push(t);
  return out;
};

// A hover step: a selector (the element's centre), or [selector, {x, y}] for a point of its box in percent.
// The point is kept one pixel inside the box, so 100 is the last pixel of the element and never its neighbour.
export async function hoverStep(page, hover) {
  if (typeof hover === 'string') return page.hover(hover, { timeout: STEP_TIMEOUT });
  const [selector, at] = hover;
  const box = await page.locator(selector).first().boundingBox({ timeout: STEP_TIMEOUT });
  if (!box) throw new Error(`Hover on ${selector} failed: the element has no box (not visible)`);
  const inside = (size, pct) => Math.min(Math.max(size - 1, 0), (size * pct) / 100);
  return page.hover(selector, { timeout: STEP_TIMEOUT, position: { x: inside(box.width, at.x), y: inside(box.height, at.y) } });
}

// A press step: a key to whatever has focus, or [selector, key] to focus that control first.
export async function pressStep(page, press) {
  const [selector, key] = Array.isArray(press) ? press : [null, press];
  if (selector) await page.locator(selector).first().focus({ timeout: STEP_TIMEOUT });
  await page.keyboard.press(key === 'Space' ? ' ' : key);
}

// A drag step, [selector, [dx, dy]]: press on the control's centre, move there in steps as a hand does, release.
export async function dragStep(page, [selector, [dx, dy]]) {
  const el = page.locator(selector).first();
  await el.scrollIntoViewIfNeeded({ timeout: STEP_TIMEOUT });
  const box = await el.boundingBox({ timeout: STEP_TIMEOUT });
  if (!box) throw new Error(`Drag on ${selector} failed: the element has no box (not visible)`);
  const [x, y] = [box.x + box.width / 2, box.y + box.height / 2];
  await page.mouse.move(x, y);
  await page.mouse.down();
  await page.mouse.move(x + dx, y + dy, { steps: 8 });
  await page.mouse.up();
}

async function applySteps(page, steps) {
  for (const step of steps) {
    if ('click' in step) await page.click(step.click, { timeout: STEP_TIMEOUT });
    else if ('fill' in step) await page.fill(step.fill[0], step.fill[1], { timeout: STEP_TIMEOUT });
    else if ('hover' in step) await hoverStep(page, step.hover);
    else if ('press' in step) await pressStep(page, step.press);
    else if ('drag' in step) await dragStep(page, step.drag);
    // Scroll a section into view, then render a frame so scroll events and intersection observers see it.
    else if ('scroll' in step) { await scrollTo(page, step.scroll); await page.screenshot(TINY); }
    // A wait advances the page's fake clock, never real time.
    else if ('wait' in step) await page.clock.runFor(step.wait);
  }
}

// The page's fake clock belongs to its browser context, so every capture gets a context of its own.
// An overall deadline (ATELIER_RENDER_MOTION_CAPTURE_TIMEOUT_MS, default 60s) ends a capture of a page that
// stalls the browser (a real-time busy loop): the context is closed and the transition is reported failed.
// The context is closed on every path, including a failure between creating it and returning.
export async function capture({ makeContext, url, target, transition, primary, tokens, reduced, reapply }) {
  let context;
  let timer;
  try {
    context = await makeContext(reduced ? { reducedMotion: 'reduce' } : {});
    const work = captureIn(context, { url, target, transition, primary, tokens, reduced, reapply });
    work.catch(() => {}); // once the deadline has won, closing the context rejects it: that is expected
    const deadline = new Promise((_, reject) => {
      timer = setTimeout(() => reject(new Error(`capture exceeded the ${CAPTURE_TIMEOUT}ms deadline (the page stalled the browser?)`)), CAPTURE_TIMEOUT);
    });
    return await Promise.race([work, deadline]);
  } finally {
    clearTimeout(timer);
    if (context) await context.close().catch(() => {});
  }
}

const TINY = { animations: 'allow', clip: { x: 0, y: 0, width: 1, height: 1 } };
// Fake time given to the page at each scrub position, for a smoothed scroll value (a lerp, a spring) to land.
const SCRUB_DWELL_MS = 300;
// Window scroll positions for a section's percentages. cover (CSS view() default): 0% when its top meets the
// bottom of the viewport, 100% when its bottom leaves the top. contain (pinned): the part of the scroll where it
// fills the viewport, or sits wholly inside it. Clamped to what the document can scroll.
const SCRUB_RANGE = ([sel, range, positions]) => {
  const el = document.querySelector(sel);
  if (!el) throw new Error(`scrub section ${sel}: no element matches`);
  const se = document.scrollingElement || document.documentElement;
  const vh = innerHeight;
  const max = se.scrollHeight - vh;
  if (max <= 0) throw new Error('the page does not scroll (scrolling inside an element is not supported)');
  const r = el.getBoundingClientRect();
  const top = r.top + scrollY;
  const [a, b] = range === 'contain' ? [Math.min(top, top + r.height - vh), Math.max(top, top + r.height - vh)] : [top - vh, top + r.height];
  return positions.map((p) => Math.round(Math.min(max, Math.max(0, a + ((b - a) * p) / 100))));
};
// Instant scroll that brings an element into view: centred when it fits, its top at the top when it is taller.
const INTO_VIEW = (sel) => {
  const el = document.querySelector(sel);
  if (!el) throw new Error(`scroll target ${sel}: no element matches`);
  el.scrollIntoView({ block: el.getBoundingClientRect().height <= innerHeight ? 'center' : 'start', behavior: 'instant' });
};
// A scroll step: "<css>" brings the section into view, ["<css>", percent] stops that far through its pinned pass,
// where a "while pinned" scrub films that percentage. Used by a motion trigger and by a still's setup (run.mjs).
export async function scrollTo(page, to) {
  if (typeof to === 'string') return page.evaluate(INTO_VIEW, to);
  const [y] = await page.evaluate(SCRUB_RANGE, [to[0], 'contain', [to[1]]]);
  return page.evaluate((top) => window.scrollTo({ top, left: window.scrollX, behavior: 'instant' }), y);
}
// Fake time at each pointer point, for a follower's easing (a lerp, a spring, a CSS transition) to move. The
// pointer rests there at least POINTER_DWELL_MS, sampled every POINTER_STEP_MS, and longer while a transition or
// animation the move started is still on its way, up to POINTER_REST_MAX_MS. The frame is taken at the end of the
// rest, so a follower that eases is filmed where it arrives. Before this the frame was taken the moment the
// transition was first stepped, at 0ms of it, and the next move cancelled it: the follower never moved on film
// (motion-lab finding 23).
const POINTER_DWELL_MS = 150;
const POINTER_STEP_MS = 50;
const POINTER_REST_MAX_MS = 1000;
export const POINTER_REST = { stepMs: POINTER_STEP_MS, minMs: POINTER_DWELL_MS, maxMs: POINTER_REST_MAX_MS };
// The pointer path in viewport pixels. pointer: a diagonal from 16px outside the area's top-left corner to 16px
// outside its bottom-right, through its centre, so entering and leaving are both filmed. drag: from the control's
// centre to centre + by. Points are clamped to the viewport.
const PATH_POINTS = ([sel, kind, by, n]) => {
  const el = document.querySelector(sel);
  if (!el) throw new Error(`${kind} target ${sel}: no element matches`);
  const r = el.getBoundingClientRect();
  const [x0, y0, x1, y1] = kind === 'drag'
    ? [r.left + r.width / 2, r.top + r.height / 2, r.left + r.width / 2 + by[0], r.top + r.height / 2 + by[1]]
    : [r.left - 16, r.top - 16, r.right + 16, r.bottom + 16];
  const clamp = (v, hi) => Math.round(Math.min(hi - 1, Math.max(0, v)));
  return Array.from({ length: n }, (_, i) => [clamp(x0 + ((x1 - x0) * i) / (n - 1), innerWidth), clamp(y0 + ((y1 - y0) * i) / (n - 1), innerHeight)]);
};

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
    const isScrub = !!transition.trigger.scrub;
    const pathKind = transition.trigger.pointer ? 'pointer' : transition.trigger.drag ? 'drag' : null;
    if (isLoad) {
      await page.evaluate('window.__atelierMotion.begin(false)');
    } else {
      // Let load-time script run on the fake clock, put the page in the target's own state with all motion
      // settled, then start the transition with the trigger steps.
      await page.clock.runFor(1000);
      await page.evaluate('window.__atelierMotion.settle()');
      await applySteps(page, target.setup || []);
      // A pointer area or drag control is brought into view first, so what that scroll sets off has settled.
      if (pathKind) await page.evaluate(INTO_VIEW, transition.trigger[pathKind]);
      await page.clock.runFor(500);
      await page.evaluate('window.__atelierMotion.settle()');
      await page.evaluate(reapply);
      if (!isScrub) await page.evaluate('window.__atelierMotion.markLayers()');
      await page.evaluate(`window.__atelierMotion.begin(true, ${isScrub})`);
      if (!isScrub && !pathKind) await applySteps(page, transition.trigger);
    }

    const { windowMs, frames: n } = transition;
    let frameTimes;
    let times;
    let acts = null; // scrub: what happens before each sample (a scroll)
    let labels = null;
    let pts = null; // pointer, drag: the path, in viewport pixels
    const scrollYs = [];
    if (isScrub) {
      const ys = await page.evaluate(SCRUB_RANGE, [transition.trigger.scrub, transition.trigger.range, positionsOf(transition)]);
      frameTimes = ys.map((_, i) => (i + 1) * SCRUB_DWELL_MS);
      // Scroll, render a frame so the scroll event, scroll timelines and observers see it, then the page's own
      // easing (a lerp, a spring) gets the dwell on the fake clock before the sample.
      acts = ys.map((y) => async () => {
        await page.evaluate((top) => window.scrollTo({ top, left: window.scrollX, behavior: 'instant' }), y);
        await page.screenshot(TINY);
        scrollYs.push(await page.evaluate('Math.round(window.scrollY)'));
      });
    } else if (pathKind) {
      pts = await page.evaluate(PATH_POINTS, [transition.trigger[pathKind], pathKind, transition.trigger.by || null, n]);
      const drag = pathKind === 'drag';
      labels = pts.map(([x, y], i) => `${drag && i === 0 ? 'press at ' : drag && i === pts.length - 1 ? 'release at ' : ''}x ${x}, y ${y}`);
      frameTimes = [];
      times = [];
    }
    if (acts) {
      times = frameTimes;
      acts = new Map(frameTimes.map((t, i) => [t, acts[i]]));
    } else if (!pathKind) {
      frameTimes = Array.from({ length: n }, (_, i) => Math.round((i * windowMs) / (n - 1)));
      // The reduced run scans as long as the normal one, so late content is not compared with a run that ended early.
      const scanLoad = isLoad && primary;
      const stepMs = scanLoad && !reduced ? 25 : 50;
      const scanEnd = scanLoad ? Math.max(windowMs, (tokens ? tokens.loadBudgetMs : TOKEN_DEFAULTS.loadBudgetMs) + 500) : windowMs;
      times = [...new Set([...range(0, scanEnd + TAIL_MS, stepMs), ...frameTimes])].sort((a, b) => a - b);
    }
    const lastT = frameTimes[frameTimes.length - 1];
    const wantFrame = (t) => (reduced ? t === frameTimes[0] || t === lastT : frameTimes.includes(t));

    const samples = [];
    const frames = [];
    const contentAt = []; // scrub: the content at each position
    let prev = 0;
    const sampleAt = async (t, frame) => {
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
      const buf = frame ? await page.screenshot({ animations: 'allow' }) : await page.screenshot(TINY);
      const s = await page.evaluate(`window.__atelierMotion.sample(${JSON.stringify(primary || null)})`);
      samples.push({ t, ...s });
      if (frame) frames.push({ t, buf });
      if (isScrub) contentAt.push(await page.evaluate('window.__atelierMotion.content(true)'));
    };
    for (const t of times) {
      if (acts && acts.has(t)) await acts.get(t)();
      await sampleAt(t, wantFrame(t));
    }
    // Pointer and drag. At each point: move, sample at once (a transition the move starts is born here, and what
    // jumped with the pointer is where it now is), then rest, sampling every step, until the dwell is over and
    // nothing the move started is still travelling. The frame is the end of that rest.
    const moves = []; // the index of the first sample after each move
    let from = 0; // a drag: the first sample after the release
    if (pathKind) {
      const drag = pathKind === 'drag';
      const last = pts.length - 1;
      // The reduced run keeps two frames. A pointer path starts and ends outside the area, where a follower is
      // hidden, so its two are the first and last points inside (motion-lab finding 21).
      const keep = !reduced ? null : pathKind === 'pointer' && pts.length >= 4 ? [1, last - 1] : [0, last];
      let t = 0;
      for (let i = 0; i < pts.length; i++) {
        await page.mouse.move(pts[i][0], pts[i][1]);
        // A drag presses at the first point and releases at the last, after moving there.
        if (drag && i === 0) await page.mouse.down();
        if (drag && i === last) { await page.mouse.up(); from = samples.length; }
        await page.screenshot(TINY);
        moves.push(samples.length);
        await sampleAt(t, false);
        let rested = 0;
        for (let done = false; !done;) {
          t += POINTER_STEP_MS;
          rested += POINTER_STEP_MS;
          // Asked before this step: the last one left nothing travelling, so this sample is the settled frame.
          done = rested >= POINTER_DWELL_MS && (rested >= POINTER_REST_MAX_MS || !(await page.evaluate('window.__atelierMotion.live()')));
          await sampleAt(t, done && (!keep || keep.includes(i)));
        }
        frameTimes.push(t);
      }
      // After a drag's release, 500ms more of samples (no frames) catch the snap or fling that follows.
      if (drag) for (let k = 0; k < TAIL_MS / POINTER_STEP_MS; k++) { t += POINTER_STEP_MS; await sampleAt(t, false); }
    }
    // What the trigger acts on: the last step that names an element, or the pointer area or dragged control.
    const steps = Array.isArray(transition.trigger) ? transition.trigger : [];
    const targetOf = (s) => { const [k, v] = Object.entries(s)[0]; return Array.isArray(v) ? v[0] : k === 'press' ? null : v; };
    const subject = JSON.stringify(steps.map(targetOf).filter((s) => typeof s === 'string').pop() || (pathKind ? transition.trigger[pathKind] : null));
    const content = await page.evaluate(`window.__atelierMotion.content(false, ${subject})`);
    const contentScope = await page.evaluate(`window.__atelierMotion.subject(${subject})`);
    // The layers the trigger opened. A load film and a scrub compare the whole page, so they have none.
    const opened = isLoad || isScrub ? { layers: [], content: [] } : await page.evaluate('window.__atelierMotion.opened()');
    // A drag, as a path or as a trigger step: what is still in the dragged control's container at the end.
    const dragStepOf = steps.findLast((s) => s.drag);
    const dragged = pathKind === 'drag' ? transition.trigger.drag : dragStepOf ? dragStepOf.drag[0] : null;
    const reachable = dragged ? await page.evaluate(`window.__atelierMotion.reachable(${JSON.stringify(dragged)})`) : null;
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
      samples, frames, frameTimes, content, observed, scrollDriven, stepErrors, shiftSupported, shifts, pixelsDiffer, fingerprint, scrub: isScrub, scrollYs, labels,
      contentAt, reachable, contentScope, opened, positions: isScrub ? positionsOf(transition) : null,
      positional: !!acts || !!pathKind,
      truncated: samples.some((s) => s.truncated),
      iframes: Math.max(0, ...samples.map((s) => s.iframes)),
      media: { canvas: Math.max(0, ...samples.map((s) => s.media.canvas)), video: Math.max(0, ...samples.map((s) => s.media.video)) },
      closedRoots: Math.max(0, ...samples.map((s) => s.closedRoots)),
      // A drag: what the hand moves while pressed is not motion to remove; movement counts from the release on.
      // A pointer film under reduced motion: what moves as the pointer moves is the hand's too, so only what
      // keeps moving while the pointer rests counts (an ease finishing, a lerp catching up).
      movement: findMovement(samples, from, reduced && pathKind === 'pointer' ? moves : null),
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
      .map((f) => `<figure><img src="data:image/png;base64,${f.buf.toString('base64')}"><figcaption>${esc(f.label || `${f.t} ms`)}</figcaption></figure>`)
      .join('');
    await page.setContent(
      `<!doctype html><meta charset="utf-8"><style>
html,body{margin:0;background:#fff;color:#111;font:12px/1.4 ui-monospace,Menlo,Consolas,monospace}
body{padding:16px;width:max-content}
h1{font-size:13px;margin:0 0 12px;font-weight:600}
.row{display:flex;flex-wrap:wrap;gap:12px;align-items:flex-start;max-width:2484px}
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
const triggerName = (t) => (t.trigger === 'load' ? 'load' : Array.isArray(t.trigger) ? 'steps' : Object.keys(t.trigger)[0]);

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
    const scrub = transition.trigger.scrub ? transition.trigger : null;
    const ptr = transition.trigger.pointer || transition.trigger.drag ? transition.trigger : null;
    const entry = {
      name: transition.name, trigger: triggerName(transition), windowMs: transition.windowMs,
      ...(scrub ? { section: scrub.scrub, range: scrub.range, positions: positionsOf(transition) } : {}),
      ...(ptr && ptr.pointer ? { area: ptr.pointer } : {}),
      ...(ptr && ptr.drag ? { control: ptr.drag, by: ptr.by } : {}),
    };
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
      // A scrub's frames are scroll positions: each is labelled with its percentage, and the window scrollY of
      // each position is kept (equal neighbours mean the document could not scroll that far).
      // A pointer or drag frame is labelled with where the pointer is, in viewport pixels.
      if (scrub) normal.frames.forEach((f, i) => { f.label = `${entry.positions[i]}% (scrollY ${normal.scrollYs[i]})`; });
      // A ranged scrub: which frames are each range's start, middle and end, and whether anything changed across
      // it. A range whose start and end frames are the same picture is a step that did not happen on film.
      if (scrub && scrub.ranges) {
        entry.ranges = scrub.ranges.map(([from, to]) => {
          const at = [from, Math.round((from + to) / 2), to].map((p) => entry.positions.indexOf(p));
          return { from, to, frames: at, changed: !normal.frames[at[0]].buf.equals(normal.frames[at[2]].buf) };
        });
      }
      if (ptr) normal.frames.forEach((f, i) => { f.label = normal.labels[i]; });
      Object.assign(entry, {
        frameTimes: scrub || ptr ? [] : normal.frameTimes,
        ...(scrub ? { scrollY: normal.scrollYs } : {}),
        // How long the pointer rests at each point: at least minMs, and until a transition the move started ends.
        ...(ptr ? { pointerPath: normal.labels, pointerRest: POINTER_REST } : {}),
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
      // A load-budget pass or fail also needs the second capture (see confirmLoadBudget), and then the same
      // comparison measures the flag too.
      // A canvas or a video can change pixels with nothing flagged, so their presence also needs the measurement.
      const hasMedia = normal.media.canvas + normal.media.video > 0;
      const jsDriven = normal.jsDriven.length > 0 || hasMedia || (normal.observed.length === 0 && normal.pixelsDiffer);
      const lb = entry.checks['load-budget'];
      const needsLoadBudgetRun = lb.status === 'pass' || lb.status === 'fail';
      if (!jsDriven && !needsLoadBudgetRun) {
        entry.deterministic = true;
      } else {
        let again = null;
        try {
          again = await capture({ ...args, reduced: false });
        } catch (err) {
          entry.deterministic = null;
          entry.determinismNote = `the verification run failed: ${oneLine(err)}`;
          if (needsLoadBudgetRun) {
            entry.checks['load-budget'] = { status: 'not-checked', reason: `the confirmation run for the load budget failed: ${oneLine(err)}`, details: lb.details };
          }
        }
        if (again) {
          entry.deterministic = again.fingerprint === normal.fingerprint;
          const flagged = normal.jsDriven.length > 0 || (normal.observed.length === 0 && normal.pixelsDiffer);
          const why = flagged ? 'JS-driven motion' : hasMedia ? 'a canvas or video on the page' : 'a second run to confirm the load budget';
          entry.determinismNote = entry.deterministic
            ? `${why}; a second run matched exactly`
            : `${why}; a second run differed, so the page reads real time (document.timeline, network, workers or a real-time callback) and these frames are best effort`;
          if (needsLoadBudgetRun) entry.checks['load-budget'] = confirmLoadBudget(lb, tokens, transition, primary, again);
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
          const span = scrub ? `scrub through ${scrub.scrub}, ${scrub.range === 'contain' ? 'while pinned' : 'full pass'}`
            : ptr && ptr.pointer ? `pointer over ${ptr.pointer}, each frame once the pointer has rested (${POINTER_DWELL_MS} ms or more)`
              : ptr ? `drag ${ptr.drag} by ${ptr.by.join(', ')}, each frame once the pointer has rested (${POINTER_DWELL_MS} ms or more)` : `${transition.windowMs} ms window`;
          await writeContactSheet(browser, path.join(slugDir, sheet), `${target.state} / ${transition.name} / ${theme} ${bp} (${span})`, normal.frames);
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
