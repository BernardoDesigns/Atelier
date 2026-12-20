// The click-through half of the reach check (conventions.md C98, C99, C100; U47). The still half (reach.mjs) caught
// none of four real portfolio bugs on the December 19 replay: three only show after a click. For one shot this
// names "dead" controls (a pointer click changes nothing at all), "lost" removals (a covered control offers
// Delete when pressed from the keyboard, and a pointer clicking where it is drawn gets none) and "strips" (a
// strip with its scrollbar turned off hides controls, and nothing drawn beside it moves it).
// Safe on a real app: while it clicks, writes (anything but GET and HEAD), page loads and new windows are stopped
// and counted as signs of life; storage is put back and the page loaded again after any click that changed
// something. A warning, never a failure. Limits are in render/README.md under `probe`.
import { DESCRIBE_SRC } from './describe.mjs';

export const DEAD_CAP = 40;
export const LOST_CAP = 10;
const SETTLE_MS = 300;
const WATCH_MS = 500;
export const REMOVES = /^(delete|remove|trash|discard)\b/i;

// In every frame: the controls a person can click, tagged with an index so the probe can find them again.
// Links that go somewhere are left out: following one is a sign of life by itself.
const TAG = `((describe, startAt) => {
  // Things a person clicks to act. A field, a list box or a slider is used by typing, picking or dragging, and a
  // click in the middle of a slider that already sits there changes nothing, so they are left to the still check.
  const SEL = 'button,input[type="button"],input[type="submit"],input[type="checkbox"],input[type="radio"],summary,a:not([href]),'
    + '[role="button"],[role="link"],[role="tab"],[role="menuitem"],[role="checkbox"],[role="switch"],[role="radio"],[role="option"]';
  const up = (n) => n.parentElement || (n.getRootNode() instanceof ShadowRoot ? n.getRootNode().host : null);
  const skip = (el) => {
    if (el.disabled || el.getAttribute('aria-disabled') === 'true') return true;
    if (el.checkVisibility && !el.checkVisibility({ checkVisibilityCSS: true, visibilityProperty: true })) return true;
    if (getComputedStyle(el).pointerEvents === 'none') return true;
    for (let n = el; n; n = up(n)) if (n.matches('[inert],[aria-hidden="true"],fieldset[disabled]')) return true;
    const r = el.getBoundingClientRect();
    return r.width < 1 || r.height < 1;
  };
  const name = (el) => (el.getAttribute('aria-label') || (el.labels && el.labels[0] && el.labels[0].textContent) || el.textContent || el.value || '').trim().replace(/\\s+/g, ' ').slice(0, 60);
  const out = [];
  let i = startAt;
  for (const el of document.querySelectorAll(SEL)) {
    if (skip(el)) continue;
    el.setAttribute('data-atelier-probe', String(i));
    out.push({ i: i++, element: describe(el), name: name(el), icon: !(el.textContent || '').trim() });
  }
  return out;
})`;

// What a person sees offered: the names of the drawn controls, links included, across the frame.
const OFFERED = `(() => [...document.querySelectorAll('a[href],button,[role="button"],[role="menuitem"]')]
  .filter((el) => el.checkVisibility && el.checkVisibility() && el.getBoundingClientRect().width >= 1 && !el.disabled)
  .map((el) => (el.getAttribute('aria-label') || el.textContent || '').trim().replace(/\\s+/g, ' ').slice(0, 60))
  .filter(Boolean))()`;

// The page's frame, for the twin check: controls outside <main> (site bar, header, footer, a nav outside main).
export const FRAME_CONTROLS = `(() => [...document.querySelectorAll('a[href],button,[role="button"],[role="link"]')]
  .filter((el) => !el.closest('main,[role="main"],dialog') && el.closest('header,footer,nav,[role="banner"],[role="contentinfo"],[role="navigation"]'))
  .filter((el) => el.checkVisibility && el.checkVisibility() && el.getBoundingClientRect().width >= 1)
  .map((el) => (el.getAttribute('aria-label') || el.textContent || '').trim().replace(/\\s+/g, ' ').slice(0, 60))
  .filter(Boolean))()`;

// Any change in one frame: DOM, focus moving away, scroll, a Storybook action.
const WATCH = `(() => {
  const w = (window.__atelierWatch = { changes: 0, actions: 0, focus: document.activeElement, scroll: [] });
  w.observer = new MutationObserver((list) => { w.changes += list.length; });
  w.observer.observe(document, { subtree: true, childList: true, attributes: true, characterData: true });
  const scrollers = [document.scrollingElement, ...document.querySelectorAll('*')].filter((el) => el && (el.scrollWidth > el.clientWidth || el.scrollHeight > el.clientHeight));
  w.scroll = scrollers.slice(0, 200).map((el) => [el, el.scrollLeft, el.scrollTop]);
  const ch = window.__STORYBOOK_ADDONS_CHANNEL__;
  if (ch && ch.on && !window.__atelierActionHook) {
    window.__atelierActionHook = true;
    ch.on('storybook/actions/action-event', () => { if (window.__atelierWatch) window.__atelierWatch.actions++; });
  }
  window.open = () => { w.changes++; return null; };
})()`;
const READ_WATCH = (clicked) => {
  const w = window.__atelierWatch;
  if (!w) return 0;
  w.observer.disconnect();
  let n = w.changes + w.actions;
  const now = document.activeElement;
  if (now !== w.focus && now !== document.body && !(clicked && clicked.contains(now))) n++;
  for (const [el, x, y] of w.scroll) if (el.scrollLeft !== x || el.scrollTop !== y) n++;
  window.__atelierWatch = null;
  return n;
};

// Strips with their scrollbar turned off and controls past their edge, plus icon-only controls beside them (a chevron).
const STRIPS = `((describe) => {
  const SEL = 'a[href],button,input,select,textarea,[role="button"],[role="link"],[role="tab"],[role="menuitem"]';
  const hiddenBar = (el) => {
    if (getComputedStyle(el).scrollbarWidth === 'none') return true;
    for (const sheet of document.styleSheets) {
      let rules;
      try { rules = sheet.cssRules; } catch { continue; }
      for (const r of rules || []) {
        const sel = r.selectorText || '';
        if (!sel.includes('::-webkit-scrollbar')) continue;
        const base = sel.split(',').map((s) => s.trim()).filter((s) => s.endsWith('::-webkit-scrollbar')).map((s) => s.replace('::-webkit-scrollbar', ''));
        const st = r.style;
        if ((st.display === 'none' || st.width === '0px' || st.height === '0px') && base.some((b) => { try { return el.matches(b || '*'); } catch { return false; } })) return true;
      }
    }
    return false;
  };
  const out = [];
  let n = 0;
  for (const s of document.querySelectorAll('*')) {
    const cs = getComputedStyle(s);
    if (!/auto|scroll/.test(cs.overflowX) || s.scrollWidth <= s.clientWidth + 1 || !hiddenBar(s)) continue;
    const box = s.getBoundingClientRect();
    const past = [...s.querySelectorAll(SEL)].filter((c) => c.checkVisibility() && c.getBoundingClientRect().width >= 1)
      .filter((c) => { const r = c.getBoundingClientRect(); return r.right > box.right + 1 || r.left < box.left - 1; });
    if (!past.length) continue;
    const id = 's' + n++;
    s.setAttribute('data-atelier-strip', id);
    let host = s.parentElement, near = [];
    for (let k = 0; k < 3 && host && !near.length; k++, host = host.parentElement) {
      near = [...host.querySelectorAll(SEL)].filter((c) => !s.contains(c) && c.checkVisibility() && !(c.textContent || '').trim() && !(c.type === 'submit' && c.form));
    }
    near.forEach((c, j) => c.setAttribute('data-atelier-near', id + '-' + j));
    const label = (c) => { const t = (c.getAttribute('aria-label') || c.textContent || '').trim().replace(/\\s+/g, ' ').slice(0, 60); return describe(c) + (t ? ' "' + t + '"' : ''); };
    out.push({ id, strip: describe(s), past: past.map(label), near: near.length });
  }
  return out;
})`;

const elementAt = (el) => {
  const r = el.getBoundingClientRect();
  const hit = document.elementFromPoint(r.left + r.width / 2, r.top + r.height / 2);
  return { hits: !!hit && (hit === el || el.contains(hit)) };
};

async function guard(page) {
  const seen = { n: 0 };
  const onRoute = (route) => {
    const req = route.request();
    if (!['GET', 'HEAD'].includes(req.method()) || req.isNavigationRequest()) { seen.n++; return route.abort(); }
    return route.fallback();
  };
  const onDialog = (d) => { seen.n++; d.dismiss().catch(() => {}); };
  const onPopup = (p) => { seen.n++; p.close().catch(() => {}); };
  await page.route('**/*', onRoute);
  page.on('dialog', onDialog);
  page.on('popup', onPopup);
  return {
    seen,
    undo: async () => { await page.unroute('**/*', onRoute).catch(() => {}); page.off('dialog', onDialog); page.off('popup', onPopup); },
  };
}

const frames = (page) => page.frames().filter((f) => !f.isDetached());
async function each(page, script) {
  const out = [];
  for (const f of frames(page)) out.push(await f.evaluate(script).catch(() => null));
  return out;
}
async function offered(page) {
  return new Set((await each(page, OFFERED)).flat().filter(Boolean));
}
async function storage(page) {
  return each(page, `(() => { try { return [JSON.stringify(localStorage), JSON.stringify(sessionStorage)]; } catch { return null; } })()`);
}
async function restoreStorage(page, saved) {
  const fs = frames(page);
  for (let k = 0; k < fs.length && k < saved.length; k++) {
    if (!saved[k]) continue;
    await fs[k].evaluate(([l, s]) => {
      try {
        localStorage.clear(); Object.entries(JSON.parse(l)).forEach(([a, b]) => localStorage.setItem(a, b));
        sessionStorage.clear(); Object.entries(JSON.parse(s)).forEach(([a, b]) => sessionStorage.setItem(a, b));
      } catch {}
    }, saved[k]).catch(() => {});
  }
}

// Tags every frame's controls. Returns [{ fi, i, element, name, icon }]: fi is the frame's place in page.frames(),
// which stays the same when the page is loaded again, where the frame objects do not.
async function tag(page) {
  const list = [];
  let start = 0;
  for (const [fi, f] of frames(page).entries()) {
    const got = await f.evaluate(`${TAG}(${DESCRIBE_SRC}, ${start})`).catch(() => []);
    for (const c of got) list.push({ fi, ...c });
    start += got.length;
  }
  return list;
}
const frameAt = (page, fi) => frames(page)[fi];
const handle = (page, c) => (frameAt(page, c.fi) ? frameAt(page, c.fi).$(`[data-atelier-probe="${c.i}"]`).catch(() => null) : null);

// A pointer click: rest on it first so hover effects settle, then press and release without moving. Returns the
// signs of life that followed, or null when the pointer cannot land on it (the still check's business).
async function pointerClick(page, c, seen) {
  const el = await handle(page, c);
  if (!el) return null;
  await el.scrollIntoViewIfNeeded().catch(() => {});
  const at = await el.evaluate(elementAt).catch(() => null);
  if (!at || !at.hits) return null;
  const box = await el.boundingBox();
  if (!box) return null;
  await page.mouse.move(box.x + box.width / 2, box.y + box.height / 2);
  await page.waitForTimeout(SETTLE_MS);
  await each(page, WATCH);
  const before = seen.n;
  await page.mouse.down();
  await page.mouse.up();
  await page.waitForTimeout(WATCH_MS);
  let n = seen.n - before;
  for (const [fi, f] of frames(page).entries()) {
    const clicked = fi === c.fi ? await handle(page, c) : null;
    n += await f.evaluate(READ_WATCH, clicked).catch(() => 0);
  }
  return n;
}

// One shot's probe. `reload` brings the page back to the state the PNG shows (load, setup, settle).
export async function probeShot(page, { reload, deep = true } = {}) {
  const found = { dead: [], lost: [], strips: [] };
  const { seen, undo } = await guard(page);
  const saved = await storage(page);
  let dirty = false;
  const guardNow = { seen, undo };
  const fresh = async () => {
    if (!dirty) return false;
    await guardNow.undo();
    await restoreStorage(page, saved);
    await reload();
    Object.assign(guardNow, await guard(page));
    dirty = false;
    return true;
  };
  try {
    // Strips: a chevron that moves the strip is a way; with none, every control past the edge is named.
    for (const frame of frames(page)) {
      const strips = (await frame.evaluate(`${STRIPS}(${DESCRIBE_SRC})`).catch(() => null)) || [];
      for (const s of strips) {
        let moves = false;
        for (let j = 0; j < s.near && !moves; j++) {
          const near = await frame.$(`[data-atelier-near="${s.id}-${j}"]`);
          const strip = await frame.$(`[data-atelier-strip="${s.id}"]`);
          if (!near || !strip) continue;
          const x0 = await strip.evaluate((el) => el.scrollLeft);
          await near.evaluate((el) => el.click());
          await page.waitForTimeout(WATCH_MS);
          const x1 = await strip.evaluate((el) => el.scrollLeft).catch(() => x0);
          if (x1 !== x0) { moves = true; await strip.evaluate((el, x) => { el.style.scrollBehavior = 'auto'; el.scrollLeft = x; el.style.scrollBehavior = ''; }, x0).catch(() => {}); }
        }
        if (!moves) for (const el of s.past) found.strips.push({ element: el, why: `past the edge of ${s.strip}: its scrollbar is turned off and nothing drawn beside it moves it` });
      }
    }
    if (!deep) return found;

    const findCovered = async () => {
      const out = [];
      for (const [fi, frame] of frames(page).entries()) {
        const got = await frame.evaluate(`(${coveredInFrame.toString()})()`).catch(() => []);
        for (const sel of got) out.push({ fi, sel });
      }
      return out;
    };
    const covered = (await findCovered()).slice(0, LOST_CAP);
    const base = await offered(page);
    const coveredHandle = async (c) => {
      if (await fresh()) await findCovered();
      const frame = frameAt(page, c.fi);
      return frame ? frame.$(c.sel).catch(() => null) : null;
    };
    for (const c of covered) {
      const el = await coveredHandle(c);
      if (!el) continue;
      const label = await el.evaluate((n) => (n.getAttribute('aria-label') || n.textContent || '').trim().slice(0, 60)).catch(() => '');
      const desc = await el.evaluate((n, src) => (0, eval)(src)(n), DESCRIBE_SRC).catch(() => c.sel);
      await el.evaluate((n) => n.click());
      dirty = true;
      await page.waitForTimeout(WATCH_MS);
      const byKey = [...(await offered(page))].filter((n) => !base.has(n) && REMOVES.test(n));
      if (!byKey.length) continue;
      const again = await coveredHandle(c);
      if (!again) continue;
      await again.scrollIntoViewIfNeeded().catch(() => {});
      const box = await again.boundingBox();
      if (!box) continue;
      await page.mouse.click(box.x + box.width / 2, box.y + box.height / 2);
      dirty = true;
      await page.waitForTimeout(WATCH_MS);
      const byPointer = await offered(page);
      const gone = byKey.filter((n) => !byPointer.has(n));
      if (gone.length) found.lost.push({ element: desc + (label ? ` "${label}"` : ''), why: `a pointer loses ${gone.join(', ')}: pressed from the keyboard it offers that, clicked where it is drawn it lands on what sits on top, which does not` });
    }

    await fresh();
    let list = await tag(page);
    const seenKey = new Set();
    list = list.filter((c) => { const k = c.element + '|' + c.name; return !seenKey.has(k) && seenKey.add(k); }).slice(0, DEAD_CAP);
    for (const c of list) {
      if (await fresh()) await tag(page);
      const n = await pointerClick(page, c, guardNow.seen);
      if (process.env.ATELIER_PROBE_DEBUG) console.error('probe', c.fi, c.element, c.name, n);
      if (n === null) continue;
      if (n === 0) found.dead.push({ element: c.element + (c.name ? ` "${c.name}"` : ''), why: 'does nothing: a click changed nothing on the page, sent nothing and went nowhere' });
      else dirty = true;
    }
    return found;
  } finally {
    await guardNow.undo();
  }
}

// Runs in a frame. CSS selectors for the controls a pointer cannot reach because something else is drawn on
// top of their centre, each tagged so the probe finds it again.
function coveredInFrame() {
  const SEL = 'button,[role="button"],[role="tab"],[role="menuitem"]';
  const out = [];
  let i = 0;
  for (const el of document.querySelectorAll(SEL)) {
    if (el.disabled || !el.checkVisibility || !el.checkVisibility()) continue;
    if (el.closest('[inert],[aria-hidden="true"]')) continue;
    el.scrollIntoView({ block: 'center', inline: 'center', behavior: 'instant' });
    const r = el.getBoundingClientRect();
    if (r.width < 1 || r.height < 1) continue;
    const hit = document.elementFromPoint(r.left + r.width / 2, r.top + r.height / 2);
    if (!hit || hit === el || el.contains(hit) || hit.contains(el)) continue;
    el.setAttribute('data-atelier-covered', String(i));
    out.push(`[data-atelier-covered="${i++}"]`);
  }
  window.scrollTo(0, 0);
  return out;
}

export function probeWarnings(shots, cap = 12) {
  const groups = new Map();
  for (const s of shots.filter((x) => x.status === 'ok' && x.probe)) {
    for (const u of [...s.probe.strips, ...s.probe.lost, ...s.probe.dead]) {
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
    lines.push(`${state}: ${element} at ${[...g.bps].join(', ')}: ${why} (${g.paths.length} shots, first ${g.paths[0]}). A drawn control does something, and stays reachable by pointer and by tap (conventions.md C98, C100).`);
  }
  if (lines.length <= cap) return lines;
  return [...lines.slice(0, cap), `${lines.length - cap} more from the click-through probe are in the manifest, under "probe" on each shot.`];
}

// The twin check: a state that names a twin (edit mode naming the page it edits) draws every control of the
// twin's frame too (conventions.md C99, edit mode is the real page). One line per state and width.
export function frameWarnings(shots, frameOf, twins) {
  const lines = [];
  for (const [state, twin] of twins) {
    const byBp = new Map();
    for (const s of shots.filter((x) => x.state === state && x.status === 'ok' && x.theme === 'light')) {
      const mine = frameOf.get(`${state}|${s.theme}|${s.bp}`);
      const theirs = frameOf.get(`${twin}|${s.theme}|${s.bp}`);
      if (!mine || !theirs) continue;
      const missing = [...new Set(theirs)].filter((n) => !mine.includes(n));
      if (!missing.length) continue;
      s.frameMissing = missing;
      byBp.set(s.bp, missing);
    }
    if (!byBp.size) continue;
    const all = [...new Set([...byBp.values()].flat())];
    lines.push(`${state}: drops ${all.length} control${all.length === 1 ? '' : 's'} of the page it edits, ${twin}, at ${[...byBp.keys()].join(', ')}: ${all.slice(0, 8).join(', ')}${all.length > 8 ? ', ...' : ''}. Edit mode is the real page: its frame stays (conventions.md C99).`);
  }
  return lines;
}
