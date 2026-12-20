// Controls that are drawn but cannot be reached (conventions.md C98, the render half).
//
// For one shot, in the state the PNG shows, it lists every control that is:
//   - "covered by <element>": another element sits on top of it everywhere it was tried, so a click lands there;
//   - "no size": it is rendered, and neither it nor anything inside it takes up any room;
//   - "off screen": it sits where the page never scrolls to (left of or above the page, or outside a page
//     that does not scroll that way), or it is fixed outside the window;
//   - "cut off by <element>": an ancestor that hides its overflow and does not scroll leaves none of it showing.
// A control inside a box that scrolls (overflow auto or scroll) has a path, by scroll or by swipe, and is fine.
//
// It is a WARNING, like focusOnLoad: it names the control and never fails a render. It runs last on the page,
// after the PNG, the cross-state measurement and axe, because it scrolls controls into view to try them.
//
// What it leaves alone, on purpose: anything hidden (display, visibility, content-visibility), disabled, inert,
// aria-hidden or with pointer-events off; everything outside an open modal <dialog>; a control reached through
// its <label>, which is tried in the control's place.
// What it cannot see: whether a control does anything when it is used (the walk half, not built), a control
// drawn on a canvas, anything inside an iframe, and a cover that only appears on hover or after a delay.
import { DESCRIBE_SRC } from './describe.mjs';

export const UNREACHABLE_CAP = 20;

// Runs in the page. Kept as a real function so it reads as code; its source is sent with evaluate().
function findUnreachable(describe, cap) {
  const SEL = 'a[href],button,input:not([type="hidden"]),select,textarea,summary,[role="button"],[role="link"],[role="tab"],'
    + '[role="menuitem"],[role="checkbox"],[role="switch"],[role="radio"],[role="option"],[tabindex]:not([tabindex="-1"]),'
    + '[contenteditable=""],[contenteditable="true"]';
  const up = (n) => n.parentElement || (n.getRootNode() instanceof ShadowRoot ? n.getRootNode().host : null);
  const holds = (a, b) => { for (let n = b; n; n = up(n)) if (n === a) return true; return false; };
  const sized = (r) => r.width >= 1 && r.height >= 1;
  const all = [];
  const collect = (root) => {
    for (const el of root.querySelectorAll(SEL)) all.push(el);
    for (const el of root.querySelectorAll('*')) if (el.shadowRoot) collect(el.shadowRoot);
  };
  const modal = document.querySelector('dialog:modal');
  collect(modal || document);

  const skipped = (el) => {
    if (el.disabled) return true;
    if (el.checkVisibility && !el.checkVisibility({ checkVisibilityCSS: true, visibilityProperty: true, contentVisibilityAuto: true })) return true;
    if (getComputedStyle(el).pointerEvents === 'none') return true;
    for (let n = el; n; n = up(n)) {
      if (n.matches('[inert],[aria-hidden="true"],fieldset[disabled]')) return true;
    }
    return false;
  };
  // The thing a person aims at: the control, the first thing inside it that has a size, or its label.
  const aim = (el) => {
    if (sized(el.getBoundingClientRect())) return el;
    for (const kid of el.querySelectorAll('*')) if (sized(kid.getBoundingClientRect())) return kid;
    for (const label of el.labels || []) if (sized(label.getBoundingClientRect())) return label;
    return null;
  };
  const de = document.documentElement;
  const body = document.body;
  // The page's own scrolling: body's overflow counts for the window when html leaves its own alone.
  const pageFlow = (axis) => {
    const h = getComputedStyle(de)[axis];
    return h !== 'visible' || !body ? h : getComputedStyle(body)[axis];
  };
  const pageScrolls = { x: !/hidden|clip/.test(pageFlow('overflowX')), y: !/hidden|clip/.test(pageFlow('overflowY')) };
  const rtl = getComputedStyle(de).direction === 'rtl';

  // Where the target stands with nothing scrolled by hand: null when it has a path, else why it has none.
  const noPath = (el, target) => {
    let box = target.getBoundingClientRect();
    box = { left: box.left, right: box.right, top: box.top, bottom: box.bottom };
    const pos = getComputedStyle(target).position;
    if (pos === 'fixed') {
      const out = box.right <= 0 || box.bottom <= 0 || box.left >= de.clientWidth || box.top >= de.clientHeight;
      return out ? 'off screen' : null;
    }
    // An absolutely placed box is only cut by ancestors from its offset parent up.
    let from = up(target);
    if (pos === 'absolute' && target.offsetParent) from = target.offsetParent;
    for (let a = from; a && a !== de && a !== body; a = up(a)) {
      const cs = getComputedStyle(a);
      if (cs.overflowX === 'visible' && cs.overflowY === 'visible') continue;
      const r = a.getBoundingClientRect();
      const outX = box.right <= r.left + 1 || box.left >= r.right - 1;
      const outY = box.bottom <= r.top + 1 || box.top >= r.bottom - 1;
      if ((outX && /hidden|clip/.test(cs.overflowX)) || (outY && /hidden|clip/.test(cs.overflowY))) return 'cut off by ' + describe(a);
      // Out of sight inside a box that scrolls: from here up, where that box stands is what counts.
      if (outX || outY) box = { left: r.left, right: r.right, top: r.top, bottom: r.bottom };
      if (getComputedStyle(a).position === 'fixed') {
        const out = box.right <= 0 || box.bottom <= 0 || box.left >= de.clientWidth || box.top >= de.clientHeight;
        return out ? 'off screen' : null;
      }
    }
    const left = box.left + window.scrollX, right = box.right + window.scrollX;
    const top = box.top + window.scrollY, bottom = box.bottom + window.scrollY;
    const maxX = pageScrolls.x ? Math.max(de.scrollWidth, body ? body.scrollWidth : 0) : de.clientWidth;
    const maxY = pageScrolls.y ? Math.max(de.scrollHeight, body ? body.scrollHeight : 0) : de.clientHeight;
    if (bottom <= 0 || top >= maxY) return 'off screen';
    if (!rtl && (right <= 0 || left >= maxX)) return 'off screen';
    return null;
  };

  const deepAt = (x, y) => {
    let el = document.elementFromPoint(x, y);
    while (el && el.shadowRoot) {
      const inner = el.shadowRoot.elementFromPoint(x, y);
      if (!inner || inner === el) break;
      el = inner;
    }
    return el;
  };
  // Tried at five points of what shows in the window. Covered only when a stranger is on top at every one.
  const cover = (el, target) => {
    target.scrollIntoView({ block: 'center', inline: 'center', behavior: 'instant' });
    const r = target.getBoundingClientRect();
    const l = Math.max(r.left, 0), t = Math.max(r.top, 0);
    const w = Math.min(r.right, de.clientWidth) - l, h = Math.min(r.bottom, de.clientHeight) - t;
    if (w < 1 || h < 1) return null;
    let by = null;
    for (const [fx, fy] of [[0.5, 0.5], [0.25, 0.25], [0.75, 0.25], [0.25, 0.75], [0.75, 0.75]]) {
      const hit = deepAt(l + w * fx, t + h * fy);
      if (!hit) return null;
      // Itself, something inside it, something it sits in, or its label: not a cover.
      if (holds(el, hit) || holds(target, hit) || holds(hit, target)) return null;
      const label = hit.closest && hit.closest('label');
      if (label && label.control === el) return null;
      by = by || hit;
    }
    return by ? 'covered by ' + describe(by) : null;
  };

  // Every control gets its place read before anything is scrolled, then the ones with a path are tried.
  const found = [];
  const toTry = [];
  const place = (el) => {
    const target = aim(el);
    if (!target) return { why: 'no size' };
    const why = noPath(el, target);
    return why ? { why } : { target };
  };
  for (const el of all) {
    if (skipped(el)) continue;
    const at = place(el);
    if (!at.why) { toTry.push([el, at.target]); continue; }
    // A skip link sits off screen until it has focus. One that shows itself on focus has a path.
    let shows = false;
    try {
      el.focus({ preventScroll: true });
      shows = document.activeElement === el && !place(el).why;
      el.blur();
    } catch {}
    if (!shows) found.push({ element: describe(el), why: at.why });
  }
  // Trying a control scrolls it into view, inside any box that scrolls too: every scroller goes back where it was,
  // so what runs after (the click-through probe) sees the page as the picture does.
  const x = window.scrollX, y = window.scrollY;
  const boxes = [...document.querySelectorAll('*')].filter((n) => n.scrollLeft || n.scrollTop || n.scrollWidth > n.clientWidth || n.scrollHeight > n.clientHeight)
    .map((n) => [n, n.scrollLeft, n.scrollTop]);
  for (const [el, target] of toTry.slice(0, 400)) {
    const why = cover(el, target);
    if (why) found.push({ element: describe(el), why });
  }
  for (const [n, l, t] of boxes) { n.style.scrollBehavior = 'auto'; n.scrollLeft = l; n.scrollTop = t; n.style.scrollBehavior = ''; }
  window.scrollTo(x, y);
  const seen = new Set();
  const list = found.filter((f) => !seen.has(f.element + '|' + f.why) && seen.add(f.element + '|' + f.why));
  return { list: list.slice(0, cap), more: Math.max(0, list.length - cap) };
}

export const UNREACHABLE = `(${findUnreachable.toString()})(${DESCRIBE_SRC}, ${UNREACHABLE_CAP})`;

// One line per state, control and reason, not one per shot: it says at which widths, so a bar that only
// loses a tool on a phone reads as that.
export function reachWarnings(shots, cap = 12) {
  const groups = new Map();
  for (const s of shots.filter((x) => x.status === 'ok' && x.unreachable)) {
    for (const u of s.unreachable) {
      const key = JSON.stringify([s.state, u.element, u.why]);
      const g = groups.get(key) || { bps: new Set(), paths: [] };
      g.bps.add(s.bp);
      g.paths.push(s.path);
      groups.set(key, g);
    }
  }
  const lines = [];
  for (const [key, g] of groups) {
    const [state, element, why] = JSON.parse(key);
    lines.push(`${state}: ${element} is drawn but cannot be reached at ${[...g.bps].join(', ')}: ${why} (${g.paths.length} shots, first ${g.paths[0]}). A drawn control stays reachable by pointer and by tap (conventions.md C98).`);
  }
  if (lines.length <= cap) return lines;
  return [...lines.slice(0, cap), `${lines.length - cap} more controls that cannot be reached are in the manifest, under "unreachable" on each shot.`];
}
