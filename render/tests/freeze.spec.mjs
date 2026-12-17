// Frozen walks: a passed walk log freezes into a Playwright replay that passes against the page it was
// walked on, with no model, and fails, naming the step, when the core task's control is removed.
import { test, expect } from '@playwright/test';
import { spawn } from 'node:child_process';
import { createServer as createNetServer } from 'node:net';
import { cp, mkdir, readFile, readdir, symlink, writeFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { mkTmp, cleanupTmp } from './helpers.mjs';
import { checkLog, freeze as freezeWalk, FreezeError, HEADER, specSource } from '../src/freeze.mjs';
import { startWalk } from '../src/walk.mjs';

test.afterAll(cleanupTmp);
test.setTimeout(120000);

const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(here, '..');
const LOG = path.join(here, 'fixtures', 'frozen', 'gear-desk-clean', 'log.json');
const SITE = path.join(here, 'fixtures', 'walk', 'clean');
const SLUG_DIR = path.join('.atelier', 'walk', 'gear-desk-clean');
// Every walk here runs on fixtures. The planted break costs 15 seconds a run, so only the tests about it plant it.
const freeze = (o) => freezeWalk({ against: 'fake', check: async () => null, ...o });
const planted = (o) => freezeWalk({ against: 'fake', ...o });
const passed = async () => JSON.parse(await readFile(LOG, 'utf8'));

// A throwaway host: the walk log where /build leaves it, the walked site as its built folder, and render's
// node_modules linked in so the replay's own '@playwright/test' import resolves.
async function host(edit, { server = false } = {}) {
  const dir = await mkTmp();
  await mkdir(path.join(dir, SLUG_DIR), { recursive: true });
  const log = await passed();
  await writeFile(path.join(dir, SLUG_DIR, 'log.json'), JSON.stringify(edit ? edit(log) || log : log));
  await cp(SITE, path.join(dir, 'site'), { recursive: true });
  if (server) await cp(path.join(here, 'fixtures', 'frozen', 'server'), dir, { recursive: true });
  await symlink(path.join(root, 'node_modules'), path.join(dir, 'node_modules'), 'dir');
  return dir;
}

// Runs the frozen replays the way a host's CI does: plain Playwright, its own config, no model anywhere.
function replay(dir, extra = {}) {
  const env = Object.fromEntries(Object.entries(process.env).filter(([k]) => !/^(TEST_|PW_|PLAYWRIGHT_(?!BROWSERS_PATH))/.test(k)));
  const cli = path.join(root, 'node_modules', '@playwright', 'test', 'cli.js');
  return new Promise((resolve) => {
    const child = spawn(process.execPath, [cli, 'test', '--config', 'e2e/frozen/playwright.config.ts'], { cwd: dir, env: { ...env, ...extra } });
    let out = '';
    child.stdout.on('data', (d) => (out += d));
    child.stderr.on('data', (d) => (out += d));
    child.on('close', (code) => resolve({ code, out }));
  });
}

test.describe('freeze, then replay', () => {
  test('the passed walk freezes, the replay passes, and fails naming the step when Save is removed', async () => {
    const dir = await host();
    const r = await freeze({ root: dir, slug: 'gear-desk-clean', serve: 'site' });
    expect(r).toMatchObject({ slug: 'gear-desk-clean', steps: 4, skipped: [], metAtStep: 4 });

    const spec = await readFile(path.join(dir, 'e2e', 'frozen', 'gear-desk-clean.replay.ts'), 'utf8');
    for (const f of ['gear-desk-clean.replay.ts', 'frozen.ts', 'playwright.config.ts']) {
      expect((await readFile(path.join(dir, 'e2e', 'frozen', f), 'utf8')).split('\n')[0]).toBe(`// ${HEADER}`);
    }
    // A host's lint must pass: the disable has to come before @ts-nocheck, or ban-ts-comment fires on it.
    expect(await readFile(path.join(dir, 'e2e', 'frozen', 'frozen.ts'), 'utf8')).toMatch(/^\/\/ .*\n\/\* eslint-disable \*\/\n\/\/ @ts-nocheck\n/);
    expect(spec).toContain(`page.getByRole("switch", { name: "Text messages", exact: true })`);
    expect(spec).toContain(`page.getByRole("button", { name: "Save", exact: true })`);
    expect(spec).toContain('"text":"Saved. Overdue alerts: email only."');
    expect(spec).not.toMatch(/locator\(|\$\(|querySelector|data-save|anthropic|claude/i);

    const green = await replay(dir);
    console.log(`--- replay against the walked page (exit ${green.code}) ---\n${green.out}`);
    expect(green.code, green.out).toBe(0);
    expect(green.out).toMatch(/1 passed/);

    // The core task's control goes: the Save button is cut from the built page.
    const page = path.join(dir, 'site', 'notifications.html');
    const html = await readFile(page, 'utf8');
    const cut = html.replace(/<button[^>]*data-save[^>]*>Save<\/button>/, '');
    expect(cut).not.toBe(html);
    await writeFile(page, cut);

    const red = await replay(dir);
    console.log(`--- replay with the Save button removed (exit ${red.code}) ---\n${red.out}`);
    expect(red.code).toBe(1);
    expect(red.out).toMatch(/1 failed/);
    expect(red.out).toContain('step 4: button "Save" should be on the page');
  });

  test('a replay goes red when the page reaches the end but done-when no longer holds', async () => {
    const dir = await host();
    await freeze({ root: dir, slug: 'gear-desk-clean', serve: 'site' });
    // Save still there, but it now saves the wrong thing.
    const app = path.join(dir, 'site', 'app.js');
    await writeFile(app, (await readFile(app, 'utf8')).replace("' only'", "' too'"));
    const red = await replay(dir);
    expect(red.code, red.out).toBe(1);
    expect(red.out).toContain('done when {"text":"Saved. Overdue alerts: email only."}');
  });

  test('the walk logs a typed submit, and the replay presses Enter for it', async () => {
    const dir = await mkTmp();
    const walk = await startWalk({ slug: 'submit-log', baseUrl: 'http://fixture.test', fixturesDir: SITE, task: 'Search for a stove.', out: path.join(dir, 'walk') }, { allowOutside: true });
    const hit = walk.find({ role: 'searchbox', name: 'Search gear' });
    await walk.type({ ref: hit.ref, text: 'stove', submit: true, why: 'test', sure: 'yes' });
    await walk.close();
    const log = JSON.parse(await readFile(path.join(dir, 'walk', 'submit-log', 'log.json'), 'utf8'));
    expect(log.steps[0]).toMatchObject({ tool: 'type', text: 'stove', submit: true, target: { role: 'searchbox', name: 'Search gear' } });
    const src = specSource(await passed(), { steps: [log.steps[0]], skipped: [] }, { serve: 'site', hostRoot: '../..', source: { path: 'log.json', sha256: 'x' } });
    expect(src).toContain('await typeInto(control, "stove", true);');
    // A short scroll replays as a short scroll, a full one as before (finding 11).
    const scroll = (short) => ({ n: 1, tool: 'scroll', target: null, direction: 'down', ...(short ? { short } : {}), why: 'x', urlAfter: '/' });
    const scrolled = specSource(await passed(), { steps: [scroll(true), { ...scroll(false), n: 2 }], skipped: [] }, { serve: 'site', hostRoot: '../..', source: { path: 'log.json', sha256: 'x' } });
    expect(scrolled).toContain('await scrollPage(page, "down", true);');
    expect(scrolled).toContain('await scrollPage(page, "down");');
  });

  test('the CLI freezes from the host root, and refuses with the reason and exit 1', async () => {
    const run = (dir, args) => new Promise((resolve) => {
      const child = spawn(process.execPath, [path.join(root, 'freeze.mjs'), ...args], { cwd: dir });
      let out = '';
      child.stdout.on('data', (d) => (out += d));
      child.stderr.on('data', (d) => (out += d));
      child.on('close', (code) => resolve({ code, out }));
    });
    const dir = await host();
    const replayFile = path.join(dir, 'e2e', 'frozen', 'gear-desk-clean.replay.ts');
    // What it ran against has to be said, in one of three words, before anything is written (U26).
    for (const against of [[], ['--against', 'staging']]) {
      const unsaid = await run(dir, ['gear-desk-clean', '--serve', 'site', ...against]);
      expect(unsaid.code, unsaid.out).toBe(1);
      expect(unsaid.out).toContain('Not frozen: Say what the replay runs against: --against real, preview or fake.');
      await expect(readFile(replayFile, 'utf8')).rejects.toThrow('ENOENT');
    }
    const ok = await run(dir, ['gear-desk-clean', '--serve', 'site', '--against', 'fake']);
    expect(ok.code, ok.out).toBe(0);
    expect(ok.out).toContain('Froze "gear-desk-clean": 4 steps, done-when met at step 4, against: fake.');
    expect(ok.out).toContain('It can fail: with what done-when looks for hidden, the replay went red.');
    expect(await readFile(replayFile, 'utf8')).toMatch(/^\/\/ against: fake$/m);
    const no = await run(await host((l) => { l.outcome = 'stuck'; }), ['gear-desk-clean', '--serve', 'site', '--against', 'fake']);
    expect(no.code).toBe(1);
    expect(no.out).toContain('Not frozen: The walk did not pass: its outcome is "stuck".');
  });

  test('an existing replay is never overwritten', async () => {
    const dir = await host();
    await freeze({ root: dir, slug: 'gear-desk-clean', serve: 'site' });
    await expect(freeze({ root: dir, slug: 'gear-desk-clean', serve: 'site' })).rejects.toThrow(/only replaced by --refreeze from a newer passed walk/);
  });
});

test.describe('a replay has to be able to fail (U22)', () => {
  const left = (dir) => readdir(path.join(dir, 'e2e')).catch(() => []);

  test('the gear desk walk goes red on a planted break, at its done check and nowhere before', async () => {
    const dir = await host();
    await freeze({ root: dir, slug: 'gear-desk-clean', serve: 'site' });
    const red = await replay(dir, { ATELIER_PLANTED_BREAK: '1' });
    console.log(`--- the frozen gear desk walk on a planted break (exit ${red.code}) ---\n${red.out}`);
    expect(red.code).toBe(1);
    expect(red.out).toContain('Error: done when {"text":"Saved. Overdue alerts: email only."}');
    expect(red.out).not.toContain('Error: step');
    const green = await replay(dir);
    expect(green.code, green.out).toBe(0);
  });

  test('a done-when that is only an address is refused, and nothing is left behind', async () => {
    const dir = await host((l) => {
      l.steps = l.steps.slice(0, 1);
      l.doneWhenCondition = { urlPath: new URL(l.steps[0].urlAfter, l.baseUrl).pathname };
      l.doneWhen.metAtStep = 1;
    });
    await expect(planted({ root: dir, slug: 'gear-desk-clean', serve: 'site' })).rejects.toThrow('so it checks nothing. Its done-when is only an address');
    expect(await left(dir)).toEqual([]);
  });

  test('several strings and a selector can fail too', async () => {
    for (const cond of [{ all: ['Saved.', 'email only'] }, { selector: '[role=status]' }]) {
      const dir = await host((l) => { l.doneWhenCondition = cond; });
      await planted({ root: dir, slug: 'gear-desk-clean', serve: 'site' });
      expect(await left(dir)).toEqual(['frozen']);
    }
  });

  test('a replay that stops before its done check is refused with the step, and the one it would replace stays', async () => {
    const dir = await host();
    await freeze({ root: dir, slug: 'gear-desk-clean', serve: 'site' });
    const file = path.join(dir, 'e2e', 'frozen', 'gear-desk-clean.replay.ts');
    const before = await readFile(file, 'utf8');
    const log = await passed();
    log.endedAt = new Date(Date.parse(log.endedAt) + 60000).toISOString();
    log.steps[3].target.name = 'Save changes';
    await writeFile(path.join(dir, SLUG_DIR, 'log.json'), JSON.stringify(log));
    await expect(planted({ root: dir, slug: 'gear-desk-clean', serve: 'site', refreeze: true })).rejects.toThrow(/never got to its done check.*step 4: button "Save changes" should be on the page/);
    expect(await readFile(file, 'utf8')).toBe(before);
    expect(await left(dir)).toEqual(['frozen']);
  });
});

test.describe('re-freeze', () => {
  const later = (iso, ms) => new Date(Date.parse(iso) + ms).toISOString();
  const rewalk = async (dir, edit) => {
    const file = path.join(dir, SLUG_DIR, 'log.json');
    const log = JSON.parse(await readFile(file, 'utf8'));
    await writeFile(file, JSON.stringify(edit(log) || log));
  };
  const specOf = (dir) => readFile(path.join(dir, 'e2e', 'frozen', 'gear-desk-clean.replay.ts'), 'utf8');

  test('a newer passed walk replaces the replay, and the header names the new walk', async () => {
    const dir = await host();
    await freeze({ root: dir, slug: 'gear-desk-clean', serve: 'site' });
    const old = await passed();
    await rewalk(dir, (l) => { l.endedAt = later(old.endedAt, 60000); });
    await freeze({ root: dir, slug: 'gear-desk-clean', serve: 'site', refreeze: true });
    expect(await specOf(dir)).toContain(`walked ${later(old.endedAt, 60000)}`);
    const green = await replay(dir);
    expect(green.code, green.out).toBe(0);
  });

  test('an older or the same walk is refused, saying why, and the replay is untouched', async () => {
    const dir = await host();
    await freeze({ root: dir, slug: 'gear-desk-clean', serve: 'site' });
    const before = await specOf(dir);
    const old = await passed();
    await expect(freeze({ root: dir, slug: 'gear-desk-clean', serve: 'site', refreeze: true })).rejects.toThrow(`not after the one e2e/frozen/gear-desk-clean.replay.ts was frozen from (${old.endedAt})`);
    await rewalk(dir, (l) => { l.endedAt = later(old.endedAt, -60000); });
    await expect(freeze({ root: dir, slug: 'gear-desk-clean', serve: 'site', refreeze: true })).rejects.toThrow('Re-freeze only from a newer passed walk.');
    expect(await specOf(dir)).toBe(before);
  });

  test('a newer walk that failed is refused with its outcome', async () => {
    const dir = await host();
    await freeze({ root: dir, slug: 'gear-desk-clean', serve: 'site' });
    const before = await specOf(dir);
    await rewalk(dir, (l) => { l.endedAt = later(l.endedAt, 60000); l.outcome = 'stuck'; });
    await expect(freeze({ root: dir, slug: 'gear-desk-clean', serve: 'site', refreeze: true })).rejects.toThrow('The walk did not pass: its outcome is "stuck".');
    expect(await specOf(dir)).toBe(before);
  });

  test('nothing to re-freeze, or a hand-written file in its place, is refused', async () => {
    const dir = await host();
    await expect(freeze({ root: dir, slug: 'gear-desk-clean', serve: 'site', refreeze: true })).rejects.toThrow('nothing to re-freeze');
    await mkdir(path.join(dir, 'e2e', 'frozen'), { recursive: true });
    await writeFile(path.join(dir, 'e2e', 'frozen', 'gear-desk-clean.replay.ts'), "import { test } from '@playwright/test';\n");
    await expect(freeze({ root: dir, slug: 'gear-desk-clean', serve: 'site', refreeze: true })).rejects.toThrow('has no frozen-walk header');
  });
});

test.describe('server mode', () => {
  // A free port for the fixture server, so parallel shards never collide.
  const freePort = () => new Promise((resolve) => {
    const s = createNetServer().listen(0, '127.0.0.1', () => { const { port } = s.address(); s.close(() => resolve(port)); });
  });

  test('--serve start replays against the host\'s own server, and goes red when Save is removed', async () => {
    const port = await freePort();
    const dir = await host((l) => { l.baseUrl = `http://127.0.0.1:${port}`; l.fixturesDir = null; }, { server: true });
    const r = await freeze({ root: dir, slug: 'gear-desk-clean', serve: 'start' });
    expect(r.server).toBe('npm run start');
    const config = await readFile(path.join(dir, 'e2e', 'frozen', 'playwright.config.ts'), 'utf8');
    expect(config).toContain('command: "npm run start"');
    expect(config).toContain(`url: "http://127.0.0.1:${port}"`);
    expect(config).toContain('timeout: 180_000');
    expect(await readFile(path.join(dir, 'e2e', 'frozen', 'gear-desk-clean.replay.ts'), 'utf8')).toContain('serve: null');

    const green = await replay(dir);
    console.log(`--- server mode, replay against the host's server (exit ${green.code}) ---\n${green.out}`);
    expect(green.code, green.out).toBe(0);

    const page = path.join(dir, 'site', 'notifications.html');
    await writeFile(page, (await readFile(page, 'utf8')).replace(/<button[^>]*data-save[^>]*>Save<\/button>/, ''));
    const red = await replay(dir);
    expect(red.code).toBe(1);
    expect(red.out).toContain('step 4: button "Save" should be on the page');
  });

  test('freezing never starts the host\'s server: it asks for one, and uses the one that is running', async () => {
    const port = await freePort();
    const dir = await host((l) => { l.baseUrl = `http://127.0.0.1:${port}`; l.fixturesDir = null; }, { server: true });
    await expect(planted({ root: dir, slug: 'gear-desk-clean', serve: 'start' })).rejects.toThrow(`Nothing answers at http://127.0.0.1:${port}.`);
    const server = spawn(process.execPath, ['server.mjs'], { cwd: dir, env: { ...process.env, PORT: String(port) } });
    try {
      await expect.poll(() => fetch(`http://127.0.0.1:${port}`).then(() => true, () => false), { timeout: 15000 }).toBe(true);
      await planted({ root: dir, slug: 'gear-desk-clean', serve: 'start' });
    } finally {
      server.kill();
    }
    expect(await readFile(path.join(dir, 'e2e', 'frozen', 'playwright.config.ts'), 'utf8')).toContain('webServer');
  });

  test('a build script runs before start, and a static freeze keeps the server in the shared config', async () => {
    const port = await freePort();
    const dir = await host((l) => { l.baseUrl = `http://127.0.0.1:${port}`; l.fixturesDir = null; }, { server: true });
    const pkg = path.join(dir, 'package.json');
    await writeFile(pkg, JSON.stringify({ scripts: { build: 'node -e ""', preview: 'node server.mjs' } }));
    await writeFile(path.join(dir, 'pnpm-lock.yaml'), "lockfileVersion: '9.0'\n");
    expect((await freeze({ root: dir, slug: 'gear-desk-clean', serve: 'preview' })).server).toBe('pnpm run build && pnpm run preview');
    const other = path.join(dir, '.atelier', 'walk', 'other');
    await mkdir(other, { recursive: true });
    await writeFile(path.join(other, 'log.json'), JSON.stringify({ ...(await passed()), slug: 'other', fixturesDir: 'site' }));
    await freeze({ root: dir, slug: 'other' });
    expect(await readFile(path.join(dir, 'e2e', 'frozen', 'playwright.config.ts'), 'utf8')).toContain('pnpm run build && pnpm run preview');
  });

  test('server mode needs a local origin; a missing folder or script is refused', async () => {
    const dir = await host((l) => { l.baseUrl = 'https://staging.example.com'; l.fixturesDir = null; }, { server: true });
    await expect(freeze({ root: dir, slug: 'gear-desk-clean', serve: 'start' })).rejects.toThrow('Pass --url http://localhost:<port>.');
    await expect(freeze({ root: dir, slug: 'gear-desk-clean', serve: 'dist' })).rejects.toThrow('There is no folder "dist" in the host');
  });
});

test.describe('what cannot be frozen', () => {
  const refuses = async (edit, why) => {
    const log = await passed();
    expect(() => checkLog(edit(log) || log)).toThrow(FreezeError);
    expect(() => checkLog(edit(log) || log)).toThrow(why);
  };

  test('a walk that did not pass', async () => {
    await refuses((l) => { l.outcome = 'stuck'; }, 'its outcome is "stuck"');
    await refuses((l) => { l.outcome = 'step-cap'; }, 'its outcome is "step-cap"');
    await refuses((l) => { l.doneWhen.met = false; l.doneWhen.metAtStep = null; }, 'done-when was never met');
    await refuses((l) => { l.doneWhen.met = null; l.doneWhen.invalid = 'held before the first step'; }, 'held before the first step');
    await refuses((l) => { l.doneWhen = { given: false }; l.doneWhenCondition = null; }, 'no done-when check');
  });

  test('a log from before walks recorded their done-when condition: walk again', async () => {
    await refuses((l) => { delete l.doneWhenCondition; }, 'Walk again, then freeze.');
    await refuses((l) => { delete l.viewport; }, 'Walk again, then freeze.');
  });

  test('a step on a control with no role, or no visible label', async () => {
    await refuses((l) => { l.steps[3].target = { role: 'clickable', name: 'Save', visibleLabel: true }; }, 'Step 4 acted on "Save" that has no role');
    await refuses((l) => { l.steps[3].target = { role: 'button', name: 'Save changes', visibleLabel: false }; }, 'Step 4 acted on a button with no visible label');
    await refuses((l) => { l.steps[2].target = { role: 'switch', name: '', visibleLabel: false }; }, 'Step 3 acted on a switch with no visible label');
  });

  test('a pointer step is repeated: a hover on its control by role and label, or a move to its point', async () => {
    const log = await passed();
    log.steps[0] = { ...log.steps[0], tool: 'pointer' };
    log.steps[1] = { ...log.steps[1], tool: 'pointer', target: null, at: { x: 25, y: 50 } };
    const code = specSource(log, checkLog(log), { serve: 'site', hostRoot: '.', source: { path: 'log.json', sha256: 'x' } });
    expect(code).toContain(`await test.step("1. pointer ${log.steps[0].target.role} \\"${log.steps[0].target.name}\\"", async () => {`);
    expect(code).toContain('await control.hover();');
    expect(code).toContain('await test.step("2. pointer 25, 50", async () => {');
    expect(code).toContain('await pointTo(page, 25, 50);');
    await refuses((l) => { l.steps[3] = { ...l.steps[3], tool: 'pointer', target: { role: 'clickable', name: 'Save', visibleLabel: true } }; }, 'Step 4 acted on "Save" that has no role');
  });

  test('a drag step is repeated from its control or its point, and a carousel walk with a drag and a key replays', async () => {
    const log = await passed();
    log.steps[0] = { ...log.steps[0], tool: 'drag', by: [-200, 0] };
    const code = specSource(log, checkLog(log), { serve: 'site', hostRoot: '.', source: { path: 'log.json', sha256: 'x' } });
    expect(code).toContain(`await test.step("1. drag ${log.steps[0].target.role} \\"${log.steps[0].target.name}\\" by -200, 0", async () => {`);
    expect(code).toContain('await dragBy(page, control, [-200,0]);');
    await refuses((l) => { l.steps[3] = { ...l.steps[3], tool: 'drag', by: [-200, 0], target: { role: 'clickable', name: 'Save', visibleLabel: true } }; }, 'Step 4 acted on "Save" that has no role');

    // The real thing: the render harness's carousel, walked to its last card by a drag then an arrow key.
    const dir = await mkTmp();
    const strip = path.join(here, 'fixtures', 'press-drag');
    await cp(strip, path.join(dir, 'site'), { recursive: true });
    await symlink(path.join(root, 'node_modules'), path.join(dir, 'node_modules'), 'dir');
    const walk = await startWalk({ slug: 'strip', baseUrl: 'http://fixture.test', start: '/strip.html', fixturesDir: strip, task: 'Get to the last card.', out: path.join(dir, '.atelier', 'walk'), doneWhen: { text: 'Card 3 of 3' } }, { allowOutside: true });
    await walk.look();
    await walk.drag({ x: 15, y: 10, by: [-120, 0], why: 'bring the next card in', sure: 'yes' });
    await walk.press({ key: 'ArrowRight', why: 'one more card', sure: 'yes' });
    await walk.finish({ outcome: 'done' });
    expect(await freeze({ root: dir, slug: 'strip', serve: 'site' })).toMatchObject({ steps: 2, skipped: [], metAtStep: 2 });
    const spec = await readFile(path.join(dir, 'e2e', 'frozen', 'strip.replay.ts'), 'utf8');
    expect(spec).toContain('await test.step("1. drag 15, 10 by -120, 0", async () => {');
    expect(spec).toContain('await dragBy(page, {"x":15,"y":10}, [-120,0]);');
    expect(spec).toContain('await page.keyboard.press("ArrowRight");');
    const green = await replay(dir);
    expect(green.code, green.out).toBe(0);

    // The strip stops answering a drag: the key alone gets to card 2, and the replay fails on done-when.
    const page = path.join(dir, 'site', 'strip.html');
    const html = await readFile(page, 'utf8');
    const cut = html.replace("strip.addEventListener('pointerdown'", "strip.addEventListener('nothing'");
    expect(cut).not.toBe(html);
    await writeFile(page, cut);
    const red = await replay(dir);
    expect(red.code, red.out).toBe(1);
    expect(red.out).toContain('Card 3 of 3');
  });

  test('a live-server walk needs --serve, and the folder must be inside the host', async () => {
    const dir = await host((l) => { l.fixturesDir = null; });
    await expect(freeze({ root: dir, slug: 'gear-desk-clean' })).rejects.toThrow('Pass --serve <the built folder>');
    await expect(freeze({ root: dir, slug: 'gear-desk-clean', serve: '../elsewhere' })).rejects.toThrow('must be inside the host');
  });

  test('only the steps up to done-when are repeated, and an errored step is named, not repeated', async () => {
    const log = await passed();
    log.steps[2] = { ...log.steps[2], error: 'That control is disabled, so nothing happened.' };
    log.steps.push({ ...log.steps[0], n: 5 });
    const plan = checkLog(log);
    expect(plan.steps.map((s) => s.n)).toEqual([1, 2, 4]);
    expect(plan.skipped.map((s) => s.n)).toEqual([3]);
  });
});
