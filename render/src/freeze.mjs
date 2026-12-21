// Frozen walks: turn a walk log that passed into a plain Playwright replay the host commits and runs in CI,
// with no model. A replay finds controls by role and visible label, repeats the steps up to the one where
// done-when first held, and checks done-when with the walk's own probe, so "done" means the same thing.
import { createHash } from 'node:crypto';
import { access, mkdir, readFile, writeFile } from 'node:fs/promises';
import path from 'node:path';
import { cannotFail, plantBreak } from './planted-break.mjs';
import { probe, scrollStep } from './walk.mjs';

export const HEADER = 'Generated from a passed walk. Never edit to make it pass. Re-freeze from a new passed walk.';
export const OUT = path.join('e2e', 'frozen');
export class FreezeError extends Error {}
// What a check really touches, the same three words as under a SPEC's promises (disciplines/spec-writing.md).
export const AGAINST = ['real', 'preview', 'fake'];

const WALK_AGAIN = 'This log was written before walks recorded their done-when condition and viewport. Walk again, then freeze.';
const J = (v) => JSON.stringify(v);
const esc = (s) => s.replace(/[.*+?^${}()|[\]\\/]/g, '\\$&');
const label = (t) => `${t.role} "${t.name}"`;

// The steps a replay repeats, or a FreezeError saying why this log cannot be frozen.
export function checkLog(log) {
  const fail = (why) => { throw new FreezeError(why); };
  if (!log || typeof log !== 'object' || !Array.isArray(log.steps)) fail('That is not a walk log.');
  if (!/^[a-z0-9]+(-[a-z0-9]+)*$/.test(log.slug || '')) fail(`The log's slug "${log.slug}" is not a valid slug.`);
  if (!('doneWhenCondition' in log) || !('viewport' in log)) fail(WALK_AGAIN);
  if (log.outcome !== 'done') fail(`The walk did not pass: its outcome is "${log.outcome}".`);
  const d = log.doneWhen || {};
  if (!d.given || !log.doneWhenCondition) fail('The walk had no done-when check, so a replay would have nothing to prove.');
  if (d.invalid) fail(`The walk's done-when ${d.invalid}, so it proves nothing.`);
  if (d.met !== true || !Number.isInteger(d.metAtStep) || d.metAtStep < 1) fail('The walk did not pass: done-when was never met.');

  const steps = [];
  const skipped = [];
  for (const s of log.steps.filter((x) => x.n <= d.metAtStep)) {
    if (s.error) { skipped.push(s); continue; }
    if (!['click', 'type', 'press', 'scroll', 'pointer', 'drag', 'back'].includes(s.tool)) fail(`Step ${s.n} uses "${s.tool}", which a replay cannot repeat.`);
    const t = s.target;
    if (s.tool === 'click' || s.tool === 'type' || ((s.tool === 'pointer' || s.tool === 'drag') && !s.at)) {
      if (!t || !t.role || t.role === 'clickable') {
        fail(`Step ${s.n} acted on ${t && t.name ? `"${t.name}"` : 'a control'} that has no role, so a replay cannot find it by role. Give it a real one (a button, a link), walk again, then freeze.`);
      }
      if (!t.visibleLabel || !t.name) {
        fail(`Step ${s.n} acted on a ${t.role} with no visible label, so a replay cannot find it by label. Give it one, walk again, then freeze.`);
      }
    }
    steps.push(s);
  }
  return { steps, skipped, metAtStep: d.metAtStep };
}

// A role and visible-label locator. A name the walk cut short (ending in "…") is matched as a prefix.
function locator(t) {
  const name = t.name.endsWith('…') ? `/^${esc(t.name.slice(0, -1))}/` : J(t.name);
  return `page.getByRole(${J(t.role)}, { name: ${name}${t.name.endsWith('…') ? '' : ', exact: true'} })`;
}

function stepCode(s, baseUrl) {
  const head = `${s.n}. ${s.tool}${s.target ? ' ' + label(s.target) : s.key ? ' ' + s.key : s.direction ? ' ' + s.direction : s.at ? ` ${s.at.x}, ${s.at.y}` : ''}${s.by ? ` by ${s.by[0]}, ${s.by[1]}` : ''}`;
  const lines = [];
  if (s.target) {
    lines.push(`const control = ${locator(s.target)};`);
    lines.push(`await expect(control, ${J(`step ${s.n}: ${label(s.target)} should be on the page`)}).toBeVisible();`);
  }
  if (s.tool === 'click') lines.push('await control.click();');
  if (s.tool === 'type') lines.push(`await typeInto(control, ${J(s.text)}, ${s.submit === true});`);
  if (s.tool === 'press') lines.push(`await page.keyboard.press(${J(s.key === 'Space' ? ' ' : s.key)});`);
  if (s.tool === 'scroll') lines.push(`await scrollPage(page, ${J(s.direction)}${s.short ? ', true' : ''});`);
  if (s.tool === 'pointer') lines.push(s.target ? 'await control.hover();' : `await pointTo(page, ${J(s.at.x)}, ${J(s.at.y)});`);
  if (s.tool === 'drag') lines.push(`await dragBy(page, ${s.target ? 'control' : J(s.at)}, ${J(s.by)});`);
  if (s.tool === 'back') lines.push('await page.goBack();');
  lines.push(`await expect(page, ${J(`step ${s.n}: the page should be at ${s.urlAfter}`)}).toHaveURL(${J(new URL(s.urlAfter, baseUrl).href)});`);
  return `  // why: ${s.why.replace(/\s+/g, ' ')}\n  await test.step(${J(head)}, async () => {\n${lines.map((l) => '    ' + l).join('\n')}\n  });`;
}

export function specSource(log, { steps, skipped }, { serve, hostRoot, source, against }) {
  const cond = log.doneWhenCondition;
  const skippedLines = skipped.map((s) => `  // Step ${s.n} is not repeated: it errored in the walk (${s.error.replace(/\s+/g, ' ')}), so it changed nothing.`);
  return `// ${HEADER}
// Walk "${log.slug}": ${log.task.replace(/\s+/g, ' ')}
// From ${source.path}, walked ${log.endedAt}, sha256 ${source.sha256}.
// against: ${against}
/* eslint-disable */
import { test, expect } from '@playwright/test';
import { open, isDone, dragBy, pointTo, scrollPage, typeInto } from './frozen';

const DONE_WHEN = ${J(cond)};

test.use({ viewport: ${J(log.viewport)} });

test(${J(log.task)}, async ({ page }, testInfo) => {
  await open(page, testInfo, { baseUrl: ${J(log.baseUrl)}, start: ${J(log.start)}, serve: ${J(serve)}, hostRoot: ${J(hostRoot)}, done: DONE_WHEN });
  expect(await isDone(page, DONE_WHEN), 'done-when must not hold before the first step').toBe(false);
${[...skippedLines, ...steps.map((s) => stepCode(s, log.baseUrl))].join('\n')}
  await expect.poll(() => isDone(page, DONE_WHEN), { message: ${J(`done when ${J(cond)}`)} }).toBe(true);
});
`;
}

// The runtime every replay shares: the walk's fixture serving, its done check and its scroll, word for word.
export function helperSource() {
  return `// ${HEADER}
/* eslint-disable */
// @ts-nocheck
import { readFile } from 'node:fs/promises';
import path from 'node:path';

const MIME = { '.html': 'text/html', '.js': 'text/javascript', '.mjs': 'text/javascript', '.css': 'text/css', '.json': 'application/json',
  '.svg': 'image/svg+xml', '.png': 'image/png', '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg', '.webp': 'image/webp', '.gif': 'image/gif',
  '.woff': 'font/woff', '.woff2': 'font/woff2', '.ico': 'image/x-icon', '.txt': 'text/plain' };

// Only ever planted while freezing, to see that the replay can fail. Copied from render/src/planted-break.mjs.
const plantBreak = ${plantBreak.toString()};

// Serve the built folder at the walk's origin by route interception, as the walk did, or, with no folder
// (server mode), let the host's own server answer. Either way nothing leaves the origin.
export async function open(page, testInfo, { baseUrl, start, serve, hostRoot, done }) {
  if (process.env.ATELIER_PLANTED_BREAK && done) await page.addInitScript(plantBreak, done);
  const origin = new URL(baseUrl).origin;
  const root = serve && path.resolve(testInfo.project.testDir, hostRoot, serve);
  await page.context().route('**/*', async (route) => {
    const url = new URL(route.request().url());
    if (url.origin !== origin) return route.abort();
    if (!root) return route.continue();
    let rel = decodeURIComponent(url.pathname);
    if (rel.endsWith('/')) rel += 'index.html';
    const file = path.resolve(root, '.' + rel);
    if (file !== root && !file.startsWith(root + path.sep)) return route.fulfill({ status: 403, body: 'forbidden' });
    try {
      const body = await readFile(file);
      return route.fulfill({ status: 200, body, contentType: MIME[path.extname(file).toLowerCase()] || 'application/octet-stream' });
    } catch {
      return route.fulfill({ status: 404, contentType: 'text/plain', body: 'not found' });
    }
  });
  await page.goto(new URL(start, baseUrl).href);
}

// The walk's own probe (render/src/walk.mjs), copied at freeze time.
const probe = ${probe.toString()};

export async function isDone(page, d) {
  const seen = await page.evaluate(probe, { mode: 'done', text: d.text, all: d.all, selector: d.selector });
  if (d.text !== undefined && !seen.text) return false;
  if (d.all !== undefined && !seen.all) return false;
  if (d.any !== undefined) {
    let one = false;
    for (const t of d.any) if ((await page.evaluate(probe, { mode: 'done', text: t })).text) { one = true; break; }
    if (!one) return false;
  }
  if (d.selector !== undefined && !seen.selector) return false;
  if (d.urlPath !== undefined && new URL(page.url()).pathname !== d.urlPath) return false;
  return true;
}

// The walk's own scroll step, copied at freeze time. short: the walk's step was a short one (a quarter of the screen).
const scrollStep = ${scrollStep.toString()};

export async function scrollPage(page, dir, short = false) {
  await page.evaluate(scrollStep, { direction: dir, short });
}

// The walk's pointer move to a point: percent of the screen, in steps so the page gets moves along the way.
export async function pointTo(page, x, y) {
  const v = page.viewportSize();
  await page.mouse.move((v.width * x) / 100, (v.height * y) / 100, { steps: 8 });
}

// The walk's drag: press on a control's middle, or on a point in percent of the screen, move by [dx, dy] pixels
// in 8 moves, release.
export async function dragBy(page, from, [dx, dy]) {
  const v = page.viewportSize();
  let x = (v.width * from.x) / 100;
  let y = (v.height * from.y) / 100;
  if (typeof from.boundingBox === 'function') {
    await from.scrollIntoViewIfNeeded();
    const box = await from.boundingBox();
    x = box.x + box.width / 2;
    y = box.y + box.height / 2;
  }
  await page.mouse.move(x, y);
  await page.mouse.down();
  await page.mouse.move(x + dx, y + dy, { steps: 8 });
  await page.mouse.up();
}

export async function typeInto(control, text, submit) {
  if ((await control.evaluate((e) => e.tagName)) === 'SELECT') return control.selectOption({ label: text });
  await control.fill(text);
  if (submit) await control.press('Enter');
}
`;
}

// server: { command, url, hostRoot } in server mode. The 3-minute webServer wait is for a cold build on a
// slow runner; it only ever ends a run that would otherwise hang.
export function configSource(server) {
  const web = server ? `
  webServer: {
    command: ${J(server.command)},
    cwd: ${J(server.hostRoot)},
    url: ${J(server.url)},
    env: { PORT: ${J(new URL(server.url).port || '80')} },
    reuseExistingServer: !process.env.CI,
    timeout: 180_000,
  },` : '';
  return `// ${HEADER}
import { defineConfig } from '@playwright/test';

// Frozen walks only. No retries: a replay that fails is a real failure, never a flake to retry past.
export default defineConfig({
  testDir: '.',
  // Not *.spec.ts: Vitest's and Jest's default patterns would pick a replay up as a unit test.
  testMatch: '*.replay.ts',
  fullyParallel: true,
  forbidOnly: true,
  retries: 0,
  reporter: 'list',
  timeout: 120_000,
  expect: { timeout: 15_000 },
  use: { browserName: 'chromium', serviceWorkers: 'block' },${web}
});
`;
}

const exists = (f) => access(f).then(() => true, () => false);
const LOCKS = [['pnpm-lock.yaml', 'pnpm'], ['yarn.lock', 'yarn'], ['package-lock.json', 'npm']];

// Server mode: --serve start or --serve preview names one of the host's scripts. The webServer builds
// first when there is a build script, then runs that one.
async function serverFor(root, script, url) {
  let pkg = {};
  try {
    pkg = JSON.parse(await readFile(path.resolve(root, 'package.json'), 'utf8'));
  } catch {}
  const scripts = pkg.scripts || {};
  if (!scripts[script]) return null;
  let pm = 'npm';
  for (const [file, name] of LOCKS) if (await exists(path.resolve(root, file))) { pm = name; break; }
  return { command: [scripts.build ? `${pm} run build` : '', `${pm} run ${script}`].filter(Boolean).join(' && '), url };
}

// The walk an existing replay was frozen from, read back from its header. null when it isn't a frozen replay.
function frozenFrom(text) {
  if (text.split('\n')[0] !== `// ${HEADER}`) return null;
  const m = /^\/\/ From .*, walked (\S+), sha256 \w+\.$/m.exec(text);
  return m ? m[1] : null;
}

// Freeze one log into <root>/<out>. Returns what was written and what was left out. check: runs the replay
// against the planted break, and only the tests pass their own.
export async function freeze({ root = '.', slug, log: logPath, serve, url, against, refreeze = false, out = OUT, check = cannotFail }) {
  if (!AGAINST.includes(against)) {
    throw new FreezeError(`Say what the replay runs against: --against real, preview or fake. Data or services that are mocked or come from files make it fake.${against ? ` "${against}" is none of them.` : ''}`);
  }
  logPath = logPath || path.join('.atelier', 'walk', slug || '', 'log.json');
  let raw;
  try {
    raw = await readFile(path.resolve(root, logPath));
  } catch {
    throw new FreezeError(`No walk log at ${logPath}.`);
  }
  let log;
  try {
    log = JSON.parse(raw);
  } catch {
    throw new FreezeError(`${logPath} is not valid JSON.`);
  }
  const plan = checkLog(log);
  if (slug && slug !== log.slug) throw new FreezeError(`The log is for "${log.slug}", not "${slug}".`);
  serve = serve || log.fixturesDir;
  if (!serve) throw new FreezeError('The walk ran against a live server. Pass --serve <the built folder>, such as dist, or --serve start (or preview) to replay against the host\'s own server.');
  const dir = path.resolve(root, out);
  const hostRoot = path.relative(dir, path.resolve(root)) || '.';
  const server = await serverFor(root, serve, url || new URL(log.baseUrl).origin);
  if (server) {
    if (!/^http:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/.test(server.url)) {
      throw new FreezeError(`Server mode replays against a local server, but the walk's origin is ${server.url}. Pass --url http://localhost:<port>.`);
    }
    server.hostRoot = hostRoot;
  } else if (path.isAbsolute(serve) || serve.split(/[\\/]/).includes('..')) {
    throw new FreezeError(`The folder to serve must be inside the host, relative to its root: "${serve}". Pass --serve <folder>.`);
  } else if (!(await exists(path.resolve(root, serve)))) {
    throw new FreezeError(`There is no folder "${serve}" in the host, and no package.json script by that name. Build first, or name the start or preview script.`);
  }
  const spec = path.join(dir, `${log.slug}.replay.ts`);
  const shown = path.join(out, log.slug + '.replay.ts');
  if ((await exists(spec)) !== refreeze) {
    throw new FreezeError(refreeze
      ? `${shown} doesn't exist yet, so there is nothing to re-freeze. Freeze it first.`
      : `${shown} already exists. A frozen replay is only replaced by --refreeze from a newer passed walk, never by hand.`);
  }
  if (refreeze) {
    const was = frozenFrom(await readFile(spec, 'utf8'));
    if (!was) throw new FreezeError(`${shown} has no frozen-walk header, so it isn't a frozen replay and is left alone.`);
    if (!(Date.parse(log.endedAt) > Date.parse(was))) {
      throw new FreezeError(`This walk ended ${log.endedAt}, not after the one ${shown} was frozen from (${was}). Re-freeze only from a newer passed walk.`);
    }
  }
  const source = { path: logPath, sha256: createHash('sha256').update(raw).digest('hex').slice(0, 16) };
  const base = server ? server.url : log.baseUrl;
  const replay = specSource({ ...log, baseUrl: base }, plan, { serve: server ? null : serve, hostRoot, source, against });
  // The trial's own config has no server in it, so this never starts one.
  const files = { [`${log.slug}.replay.ts`]: replay, 'frozen.ts': helperSource(), 'playwright.config.ts': configSource() };
  const why = await check({ root, dir, files, cond: log.doneWhenCondition, url: server && server.url });
  if (why) throw new FreezeError(why);
  await mkdir(dir, { recursive: true });
  await writeFile(spec, replay);
  await writeFile(path.join(dir, 'frozen.ts'), files['frozen.ts']);
  // One config serves every replay, so a static freeze never drops another replay's server.
  const config = path.join(dir, 'playwright.config.ts');
  if (server || !(await exists(config)) || !(await readFile(config, 'utf8')).includes('webServer')) {
    await writeFile(config, configSource(server));
  }
  return { slug: log.slug, spec, steps: plan.steps.length, skipped: plan.skipped.map((s) => s.n), metAtStep: plan.metAtStep, server: server && server.command };
}
