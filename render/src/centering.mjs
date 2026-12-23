// The room beside each main part (C106, the upright iPad mini). Two portfolio faults had nothing overflowing,
// so no check spoke: a button parked at 63% of the page, and text two columns nearer the left than the right.
//
// It runs on windows narrower than 900px only. Above that, off center is a composition the direction may choose.
// For one shot, in the state the PNG shows, it walks down from <body> and names a part that stands alone in its
// row and is neither centered nor lined up with an edge:
//   - in the flow: its left and right room, inside its parent's content box, differ by 16px or more, and it
//     sits more than 16px from both sides. A part at an edge is lined up on purpose, so it is left alone, and so
//     is text beside an icon (Canon's yellow notices gave both false alarms).
//   - positioned (absolute or fixed): only a control, or a filled or outlined shape that holds an icon or words,
//     with no words or control beside it, measured against the window, and not when it is parked in a corner
//     (within a tenth of the window from either side). aria-hidden doesn't excuse it: the eye still sees it, and
//     the portfolio's button was a plain <div> kept from screen readers.
// A named part is not looked into, and parts with the same room share a line, so one wrong column is one line.
//
// It is a WARNING, like the spacing and reach checks: it names the part and never fails a render.
// What it cannot see: text set off center inside a box that is itself centered, a drawing on a canvas, anything
// in an iframe, parts inside a container narrower than half the window, and whether the owner wanted it so.
import { DESCRIBE_SRC } from './describe.mjs';

export const NARROW = 900;
export const OFF_CENTER_CAP = 12;

// Runs in the page. Kept as a real function so it reads as code; its source is sent with evaluate().
function measureRoom(describe, cap) {
  const INSET = 16; // a part this near a side is lined up with it, with a little padding (U67)
  const W = document.documentElement.clientWidth;
  const CONTROL = 'a[href],button,input:not([type="hidden"]),select,textarea,summary,[role="button"],[role="link"]';
  const SKIP = ['SCRIPT', 'STYLE', 'TEMPLATE', 'BR', 'IFRAME'];
  const shown = (el) => {
    if (SKIP.includes(el.tagName) || el.closest('svg')) return false;
    if (el.checkVisibility && !el.checkVisibility({ opacityProperty: true, visibilityProperty: true })) return false;
    const r = el.getBoundingClientRect();
    // Text kept for screen readers is a 1px box.
    return r.width > 2 && r.height > 2;
  };
  // An icon drawn beside a part is in its row too (U67): text after a warning sign isn't alone.
  const icon = (el) => el.tagName.toLowerCase() === 'svg' && el.getBoundingClientRect().width > 2;
  const positioned = (el) => ['absolute', 'fixed'].includes(getComputedStyle(el).position);
  const sameRow = (a, b) => {
    const ra = a.getBoundingClientRect(), rb = b.getBoundingClientRect();
    return ra.top < rb.bottom - 1 && rb.top < ra.bottom - 1;
  };
  const found = [];
  const note = (el, left, right) => found.push({ element: describe(el), left: Math.round(left), right: Math.round(right) });

  const walk = (parent) => {
    // Words beside an element are its row: a unit after a number is part of a line of text.
    if ([...parent.childNodes].some((n) => n.nodeType === 3 && n.data.trim())) return;
    const box = parent.getBoundingClientRect();
    const cs = getComputedStyle(parent);
    const from = box.left + parseFloat(cs.borderLeftWidth) + parseFloat(cs.paddingLeft);
    const to = box.right - parseFloat(cs.borderRightWidth) - parseFloat(cs.paddingRight);
    if (to - from < W / 2) return;
    const flat = (el) => [...el.children].flatMap((k) => (getComputedStyle(k).display === 'contents' ? flat(k) : [k]));
    const kids = flat(parent).filter((k) => shown(k) && !positioned(k) && !k.closest('[aria-hidden="true"]'));
    const icons = [...parent.children].filter((k) => icon(k) && !positioned(k));
    for (const el of kids) {
      const r = el.getBoundingClientRect();
      const left = r.left - from, right = to - r.right;
      const alone = getComputedStyle(el).display !== 'inline' && ![...kids, ...icons].some((k) => k !== el && sameRow(k, el));
      if (alone && left > INSET && right > INSET && Math.abs(left - right) >= 16) note(el, left, right);
      else walk(el);
    }
  };
  walk(document.body);

  const all = [...document.body.querySelectorAll('*')].filter(shown);
  const hasWords = (el) => [...el.childNodes].some((n) => n.nodeType === 3 && n.data.trim());
  const painted = (el) => {
    const cs = getComputedStyle(el);
    return !/^(transparent|rgba\(0, 0, 0, 0\))$/.test(cs.backgroundColor) || parseFloat(cs.borderTopWidth) > 0;
  };
  const mark = (el) => el.matches(CONTROL) || (painted(el) && (el.innerText.trim() || el.querySelector('svg, img')));
  const beside = all.filter((el) => el.matches(CONTROL) || hasWords(el));
  for (const el of all) {
    const r = el.getBoundingClientRect();
    if (r.width > W / 2 || !positioned(el) || !mark(el)) continue;
    const left = r.left, right = W - r.right;
    if (Math.min(left, right) <= W / 10 || Math.abs(left - right) < 16) continue;
    if (!beside.some((k) => !el.contains(k) && !k.contains(el) && sameRow(k, el))) note(el, left, right);
  }
  return { list: found.slice(0, cap), more: Math.max(0, found.length - cap) };
}

export const OFF_CENTER = `(${measureRoom.toString()})(${DESCRIBE_SRC}, ${OFF_CENTER_CAP})`;

// One line per state and pair of rooms, with the parts that have it and the widths it shows at.
export function centeringWarnings(shots) {
  const groups = new Map();
  for (const s of shots.filter((x) => x.status === 'ok' && x.offCenter)) {
    for (const o of s.offCenter) {
      const key = JSON.stringify([s.state, s.bp, o.left, o.right]);
      const g = groups.get(key) || { ...o, state: s.state, bp: s.bp, parts: new Set(), paths: new Set() };
      g.parts.add(o.element);
      g.paths.add(s.path);
      groups.set(key, g);
    }
  }
  return [...groups.values()].map((g) => {
    const parts = [...g.parts];
    const named = parts.slice(0, 4).join(', ') + (parts.length > 4 ? ` and ${parts.length - 4} more` : '');
    return `${g.state}: ${named} ${parts.length > 1 ? 'are' : 'is'} off center at ${g.bp}, with ${g.left}px of room on the left and ${g.right}px on the right (${g.paths.size} shots, first ${[...g.paths][0]}). Center it or line it up with an edge on a window this narrow, unless the owner chose it (conventions.md C106).`;
  });
}
