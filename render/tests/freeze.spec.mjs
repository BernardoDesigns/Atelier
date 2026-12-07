// Frozen walks: a passed walk log freezes into a Playwright replay that passes against the page it was
// walked on, with no model, and fails, naming the step, when the core task's control is removed.
import { test, expect } from '@playwright/test';
import { spawn } from 'node:child_process';
import { cp, mkdir, readFile, symlink, writeFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { mkTmp, cleanupTmp } from './helpers.mjs';
import { checkLog, freeze, FreezeError, HEADER, specSource } from '../src/freeze.mjs';
import { startWalk } from '../src/walk.mjs';

test.afterAll(cleanupTmp);
test.setTimeout(120000);

const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(here, '..');
const LOG = path.join(here, 'fixtures', 'frozen', 'gear-desk-clean', 'log.json');
const SITE = path.join(here, 'fixtures', 'walk', 'clean');
const SLUG_DIR = path.join('.atelier', 'walk', 'gear-desk-clean');
const passed = async () => JSON.parse(await readFile(LOG, 'utf8'));

// A throwaway host: the walk log where /build leaves it, the walked site as its built folder, and render's
// node_modules linked in so the replay's own '@playwright/test' import resolves.
async function host(edit) {
  const dir = await mkTmp();
  await mkdir(path.join(dir, SLUG_DIR), { recursive: true });
  const log = await passed();
  await writeFile(path.join(dir, SLUG_DIR, 'log.json'), JSON.stringify(edit ? edit(log) || log : log));
  await cp(SITE, path.join(dir, 'site'), { recursive: true });
  await symlink(path.join(root, 'node_modules'), path.join(dir, 'node_modules'), 'dir');
  return dir;
}

// Runs the frozen replays the way a host's CI does: plain Playwright, its own config, no model anywhere.
function replay(dir) {
  const env = Object.fromEntries(Object.entries(process.env).filter(([k]) => !/^(TEST_|PW_|PLAYWRIGHT_(?!BROWSERS_PATH))/.test(k)));
  const cli = path.join(root, 'node_modules', '@playwright', 'test', 'cli.js');
  return new Promise((resolve) => {
    const child = spawn(process.execPath, [cli, 'test', '--config', 'e2e/frozen/playwright.config.ts'], { cwd: dir, env });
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

    const spec = await readFile(path.join(dir, 'e2e', 'frozen', 'gear-desk-clean.spec.ts'), 'utf8');
    for (const f of ['gear-desk-clean.spec.ts', 'frozen.ts', 'playwright.config.ts']) {
      expect((await readFile(path.join(dir, 'e2e', 'frozen', f), 'utf8')).split('\n')[0]).toBe(`// ${HEADER}`);
    }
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
  });

  test('the CLI freezes from the host root, and refuses with the reason and exit 1', async () => {
    const run = (dir, args) => new Promise((resolve) => {
      const child = spawn(process.execPath, [path.join(root, 'freeze.mjs'), ...args], { cwd: dir });
      let out = '';
      child.stdout.on('data', (d) => (out += d));
      child.stderr.on('data', (d) => (out += d));
      child.on('close', (code) => resolve({ code, out }));
    });
    const ok = await run(await host(), ['gear-desk-clean', '--serve', 'site']);
    expect(ok.code, ok.out).toBe(0);
    expect(ok.out).toContain('Froze "gear-desk-clean": 4 steps, done-when met at step 4.');
    const no = await run(await host((l) => { l.outcome = 'stuck'; }), ['gear-desk-clean', '--serve', 'site']);
    expect(no.code).toBe(1);
    expect(no.out).toContain('Not frozen: The walk did not pass: its outcome is "stuck".');
  });

  test('an existing replay is never overwritten', async () => {
    const dir = await host();
    await freeze({ root: dir, slug: 'gear-desk-clean', serve: 'site' });
    await expect(freeze({ root: dir, slug: 'gear-desk-clean', serve: 'site' })).rejects.toThrow(/only replaced by re-freezing/);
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
