// Cross-state table. The harness records every named element in each shot (elements.json), and this
// module compares the same element across states, themes and breakpoints and writes cross-state.md:
// a candidates table (differences nobody has explained yet) and a table of what each element measures.
// A candidate is a lead for the Critic, never a verdict: the SPEC may explain it (a disabled colour).
import { readFile, writeFile } from 'node:fs/promises';
import path from 'node:path';

// Page-side. Named elements only: controls, headings, labels, table headings, and leaf elements with a
// data-slot. Colours go through a canvas so oklch(), color-mix() and named colours all come back as
// sRGB bytes, "#rrggbb" or "transparent". At most 300 per shot, in document order.
export const MEASURE_ELEMENTS = `(() => {
  const SEL = 'button,a[href],input:not([type=hidden]),select,textarea,h1,h2,h3,h4,h5,h6,label,th,legend,[role],[data-slot]';
  const TAG = { button: 'button', a: 'link', select: 'combobox', textarea: 'textbox', label: 'label', th: 'columnheader', legend: 'legend' };
  const ctx = document.createElement('canvas').getContext('2d', { willReadFrequently: true });
  const seen = new Map();
  const hex = (v) => {
    if (seen.has(v)) return seen.get(v);
    ctx.clearRect(0, 0, 1, 1); ctx.fillStyle = '#000'; ctx.fillStyle = v; ctx.fillRect(0, 0, 1, 1);
    const [r, g, b, a] = ctx.getImageData(0, 0, 1, 1).data;
    const out = a < 8 ? 'transparent' : '#' + [r, g, b].map((n) => n.toString(16).padStart(2, '0')).join('');
    seen.set(v, out);
    return out;
  };
  const text = (el) => (el.textContent || '').replace(/\\s+/g, ' ').trim();
  const out = [];
  for (const el of document.querySelectorAll(SEL)) {
    if (out.length >= 300) break;
    const tag = el.tagName.toLowerCase();
    const slot = el.getAttribute('data-slot');
    // A heading keeps its level (h1, h3), so a page title and a group heading of the same name stay apart.
    let role = el.getAttribute('role') || TAG[tag] || (/^h[1-6]$/.test(tag) ? tag : null);
    if (role === 'heading') role = 'h' + (el.getAttribute('aria-level') || 2);
    if (tag === 'input') role = el.getAttribute('role') || ({ checkbox: 'checkbox', radio: 'radio', submit: 'button', button: 'button' })[el.type] || 'textbox';
    if (tag === 'th' && el.getAttribute('scope') === 'row') role = 'rowheader';
    if (!role) {
      // A data-slot with no role of its own counts only as a short leaf (a badge, a tag), never a container.
      if (el.querySelector('[data-slot]') || text(el).length > 40) continue;
      role = slot;
    }
    if (role === 'presentation' || role === 'none') continue;
    const r = el.getBoundingClientRect();
    const cs = getComputedStyle(el);
    if (r.width < 1 || r.height < 1 || cs.visibility === 'hidden' || Number(cs.opacity) === 0) continue;
    const labelled = (el.getAttribute('aria-labelledby') || '').split(/\\s+/).map((id) => document.getElementById(id)).filter(Boolean).map(text).join(' ');
    const name = (el.getAttribute('aria-label') || labelled || (el.labels && el.labels[0] ? text(el.labels[0]) : '') || el.getAttribute('alt') || text(el)).slice(0, 80);
    if (!name) continue;
    const e = {
      role, name, x: Math.round(r.left + scrollX), y: Math.round(r.top + scrollY), w: Math.round(r.width), h: Math.round(r.height),
      color: hex(cs.color), background: hex(cs.backgroundColor),
      border: parseFloat(cs.borderTopWidth) > 0 && cs.borderTopStyle !== 'none' ? hex(cs.borderTopColor) : 'none',
      type: Math.round(parseFloat(cs.fontSize) * 10) / 10 + 'px/' + cs.fontWeight + ' ' + cs.fontFamily.split(',')[0].replace(/["']/g, '').trim(),
    };
    if (slot) e.slot = slot;
    if (el.getAttribute('data-variant')) e.variant = el.getAttribute('data-variant');
    const flags = [];
    if (el.disabled || el.getAttribute('aria-disabled') === 'true') flags.push('disabled');
    if (el.checked || ['aria-checked', 'aria-pressed', 'aria-selected'].some((a) => el.getAttribute(a) === 'true')) flags.push('on');
    if (el.getAttribute('aria-busy') === 'true') flags.push('busy');
    if (flags.length) e.flags = flags.join(' ');
    out.push(e);
  }
  return out;
})()`;

const shotName = (s) => `${s.state}.${s.theme}.${s.bp}.png`;
const keyOf = (e) => `${e.role} "${e.name}"`;
const rgb = (c) => (/^#[0-9a-f]{6}$/.test(c) ? [1, 3, 5].map((i) => parseInt(c.slice(i, i + 2), 16)) : null);
// Chroma: how far a colour is from grey. Two greys that differ are a scale, two near reds are a slip.
const chroma = (c) => Math.max(...c) - Math.min(...c);
const distance = (a, b) => Math.hypot(a[0] - b[0], a[1] - b[1], a[2] - b[2]);
const TEXT_ROLES = ['label', 'rowheader', 'columnheader', 'legend'];
const isHeading = (i) => /^h[1-6]$/.test(i.role);
// A text block is as wide as its container or its table column, so only a control's size is compared.
const isControl = (i) => !isHeading(i) && !TEXT_ROLES.includes(i.role);

// Every element with its shot, grouped by role and name.
function groups(shots) {
  const by = new Map();
  for (const s of shots) {
    const count = {};
    for (const e of s.elements || []) count[keyOf(e)] = (count[keyOf(e)] || 0) + 1;
    for (const e of s.elements || []) {
      const k = keyOf(e);
      if (!by.has(k)) by.set(k, []);
      by.get(k).push({ ...e, shot: shotName(s), state: s.state, theme: s.theme, bp: s.bp, repeated: count[k] > 1 });
    }
  }
  return by;
}

// The two commonest values of one property among instances that should agree, with a shot for each.
function split(items, value) {
  const by = new Map();
  for (const it of items) by.set(value(it), [...(by.get(value(it)) || []), it]);
  if (by.size < 2) return null;
  const [a, b] = [...by.entries()].sort((p, q) => q[1].length - p[1].length);
  return { a: a[0], b: b[0], A: a[1][0], B: b[1].find((i) => i.shot !== a[1][0].shot) || b[1][0] };
}

const partition = (items, part) => {
  const by = new Map();
  for (const it of items) by.set(part(it), [...(by.get(part(it)) || []), it]);
  return [...by.values()];
};

// What should hold still, and across what. Size and type are compared within a breakpoint (themes
// included), colours within a theme (breakpoints included). Position only flags a small jump.
const RULES = [
  ['size', (i) => i.bp, (i) => `${i.w}x${i.h}`],
  ['type', (i) => i.bp, (i) => i.type],
  ['text colour', (i) => i.theme, (i) => i.color],
  ['background', (i) => i.theme, (i) => i.background],
  ['border', (i) => i.theme, (i) => i.border],
];

export function candidates(shots) {
  const out = [];
  const add = (element, property, d, note = '') => {
    const flag = [d.A, d.B].filter((i) => i.flags).map((i) => `${i.flags} in ${i.shot}`).join('; ');
    out.push({ element, property, a: d.a, b: d.b, shotA: d.A.shot, shotB: d.B.shot, note: [note, flag].filter(Boolean).join('; ') });
  };
  const by = groups(shots);
  for (const [key, items] of by) {
    for (const [property, part, value] of RULES) {
      if (property === 'size' && !isControl(items[0])) continue;
      const found = partition(items, part).map((p) => split(p, value)).filter(Boolean);
      if (found.length) add(key, property, found[0], found.length > 1 ? `also in ${found.length - 1} more theme or breakpoint` : '');
    }
    // A small jump between states at one breakpoint: same size, 1 to 8px apart. Bigger moves are layout.
    for (const p of partition(items.filter((i) => !i.repeated), (i) => `${i.theme}.${i.bp}`)) {
      const d = split(p, (i) => `${i.x},${i.y}`);
      if (!d || d.A.w !== d.B.w || d.A.h !== d.B.h) continue;
      const move = Math.max(Math.abs(d.A.x - d.B.x), Math.abs(d.A.y - d.B.y));
      if (move <= 8) { add(key, 'position', d, `moved ${move}px`); break; }
    }
  }
  const all = [...by.values()].flat();
  // Two controls of one role whose fills are close but not the same (two reds): compared across elements,
  // because the two are rarely named alike (a row's Retire and a dialog's Retire camera body).
  for (const p of partition(all.filter((i) => i.role === 'button' && !/disabled/.test(i.flags || '')), (i) => i.theme)) {
    // The first element seen with each fill stands for it, so each colour is cited in the state that introduces it.
    const fills = [...new Map(p.filter((i) => rgb(i.background) && chroma(rgb(i.background)) >= 60).reverse().map((i) => [i.background, i])).values()].reverse();
    for (let i = 0; i < fills.length; i++) for (let j = i + 1; j < fills.length; j++) {
      const [A, B] = [fills[i], fills[j]];
      if (distance(rgb(A.background), rgb(B.background)) > 70 || keyOf(A) === keyOf(B)) continue;
      add(`${keyOf(A)} and ${keyOf(B)}`, 'near fills', { a: A.background, b: B.background, A, B }, 'two close colours on one kind of control');
    }
  }
  // Hierarchy inside one shot: a heading set in the same size and weight as the labels under it.
  const flat = new Set();
  for (const p of partition(all, (i) => i.shot)) {
    for (const h of p.filter(isHeading)) {
      const twin = p.find((i) => TEXT_ROLES.includes(i.role) && i.type === h.type);
      if (!twin || flat.has(keyOf(h))) continue;
      flat.add(keyOf(h));
      add(`${keyOf(h)} and ${keyOf(twin)}`, 'flat type', { a: h.type, b: twin.type, A: h, B: twin }, 'a heading in the same size and weight as a label');
    }
  }
  return out;
}

const cell = (v) => String(v).replace(/\|/g, '\\|');

export function crossStateMarkdown(slug, shots) {
  const found = candidates(shots);
  const by = groups(shots);
  const lines = [`# Cross-state table: ${slug}`, '',
    `${by.size} named elements across ${shots.length} shots. ${found.length} candidates. A candidate is a difference to explain, not a finding: the SPEC may list it.`, '',
    '## Candidates', ''];
  if (!found.length) lines.push('None.');
  else {
    lines.push('| # | Element | Property | A | B | Shot A | Shot B | Note |', '|---|---|---|---|---|---|---|---|');
    found.forEach((c, i) => lines.push(`| ${i + 1} | ${[c.element, c.property, c.a, c.b, c.shotA, c.shotB, c.note || 'none'].map(cell).join(' | ')} |`));
  }
  // One row per element and distinct look, so an element that never changes is one row.
  lines.push('', '## Elements', '', '| Element | Size | Position | Text | Background | Border | Type | Shots |', '|---|---|---|---|---|---|---|---|');
  for (const [key, items] of by) {
    for (const p of partition(items, (i) => [i.w, i.h, i.color, i.background, i.border, i.type].join(' '))) {
      const i = p[0];
      lines.push(`| ${[key + (i.flags ? ` (${i.flags})` : ''), `${i.w}x${i.h}`, `${i.x},${i.y}`, i.color, i.background, i.border, i.type,
        i.shot + (p.length > 1 ? ` +${p.length - 1}` : '')].map(cell).join(' | ')} |`);
    }
  }
  return lines.join('\n') + '\n';
}

// Writes elements.json (what was measured) and cross-state.md (the table) beside the manifest.
export async function writeCrossState(dir, slug, shots) {
  await writeFile(path.join(dir, 'elements.json'), JSON.stringify({ slug, shots }, null, 2) + '\n');
  const file = path.join(dir, 'cross-state.md');
  await writeFile(file, crossStateMarkdown(slug, shots));
  return file;
}

// Rebuilds cross-state.md from an elements.json already on disk.
export async function rebuildCrossState(elementsFile) {
  const { slug, shots } = JSON.parse(await readFile(elementsFile, 'utf8'));
  return writeCrossState(path.dirname(elementsFile), slug, shots);
}
