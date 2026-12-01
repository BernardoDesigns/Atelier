// Motion mode: a frame strip per transition and four mechanical checks. Opt-in per target (plan `motion` key).
//
// How time is controlled (checked by experiment on Chromium under Playwright 1.65.1):
//   - CSS animations, CSS transitions and Web Animations: every Animation object is paused and stepped by
//     setting `currentTime`. A page-level `animation-play-state: paused !important` rule holds CSS animations
//     from their first frame, a `transitionrun` listener pauses CSS transitions the moment they exist, and
//     `Element.prototype.animate` is wrapped so a script-created animation starts paused.
//   - JavaScript-driven motion (setTimeout, setInterval, requestAnimationFrame, Date.now, performance.now):
//     Playwright's `page.clock` is installed before navigation and paused at once, then advanced with
//     `runFor` between frames. The clock does not control `document.timeline`, CSS or Web Animation playback,
//     video, workers or the network, which is why CSS and Web Animations are stepped by hand.
//   - Layout-shift entries do fire under this stepping, as long as a frame is rendered after each step. A
//     1x1 screenshot between strip frames forces that.
// A transition whose motion is JS-driven is captured a second time and the two runs are compared, so the
// `deterministic` flag in the manifest is measured, not assumed.
import { writeFile } from 'node:fs/promises';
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
const MAX_SCAN_MS = 12000;
export const CHECKS = ['tokens', 'reduced-motion', 'layout-shift', 'load-budget'];

// ---------------------------------------------------------------------------------------------------------
// Page side. String.raw keeps the backslashes of the regular expressions as written.
const PAGE_INIT = String.raw`(() => {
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
  const M = (window.__atelierMotion = {
    ids: new WeakMap(), nextId: 1, pre: new WeakSet(), born: new WeakMap(), animatedIds: new Set(),
    observed: [], descs: {}, newDescs: {}, shifts: [], drained: 0, cur: 0, shiftSupported: false, obs: null,
  });
  const idOf = (el) => { let id = M.ids.get(el); if (!id) { id = M.nextId++; M.ids.set(el, id); } return id; };
  const descOf = (el) => {
    const id = idOf(el);
    if (!(id in M.descs)) { M.descs[id] = describe(el); M.newDescs[id] = M.descs[id]; }
    return M.descs[id];
  };
  const round = (n) => Math.round(n * 100) / 100;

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

  // Hold CSS animations on their first frame from the start.
  const st = document.createElement('style');
  st.textContent = '*,*::before,*::after{animation-play-state:paused!important}';
  const add = () => document.documentElement.appendChild(st);
  if (document.documentElement) add();
  else new MutationObserver((m, mo) => { if (document.documentElement) { mo.disconnect(); add(); } }).observe(document, { childList: true });

  // Hold CSS transitions the moment they exist, and script-created animations at creation.
  document.addEventListener('transitionrun', () => {
    for (const a of document.getAnimations()) if (a instanceof CSSTransition && a.playState === 'running') { try { a.pause(); } catch {} }
  }, true);
  const nativeAnimate = Element.prototype.animate;
  Element.prototype.animate = function (...args) {
    const a = nativeAnimate.apply(this, args);
    try { a.pause(); } catch {}
    return a;
  };

  // Jump every animation to its end state; infinite ones to their first frame (as the still shots do).
  M.settle = () => {
    for (const a of document.getAnimations()) {
      const t = a.effect && a.effect.getComputedTiming ? a.effect.getComputedTiming() : null;
      if (t && t.endTime === Infinity) { a.pause(); a.currentTime = 0; }
      else { try { a.finish(); } catch { a.pause(); } }
    }
  };
  // Start of a transition. markPre: animations that exist now are not part of it (a click-triggered transition).
  M.begin = (markPre) => {
    if (markPre) for (const a of document.getAnimations()) M.pre.add(a);
    if (M.obs) M.obs.takeRecords();
    M.shifts = []; M.drained = 0;
  };
  const record = (a) => {
    const eff = a.effect;
    const timing = eff && eff.getTiming ? eff.getTiming() : {};
    const target = eff && eff.target ? eff.target : null;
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
    if (target) M.animatedIds.add(idOf(target));
    // Where the easing lives: a CSS animation's animation-timing-function is applied to each keyframe (the
    // effect's own easing stays linear); a transition's timing function is the effect easing; a script
    // animation can use either. Keyframe easings count except on the last keyframe, which is never used.
    const easings = new Set();
    const effEasing = String(timing.easing || 'linear');
    if (type !== 'animation' || effEasing !== 'linear') easings.add(effEasing);
    try {
      const kfs = eff.getKeyframes();
      for (const k of kfs.slice(0, -1)) {
        const e = String(k.easing || 'linear');
        if (type === 'animation' || e !== 'linear') easings.add(e);
      }
    } catch {}
    if (!easings.size) easings.add('linear');
    M.observed.push({
      type, property,
      element: target ? descOf(target) + (eff.pseudoElement || '') : '(no target)',
      duration: typeof timing.duration === 'number' ? timing.duration : 0,
      easings: [...easings],
      infinite: timing.iterations === Infinity,
    });
  };
  M.step = (t) => {
    M.cur = t;
    for (const a of document.getAnimations()) {
      if (M.pre.has(a)) continue;
      if (!M.born.has(a)) { M.born.set(a, t); record(a); }
      if (a.playState === 'running') { try { a.pause(); } catch {} }
      a.currentTime = t - M.born.get(a);
    }
  };

  // Is the primary element usable right now: in the viewport, not visibility:hidden, effective opacity at
  // least 0.9, pointer-events not none, and a hit test at the centre of its visible part returns it.
  M.usable = (sel) => {
    const el = document.querySelector(sel);
    if (!el) return { ok: false, why: 'no element matches' };
    const r = el.getBoundingClientRect();
    const vw = innerWidth, vh = innerHeight;
    if (r.width <= 0 || r.height <= 0) return { ok: false, why: 'has no size' };
    if (r.right <= 0 || r.bottom <= 0 || r.left >= vw || r.top >= vh) return { ok: false, why: 'outside the viewport' };
    const cs = getComputedStyle(el);
    if (cs.visibility !== 'visible') return { ok: false, why: 'visibility ' + cs.visibility };
    let op = 1;
    for (let p = el; p; p = p.parentElement) op *= parseFloat(getComputedStyle(p).opacity);
    if (op < ${USABLE_OPACITY}) return { ok: false, why: 'effective opacity ' + op.toFixed(2) };
    if (cs.pointerEvents === 'none') return { ok: false, why: 'pointer-events none' };
    const x = (Math.max(r.left, 0) + Math.min(r.right, vw)) / 2, y = (Math.max(r.top, 0) + Math.min(r.bottom, vh)) / 2;
    const hit = document.elementFromPoint(x, y);
    if (!hit || !(hit === el || el.contains(hit))) return { ok: false, why: 'covered by ' + (hit ? describe(hit) : 'nothing') };
    return { ok: true, why: '' };
  };

  // One sample of the page: per-element box and style, new layout-shift entries, the primary's usability.
  M.sample = (primary) => {
    if (M.obs) for (const e of M.obs.takeRecords()) pushShift(e);
    const snap = {};
    let count = 0;
    for (const el of document.querySelectorAll('body, body *')) {
      if (SKIP.has(el.tagName)) continue;
      if (++count > 800) break;
      const id = idOf(el);
      descOf(el);
      const cs = getComputedStyle(el), r = el.getBoundingClientRect();
      snap[id] = [round(r.x), round(r.y), round(r.width), round(r.height), cs.opacity, cs.transform, cs.visibility, cs.color,
        cs.backgroundColor, el.getAttribute('style') || '', el.parentElement ? idOf(el.parentElement) : 0];
    }
    const out = { snap, newDescs: M.newDescs, animated: [...M.animatedIds], shifts: M.shifts.slice(M.drained), usable: primary ? M.usable(primary) : null };
    M.newDescs = {};
    M.drained = M.shifts.length;
    return out;
  };

  // The content on the page right now: visible text and visible media/controls, as stable strings.
  M.content = () => {
    const out = new Set();
    for (const el of document.querySelectorAll('body *')) {
      if (SKIP.has(el.tagName)) continue;
      let text = '';
      for (const n of el.childNodes) if (n.nodeType === 3) text += n.nodeValue;
      text = text.replace(/\s+/g, ' ').trim();
      const media = ['IMG', 'SVG', 'VIDEO', 'CANVAS', 'INPUT', 'TEXTAREA', 'SELECT', 'BUTTON'].includes(el.tagName.toUpperCase());
      if (!text && !media) continue;
      const r = el.getBoundingClientRect();
      if (r.width <= 0 || r.height <= 0 || r.right <= 0 || r.left >= innerWidth) continue;
      if (getComputedStyle(el).visibility !== 'visible') continue;
      let op = 1;
      for (let p = el; p; p = p.parentElement) op *= parseFloat(getComputedStyle(p).opacity);
      if (op < ${USABLE_OPACITY}) continue;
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

// Elements whose box moved, scaled or rotated between two consecutive samples (opacity and colour do not count).
export function findMovement(samples) {
  const descs = mergeDescs(samples);
  const moved = new Map(); // element description -> Set of kinds
  const zero = (v) => !v[0] && !v[1] && !v[2] && !v[3];
  for (let i = 1; i < samples.length; i++) {
    const a = samples[i - 1].snap;
    const b = samples[i].snap;
    for (const id of Object.keys(b)) {
      const p = a[id];
      const c = b[id];
      if (!p || zero(p) || zero(c)) continue;
      const kinds = [];
      if (Math.abs(c[0] - p[0]) > MOVE_EPSILON || Math.abs(c[1] - p[1]) > MOVE_EPSILON) kinds.push('position');
      if (Math.abs(c[2] - p[2]) > MOVE_EPSILON || Math.abs(c[3] - p[3]) > MOVE_EPSILON) kinds.push('size');
      if (c[5] !== p[5]) kinds.push('transform');
      if (!kinds.length) continue;
      const name = descs[id] || `#${id}`;
      const set = moved.get(name) || new Set();
      kinds.forEach((k) => set.add(k));
      moved.set(name, set);
    }
  }
  return [...moved].map(([element, set]) => ({ element, kinds: [...set].sort() }));
}

// Elements whose style changed with no Animation object on them or on an ancestor: JS-driven motion.
export function findJsDriven(samples) {
  if (samples.length < 2) return [];
  const descs = mergeDescs(samples);
  const animated = new Set(samples.flatMap((s) => s.animated));
  const parents = {};
  for (const s of samples) for (const id of Object.keys(s.snap)) parents[id] = String(s.snap[id][10]);
  const covered = (id) => {
    for (let p = String(id), n = 0; p && p !== '0' && n < 200; p = parents[p], n++) if (animated.has(Number(p))) return true;
    return false;
  };
  const changed = new Set();
  for (let i = 1; i < samples.length; i++) {
    const a = samples[i - 1].snap;
    const b = samples[i].snap;
    for (const id of Object.keys(b)) {
      const p = a[id];
      if (!p) continue;
      const c = b[id];
      let diff = false;
      for (let k = 4; k <= 9; k++) if (c[k] !== p[k]) diff = true;
      if (diff && !covered(id)) changed.add(id);
    }
  }
  return [...changed].map((id) => descs[id] || `#${id}`);
}

const stableKey = (element, property, value) => `${element}|${property}|${value}`;

export function checkTokens(tokens, cap) {
  if (!tokens) return { status: 'not-checked', reason: 'no motion tokens file given (pass --motion-tokens <file>)' };
  const observed = cap.observed;
  const js = cap.jsDriven;
  if (observed.length === 0) {
    if (js.length > 0 || cap.pixelsDiffer) {
      return {
        status: 'not-checked',
        reason: `only JS-driven motion was seen (${js.length ? `${js.length} element(s) changed with no Animation object` : 'frames differ with no Animation object'}), and that cannot be checked against tokens`,
        details: { unchecked: { jsDriven: { count: js.length, elements: js.slice(0, 10) } } },
      };
    }
    return { status: 'not-checked', reason: 'no animation or transition was observed in the window' };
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
  const details = { animations: observed.length, violations };
  if (js.length) details.unchecked = { jsDriven: { count: js.length, elements: js.slice(0, 10) } };
  return violations.length
    ? { status: 'fail', reason: `${violations.length} off-token value(s) in ${observed.length} animation(s)`, details }
    : { status: 'pass', reason: `${observed.length} animation(s), all durations and easings on token${js.length ? `; ${js.length} JS-driven element(s) not checked` : ''}`, details };
}

export function checkReducedMotion(normal, reduced) {
  if (!reduced) return { status: 'not-checked', reason: 'the reduced-motion run did not complete' };
  if (normal.movement.length === 0) {
    return { status: 'not-checked', reason: 'the normal run has no movement (only opacity or colour changes), so there is nothing to remove under reduced motion' };
  }
  if (reduced.movement.length > 0) {
    const violations = reduced.movement.map((m) => ({ key: stableKey(m.element, 'movement', m.kinds.join('+')), element: m.element, property: 'movement', value: m.kinds.join('+') }));
    return {
      status: 'fail',
      reason: `${violations.length} element(s) still move with prefers-reduced-motion: reduce`,
      details: { normalMovingElements: normal.movement.length, violations },
    };
  }
  const have = new Set(reduced.content);
  const missing = normal.content.filter((c) => !have.has(c));
  if (missing.length) {
    const violations = missing.map((c) => ({ key: stableKey(c, 'content', 'missing at the end of the reduced run'), element: c, property: 'content', value: 'missing at the end of the reduced run' }));
    return {
      status: 'fail',
      reason: `${missing.length} piece(s) of the final content are missing at the end of the reduced-motion run`,
      details: { normalMovingElements: normal.movement.length, violations },
    };
  }
  return { status: 'pass', reason: `${normal.movement.length} element(s) move normally, none move under reduced motion, and the final content is present`, details: { normalMovingElements: normal.movement.length } };
}

export function checkLayoutShift(tokens, cap) {
  const ceiling = tokens ? tokens.layoutShiftMax : TOKEN_DEFAULTS.layoutShiftMax;
  if (!cap.shiftSupported) return { status: 'not-checked', reason: 'this browser does not report layout-shift entries' };
  const total = Math.round(cap.shifts.reduce((a, s) => a + s.value, 0) * 100000) / 100000;
  const byElement = new Map();
  for (const s of cap.shifts) {
    for (const el of s.sources.length ? s.sources : ['(unknown element)']) byElement.set(el, (byElement.get(el) || 0) + s.value);
  }
  const violations = [...byElement].map(([element, v]) => {
    const value = (Math.round(v * 10000) / 10000).toFixed(4);
    return { key: stableKey(element, 'layout-shift', value), element, property: 'layout-shift', value };
  });
  const details = { total, ceiling, entries: cap.shifts.length };
  if (total > ceiling) {
    return { status: 'fail', reason: `layout shift ${total} is above the ceiling ${ceiling}`, details: { ...details, violations } };
  }
  return { status: 'pass', reason: `layout shift ${total} is at or under the ceiling ${ceiling}`, details };
}

export function checkLoadBudget(tokens, transition, primary, cap) {
  if (transition.trigger !== 'load') return { status: 'not-checked', reason: 'only a load-triggered transition has a load budget' };
  if (!primary) return { status: 'not-checked', reason: 'no motion.primary selector in the plan' };
  const budget = tokens ? tokens.loadBudgetMs : TOKEN_DEFAULTS.loadBudgetMs;
  const first = cap.samples.find((s) => s.usable && s.usable.ok);
  const last = cap.samples[cap.samples.length - 1];
  if (!first) {
    const why = last && last.usable ? last.usable.why : 'unknown';
    return {
      status: 'fail',
      reason: `${primary} was never usable in the ${last ? last.t : 0}ms scanned (last blocker: ${why}), budget ${budget}ms`,
      details: { primary, budgetMs: budget, measuredMs: null, scannedMs: last ? last.t : 0, lastBlocker: why },
    };
  }
  const measuredMs = first.t;
  const details = { primary, budgetMs: budget, measuredMs, resolutionMs: 25 };
  return measuredMs <= budget
    ? { status: 'pass', reason: `${primary} was usable at ${measuredMs}ms, budget ${budget}ms`, details }
    : { status: 'fail', reason: `${primary} was usable at ${measuredMs}ms, over the ${budget}ms budget`, details };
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
    const scanEnd = scanLoad ? Math.min(Math.max(windowMs, (tokens ? tokens.loadBudgetMs : TOKEN_DEFAULTS.loadBudgetMs) + 1000), MAX_SCAN_MS) : windowMs;
    const times = [...new Set([...range(0, scanEnd + TAIL_MS, stepMs), ...frameTimes])].sort((a, b) => a - b);
    const wantFrame = (t) => (reduced ? t === 0 || t === windowMs : frameTimes.includes(t));

    const samples = [];
    const frames = [];
    let prev = 0;
    for (const t of times) {
      if (t > prev) await page.clock.runFor(t - prev);
      prev = t;
      await page.evaluate(`window.__atelierMotion.step(${t})`);
      // A real frame after each step: it gives layout-shift entries a frame to be computed in. Frames the
      // strip needs are full viewport shots, the rest are 1x1 clips.
      const buf = wantFrame(t)
        ? await page.screenshot({ animations: 'allow' })
        : await page.screenshot({ animations: 'allow', clip: { x: 0, y: 0, width: 1, height: 1 } });
      const s = await page.evaluate(`window.__atelierMotion.sample(${JSON.stringify(primary || null)})`);
      samples.push({ t, ...s });
      if (wantFrame(t)) frames.push({ t, buf });
    }
    const content = await page.evaluate('window.__atelierMotion.content()');
    const observed = await page.evaluate('window.__atelierMotion.observed');
    const shiftSupported = await page.evaluate('window.__atelierMotion.shiftSupported');
    const shifts = samples.flatMap((s) => s.shifts);
    const hashes = frames.map((f) => sha(f.buf));
    const pixelsDiffer = new Set(hashes).size > 1;
    // Every sample (box and style of each element, shifts, usability) plus the strip frames: two runs that
    // did the same thing give the same fingerprint.
    const fingerprint = sha(JSON.stringify(samples), ...frames.map((f) => f.buf));
    return {
      samples, frames, frameTimes, content, observed, shiftSupported, shifts, pixelsDiffer, fingerprint,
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

// Every motion check on a Storybook target is not-checked, never a silent pass, and no strip is written.
export function motionUnsupported(motion) {
  const reason = 'motion mode does not support Storybook targets yet';
  return motion.transitions.map((t) => ({
    name: t.name, trigger: triggerName(t), windowMs: t.windowMs, frameTimes: [], frames: [], contactSheet: null, deterministic: null,
    checks: notChecked(reason),
  }));
}

export async function runMotion({ browser, makeContext, target, theme, bp, tokens, slugDir, reapply, targetUrl }) {
  const results = [];
  const primary = target.motion.primary || null;
  for (const transition of target.motion.transitions) {
    const base = `${target.state}.${theme}.${bp}.motion-${transition.name}`;
    const entry = { name: transition.name, trigger: triggerName(transition), windowMs: transition.windowMs };
    try {
      const args = { makeContext, url: targetUrl, target, transition, primary, tokens, reapply };
      const normal = await capture({ ...args, reduced: false });
      let reduced = null;
      try {
        reduced = await capture({ ...args, reduced: true });
      } catch {}

      const jsDriven = normal.jsDriven.length > 0 || (normal.observed.length === 0 && normal.pixelsDiffer);
      let deterministic = true;
      let note;
      if (jsDriven) {
        // JS-driven motion is driven by the fake clock. Whether it is repeatable depends on the page not
        // reading real time (document.timeline, the network, workers), so run it again and compare.
        const again = await capture({ ...args, reduced: false });
        deterministic = again.fingerprint === normal.fingerprint;
        note = deterministic
          ? 'JS-driven motion, driven by the fake clock; a second run matched exactly'
          : 'JS-driven motion; a second run differed, so the page reads real time (document.timeline, network or workers) and these frames are best effort';
      }

      const frameFiles = [];
      for (let i = 0; i < normal.frames.length; i++) {
        const name = `${base}.f${i}.png`;
        await writeFile(path.join(slugDir, name), normal.frames[i].buf);
        frameFiles.push(name);
      }
      const sheet = `${base}.sheet.png`;
      await writeContactSheet(browser, path.join(slugDir, sheet), `${target.state} / ${transition.name} / ${theme} ${bp} (${transition.windowMs} ms window)`, normal.frames);

      let reducedFrames;
      if (reduced && reduced.frames.length) {
        const first = `${base}.reduced-first.png`;
        const last = `${base}.reduced-last.png`;
        await writeFile(path.join(slugDir, first), reduced.frames[0].buf);
        await writeFile(path.join(slugDir, last), reduced.frames[reduced.frames.length - 1].buf);
        reducedFrames = { first, last };
      }

      Object.assign(entry, {
        frameTimes: normal.frameTimes,
        frames: frameFiles,
        contactSheet: sheet,
        ...(reducedFrames ? { reducedFrames } : {}),
        deterministic,
        ...(note ? { determinismNote: note } : {}),
        ...(normal.jsDriven.length ? { jsDriven: { count: normal.jsDriven.length, elements: normal.jsDriven.slice(0, 10) } } : {}),
        checks: {
          tokens: checkTokens(tokens, normal),
          'reduced-motion': checkReducedMotion(normal, reduced),
          'layout-shift': checkLayoutShift(tokens, normal),
          'load-budget': checkLoadBudget(tokens, transition, primary, normal),
        },
      });
    } catch (err) {
      const reason = `transition failed: ${String(err.message).split('\n')[0]}`;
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
