// Render plan loading and validation.
//
// Plan shape:
//   { baseUrl: string, slug: string, targets: [ { state: string, url: string, setup?: Step[], scale?: 1 | 2, twin?: string, frames?: [{ name, selector }] } ] }
// twin names the state of the page this one edits: the reach check says which of its frame's controls (site bar,
// header, footer) this state does not draw (conventions.md C99). Targets share cookies within a theme and width,
// so a first target can sign in for the rest.
// scale 2 adds a <state>.<theme>.<bp>@2x.png beside every still of that target (see run.mjs, shoot2x).
// Setup steps (run in order after the page loads, before the screenshot):
//   { click: "<css selector>" }   in a click or a fill, "<frame css> >>> <css>" reaches inside an iframe
//   { fill: ["<css selector>", "<value>"] }
//   { hover: "<css selector>" }   real pointer hover (mouse move), so CSS :hover applies
//   { hover: ["<css selector>", { x: 0..100, y: 0..100 }] }   the same, at that point of the element's box (percent)
//   { wait: <milliseconds, 0..30000> }
//   { press: "<key>" }   one key, to whatever has focus ("Tab" moves focus as a keyboard does)
//   { press: ["<css selector>", "<key>"] }   focus that control, then the key
//   { drag: ["<css selector>", [dx, dy]] }   press on the control's centre, move by that many pixels, release
// A target may also carry an opt-in "motion" block (see validateMotion below).
import { readFile } from 'node:fs/promises';

export const THEMES = ['light', 'dark'];
// An iPad mini held upright: 744px sits between most repos' breakpoints. Always shot, whatever a host file says.
export const TABLET = { width: 744, height: 1133 };
export const BREAKPOINTS = { sm: 375, tablet: TABLET.width, md: 768, lg: 1280 };
// The window a breakpoint is shot in: the tablet has its own height and a touch screen, the others are 800px tall.
export const screen = (bp, width) => (bp === 'tablet'
  ? { viewport: { ...TABLET }, hasTouch: true }
  : { viewport: { width, height: 800 } });

export class PlanError extends Error {}

// The keys a press step takes, and the walker's press tool with it.
export const PRESS_KEYS = ['Tab', 'Shift+Tab', 'Enter', 'Escape', 'Space', 'ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight', 'Backspace'];
// A drag's offset: [dx, dy] in whole pixels, up to 2000 each, not both 0.
export const goodBy = (by) => Array.isArray(by) && by.length === 2 && by.every((n) => Number.isInteger(n) && Math.abs(n) <= 2000) && (by[0] !== 0 || by[1] !== 0);

// File-name-safe form of a state name. Dots are replaced because the shot
// file name is <state>.<theme>.<bp>.png and must stay parseable.
export function slugify(value) {
  return String(value)
    .trim()
    .replace(/[^A-Za-z0-9_-]+/g, '-')
    .replace(/^-+|-+$/g, '');
}

// A scroll step brings a section into view ({ scroll: "<css>" }). In a still's setup it may also stop partway
// through the section's pinned pass ({ scroll: ["<css>", 60] }, the 60% a "while pinned" scrub films), so a state
// that only exists at a scroll position can be shot. inTrigger: a motion trigger takes the selector form only.
function validateStep(step, where, inTrigger = false) {
  if (!step || typeof step !== 'object' || Array.isArray(step)) {
    throw new PlanError(`${where}: a setup step must be an object like {"click":"#id"}`);
  }
  const keys = Object.keys(step);
  if (keys.length !== 1) {
    throw new PlanError(`${where}: a setup step must have exactly one key (click, fill, hover, press, drag, scroll or wait)`);
  }
  const [key] = keys;
  const val = step[key];
  if (key === 'click') {
    if (typeof val !== 'string' || !val) throw new PlanError(`${where}: click needs a selector string`);
  } else if (key === 'hover') {
    // [selector, {x, y}]: the pointer goes to that point of the element's box, in percent, as the walker's pointer
    // tool counts the screen. 0,0 is the top left corner, 100,50 the middle of the right edge (motion-lab finding 19).
    const pct = (n) => typeof n === 'number' && Number.isFinite(n) && n >= 0 && n <= 100;
    const at = Array.isArray(val) && val.length === 2 && typeof val[0] === 'string' && val[0]
      && val[1] && typeof val[1] === 'object' && pct(val[1].x) && pct(val[1].y) && Object.keys(val[1]).length === 2;
    if (!at && (typeof val !== 'string' || !val)) {
      throw new PlanError(`${where}: hover needs a selector string, or [selector, {"x": percent, "y": percent}] with both from 0 to 100`);
    }
  } else if (key === 'scroll') {
    const at = !inTrigger && Array.isArray(val) && val.length === 2 && typeof val[0] === 'string' && val[0] && Number.isInteger(val[1]) && val[1] >= 0 && val[1] <= 100;
    if (!at && (typeof val !== 'string' || !val)) {
      throw new PlanError(`${where}: scroll needs a selector string${inTrigger ? '' : ', or [selector, percent] with a whole percent from 0 to 100'}`);
    }
  } else if (key === 'fill') {
    if (!Array.isArray(val) || val.length !== 2 || typeof val[0] !== 'string' || typeof val[1] !== 'string' || !val[0]) {
      throw new PlanError(`${where}: fill needs [selector, value] as two strings`);
    }
  } else if (key === 'wait') {
    if (typeof val !== 'number' || !Number.isFinite(val) || val < 0 || val > 30000) {
      throw new PlanError(`${where}: wait needs milliseconds between 0 and 30000`);
    }
  } else if (key === 'press') {
    // A key, or [selector, key]: a state or a transition that only a keyboard reaches (motion-lab findings 26, 27).
    const k = Array.isArray(val) ? val[1] : val;
    const sel = !Array.isArray(val) || (val.length === 2 && typeof val[0] === 'string' && val[0]);
    if (!sel || !PRESS_KEYS.includes(k)) {
      throw new PlanError(`${where}: press needs a key, or [selector, key], with the key one of ${PRESS_KEYS.join(', ')}`);
    }
  } else if (key === 'drag') {
    const by = Array.isArray(val) && val.length === 2 ? val[1] : null;
    if (!by || typeof val[0] !== 'string' || !val[0] || !goodBy(by)) {
      throw new PlanError(`${where}: drag needs [selector, [dx, dy]], whole pixels up to 2000 each, not both 0`);
    }
  } else {
    throw new PlanError(`${where}: unknown setup step "${key}" (use click, fill, hover, press, drag, scroll or wait)`);
  }
}

// Returns a normalised copy of the plan. Throws PlanError with a single-line message.
// Which Figma frames a target draws, on a host that started in Figma (U52, src/frames.mjs).
function validateFrames(list, where) {
  const ok = (f) => f && typeof f === 'object' && !Array.isArray(f) && Object.keys(f).sort().join() === 'name,selector'
    && [f.name, f.selector].every((v) => typeof v === 'string' && v.trim());
  if (!Array.isArray(list) || !list.length || !list.every(ok)) {
    throw new PlanError(`${where} must be a non-empty array of {"name": "<frame>", "selector": "<css>"}`);
  }
  if (new Set(list.map((f) => f.name)).size !== list.length) throw new PlanError(`${where} names a frame twice`);
  return list.map(({ name, selector }) => ({ name, selector }));
}

export function validatePlan(plan) {
  if (!plan || typeof plan !== 'object' || Array.isArray(plan)) {
    throw new PlanError('Invalid plan: expected a JSON object');
  }
  for (const key of ['baseUrl', 'slug', 'targets']) {
    if (plan[key] === undefined || plan[key] === null || plan[key] === '') {
      throw new PlanError(`Invalid plan: missing "${key}"`);
    }
  }
  if (typeof plan.baseUrl !== 'string') throw new PlanError('Invalid plan: "baseUrl" must be a string');
  let base;
  try {
    base = new URL(plan.baseUrl);
  } catch {
    throw new PlanError(`Invalid plan: "baseUrl" is not a URL: ${plan.baseUrl}`);
  }
  if (base.protocol !== 'http:' && base.protocol !== 'https:') {
    throw new PlanError('Invalid plan: "baseUrl" must be http or https');
  }
  if (typeof plan.slug !== 'string' || slugify(plan.slug) !== plan.slug) {
    throw new PlanError('Invalid plan: "slug" may only contain letters, digits, "-" and "_"');
  }
  if (!Array.isArray(plan.targets) || plan.targets.length === 0) {
    throw new PlanError('Invalid plan: "targets" must be a non-empty array');
  }
  const seen = new Set();
  const targets = plan.targets.map((t, i) => {
    const where = `Invalid plan: targets[${i}]`;
    if (!t || typeof t !== 'object') throw new PlanError(`${where} must be an object`);
    if (typeof t.state !== 'string' || !t.state) throw new PlanError(`${where} is missing "state"`);
    if (typeof t.url !== 'string' || !t.url) throw new PlanError(`${where} is missing "url"`);
    const state = slugify(t.state);
    if (!state) throw new PlanError(`${where} "state" has no usable characters`);
    if (seen.has(state.toLowerCase())) throw new PlanError(`Invalid plan: duplicate state "${state}"`);
    seen.add(state.toLowerCase());
    if (t.setup !== undefined) {
      if (!Array.isArray(t.setup)) throw new PlanError(`${where} "setup" must be an array`);
      t.setup.forEach((s, j) => validateStep(s, `${where}.setup[${j}]`));
    }
    if (t.scale !== undefined && t.scale !== 1 && t.scale !== 2) throw new PlanError(`${where} "scale" must be 1 or 2`);
    const motion = t.motion === undefined ? null : validateMotion(t.motion, `${where}.motion`);
    if (t.twin !== undefined && (typeof t.twin !== 'string' || !slugify(t.twin))) throw new PlanError(`${where} "twin" must name another state`);
    const frames = t.frames === undefined ? null : validateFrames(t.frames, `${where}.frames`);
    return {
      state, url: t.url, ...(frames ? { frames } : {}), ...(t.setup ? { setup: t.setup } : {}), ...(motion ? { motion } : {}),
      ...(t.scale === 2 ? { scale: 2 } : {}), ...(t.twin ? { twin: slugify(t.twin) } : {}),
    };
  });
  // A twin is the page an edit state edits (the reach check's frame comparison): it has to be a state of this plan.
  for (const t of targets) {
    if (t.twin && (t.twin === t.state || !targets.some((o) => o.state === t.twin))) {
      throw new PlanError(`Invalid plan: "${t.state}" names twin "${t.twin}", which is not another state in this plan`);
    }
  }
  return { baseUrl: plan.baseUrl, slug: plan.slug, targets };
}

// Motion block (opt-in, per target):
//   motion: { primary?: "<css>", shots?: [ { theme, bp } ], transitions: [ { name, trigger, windowMs?, frames? } ] }
//   trigger: "load" (the page load itself), a non-empty array of setup steps (click, fill, hover, press, drag,
//   and scroll, which brings a section into view) that start it,
//   or { scrub: "<css>", range?: "cover" | "contain" }: scroll-linked motion, filmed at evenly spaced scroll
//   positions through that section instead of over time (no windowMs; frames 5..8, default 5: 0, 25 ... 100%;
//   or ranges: [[0, 20], [20, 40], ...], filmed at each range's start, middle and end, up to 16 positions),
//   or { pointer: "<css>" } / { drag: "<css>", by?: [dx, dy] }: filmed at points along a fixed pointer path.
//   windowMs: 100..3000 (default 1000). frames: 5..8 (default 6). shots default: light at sm and light at lg.
export const MOTION_DEFAULTS = { windowMs: 1000, frames: 6, scrubFrames: 5, maxWindowMs: 3000, minWindowMs: 100, minFrames: 5, maxFrames: 8 };
export const SCRUB_RANGES = ['cover', 'contain'];
// A scrub's frames, as percentages through the section: 5 gives 0, 25, 50, 75, 100.
export const scrubPositions = (frames) => Array.from({ length: frames }, (_, i) => Math.round((i * 100) / (frames - 1)));
// A scrub with ranges (the steps of a build-up, each [from, to] in percent) is filmed at every range's start,
// middle and end, so no step falls between two frames: [[0, 20], [20, 40]] gives 0, 10, 20, 30, 40.
export const MAX_RANGE_POSITIONS = 16;
export const rangePositions = (ranges) => [...new Set(ranges.flatMap(([a, b]) => [a, Math.round((a + b) / 2), b]))].sort((x, y) => x - y);
export const positionsOf = (tr) => (tr.trigger.ranges ? rangePositions(tr.trigger.ranges) : scrubPositions(tr.frames));

function validateScrub(trig, w) {
  for (const k of Object.keys(trig)) {
    if (!['scrub', 'range', 'ranges'].includes(k)) throw new PlanError(`${w}.trigger has an unknown key "${k}" (use scrub, range or ranges)`);
  }
  if (typeof trig.scrub !== 'string' || !trig.scrub.trim()) throw new PlanError(`${w}.trigger.scrub needs a CSS selector string`);
  const range = trig.range === undefined ? 'cover' : trig.range;
  if (!SCRUB_RANGES.includes(range)) throw new PlanError(`${w}.trigger.range must be "cover" or "contain"`);
  if (trig.ranges === undefined) return { scrub: trig.scrub, range };
  const rs = trig.ranges;
  const pair = (r) => Array.isArray(r) && r.length === 2 && r.every((n) => Number.isInteger(n) && n >= 0 && n <= 100) && r[0] < r[1];
  if (!Array.isArray(rs) || rs.length === 0 || !rs.every(pair) || rs.some((r, i) => i > 0 && r[0] < rs[i - 1][1])) {
    throw new PlanError(`${w}.trigger.ranges must be [from, to] pairs of whole percentages, 0 to 100, from below to, in order and not overlapping`);
  }
  const n = rangePositions(rs).length;
  if (n > MAX_RANGE_POSITIONS) throw new PlanError(`${w}.trigger.ranges gives ${n} positions to film (each range's start, middle and end); the most is ${MAX_RANGE_POSITIONS}`);
  return { scrub: trig.scrub, range, ranges: rs.map((r) => [...r]) };
}

// { pointer: "<css>" }: the pointer crosses the area on a fixed diagonal, a frame at each point.
// { drag: "<css>", by?: [dx, dy] }: press on the control's centre, move by (dx, dy) px (default 200, 0), release.
export const DRAG_BY = [200, 0];
function validatePath(trig, w) {
  const kind = 'pointer' in trig ? 'pointer' : 'drag';
  for (const k of Object.keys(trig)) {
    if (k !== kind && !(kind === 'drag' && k === 'by')) throw new PlanError(`${w}.trigger has an unknown key "${k}" (use ${kind === 'drag' ? 'drag or by' : 'pointer'})`);
  }
  if (typeof trig[kind] !== 'string' || !trig[kind].trim()) throw new PlanError(`${w}.trigger.${kind} needs a CSS selector string`);
  if (kind === 'pointer') return { pointer: trig.pointer };
  const by = trig.by === undefined ? DRAG_BY : trig.by;
  if (!goodBy(by)) {
    throw new PlanError(`${w}.trigger.by must be [dx, dy], whole pixels up to 2000 each, not both 0`);
  }
  return { drag: trig.drag, by: [...by] };
}
export const DEFAULT_MOTION_SHOTS = [
  { theme: 'light', bp: 'sm' },
  { theme: 'light', bp: 'lg' },
];

function validateMotion(m, where) {
  if (!m || typeof m !== 'object' || Array.isArray(m)) throw new PlanError(`${where} must be an object`);
  for (const k of Object.keys(m)) {
    if (!['primary', 'shots', 'transitions'].includes(k)) throw new PlanError(`${where} has an unknown key "${k}" (use primary, shots or transitions)`);
  }
  if (m.primary !== undefined && (typeof m.primary !== 'string' || !m.primary.trim())) {
    throw new PlanError(`${where}.primary must be a non-empty CSS selector string`);
  }
  let shots = DEFAULT_MOTION_SHOTS;
  if (m.shots !== undefined) {
    if (!Array.isArray(m.shots) || m.shots.length === 0) throw new PlanError(`${where}.shots must be a non-empty array of {"theme","bp"}`);
    const seenShots = new Set();
    shots = m.shots.map((s, i) => {
      const w = `${where}.shots[${i}]`;
      if (!s || typeof s !== 'object' || Array.isArray(s)) throw new PlanError(`${w} must be an object like {"theme":"light","bp":"sm"}`);
      for (const k of Object.keys(s)) if (k !== 'theme' && k !== 'bp') throw new PlanError(`${w} has an unknown key "${k}"`);
      if (!THEMES.includes(s.theme)) throw new PlanError(`${w}.theme must be one of ${THEMES.join(', ')}`);
      if (!Object.hasOwn(BREAKPOINTS, s.bp)) throw new PlanError(`${w}.bp must be one of ${Object.keys(BREAKPOINTS).join(', ')}`);
      const key = `${s.theme}.${s.bp}`;
      if (seenShots.has(key)) throw new PlanError(`${w} repeats ${key}`);
      seenShots.add(key);
      return { theme: s.theme, bp: s.bp };
    });
  }
  if (!Array.isArray(m.transitions) || m.transitions.length === 0) {
    throw new PlanError(`${where}.transitions must be a non-empty array`);
  }
  const names = new Set();
  const transitions = m.transitions.map((tr, i) => {
    const w = `${where}.transitions[${i}]`;
    if (!tr || typeof tr !== 'object' || Array.isArray(tr)) throw new PlanError(`${w} must be an object`);
    for (const k of Object.keys(tr)) {
      if (!['name', 'trigger', 'windowMs', 'frames'].includes(k)) throw new PlanError(`${w} has an unknown key "${k}" (use name, trigger, windowMs or frames)`);
    }
    if (typeof tr.name !== 'string' || !tr.name || slugify(tr.name) !== tr.name) {
      throw new PlanError(`${w}.name must be letters, digits, "-" and "_" only`);
    }
    if (names.has(tr.name.toLowerCase())) throw new PlanError(`${where} has a duplicate transition name "${tr.name}"`);
    names.add(tr.name.toLowerCase());
    let trigger;
    if (tr.trigger === 'load') trigger = 'load';
    else if (Array.isArray(tr.trigger) && tr.trigger.length > 0) {
      tr.trigger.forEach((s, j) => {
        validateStep(s, `${w}.trigger[${j}]`, true);
        if ('wait' in s) throw new PlanError(`${w}.trigger[${j}]: wait is not allowed in a trigger (the window starts after the last step)`);
      });
      trigger = tr.trigger;
    } else if (tr.trigger && typeof tr.trigger === 'object' && !Array.isArray(tr.trigger) && ['scrub', 'pointer', 'drag'].some((k) => k in tr.trigger)) {
      trigger = 'scrub' in tr.trigger ? validateScrub(tr.trigger, w) : validatePath(tr.trigger, w);
      const kind = Object.keys(trigger)[0];
      if (tr.windowMs !== undefined) throw new PlanError(`${w}.windowMs does not apply to a ${kind} (frames are ${kind === 'scrub' ? 'scroll positions' : 'points on the path'}, not times)`);
    } else {
      throw new PlanError(`${w}.trigger must be "load" or a non-empty array of setup steps, or {"scrub"}, {"pointer"} or {"drag"} with a selector`);
    }
    // Scrub, pointer and drag frame positions, not times: no window.
    const positional = !!(trigger.scrub || trigger.pointer || trigger.drag);
    let windowMs = positional ? undefined : MOTION_DEFAULTS.windowMs;
    if (tr.windowMs !== undefined) {
      if (!Number.isInteger(tr.windowMs) || tr.windowMs < MOTION_DEFAULTS.minWindowMs || tr.windowMs > MOTION_DEFAULTS.maxWindowMs) {
        throw new PlanError(`${w}.windowMs must be a whole number of milliseconds between ${MOTION_DEFAULTS.minWindowMs} and ${MOTION_DEFAULTS.maxWindowMs}`);
      }
      windowMs = tr.windowMs;
    }
    let frames = trigger.scrub ? MOTION_DEFAULTS.scrubFrames : MOTION_DEFAULTS.frames;
    if (trigger.ranges) {
      // The normalised plan carries the count, so a plan that is validated again (run() does) passes with it.
      frames = rangePositions(trigger.ranges).length;
      if (tr.frames !== undefined && tr.frames !== frames) throw new PlanError(`${w}.frames does not apply to a scrub with ranges (the ranges set the positions)`);
    } else if (tr.frames !== undefined) {
      if (!Number.isInteger(tr.frames) || tr.frames < MOTION_DEFAULTS.minFrames || tr.frames > MOTION_DEFAULTS.maxFrames) {
        throw new PlanError(`${w}.frames must be a whole number between ${MOTION_DEFAULTS.minFrames} and ${MOTION_DEFAULTS.maxFrames}`);
      }
      frames = tr.frames;
    }
    return { name: tr.name, trigger, ...(positional ? {} : { windowMs }), frames };
  });
  return { ...(m.primary ? { primary: m.primary } : {}), shots, transitions };
}

// ---- Motion tokens (atelier.motion.json) ----
//   { "durations": [0, 150, 250], "easings": ["ease-out", "cubic-bezier(0.2, 0, 0, 1)"],
//     "loadBudgetMs": 600, "layoutShiftMax": 0.05 }
// durations and easings are required. loadBudgetMs and layoutShiftMax are optional.
export const TOKEN_DEFAULTS = { loadBudgetMs: 600, layoutShiftMax: 0.05 };

const EASING_KEYWORDS = {
  linear: 'linear',
  ease: 'cubic-bezier(0.25,0.1,0.25,1)',
  'ease-in': 'cubic-bezier(0.42,0,1,1)',
  'ease-out': 'cubic-bezier(0,0,0.58,1)',
  'ease-in-out': 'cubic-bezier(0.42,0,0.58,1)',
};

// Canonical form of a CSS easing so keywords and number formatting compare equal:
// `ease-out` and `cubic-bezier(0, 0, .58, 1)` give the same string. Returns null when it is not an easing
// the harness understands (cubic-bezier with 4 numbers and x in 0..1, steps(...), step-start, step-end,
// linear(...), the 5 keywords).
export function normalizeEasing(value) {
  if (typeof value !== 'string') return null;
  const v = value.trim().toLowerCase().replace(/\s+/g, ' ');
  if (Object.hasOwn(EASING_KEYWORDS, v)) return EASING_KEYWORDS[v];
  const cb = /^cubic-bezier\(\s*([^)]*)\)$/.exec(v);
  if (cb) {
    const parts = cb[1].split(',').map((p) => p.trim());
    if (parts.length !== 4 || parts.some((p) => !/^[+-]?(\d+\.?\d*|\.\d+)(e[+-]?\d+)?$/.test(p))) return null;
    const n = parts.map(Number);
    if (n[0] < 0 || n[0] > 1 || n[2] < 0 || n[2] > 1) return null;
    return `cubic-bezier(${n.join(',')})`;
  }
  // Chromium serialises steps(n, end) and steps(n, jump-end) as steps(n), step-end as steps(1) and step-start as
  // steps(1, start); steps(n, jump-start) means the same as start. Those all map to one form here.
  if (v === 'step-start') return 'steps(1,start)';
  if (v === 'step-end') return 'steps(1)';
  const st = /^steps\(\s*(\d+)\s*(?:,\s*(start|end|jump-start|jump-end|jump-none|jump-both)\s*)?\)$/.exec(v);
  if (st) {
    const n = Number(st[1]);
    const pos = st[2] === 'jump-start' ? 'start' : st[2] === 'jump-end' ? 'end' : st[2];
    if (n < 1 || (pos === 'jump-none' && n < 2)) return null;
    return !pos || pos === 'end' ? `steps(${n})` : `steps(${n},${pos})`;
  }
  // linear(...) is compared as the browser serialises it (stops with explicit percentages, "linear(0 0%, 0.25 50%, 1 100%)"),
  // with whitespace tidied; write it that way in the tokens file.
  const ln = /^linear\(\s*([^)]+)\)$/.exec(v);
  if (ln) return `linear(${ln[1].split(',').map((p) => p.trim()).join(', ')})`;
  return null;
}

export function validateMotionTokens(json, where = 'motion tokens') {
  const bad = (msg) => new PlanError(`Invalid ${where}: ${msg}`);
  if (!json || typeof json !== 'object' || Array.isArray(json)) throw bad('expected a JSON object');
  for (const k of Object.keys(json)) {
    if (!['durations', 'easings', 'loadBudgetMs', 'layoutShiftMax'].includes(k)) {
      throw bad(`unknown key "${k}" (use durations, easings, loadBudgetMs or layoutShiftMax)`);
    }
  }
  if (!Array.isArray(json.durations) || json.durations.length === 0 || json.durations.some((d) => typeof d !== 'number' || !Number.isFinite(d) || d < 0)) {
    throw bad('"durations" must be a non-empty array of milliseconds (numbers, 0 or more)');
  }
  if (!Array.isArray(json.easings) || json.easings.length === 0) throw bad('"easings" must be a non-empty array of CSS easing strings');
  const easings = json.easings.map((e) => {
    const n = normalizeEasing(e);
    if (!n) {
      throw bad(`"easings" has a value I cannot read: ${JSON.stringify(e)} (use linear, ease, ease-in, ease-out, ease-in-out, cubic-bezier(x1, y1, x2, y2) with x in 0..1, steps(...) or linear(...))`);
    }
    return n;
  });
  let loadBudgetMs = TOKEN_DEFAULTS.loadBudgetMs;
  if (json.loadBudgetMs !== undefined) {
    if (typeof json.loadBudgetMs !== 'number' || !Number.isFinite(json.loadBudgetMs) || json.loadBudgetMs <= 0 || json.loadBudgetMs > 10000) {
      throw bad('"loadBudgetMs" must be a number of milliseconds above 0 and at most 10000');
    }
    loadBudgetMs = json.loadBudgetMs;
  }
  let layoutShiftMax = TOKEN_DEFAULTS.layoutShiftMax;
  if (json.layoutShiftMax !== undefined) {
    if (typeof json.layoutShiftMax !== 'number' || !Number.isFinite(json.layoutShiftMax) || json.layoutShiftMax < 0 || json.layoutShiftMax > 1) {
      throw bad('"layoutShiftMax" must be a number between 0 and 1');
    }
    layoutShiftMax = json.layoutShiftMax;
  }
  return {
    durations: [...new Set([0, ...json.durations])].sort((a, b) => a - b),
    easings: [...new Set(easings)],
    loadBudgetMs,
    layoutShiftMax,
  };
}

export async function loadMotionTokens(file) {
  let text;
  try {
    text = await readFile(file, 'utf8');
  } catch {
    throw new PlanError(`Cannot read motion tokens file: ${file}`);
  }
  let json;
  try {
    json = JSON.parse(text);
  } catch {
    throw new PlanError(`Motion tokens file is not valid JSON: ${file}`);
  }
  return validateMotionTokens(json, `motion tokens file ${file}`);
}

export async function loadPlan(file) {
  let text;
  try {
    text = await readFile(file, 'utf8');
  } catch {
    throw new PlanError(`Cannot read plan file: ${file}`);
  }
  let json;
  try {
    json = JSON.parse(text);
  } catch {
    throw new PlanError(`Plan file is not valid JSON: ${file}`);
  }
  return validatePlan(json);
}
