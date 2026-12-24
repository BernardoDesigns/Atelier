// Does this page change on a window wider than the widest shot? (F134)
//
// The shots stop at lg, 1280px unless the host file says otherwise. A part that only shows from 1312px was in none
// of them, so nobody looked at it. Two ways a page says it changes further out: a media query in its CSS that
// shows, hides or rearranges something on this page, and a matchMedia() its code asks for. A state that says so gets
// one more shot per theme, `wide`. It can't see a change made from a measured width (a ResizeObserver, a container
// query), and it leaves out plain sizes on purpose (width, padding, gaps, type): most pages grow a little.
export const WIDE = { bp: 'wide', least: 1440, most: 1920 };

// Before the page's own scripts: note every query the code asks matchMedia for.
export const NOTE_QUERIES = `(() => {
  const real = window.matchMedia;
  if (!real || window.__atelierQueries) return;
  const asked = window.__atelierQueries = new Set();
  window.matchMedia = function (query) { asked.add(String(query)); return real.call(window, query); };
})();`;

// The widths past `from` where this page changes, up to `most`: the first pixel that looks different.
export const wideScript = (from, most = WIDE.most) => `(() => {
  const found = new Set();
  const px = (n, unit) => n * (unit === 'px' ? 1 : 16);
  const at = (n, unit) => Math.ceil(px(n, unit));
  const after = (n, unit) => Math.floor(px(n, unit)) + 1;
  const past = (text) => {
    const widths = [];
    const each = (re, take) => { for (const m of text.matchAll(re)) widths.push(take(m)); };
    each(/min-width\\s*:\\s*([\\d.]+)(px|rem|em)/g, (m) => at(m[1], m[2]));
    each(/max-width\\s*:\\s*([\\d.]+)(px|rem|em)/g, (m) => after(m[1], m[2]));
    // width >= X and width < X turn at X; width > X and width <= X turn just after it. X <= width reads the other way.
    each(/width\\s*(>=|<=|>|<)\\s*([\\d.]+)(px|rem|em)/g, (m) => (m[1] === '>=' || m[1] === '<' ? at : after)(m[2], m[3]));
    each(/([\\d.]+)(px|rem|em)\\s*(>=|<=|>|<)\\s*width/g, (m) => (m[3] === '<=' || m[3] === '>' ? at : after)(m[1], m[2]));
    return widths.filter((w) => w > ${from} && w <= ${most});
  };
  // Room alone (padding, margins, gaps, type size) is no reason for a shot: a library's grid adds some on every page.
  const arranges = (style) => [...style].some((name) =>
    /^(display|visibility|opacity|position|float|content|flex-direction|flex-wrap|grid-.*|column-count|top|right|bottom|left|inset.*|transform|translate|order)$/.test(name));
  const onPage = (selector) => {
    try { return !!document.querySelector(selector.replace(/::[\\w-]+(\\([^)]*\\))?/g, '')); } catch { return false; }
  };
  // A nested rule's selector, with its parent's put in.
  const full = (rule, parent) => {
    if (!rule.selectorText) return parent;
    if (!parent) return rule.selectorText;
    return rule.selectorText.includes('&') ? rule.selectorText.replaceAll('&', ':is(' + parent + ')') : ':is(' + parent + ') ' + rule.selectorText;
  };
  const inside = (rule) => rule.styleSheet ? rulesOf(rule.styleSheet) : rule.cssRules || [];
  const rulesOf = (sheet) => { try { return sheet.cssRules; } catch { return []; } };
  const touches = (rules, parent) => [...rules].some((r) => {
    const selector = full(r, parent);
    return (r.style && selector && arranges(r.style) && onPage(selector)) || touches(inside(r), selector);
  });
  const walk = (rules, parent) => {
    for (const r of rules) {
      const selector = full(r, parent);
      const widths = r.media ? past(r.media.mediaText) : [];
      if (widths.length && touches(inside(r), selector)) widths.forEach((w) => found.add(w));
      walk(inside(r), selector);
    }
  };
  for (const sheet of [...document.styleSheets, ...document.adoptedStyleSheets]) {
    const widths = past(sheet.media.mediaText);
    if (widths.length && touches(rulesOf(sheet), '')) widths.forEach((w) => found.add(w));
    walk(rulesOf(sheet), '');
  }
  for (const query of window.__atelierQueries || []) past(query).forEach((w) => found.add(w));
  return [...found].sort((a, b) => a - b);
})()`;
