// Spacing you can audit (N6): two checks against the host's own spacing scale, read from its
// docs/atelier-host.md through --host. Never a scale of Atelier's: with no host file, neither runs.
//
// For one shot, in the state the PNG shows:
//   - "off scale": a visible element's padding, its top or bottom margin, or a flex or grid gap is a value
//     the scale doesn't have (within half a pixel). Left and right margins are left out, since an auto
//     margin that centres a box computes to any width.
//   - "proximity": inside a container whose children sit in a row or a column, a child that is itself a
//     group (two visible children or more) holds more space inside it than the space between it and the
//     sibling beside it: its padding or the gap between its own children is wider than that outside gap.
//     Things that belong together sit closer than things that don't. Siblings that touch (no gap at all,
//     a joined list) are left alone.
//
// The host's design system parts are left out when the host file names their class prefix (Spacing scale,
// "- Parts prefix: cds--"): an element carrying a class that starts with it is the package's own part, and
// its padding, margins and gaps are the package's, not the build's. Off scale skips such an element; proximity
// skips such a group. A part's spacing is fixed upstream, so a warning on it is noise nobody can act on
// (Canon, v2.8.0: every spacing warning came from Carbon's own parts). The host's own elements around them
// are still checked. The count left out is in the result, so a quiet page says how quiet it was made.
//
// Both are WARNINGS, like the reach check: they name the element and never fail a render. The warning
// gate makes each one answered in the assumptions log, with its cause, or an owner and a date.
// What it cannot see: whether the gaps group things the way the content does (the squint test stays with
// the Critic and the owner), space made by an empty element or a line height, and anything in an iframe.
import { DESCRIBE_SRC } from './describe.mjs';

export const SPACING_CAP = 20;

// Runs in the page. Kept as a real function so it reads as code; its source is sent with evaluate().
function measureSpacing(describe, scale, unit, cap, prefix) {
  const root = parseFloat(getComputedStyle(document.documentElement).fontSize) || 16;
  const steps = scale.map((v) => (unit === 'rem' ? v * root : v));
  const onScale = (v) => steps.some((s) => Math.abs(Math.abs(v) - s) <= 0.5);
  const px = (v) => Math.round(v * 100) / 100;
  const shown = (el) => {
    if (el.checkVisibility && !el.checkVisibility({ checkVisibilityCSS: true, visibilityProperty: true })) return false;
    const r = el.getBoundingClientRect();
    return r.width >= 1 && r.height >= 1;
  };
  const kids = (el) => [...el.children].filter((k) => !['SCRIPT', 'STYLE', 'TEMPLATE', 'BR'].includes(k.tagName) && shown(k)
    && !['absolute', 'fixed'].includes(getComputedStyle(k).position));
  const part = (el) => !!prefix && [...el.classList].some((c) => c.startsWith(prefix));
  let leftOut = 0;
  const all = [...document.body.querySelectorAll('*')].filter((el) => !['SCRIPT', 'STYLE', 'TEMPLATE', 'svg'].includes(el.tagName)
    && !el.closest('svg') && shown(el));

  const offScale = [];
  for (const el of all) {
    if (part(el)) { leftOut += 1; continue; }
    const cs = getComputedStyle(el);
    const props = ['padding-top', 'padding-right', 'padding-bottom', 'padding-left', 'margin-top', 'margin-bottom'];
    if (/flex|grid/.test(cs.display)) props.push('row-gap', 'column-gap');
    for (const p of props) {
      const v = parseFloat(cs.getPropertyValue(p));
      if (!Number.isFinite(v) || v === 0 || onScale(v)) continue;
      offScale.push({ element: describe(el), property: p, value: px(v) });
    }
  }

  // The space between two siblings, and the axis they sit on, from their boxes. null when they overlap.
  const between = (a, b) => {
    const ra = a.getBoundingClientRect(), rb = b.getBoundingClientRect();
    if (rb.top >= ra.bottom - 0.5) return { axis: 'y', gap: rb.top - ra.bottom };
    if (rb.left >= ra.right - 0.5) return { axis: 'x', gap: rb.left - ra.right };
    if (ra.left >= rb.right - 0.5) return { axis: 'x', gap: ra.left - rb.right };
    return null;
  };
  // The widest space inside a group along one axis: its padding on that axis, or a gap between its children.
  const inside = (el, axis) => {
    const cs = getComputedStyle(el);
    let best = { what: 'padding', value: axis === 'y'
      ? Math.max(parseFloat(cs.paddingTop), parseFloat(cs.paddingBottom))
      : Math.max(parseFloat(cs.paddingLeft), parseFloat(cs.paddingRight)) };
    const ks = kids(el);
    for (let i = 1; i < ks.length; i++) {
      const g = between(ks[i - 1], ks[i]);
      if (g && g.gap > best.value) best = { what: 'gap', value: g.gap };
    }
    return best;
  };
  const proximity = [];
  for (const parent of [document.body, ...all]) {
    const ks = kids(parent);
    for (let i = 1; i < ks.length; i++) {
      const out = between(ks[i - 1], ks[i]);
      if (!out || out.gap < 0.5) continue;
      for (const child of [ks[i - 1], ks[i]]) {
        if (kids(child).length < 2) continue;
        if (part(child)) { leftOut += 1; continue; }
        const inn = inside(child, out.axis);
        if (inn.value > out.gap + 0.5) {
          proximity.push({ element: describe(child), container: describe(parent), inside: px(inn.value), what: inn.what, outside: px(out.gap) });
        }
      }
    }
  }
  const dedupe = (list, key) => { const seen = new Set(); return list.filter((x) => !seen.has(key(x)) && seen.add(key(x))); };
  const off = dedupe(offScale, (x) => `${x.element}|${x.property}|${x.value}`);
  const near = dedupe(proximity, (x) => `${x.element}|${x.what}|${x.inside}|${x.outside}`);
  return { offScale: off.slice(0, cap), offScaleMore: Math.max(0, off.length - cap),
    proximity: near.slice(0, cap), proximityMore: Math.max(0, near.length - cap), partsLeftOut: leftOut };
}

export const spacingScript = (spacing) =>
  `(${measureSpacing.toString()})(${DESCRIBE_SRC}, ${JSON.stringify(spacing.scale)}, ${JSON.stringify(spacing.unit)}, ${SPACING_CAP}, ${JSON.stringify(spacing.partsPrefix || null)})`;

// One line per state and finding, with the widths it shows at, not one per shot.
export function spacingWarnings(shots, spacing, cap = 12) {
  if (!spacing) return [];
  const groups = new Map();
  const add = (key, s) => {
    const g = groups.get(key) || { bps: new Set(), paths: [] };
    g.bps.add(s.bp);
    g.paths.push(s.path);
    groups.set(key, g);
  };
  for (const s of shots.filter((x) => x.status === 'ok' && x.spacing)) {
    for (const o of s.spacing.offScale) add(JSON.stringify(['off', s.state, o.element, o.property, o.value]), s);
    for (const p of s.spacing.proximity) add(JSON.stringify(['near', s.state, p.element, p.what, p.inside, p.outside]), s);
  }
  const scale = `${spacing.scale.join(', ')} ${spacing.unit}`;
  const lines = [];
  for (const [key, g] of groups) {
    const [kind, state, element, a, b, c] = JSON.parse(key);
    const where = `at ${[...g.bps].join(', ')} (${g.paths.length} shots, first ${g.paths[0]})`;
    lines.push(kind === 'off'
      ? `${state}: ${element} has ${a} ${b}px, off the host's spacing scale (${scale}) ${where}. Use a step of the scale, or say why in the SPEC.`
      : `${state}: ${element} holds ${b}px of ${a} inside it, wider than the ${c}px between it and its neighbour ${where}. Things that belong together sit closer than things that don't.`);
  }
  if (lines.length <= cap) return lines;
  return [...lines.slice(0, cap), `${lines.length - cap} more spacing findings are in the manifest, under "spacing" on each shot.`];
}
