// Frozen walks: turn a walk log that passed into a plain Playwright replay the host commits and runs in CI,
// with no model. A replay finds controls by role and visible label, repeats the steps up to the one where
// done-when first held, and checks done-when with the walk's own probe, so "done" means the same thing.
import { createHash } from 'node:crypto';
import { access, mkdir, readFile, writeFile } from 'node:fs/promises';
import path from 'node:path';
import { probe } from './walk.mjs';

export const HEADER = 'Generated from a passed walk. Never edit to make it pass. Re-freeze from a new passed walk.';
export const OUT = path.join('e2e', 'frozen');
export class FreezeError extends Error {}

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
    if (!['click', 'type', 'press', 'scroll', 'back'].includes(s.tool)) fail(`Step ${s.n} uses "${s.tool}", which a replay cannot repeat.`);
    const t = s.target;
    if (s.tool === 'click' || s.tool === 'type') {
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
  const head = `${s.n}. ${s.tool}${s.target ? ' ' + label(s.target) : s.key ? ' ' + s.key : s.direction ? ' ' + s.direction : ''}`;
  const lines = [];
  if (s.target) {
    lines.push(`const control = ${locator(s.target)};`);
    lines.push(`await expect(control, ${J(`step ${s.n}: ${label(s.target)} should be on the page`)}).toBeVisible();`);
  }
  if (s.tool === 'click') lines.push('await control.click();');
  if (s.tool === 'type') lines.push(`await typeInto(control, ${J(s.text)}, ${s.submit === true});`);
  if (s.tool === 'press') lines.push(`await page.keyboard.press(${J(s.key === 'Space' ? ' ' : s.key)});`);
  if (s.tool === 'scroll') lines.push(`await scrollPage(page, ${J(s.direction)});`);
  if (s.tool === 'back') lines.push('await page.goBack();');
  lines.push(`await expect(page, ${J(`step ${s.n}: the page should be at ${s.urlAfter}`)}).toHaveURL(${J(new URL(s.urlAfter, baseUrl).href)});`);
  return `  // why: ${s.why.replace(/\s+/g, ' ')}\n  await test.step(${J(head)}, async () => {\n${lines.map((l) => '    ' + l).join('\n')}\n  });`;
}

export function specSource(log, { steps, skipped }, { serve, hostRoot, source }) {
  const cond = log.doneWhenCondition;
  const skippedLines = skipped.map((s) => `  // Step ${s.n} is not repeated: it errored in the walk (${s.error.replace(/\s+/g, ' ')}), so it changed nothing.`);
  return `// ${HEADER}
// Walk "${log.slug}": ${log.task.replace(/\s+/g, ' ')}
// From ${source.path}, walked ${log.endedAt}, sha256 ${source.sha256}.
/* eslint-disable */
import { test, expect } from '@playwright/test';
import { open, isDone, scrollPage, typeInto } from './frozen';

const DONE_WHEN = ${J(cond)};

test.use({ viewport: ${J(log.viewport)} });

test(${J(log.task)}, async ({ page }, testInfo) => {
  await open(page, testInfo, { baseUrl: ${J(log.baseUrl)}, start: ${J(log.start)}, serve: ${J(serve)}, hostRoot: ${J(hostRoot)} });
  expect(await isDone(page, DONE_WHEN), 'done-when must not hold before the first step').toBe(false);
${[...skippedLines, ...steps.map((s) => stepCode(s, log.baseUrl))].join('\n')}
  await expect.poll(() => isDone(page, DONE_WHEN), { message: ${J(`done when ${J(cond)}`)} }).toBe(true);
});
`;
}

// The runtime every replay shares: the walk's fixture serving, its done check and its scroll, word for word.
export function helperSource() {
  return `// ${HEADER}
// @ts-nocheck
/* eslint-disable */
import { readFile } from 'node:fs/promises';
import path from 'node:path';

const MIME = { '.html': 'text/html', '.js': 'text/javascript', '.mjs': 'text/javascript', '.css': 'text/css', '.json': 'application/json',
  '.svg': 'image/svg+xml', '.png': 'image/png', '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg', '.webp': 'image/webp', '.gif': 'image/gif',
  '.woff': 'font/woff', '.woff2': 'font/woff2', '.ico': 'image/x-icon', '.txt': 'text/plain' };

// Serve the built folder at the walk's origin by route interception, as the walk did. No server, no port.
export async function open(page, testInfo, { baseUrl, start, serve, hostRoot }) {
  const origin = new URL(baseUrl).origin;
  const root = path.resolve(testInfo.project.testDir, hostRoot, serve);
  await page.context().route('**/*', async (route) => {
    const url = new URL(route.request().url());
    if (url.origin !== origin) return route.abort();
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
  if (d.selector !== undefined && !seen.selector) return false;
  if (d.urlPath !== undefined && new URL(page.url()).pathname !== d.urlPath) return false;
  return true;
}

export async function scrollPage(page, dir) {
  await page.evaluate((d) => {
    const step = Math.max(100, window.innerHeight - 100);
    window.scrollBy({ top: d === 'down' ? step : -step, left: 0, behavior: 'instant' });
  }, dir);
}

export async function typeInto(control, text, submit) {
  if ((await control.evaluate((e) => e.tagName)) === 'SELECT') return control.selectOption({ label: text });
  await control.fill(text);
  if (submit) await control.press('Enter');
}
`;
}

export function configSource() {
  return `// ${HEADER}
/* eslint-disable */
import { defineConfig } from '@playwright/test';

// Frozen walks only. No retries: a replay that fails is a real failure, never a flake to retry past.
export default defineConfig({
  testDir: '.',
  testMatch: '*.spec.ts',
  fullyParallel: true,
  forbidOnly: true,
  retries: 0,
  reporter: 'list',
  timeout: 120_000,
  expect: { timeout: 15_000 },
  use: { browserName: 'chromium', serviceWorkers: 'block' },
});
`;
}

const exists = (f) => access(f).then(() => true, () => false);

// Freeze one log into <root>/<out>. Returns what was written and what was left out.
export async function freeze({ root = '.', slug, log: logPath, serve, out = OUT }) {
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
  if (!serve) throw new FreezeError('The walk ran against a live server. Pass --serve <the built folder>, such as dist.');
  if (path.isAbsolute(serve) || serve.split(/[\\/]/).includes('..')) {
    throw new FreezeError(`The folder to serve must be inside the host, relative to its root: "${serve}". Pass --serve <folder>.`);
  }
  const dir = path.resolve(root, out);
  const spec = path.join(dir, `${log.slug}.spec.ts`);
  if (await exists(spec)) {
    throw new FreezeError(`${path.join(out, log.slug + '.spec.ts')} already exists. A frozen replay is only replaced by re-freezing from a newer passed walk, never by hand.`);
  }
  const source = { path: logPath, sha256: createHash('sha256').update(raw).digest('hex').slice(0, 16) };
  const hostRoot = path.relative(dir, path.resolve(root)) || '.';
  await mkdir(dir, { recursive: true });
  await writeFile(spec, specSource(log, plan, { serve, hostRoot, source }));
  await writeFile(path.join(dir, 'frozen.ts'), helperSource());
  await writeFile(path.join(dir, 'playwright.config.ts'), configSource());
  return { slug: log.slug, spec, steps: plan.steps.length, skipped: plan.skipped.map((s) => s.n), metAtStep: plan.metAtStep };
}
