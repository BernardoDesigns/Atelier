// A host that started in Figma (U52): each part a plan names is compared with the still of its Figma frame.
// Only for a host whose docs/atelier-host.md says "- Source of truth: figma <file key>". Its "- Frames:" file
// lists the frames: a name, the node, the exported still, the frame's size in px, and the theme and breakpoint
// it was drawn for. A target in the render plan says which part it shows:
//   "frames": [{ "name": "card", "selector": "#card" }]
//
// The compare is by blocks, not raw pixels: Figma and a browser draw the same letter with different edges, so the
// two pictures are averaged over blocks of 8 CSS px and a block counts as different when its colour moved by more
// than BLOCK_TOLERANCE. A swapped image, a layer in front of the wrong one or a missing part moves whole blocks.
// Parts of the still that are see-through (a rounded corner, a shadow's edge) are not compared.
//
// It is a WARNING, like the spacing checks: diffs measure, eyes judge. A part over the host's limit leaves a
// picture (frame, build, and the build with the changed blocks marked) and one line to answer in the log (U36).
// What it cannot see: a small change of colour or type under the tolerance, whether a difference is on purpose,
// states the frames don't draw, and whether the Figma file moved on since the still was exported.
import { readFile, writeFile } from 'node:fs/promises';
import path from 'node:path';
import { PlanError } from './plan.mjs';

export const BLOCK = 8;
export const BLOCK_TOLERANCE = 24; // of 255, the widest channel of a block's average colour

// The plan's names against the host's list, before a browser opens. A typo is a bad plan, not a quiet skip.
export function checkFrames(plan, figma) {
  const named = plan.targets.filter((t) => t.frames);
  if (named.length && !figma) {
    throw new PlanError(`Invalid plan: "${named[0].state}" names frames, but no host file with a "Source of truth: figma" line was given (--host docs/atelier-host.md)`);
  }
  for (const t of named) {
    for (const f of t.frames) {
      if (!figma.frames.some((x) => x.name === f.name)) {
        throw new PlanError(`Invalid plan: "${t.state}" names frame "${f.name}", which ${figma.list} doesn't list (it has ${figma.frames.map((x) => x.name).join(', ')})`);
      }
    }
  }
}

// Runs in a blank page. Draws both pictures at the frame's own size and compares them block by block.
async function comparePictures({ still, shot, width, height, builtWidth, builtHeight, block, tolerance }) {
  const load = async (b64) => {
    const img = new Image();
    img.src = `data:image/png;base64,${b64}`;
    await img.decode();
    return img;
  };
  const [a, b] = [await load(still), await load(shot)];
  const draw = (img, w, h) => {
    const c = document.createElement('canvas');
    c.width = width;
    c.height = height;
    const g = c.getContext('2d', { willReadFrequently: true });
    g.imageSmoothingQuality = 'high';
    g.drawImage(img, 0, 0, w, h);
    return { c, px: g.getImageData(0, 0, width, height).data };
  };
  const one = draw(a, width, height);
  const two = draw(b, builtWidth, builtHeight);
  // Only where both pictures have something: a different size is its own finding, not a sea of changed blocks.
  const w = Math.min(width, builtWidth);
  const h = Math.min(height, builtHeight);
  const mean = (px, x0, y0, x1, y1) => {
    const s = [0, 0, 0, 0];
    for (let y = y0; y < y1; y += 1) for (let x = x0; x < x1; x += 1) for (let i = 0; i < 4; i += 1) s[i] += px[(y * width + x) * 4 + i];
    return s.map((v) => v / ((x1 - x0) * (y1 - y0)));
  };
  const changed = [];
  let compared = 0;
  let total = 0;
  // A leftover strip under half a block joins the block before it. Left alone, a 73px part ends in a column 1px
  // wide that counts as much as a full one, and one soft edge line reads as 10% of the part.
  const steps = (size) => {
    const at = [];
    for (let n = 0; n < size; n += block) if (!n || size - n >= block / 2) at.push(n);
    return at.map((n, i) => [n, at[i + 1] ?? size]);
  };
  for (const [y, y1] of steps(h)) {
    for (const [x, x1] of steps(w)) {
      total += 1;
      const p = mean(one.px, x, y, x1, y1);
      if (p[3] < 250) continue;
      const q = mean(two.px, x, y, x1, y1);
      compared += 1;
      if (Math.max(...[0, 1, 2].map((i) => Math.abs(p[i] - q[i]))) > tolerance) changed.push([x, y, x1 - x, y1 - y]);
    }
  }
  const box = changed.length ? {
    x: Math.min(...changed.map((c) => c[0])), y: Math.min(...changed.map((c) => c[1])),
    right: Math.max(...changed.map((c) => c[0] + c[2])), bottom: Math.max(...changed.map((c) => c[1] + c[3])),
  } : null;
  // Frame, build, and the build with the changed blocks marked, side by side.
  const gap = 16;
  const sheet = document.createElement('canvas');
  const high = Math.max(height, builtHeight);
  sheet.width = width + builtWidth * 2 + gap * 2;
  sheet.height = high;
  const g = sheet.getContext('2d');
  g.fillStyle = '#808080';
  g.fillRect(0, 0, sheet.width, sheet.height);
  g.drawImage(a, 0, 0, width, height);
  g.drawImage(b, width + gap, 0, builtWidth, builtHeight);
  const left = width + builtWidth + gap * 2;
  g.drawImage(b, left, 0, builtWidth, builtHeight);
  g.fillStyle = 'rgba(255, 0, 128, 0.45)';
  for (const [x, y, bw, bh] of changed) g.fillRect(left + x, y, bw, bh);
  return { compared, total, changed: changed.length, box, sheet: sheet.toDataURL('image/png').split(',')[1] };
}

const round = (n) => Math.round(n * 10) / 10;

// Every frame this target names that was drawn for this theme and width. Returns [] when none was.
export async function compareFrames({ page, browser, target, theme, bp, figma, slugDir, frames = target.frames }) {
  const out = [];
  for (const { name, selector } of frames || []) {
    const frame = figma.frames.find((f) => f.name === name);
    if (frame.theme !== theme || frame.bp !== bp) continue;
    const found = { name, node: frame.node, selector, limit: figma.limit };
    out.push(found);
    try {
      const el = page.locator(selector).first();
      if (!(await el.count())) throw new Error(`nothing on the page matches ${selector}`);
      const shot = await el.screenshot({ animations: 'allow', timeout: 5000 });
      // The picture's own size: Playwright widens a fractional box to whole pixels.
      const builtWidth = shot.readUInt32BE(16);
      const builtHeight = shot.readUInt32BE(20);
      const still = await readFile(path.resolve(path.dirname(figma.list), frame.still));
      const context = await browser.newContext({ deviceScaleFactor: 1 });
      let r;
      try {
        const blank = await context.newPage();
        r = await blank.evaluate(comparePictures, {
          still: still.toString('base64'), shot: shot.toString('base64'), width: frame.width, height: frame.height,
          builtWidth, builtHeight, block: BLOCK, tolerance: BLOCK_TOLERANCE,
        });
      } finally {
        await context.close();
      }
      if (r.compared < r.total / 2) throw new Error(`more than half of ${frame.still} is see-through, so there is too little to compare; export the frame with its background`);
      found.drift = round((r.changed / r.compared) * 100);
      // 2px, or 2% on a large part: a line of text sets a little wider or taller in a browser than in Figma.
      const off = (built, drawn) => Math.abs(built - drawn) > Math.max(2, drawn * 0.02);
      if (off(builtWidth, frame.width) || off(builtHeight, frame.height)) {
        found.size = { frame: [frame.width, frame.height], built: [builtWidth, builtHeight] };
      }
      if (r.box) found.where = r.box;
      if (found.drift > figma.limit || found.size) {
        found.picture = `${target.state}.${theme}.${bp}.frame-${name}.png`;
        await writeFile(path.join(slugDir, found.picture), Buffer.from(r.sheet, 'base64'));
      }
    } catch (err) {
      found.error = String(err.message).split('\n')[0];
    }
  }
  return out;
}

// One line per part. The host's frames are the truth, so a render that compared none of them says so too.
export function frameDriftWarnings(shots, figma) {
  if (!figma) return [];
  const lines = [];
  let compared = 0;
  for (const s of shots) {
    for (const f of s.frames || []) {
      const at = `Figma frame ${f.name} (${f.node}) in ${s.state} at ${s.theme} ${s.bp}`;
      if (f.error) {
        lines.push(`${at} was not compared: ${f.error}.`);
        continue;
      }
      compared += 1;
      const says = [];
      if (f.drift > f.limit) says.push(`${f.drift}% of it differs, over the host's ${f.limit}% (from ${f.where.x},${f.where.y} to ${f.where.right},${f.where.bottom})`);
      if (f.size) says.push(`it is ${f.size.built.join(' by ')}px and the frame is ${f.size.frame.join(' by ')}px`);
      if (says.length) lines.push(`${at}: ${says.join(', and ')}. Look at ${f.picture}: fix the build, or say why it departs from the frame.`);
    }
  }
  if (!compared && !lines.length) {
    lines.push(`No Figma frame was compared, and this host's source of truth is Figma (${figma.list}). Name the frames this build draws in the render plan, or say why none of them applies.`);
  }
  return lines;
}
