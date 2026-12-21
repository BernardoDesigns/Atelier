import { test, expect } from '@playwright/test';
import { execFile, spawn } from 'node:child_process';
import { access, mkdir, readFile, writeFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { mkTmp, cleanupTmp } from './helpers.mjs';
import { startWalk, comesToRest, prepareWalk, runScript, validateWalkPlan, loadWalkPlan, redirectLeaves, PlanError } from '../src/walk.mjs';

test.afterAll(cleanupTmp);
test.setTimeout(90000);

const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(here, '..');
const W = (f) => path.join(here, 'fixtures', 'walk', f);
const mcpFile = path.join(root, 'walk-mcp.mjs');
const cliFile = path.join(root, 'walk.mjs');
const json = async (f) => JSON.parse(await readFile(f, 'utf8'));

// The committed plan for a fixture, pointed at an absolute fixtures folder and a temp output folder.
async function planFor(name, over = {}) {
  const dir = await mkTmp();
  const plan = { ...(await json(W(`${name}.walk-plan.json`))), fixturesDir: W(name), out: path.join(dir, 'walk'), ...over };
  return { plan, dir, slugDir: path.join(dir, 'walk', plan.slug) };
}
const probePlan = async (folder, over = {}) => {
  const dir = await mkTmp();
  const plan = { slug: `probe-${folder}`, baseUrl: 'http://fixture.test', fixturesDir: W(folder), task: 'Look around.', out: path.join(dir, 'walk'), ...over };
  return { plan, dir, slugDir: path.join(dir, 'walk', plan.slug) };
};
const open = (plan) => startWalk(plan, { allowOutside: true });
const readLog = (slugDir) => json(path.join(slugDir, 'log.json'));
const exists = (f) => access(f).then(() => true, () => false);
const isPng = (buf) => buf.subarray(0, 8).equals(Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]));
const stripTimes = (log) => ({ ...log, startedAt: 'T', endedAt: 'T' });
const refOf = (text, role, name) => new RegExp(`\\[(e\\d+)\\] ${role} "${name}"`).exec(text)?.[1];
const DONE_TEXT = 'Saved. Overdue alerts: email only.';
// One acting step on a control picked by role and name from the latest view.
const act = (walk, tool, role, name, extra = {}) => {
  const hit = walk.find({ role, name });
  if (!hit) throw new Error(`nothing on screen matches ${role} "${name}"`);
  return walk[tool]({ ref: hit.ref, why: 'test', sure: 'yes', ...extra });
};
const click = (walk, role, name, extra) => act(walk, 'click', role, name, extra);
const toNotifications = async (walk) => {
  await click(walk, 'link', 'Settings');
  await click(walk, 'link', 'Notifications');
};

// 1. plan validation
test.describe('plan validation', () => {
  const good = { slug: 'ok', baseUrl: 'http://localhost:3000', task: 'Do the thing.' };
  const bad = (over, message) => {
    expect(() => validateWalkPlan({ ...good, ...over })).toThrow(PlanError);
    expect(() => validateWalkPlan({ ...good, ...over })).toThrow(message);
  };

  test('a minimal plan gets the defaults', () => {
    const p = validateWalkPlan(good);
    expect(p).toMatchObject({ start: '/', maxSteps: 30, viewport: { width: 1280, height: 800 }, out: '.atelier/walk', doneWhen: null, fixturesDir: null });
  });
  test('a normalised plan validates again unchanged (the server validates twice)', () => {
    const once = validateWalkPlan(good);
    expect(validateWalkPlan(once)).toEqual(once);
  });
  test('each required field', () => {
    for (const k of ['slug', 'baseUrl', 'task']) {
      const p = { ...good };
      delete p[k];
      expect(() => validateWalkPlan(p)).toThrow(`missing "${k}"`);
    }
  });
  test('bad values', () => {
    bad({ slug: 'has space' }, '"slug"');
    bad({ slug: 'a.b' }, '"slug"');
    bad({ baseUrl: 'not a url' }, 'not a URL');
    bad({ baseUrl: 'file:///etc/passwd' }, 'file: URLs are not allowed');
    bad({ baseUrl: 'ftp://x.test' }, 'http or https');
    bad({ task: '   ' }, '"task"');
    bad({ task: 'x'.repeat(601) }, 'too long');
    bad({ start: 'home' }, '"start"');
    bad({ start: '//evil.test/' }, '"start"');
    bad({ maxSteps: 61 }, 'over the ceiling of 60');
    bad({ maxSteps: 0 }, '"maxSteps"');
    bad({ maxSteps: 2.5 }, '"maxSteps"');
    bad({ viewport: { width: 100, height: 800 } }, '"viewport"');
    bad({ out: '../up' }, '"out"');
    bad({ out: '/abs/path' }, '"out"');
    bad({ typo: 1 }, 'unknown key "typo"');
  });
  test('doneWhen', () => {
    bad({ doneWhen: {} }, 'at least one');
    bad({ doneWhen: { text: '' } }, 'doneWhen.text');
    bad({ doneWhen: { url: '/x' } }, 'unknown key "url"');
    bad({ doneWhen: { urlPath: 'done' } }, 'begin with "/"');
    bad({ doneWhen: [] }, '"doneWhen"');
    expect(validateWalkPlan({ ...good, doneWhen: { text: 'Saved', urlPath: '/done' } }).doneWhen).toEqual({ text: 'Saved', urlPath: '/done' });
    bad({ doneWhen: { all: [] } }, 'doneWhen.all');
    bad({ doneWhen: { all: 'Saved' } }, 'doneWhen.all');
    bad({ doneWhen: { all: ['Saved', ' '] } }, 'doneWhen.all');
    bad({ doneWhen: { all: ['Saved', 3] } }, 'doneWhen.all');
    bad({ doneWhen: { text: 'Saved', all: ['Saved'] } }, 'one of text, all or any');
    expect(validateWalkPlan({ ...good, doneWhen: { all: ['Saved', 'Email only'] } }).doneWhen).toEqual({ all: ['Saved', 'Email only'] });
  });
  test('out may leave the tree only with allowOutside', () => {
    expect(validateWalkPlan({ ...good, out: '/tmp/x' }, { allowOutside: true }).out).toBe('/tmp/x');
  });
  test('the committed fixture plans are valid and point at real folders', async () => {
    for (const name of ['clean', 'flawed']) {
      const p = await loadWalkPlan(W(`${name}.walk-plan.json`));
      expect(p.fixturesDir).toBe(`tests/fixtures/walk/${name}`);
      expect(await exists(path.join(root, p.fixturesDir, 'index.html'))).toBe(true);
    }
  });
  test('nothing answering at the base URL fails with the render harness message', async () => {
    const dir = await mkTmp();
    await expect(open({ slug: 'nope', baseUrl: 'http://127.0.0.1:1', task: 'x', out: path.join(dir, 'w') })).rejects.toThrow(/Nothing answering at http:\/\/127\.0\.0\.1:1/);
  });
});

// 2. clean walk
test('clean walk reaches doneWhen with no dead ends and one PNG per step', async () => {
  const { plan, slugDir } = await planFor('clean');
  const walk = await open(plan);
  await runScript(walk, await json(W('clean.script.json')));
  const log = await readLog(slugDir);
  expect(log.outcome).toBe('done');
  expect(log.doneWhen).toEqual({ given: true, metAtStart: false, metAtStep: 4, metAtEnd: true, met: true });
  expect(log.summary).toEqual({ steps: 4, unsure: 0, backtracks: 0, deadEnds: 0, errors: 0, rejected: 0, rejectedAfterEnd: 0 });
  expect(log.rejected).toEqual([]);
  expect(log.steps.map((s) => s.tool)).toEqual(['click', 'click', 'click', 'click']);
  expect(log.steps[0].target).toEqual({ role: 'link', name: 'Settings', visibleLabel: true });
  expect(log.steps[3].urlAfter).toBe('/notifications.html');
  for (const f of ['step-00.png', ...log.steps.map((s) => s.screenshot)]) {
    expect(isPng(await readFile(path.join(slugDir, f))), f).toBe(true);
  }
  expect(log.steps.map((s) => s.screenshot)).toEqual(['step-01.png', 'step-02.png', 'step-03.png', 'step-04.png']);
  await walk.close();
});

// 3. flawed walk
test('flawed walk down the obvious path ends in a dead end and a false done', async () => {
  const { plan, slugDir } = await planFor('flawed');
  const walk = await open(plan);
  await runScript(walk, await json(W('flawed.script.json')));
  const log = await readLog(slugDir);
  expect(log.outcome).toBe('done');
  expect(log.doneWhen).toEqual({ given: true, metAtStart: false, metAtStep: null, metAtEnd: false, met: false });
  expect(log.steps.map((s) => s.tool)).toEqual(['click', 'click', 'scroll', 'back']);
  const scroll = log.steps[2];
  expect(scroll).toMatchObject({ changed: false, notes: ['The page cannot scroll any further down.'] });
  expect(log.steps[1].urlAfter).toBe('/notifications.html');
  expect(log.summary).toEqual({ steps: 4, unsure: 2, backtracks: 1, deadEnds: 1, errors: 0, rejected: 0, rejectedAfterEnd: 0 });
  const back = log.steps[3];
  expect(back).toMatchObject({ urlAfter: '/settings.html', revisit: true, backtrack: true });
  await walk.close();
});

test('the flawed prototype can still be finished by the non-obvious route', async () => {
  const { plan, slugDir } = await planFor('flawed');
  const walk = await open(plan);
  await runScript(walk, await json(W('flawed-detour.script.json')));
  const log = await readLog(slugDir);
  expect(log.doneWhen).toEqual({ given: true, metAtStart: false, metAtStep: 4, metAtEnd: true, met: true });
  expect(log.summary).toEqual({ steps: 4, unsure: 1, backtracks: 0, deadEnds: 0, errors: 0, rejected: 0, rejectedAfterEnd: 0 });
  await walk.close();
});

// 4. the outline
test('the outline lists what a person sees and nothing else', async () => {
  const { plan } = await probePlan('outline');
  const walk = await open(plan);
  const r = await walk.look();
  const t = r.text;
  expect(t).toContain('Task: Look around.');
  expect(t).toContain('heading level 1 "Probe page"');
  expect(t).toContain('button "Go"');
  expect(t).toMatch(/\[e\d+\] button \(no name\)/);
  expect(t).toMatch(/\[e\d+\] button "Disabled thing" \(disabled\)/);
  expect(t).toMatch(/\[e\d+\] textbox "Your name" \(value "Ada"\)/);
  expect(t).toMatch(/\[e\d+\] combobox "Pick one" \(value "Beta"\)/);
  expect(t).toMatch(/\[e\d+\] clickable "Edit details"/);
  expect(t).toContain('status "Heads up, all good"');
  for (const hidden of ['Hidden heading', 'Secret', 'Ghost', 'Aria hidden', 'Invisible', 'Far below']) expect(t, hidden).not.toContain(hidden);
  for (const leak of ['testid', 'data-', 'primary-btn', 'save-btn', 'icon-only', 'clicky', '<', 'class=']) expect(t, leak).not.toContain(leak);
  expect(isPng(r.png)).toBe(true);
  // The element below the fold shows up once the page is scrolled to it.
  let r2;
  for (let i = 0; i < 4 && !(r2 && r2.text.includes('Far below')); i++) {
    r2 = await walk.scroll({ direction: 'down', why: 'see the rest', sure: 'yes' });
  }
  expect(r2.text).toContain('button "Far below"');
  expect(r2.text).not.toContain('Task:');
  await walk.close();
});

// 8. names are what a sighted person reads
test('a control is named by its visible text; what is only announced is said so', async () => {
  const { plan } = await probePlan('outline');
  const walk = await open(plan);
  const t = (await walk.look()).text;
  // aria-label, title, an sr-only span and a hidden labelledby target are not names
  expect(t).toMatch(/\[e\d+\] button \(no visible label\) announced as "Close panel"/);
  expect(t).toMatch(/\[e\d+\] button \(no visible label\) announced as "Help"/);
  expect(t).toMatch(/\[e\d+\] button \(no visible label\) announced as "Delete item"/);
  expect(t).toMatch(/\[e\d+\] button \(no visible label\) announced as "Hidden target"/);
  expect(t).toMatch(/\[e\d+\] link \(no visible label\) announced as "Logo only"/);
  expect(t).toMatch(/\[e\d+\] textbox \(no visible label\) announced as "Quiet field"/);
  // visible text wins, and the aria-label or sr-only part is not mixed in
  expect(t).toContain('button "Save draft"');
  expect(t).not.toContain('Persist');
  expect(t).toContain('button "Open"');
  expect(t).not.toContain('the menu');
  expect(t).toMatch(/\[e\d+\] textbox "Labelled field"/);
  // no accessible name at all
  expect(t).toMatch(/\[e\d+\] button \(no name\)/);
  // the log says when the agent had to act on an unlabelled control
  const close = await act(walk, 'click', 'button', 'Close panel');
  expect(close.isError).toBe(false);
  // the lead line does not read the announced name out as if it were visible
  expect(close.text.split('\n')[0]).toBe('Clicked button (no visible label).');
  const go = await act(walk, 'click', 'button', 'Go');
  expect(go.isError).toBe(false);
  expect(walk.steps.map((s) => s.target)).toEqual([
    { role: 'button', name: 'Close panel', visibleLabel: false },
    { role: 'button', name: 'Go', visibleLabel: true },
  ]);
  await walk.close();
});

// 5. rejections
test('stale refs, missing why or sure, and actions after finish are rejected without a step', async () => {
  const { plan, slugDir } = await planFor('clean');
  const walk = await open(plan);
  await walk.look();
  const stale = await walk.click({ ref: 'e99', why: 'x', sure: 'yes' });
  expect(stale).toMatchObject({ isError: true, rejected: true });
  expect(stale.text).toContain('Call look');
  const noWhy = await walk.click({ ref: 'e1', sure: 'yes' });
  expect(noWhy).toMatchObject({ isError: true, rejected: true });
  expect(noWhy.text).toContain('"why"');
  const noSure = await walk.click({ ref: 'e1', why: 'x' });
  expect(noSure.text).toContain('"sure"');
  expect((await walk.press({ key: 'Hover', why: 'x', sure: 'yes' })).text).toContain('one of: Tab');
  expect((await walk.type({ ref: 'e1', why: 'x', sure: 'yes' })).text).toContain('"text"');
  expect((await walk.finish({ outcome: 'maybe' })).rejected).toBe(true);
  expect(walk.steps.length).toBe(0);
  // every state result shows how much of the cap the turned-away calls have used
  expect((await walk.look()).text).toContain('Rejected calls: 6 of 20');
  const done = await walk.finish({ outcome: 'stuck', note: 'gave up' });
  expect(done.isError).toBe(false);
  for (const r of [await walk.look(), await walk.click({ ref: 'e1', why: 'x', sure: 'yes' }), await walk.finish({ outcome: 'done' })]) {
    expect(r).toMatchObject({ isError: true, rejected: true });
    expect(r.text).toContain('The walk is over');
  }
  const log = await readLog(slugDir);
  expect(log).toMatchObject({ outcome: 'stuck', note: 'gave up' });
  expect(log.steps).toEqual([]);
  expect(log.doneWhen).toEqual({ given: true, metAtStart: false, metAtStep: null, metAtEnd: false, met: false });
  // Every turned-away call is in the log, in order, with no screenshot, and is counted.
  expect(log.rejected.map((r) => r.tool)).toEqual(['click', 'click', 'click', 'press', 'type', 'finish', 'look', 'click', 'finish']);
  expect(log.rejected.every((r) => r.afterStep === 0 && typeof r.reason === 'string' && !('screenshot' in r))).toBe(true);
  expect(log.rejected[0].reason).toContain('Unknown ref');
  expect(log.rejected[7].reason).toContain('The walk is over');
  expect(log.summary).toEqual({ steps: 0, unsure: 0, backtracks: 0, deadEnds: 0, errors: 0, rejected: 6, rejectedAfterEnd: 3 });
  // the calls made after the walk ended are marked
  expect(log.rejected.map((r) => r.afterEnd === true)).toEqual([false, false, false, false, false, false, true, true, true]);
});

test('rejected calls count toward the cap and end the walk as step-cap', async () => {
  const { plan, slugDir } = await planFor('clean', { maxSteps: 3 });
  const walk = await open(plan);
  await walk.look();
  const a = await walk.click({ ref: 'e99', why: 'x', sure: 'yes' });
  const b = await walk.click({ ref: 'e1', sure: 'yes' });
  expect(a.text).not.toContain('The walk is over');
  expect(b.text).not.toContain('The walk is over');
  const c = await walk.press({ key: 'F13', why: 'x', sure: 'yes' });
  expect(c.text).toContain('The walk is over');
  expect(walk.ended).toBe(true);
  const log = await readLog(slugDir);
  expect(log.outcome).toBe('step-cap');
  expect(log.note).toContain('rejected calls');
  expect(log.steps).toEqual([]);
  expect(log.rejected.length).toBe(3);
  expect(log.summary.rejected).toBe(3);
});

test('typing into a field and a disabled control are logged as steps', async () => {
  const { plan, slugDir } = await probePlan('outline');
  const walk = await open(plan);
  const t = (await walk.look()).text;
  const typed = await walk.type({ ref: refOf(t, 'textbox', 'Your name'), text: 'Grace', why: 'name', sure: 'yes' });
  expect(typed.isError).toBe(false);
  expect(typed.text).toContain('value "Grace"');
  const sel = await walk.type({ ref: refOf(typed.text, 'combobox', 'Pick one'), text: 'Alpha', why: 'pick', sure: 'unsure' });
  expect(sel.text).toContain('value "Alpha"');
  const dis = await walk.click({ ref: refOf(sel.text, 'button', 'Disabled thing'), why: 'try it', sure: 'unsure' });
  expect(dis.isError).toBe(true);
  expect(dis.rejected).toBeUndefined();
  await walk.close();
  const log = await readLog(slugDir);
  expect(log.steps[0]).toMatchObject({ tool: 'type', text: 'Grace', changed: true });
  expect(log.steps[2]).toMatchObject({ changed: false, error: expect.stringContaining('disabled') });
  expect(log.summary).toEqual({ steps: 3, unsure: 2, backtracks: 0, deadEnds: 1, errors: 1, rejected: 0, rejectedAfterEnd: 0 });
});

// 6. other origins
test('a link to another origin is blocked and reported, and nothing is fetched', async () => {
  const { plan, slugDir } = await probePlan('origin');
  const walk = await open(plan);
  // Nothing is fetched from the other origin. The refused page navigation is answered locally with a 204.
  const answered = [];
  walk.context.on('response', (res) => answered.push({ url: res.url(), status: res.status() }));
  const t = (await walk.look()).text;
  const r = await walk.click({ ref: refOf(t, 'link', 'Elsewhere'), why: 'follow the link', sure: 'yes' });
  expect(r.isError).toBe(true);
  expect(r.text).toContain('another site');
  expect(r.text).toContain('Page: /\n');
  expect(r.text).toContain('link "Next page"');
  expect(walk.blocked.some((b) => b.nav && b.url.startsWith('https://other.example/page.html'))).toBe(true);
  expect(walk.blocked.some((b) => !b.nav && b.url === 'https://other.example/pixel.png')).toBe(true);
  expect(answered.filter((a) => a.url.includes('other.example') && a.status !== 204)).toEqual([]);
  const ok = await walk.click({ ref: refOf(r.text, 'link', 'Next page'), why: 'same origin is fine', sure: 'yes' });
  expect(ok.isError).toBe(false);
  await walk.close();
  const log = await readLog(slugDir);
  expect(log.steps[0]).toMatchObject({ changed: false, blocked: ['https://other.example/page.html'], urlAfter: '/' });
  expect(log.steps[0].error).toContain('another site');
  expect(log.summary).toMatchObject({ steps: 2, deadEnds: 1, errors: 1, backtracks: 0 });
});

// 7. step cap
test('the step cap ends the walk as step-cap', async () => {
  const { plan, slugDir } = await planFor('clean', { maxSteps: 2 });
  const walk = await open(plan);
  const t = (await walk.look()).text;
  const a = await walk.click({ ref: refOf(t, 'link', 'Settings'), why: 'go', sure: 'yes' });
  expect(a.text).toContain('Step 1 of 2, 1 left.');
  const b = await walk.click({ ref: refOf(a.text, 'link', 'Notifications'), why: 'go', sure: 'yes' });
  expect(b.text).toContain('The walk is over');
  const c = await walk.click({ ref: 'e1', why: 'go', sure: 'yes' });
  expect(c).toMatchObject({ isError: true, rejected: true });
  expect(walk.ended).toBe(true);
  const log = await readLog(slugDir);
  expect(log.outcome).toBe('step-cap');
  expect(log.steps.length).toBe(2);
  expect(log.doneWhen).toMatchObject({ given: true, met: false });
});

// 9. MCP server
function mcp(planFile, { cwd = root, args = ['--allow-outside'] } = {}) {
  const child = spawn(process.execPath, [mcpFile, '--plan', planFile, ...args], { cwd, stdio: ['pipe', 'pipe', 'pipe'] });
  let buf = '';
  let stderr = '';
  const lines = [];
  const waiting = new Map();
  child.stdout.on('data', (d) => {
    buf += d.toString('utf8');
    let i;
    while ((i = buf.indexOf('\n')) >= 0) {
      const line = buf.slice(0, i);
      buf = buf.slice(i + 1);
      lines.push(line);
      let msg;
      try {
        msg = JSON.parse(line);
      } catch {
        continue;
      }
      if (msg.id !== undefined && waiting.has(msg.id)) {
        waiting.get(msg.id)(msg);
        waiting.delete(msg.id);
      }
    }
  });
  child.stderr.on('data', (d) => { stderr += d.toString('utf8'); });
  const exited = new Promise((resolve) => child.on('exit', (code, signal) => resolve({ code, signal })));
  let next = 1;
  const send = (obj) => child.stdin.write(JSON.stringify(obj) + '\n');
  const rpc = (method, params) => new Promise((resolve) => {
    const id = next++;
    waiting.set(id, resolve);
    send({ jsonrpc: '2.0', id, method, params });
  });
  const call = (name, args) => rpc('tools/call', { name, arguments: args });
  return { child, lines, rpc, call, send, exited, stderr: () => stderr, end: () => child.stdin.end() };
}
async function planFile(name, over) {
  const p = await planFor(name, over);
  const file = path.join(p.dir, 'plan.json');
  await writeFile(file, JSON.stringify(p.plan));
  return { ...p, file };
}
const text = (res) => res.result.content.find((c) => c.type === 'text').text;
async function planFileFrom(plan, dir) {
  const file = path.join(dir, 'plan.json');
  await writeFile(file, JSON.stringify(plan));
  return file;
}

test('MCP server: handshake, tools, a look and a click, errors, and a clean shutdown', async () => {
  const { file, slugDir } = await planFile('clean');
  const s = mcp(file);
  const init = await s.rpc('initialize', { protocolVersion: '2025-06-18', capabilities: {}, clientInfo: { name: 'test', version: '0' } });
  expect(init.result).toMatchObject({ protocolVersion: '2025-06-18', capabilities: { tools: {} }, serverInfo: { name: 'atelier-walk' } });
  const other = await s.rpc('initialize', { protocolVersion: '1999-01-01' });
  expect(other.result.protocolVersion).toBe('2025-11-25');
  s.send({ jsonrpc: '2.0', method: 'notifications/initialized' });
  expect((await s.rpc('ping')).result).toEqual({});

  const list = await s.rpc('tools/list');
  const tools = Object.fromEntries(list.result.tools.map((t) => [t.name, t]));
  expect(Object.keys(tools).sort()).toEqual(['back', 'click', 'drag', 'finish', 'look', 'pointer', 'press', 'scroll', 'type']);
  for (const t of Object.values(tools)) expect(t.inputSchema.type).toBe('object');
  expect(tools.pointer.inputSchema.required).toEqual(['why', 'sure']);
  expect(tools.drag.inputSchema.required).toEqual(['by', 'why', 'sure']);
  for (const n of ['click', 'type', 'press', 'scroll', 'pointer', 'drag', 'back']) {
    expect(tools[n].inputSchema.required, n).toEqual(expect.arrayContaining(['why', 'sure']));
    expect(tools[n].inputSchema.properties.sure.enum).toEqual(['yes', 'unsure']);
  }
  expect(tools.click.inputSchema.required).toContain('ref');
  expect(tools.type.inputSchema.required).toEqual(expect.arrayContaining(['ref', 'text']));
  expect(tools.press.inputSchema.required).toContain('key');
  expect(tools.scroll.inputSchema.required).toContain('direction');
  expect(tools.look.inputSchema.required).toEqual([]);
  expect(tools.finish.inputSchema.required).toEqual(['outcome']);

  const look = await s.call('look', {});
  expect(look.result.isError).toBeUndefined();
  const [image, body] = look.result.content;
  expect(image).toMatchObject({ type: 'image', mimeType: 'image/png' });
  expect(isPng(Buffer.from(image.data, 'base64'))).toBe(true);
  expect(body.type).toBe('text');
  expect(body.text).toContain('Task: Turn off text messages for overdue alerts, then save.');
  const ref = refOf(body.text, 'link', 'Settings');
  expect(ref).toBeTruthy();

  const bare = await s.call('click', { ref });
  expect(bare.result.isError).toBe(true);
  expect(text(bare)).toContain('"why"');
  const click = await s.call('click', { ref, why: 'preferences live there', sure: 'yes' });
  expect(click.result.isError).toBeUndefined();
  expect(text(click)).toContain('Page: /settings.html');
  expect(click.result.content[0].type).toBe('image');

  const unknownMethod = await s.rpc('resources/list');
  expect(unknownMethod.error.code).toBe(-32601);
  const unknownTool = await s.call('hover', {});
  expect(unknownTool.error.code).toBe(-32602);

  s.end();
  const { code } = await s.exited;
  expect(code).toBe(0);
  // Every stdout line is a JSON-RPC message.
  expect(s.lines.length).toBeGreaterThan(8);
  for (const l of s.lines) expect(JSON.parse(l).jsonrpc, l.slice(0, 80)).toBe('2.0');
  // Closing stdin without finish leaves the log, abandoned, with the step so far.
  const log = await readLog(slugDir);
  expect(log.outcome).toBe('abandoned');
  expect(log.steps.length).toBe(1);
  expect(log.doneWhen).toMatchObject({ given: true, met: false });
  // No result the agent saw carries a path, the slug or the plan's folder names.
  for (const t of [text(look), text(bare), text(click)]) {
    for (const leak of [slugDir, path.dirname(slugDir), 'gear-desk-clean', 'fixtures', 'walk.lock']) expect(t, leak).not.toContain(leak);
  }
});

test('MCP server: a bad plan stops it before it speaks, a bad line gets a parse error', async () => {
  const dir = await mkTmp();
  const badFile = path.join(dir, 'bad.json');
  await writeFile(badFile, JSON.stringify({ slug: 'x', baseUrl: 'file:///etc', task: 't' }));
  const s = mcp(badFile);
  const { code } = await s.exited;
  expect(code).toBe(2);
  expect(s.stderr()).toContain('file: URLs are not allowed');
  expect(s.lines).toEqual([]);

  const { file } = await planFile('clean');
  const t = mcp(file);
  t.child.stdin.write('this is not json\n');
  await expect.poll(() => t.lines.length).toBe(1);
  expect(JSON.parse(t.lines[0]).error.code).toBe(-32700);
  t.end();
  expect((await t.exited).code).toBe(0);
});

// 8. killed without finish
test('a walk killed without finish leaves a log marked abandoned with the steps so far', async () => {
  const { file, slugDir } = await planFile('clean');
  const s = mcp(file);
  await s.rpc('initialize', { protocolVersion: '2025-06-18' });
  const look = await s.call('look', {});
  const ref = refOf(text(look), 'link', 'Settings');
  await s.call('click', { ref, why: 'preferences live there', sure: 'unsure' });
  s.child.kill('SIGKILL');
  const { signal } = await s.exited;
  expect(signal).toBe('SIGKILL');
  const log = await readLog(slugDir);
  expect(log.outcome).toBe('abandoned');
  expect(log.steps.length).toBe(1);
  expect(log.summary).toMatchObject({ steps: 1, unsure: 1 });
  expect(await exists(path.join(slugDir, 'step-01.png'))).toBe(true);
});

// 10. CLI
const runWalkCli = (args) => new Promise((resolve) => {
  execFile(process.execPath, [cliFile, ...args], { cwd: root, timeout: 120000 }, (err, stdout, stderr) => {
    resolve({ code: err ? (typeof err.code === 'number' ? err.code : 1) : 0, stdout, stderr });
  });
});

for (const [name, met] of [['clean', true], ['flawed', false]]) {
  test(`CLI scripted walk of ${name}`, async () => {
    const { plan, dir, slugDir } = await planFor(name);
    const planPath = path.join(dir, 'plan.json');
    await writeFile(planPath, JSON.stringify(plan));
    const res = await runWalkCli(['--plan', planPath, '--script', W(`${name}.script.json`), '--allow-outside']);
    expect(res.code, res.stderr).toBe(0);
    const out = JSON.parse(res.stdout);
    expect(out).toMatchObject({ outcome: 'done', doneWhen: { given: true, met } });
    expect(res.stderr).toBe('');
    expect((await readLog(slugDir)).doneWhen.met).toBe(met);
  });
}

test('CLI exit codes: a rejected script action is 1, a bad plan or missing script is 2', async () => {
  const { plan, dir } = await planFor('clean');
  const planPath = path.join(dir, 'plan.json');
  await writeFile(planPath, JSON.stringify(plan));
  const scriptPath = path.join(dir, 'bad-script.json');
  await writeFile(scriptPath, JSON.stringify([{ tool: 'click', ref: 'e1' }]));
  const rejected = await runWalkCli(['--plan', planPath, '--script', scriptPath, '--allow-outside']);
  expect(rejected.code).toBe(1);
  expect(rejected.stderr).toContain('"why"');
  const badPlan = path.join(dir, 'bad-plan.json');
  await writeFile(badPlan, JSON.stringify({ ...plan, maxSteps: 99 }));
  const res = await runWalkCli(['--plan', badPlan, '--script', W('clean.script.json'), '--allow-outside']);
  expect(res.code).toBe(2);
  expect(res.stderr).toContain('over the ceiling');
  expect((await runWalkCli(['--plan', planPath])).code).toBe(2);
});

// 11. determinism
test('the same scripted walk twice gives the same log apart from timestamps', async () => {
  const logs = [];
  for (let i = 0; i < 2; i++) {
    const { plan, slugDir } = await planFor('flawed');
    const walk = await open(plan);
    await runScript(walk, await json(W('flawed.script.json')));
    await walk.close();
    logs.push(stripTimes(await readLog(slugDir)));
  }
  expect(logs[0]).toEqual(logs[1]);
});

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

// ---- doneWhen ----
test('doneWhen that already holds at the start measures nothing: met null, invalid, and a warning', async () => {
  const { plan, slugDir } = await planFor('clean', { doneWhen: { text: 'Gear Desk' } });
  const warnings = [];
  const walk = await startWalk(plan, { allowOutside: true, onWarn: (m) => warnings.push(m) });
  await runScript(walk, await json(W('clean.script.json')));
  const log = await readLog(slugDir);
  expect(log.outcome).toBe('done');
  expect(log.doneWhen).toMatchObject({ given: true, metAtStart: true, met: null, invalid: 'held before the first step' });
  expect(warnings.length).toBe(1);
  expect(warnings[0]).toContain('already held');
});

test('CLI says on stderr when doneWhen held before the first step, and the walk still runs', async () => {
  const { plan, dir } = await planFor('clean', { doneWhen: { text: 'Gear Desk' } });
  const planPath = await planFileFrom(plan, dir);
  const res = await runWalkCli(['--plan', planPath, '--script', W('clean.script.json'), '--allow-outside']);
  expect(res.code, res.stderr).toBe(0);
  expect(res.stderr).toContain('doneWhen already held');
  expect(JSON.parse(res.stdout)).toMatchObject({ outcome: 'done', doneWhen: { met: null, invalid: 'held before the first step' } });
});

// doneWhen.all: the SPEC's Core task done when: "A" + "B". Every string has to be on the page at once.
for (const [label, all, met, atStep] of [
  ['both strings on the page', ['Saved.', 'Overdue alerts: email only.'], true, 4],
  ['one string never on the page', ['Saved.', 'Overdue alerts: never'], false, null],
]) {
  test(`doneWhen.all with ${label} is met ${met}`, async () => {
    const { plan, slugDir } = await planFor('clean', { doneWhen: { all } });
    await runScript(await open(plan), await json(W('clean.script.json')));
    expect((await readLog(slugDir)).doneWhen).toEqual({ given: true, metAtStart: false, metAtStep: atStep, metAtEnd: met, met });
  });
}
test('doneWhen.all counts only visible text, like text', async () => {
  const { plan, slugDir } = await probePlan('hidden-done', { doneWhen: { all: ['All finished', 'Reveal'] } });
  const walk = await open(plan);
  await walk.look();
  await click(walk, 'button', 'Reveal');
  await walk.finish({ outcome: 'done' });
  expect((await readLog(slugDir)).doneWhen).toMatchObject({ metAtStart: false, metAtStep: 1, met: true });
});

test('text that is not visible does not count, and a paragraph-only change is a change', async () => {
  const { plan, slugDir } = await probePlan('hidden-done', { doneWhen: { text: 'All finished' } });
  const walk = await open(plan);
  await walk.look();
  const nothing = await click(walk, 'button', 'Nothing');
  expect(nothing.text).toContain('Nothing on the page seemed to change.');
  const reveal = await click(walk, 'button', 'Reveal');
  expect(reveal.isError).toBe(false);
  await walk.finish({ outcome: 'done' });
  const log = await readLog(slugDir);
  // hidden, aria-hidden, sr-only, opacity 0, visibility hidden, off-screen, display none and zero-size copies
  // of the text were on the page from the start and none of them counted
  expect(log.doneWhen).toEqual({ given: true, metAtStart: false, metAtStep: 2, metAtEnd: true, met: true });
  expect(log.steps.map((s) => s.changed)).toEqual([false, true]);
  expect(log.summary).toMatchObject({ steps: 2, deadEnds: 1 });
});

// Motion-lab finding 11. A pinned build-up: every line is in the page from the start, waiting behind its row's
// clip edge, and scrolling brings them up one by one.
const scrollDown = (walk) => walk.scroll({ direction: 'down', why: 'see more', sure: 'yes' });
test('a pinned build-up is walked in short scrolls, shot as it stands, and done only when the text is really on screen', async () => {
  const { plan, slugDir } = await probePlan('scrub-pin', { doneWhen: { all: ['The Process'] } });
  const walk = await open(plan);
  await walk.look();
  const first = await scrollDown(walk);
  expect(first.text).toContain('That was a short scroll, a quarter of the screen: this part of the page changes as it scrolls. It cost half a step.');
  expect(first.text).toContain('Step 0.5 of 30, 29.5 left.');
  expect(first.text).not.toContain('Nothing on the page seemed to change.');
  for (let i = 1; i < 10; i++) await scrollDown(walk);
  await walk.finish({ outcome: 'done' });
  const log = await readLog(slugDir);
  // The caption rises at 80 to 90 percent of the pin: ten quarter-screen scrolls in, not one. Not at the start,
  // where it only touches the clip edge, and the last step and the end agree.
  expect(log.doneWhen).toEqual({ given: true, metAtStart: false, metAtStep: 10, metAtEnd: true, met: true });
  expect(log.steps.every((s) => s.short === true && s.changed === true)).toBe(true);
  expect(log.summary).toMatchObject({ steps: 10, deadEnds: 0 });
  // The shots show the stages: the first one is not the finished build-up the old shots jumped to.
  const shot = (n) => readFile(path.join(slugDir, `step-${n}.png`));
  const [one, five, ten] = await Promise.all([shot('01'), shot('05'), shot('10')]);
  expect(one.equals(ten)).toBe(false);
  expect(five.equals(ten)).toBe(false);
});

for (const [text, why] of [['After the story.', 'below the fold'], ['Cut by a clip path', 'cut away by a clip-path inset']]) {
  test(`doneWhen text that is ${why} is not seen`, async () => {
    const { plan, slugDir } = await probePlan('scrub-pin', { doneWhen: { text } });
    const walk = await open(plan);
    await walk.look();
    await walk.finish({ outcome: 'done' });
    expect((await readLog(slugDir)).doneWhen).toEqual({ given: true, metAtStart: false, metAtStep: null, metAtEnd: false, met: false });
  });
}

test('a short scroll is half a step against the cap', async () => {
  const { plan, slugDir } = await probePlan('scrub-pin', { maxSteps: 2 });
  const walk = await open(plan);
  await walk.look();
  for (let i = 0; i < 3; i++) expect((await scrollDown(walk)).text).not.toContain('The walk is over.');
  expect((await scrollDown(walk)).text).toContain('That was the last step you were allowed. The walk is over.');
  expect(await readLog(slugDir)).toMatchObject({ outcome: 'step-cap', summary: { steps: 4 } });
});

// Motion-lab finding 18. A hover answer and a pointer follower: neither shows until a pointer is over it.
const point = (walk, args) => walk.pointer({ why: 'see what answers', sure: 'yes', ...args });
test('pointer moves to a control or a point: a hover shows, a follower follows, and a look-only change counts', async () => {
  const { plan, slugDir } = await probePlan('pointer', { doneWhen: { text: 'Ships in two days' } });
  const walk = await open(plan);
  await walk.look();
  const left = await point(walk, { x: 25, y: 50 });
  expect(left.text).toContain('Moved the pointer to 25 across, 50 down (percent of the screen).');
  expect(left.text).not.toContain('Nothing on the page seemed to change.');
  // Same half, so no text changes: only the dot moves, and it is aria-hidden. The screen still changed.
  const same = await point(walk, { x: 40, y: 60 });
  expect(same.text).not.toContain('Nothing on the page seemed to change.');
  // The move is made in steps, so on its way out the dot is dragged to the field's edge. Below the field nothing
  // answers, and the dot stays where it was left.
  expect((await point(walk, { x: 40, y: 95 })).text).not.toContain('Nothing on the page seemed to change.');
  expect((await point(walk, { x: 60, y: 95 })).text).toContain('Nothing on the page seemed to change.');
  const over = await act(walk, 'pointer', 'button', 'Delivery');
  expect(over.text).toContain('Moved the pointer over button "Delivery".');
  await walk.finish({ outcome: 'done' });
  const log = await readLog(slugDir);
  expect(log.steps.map((s) => [s.tool, s.changed])).toEqual([['pointer', true], ['pointer', true], ['pointer', true], ['pointer', false], ['pointer', true]]);
  expect(log.steps[0]).toMatchObject({ at: { x: 25, y: 50 }, target: null });
  expect(log.steps[4].target).toEqual({ role: 'button', name: 'Delivery', visibleLabel: true });
  expect(log.doneWhen).toEqual({ given: true, metAtStart: false, metAtStep: 5, metAtEnd: true, met: true });
  expect(log.summary).toMatchObject({ steps: 5, deadEnds: 1 });
  // The shot is taken with the pointer still there: the hover answer is in it.
  expect((await readFile(path.join(slugDir, 'step-05.png'))).equals(await readFile(path.join(slugDir, 'step-04.png')))).toBe(false);
});

test('pointer needs a ref or a point, never both, and a script can find its control by name', async () => {
  const { plan, slugDir } = await probePlan('pointer');
  const walk = await open(plan);
  await walk.look();
  for (const bad of [{}, { x: 50 }, { x: 50, y: 101 }, { x: '50', y: 50 }]) {
    expect((await point(walk, bad)).text).toContain('pointer needs "ref" from the latest view, or "x" and "y"');
  }
  expect((await point(walk, { ref: walk.find({ role: 'button', name: 'Delivery' }).ref, x: 1, y: 1 })).text).toContain('not both');
  await runScript(walk, [
    { tool: 'pointer', find: { role: 'button', name: 'Delivery' }, why: 'hover it', sure: 'yes' },
    { tool: 'pointer', x: 75, y: 50, why: 'the other half', sure: 'yes' },
    { tool: 'finish', outcome: 'done' },
  ]);
  expect(await readLog(slugDir)).toMatchObject({ summary: { steps: 2, rejected: 5, deadEnds: 0 } });
});

// Motion-lab findings 26 and 27, the walker's side: a carousel is moved by a drag and by arrow keys. The fixture is
// the render harness's (tests/fixtures/press-drag), walked to its last card.
const stripPlan = async (start = '/strip.html') => {
  const dir = await mkTmp();
  const plan = { slug: 'strip', baseUrl: 'http://fixture.test', start, fixturesDir: path.join(here, 'fixtures', 'press-drag'), task: 'Get to the last card.', out: path.join(dir, 'walk'), doneWhen: { text: 'Card 3 of 3' } };
  return { plan, slugDir: path.join(dir, 'walk', 'strip') };
};
const drag = (walk, args) => walk.drag({ why: 'bring the next card in', sure: 'yes', ...args });
const walkStrip = async (start) => {
  const { plan, slugDir } = await stripPlan(start);
  const walk = await open(plan);
  await walk.look();
  const texts = [];
  // Too short to step a card: the track goes with the hand and glides back.
  texts.push((await drag(walk, { x: 15, y: 10, by: [-30, 0] })).text);
  texts.push((await drag(walk, { x: 15, y: 10, by: [-120, 0] })).text);
  // The drag's press left focus on the strip, so the key goes to it.
  texts.push((await walk.press({ key: 'ArrowRight', why: 'one more card', sure: 'yes' })).text);
  await walk.finish({ outcome: 'done' });
  const shots = await Promise.all([1, 2, 3].map((n) => readFile(path.join(slugDir, `step-0${n}.png`))));
  return { texts, shots, log: await readLog(slugDir) };
};
test('a carousel is walked to its last card by a drag and an arrow key, and every look is taken at rest', async () => {
  const { texts, shots, log } = await walkStrip('/strip.html?slow');
  expect(texts[0]).toContain('Dragged from 15 across, 10 down (percent of the screen) by -30px across, 0px down.');
  // ?slow glides back by script over 2 seconds. A look taken before the track is at rest would show it on its way
  // and count as a change.
  expect(texts[0]).toContain('Nothing on the page seemed to change.');
  expect(texts[1]).not.toContain('Nothing on the page seemed to change.');
  expect(log.steps.map((s) => [s.tool, s.changed])).toEqual([['drag', false], ['drag', true], ['press', true]]);
  expect(log.steps[1]).toMatchObject({ at: { x: 15, y: 10 }, by: [-120, 0], target: null });
  expect(log.steps[2]).toMatchObject({ key: 'ArrowRight' });
  expect(log.doneWhen).toEqual({ given: true, metAtStart: false, metAtStep: 3, metAtEnd: true, met: true });
  expect(log.summary).toMatchObject({ steps: 3, deadEnds: 1 });
  // The same walk on the 320ms CSS glide gives the same three pictures: each was taken with the track at its card.
  const fast = await walkStrip('/strip.html');
  for (const n of [0, 1, 2]) expect(shots[n].equals(fast.shots[n]), `step ${n + 1}`).toBe(true);
  expect(shots[1].equals(shots[2])).toBe(false);
});

test('a page that never comes to rest says so on the drag and the key step, and a page that does says nothing', async () => {
  const { plan, slugDir } = await stripPlan('/strip.html?restless');
  const walk = await open(plan);
  await walk.look();
  const dragged = await drag(walk, { x: 15, y: 10, by: [-120, 0] });
  expect(dragged.text).toContain('The page did not settle after the drag, 3 s: it was still changing when this was taken.');
  await walk.press({ key: 'ArrowRight', why: 'one more card', sure: 'yes' });
  await walk.finish({ outcome: 'done' });
  const log = await readLog(slugDir);
  expect(log.steps.map((s) => s.notes)).toEqual([
    ['The page did not settle after the drag, 3 s: it was still changing when this was taken.'],
    ['The page did not settle after the key press, 3 s: it was still changing when this was taken.'],
  ]);
  expect(log.doneWhen).toMatchObject({ metAtStep: 2, met: true });
  const calm = await walkStrip('/strip.html?slow');
  expect(calm.log.steps.map((s) => s.notes)).toEqual([undefined, undefined, undefined]);
});

test('rest is three pictures alike, so the two sides of a pulse are not taken for rest', async () => {
  // Each letter is one picture.
  const rest = (pictures, ms) => {
    let i = 0;
    return comesToRest(async () => Buffer.from(pictures[Math.min(i++, pictures.length - 1)]), { ms, gap: 1 }).then((rested) => [rested, i]);
  };
  expect(await rest('ABBCDDEFFF', 5000)).toEqual([true, 10]);
  expect(await rest('AAA', 5000)).toEqual([true, 3]);
  // Out of time at once: one picture is taken and nothing is alike, so it did not rest.
  expect(await rest('AB', 0)).toEqual([false, 1]);
  let n = 0;
  expect(await comesToRest(async () => Buffer.from(String(Math.floor(n++ / 2))), { ms: 60, gap: 1 })).toBe(false);
});

test('drag needs a start and a whole-pixel offset, and a script can run it', async () => {
  const { plan, slugDir } = await stripPlan();
  const walk = await open(plan);
  await walk.look();
  expect((await drag(walk, { by: [-120, 0] })).text).toContain('drag needs "ref" from the latest view, or "x" and "y"');
  for (const by of [undefined, [0, 0], [1.5, 0], [-120], [2001, 0], '-120, 0']) {
    expect((await drag(walk, { x: 15, y: 10, by })).text, String(by)).toContain('drag needs "by": [dx, dy], whole pixels across and down, up to 2000 each, not both 0.');
  }
  await runScript(walk, [
    { tool: 'drag', x: 15, y: 10, by: [-120, 0], why: 'next card', sure: 'yes' },
    { tool: 'drag', x: 15, y: 10, by: [-120, 0], why: 'last card', sure: 'yes' },
    { tool: 'finish', outcome: 'done' },
  ]);
  expect(await readLog(slugDir)).toMatchObject({ summary: { steps: 2, rejected: 7, deadEnds: 0 }, doneWhen: { metAtStep: 2, met: true } });
});

// The re-test of motion-lab finding 18. Two sections look alike and only the lower one answers the pointer.
test('a pointer that changes nothing on a long page says how much page is left, until the part that answers', async () => {
  const { plan, slugDir } = await probePlan('pointer-long');
  const walk = await open(plan);
  await walk.look();
  const MORE = 'There is more of this page below: about 3 more screens. What answers to the pointer may be further down. Scroll on and try it there.';
  const top = await point(walk, { x: 50, y: 50 });
  expect(top.text).toContain('Nothing on the page seemed to change.');
  expect(top.text).toContain(MORE);
  // 2400px of page below an 800px screen, at 600px a scroll: four scrolls reach the end.
  for (let i = 0; i < 4; i++) await walk.scroll({ direction: 'down', why: 'go on down the page', sure: 'yes' });
  const low = await point(walk, { x: 40, y: 40 });
  expect(low.text).not.toContain('Nothing on the page seemed to change.');
  expect(low.text).not.toContain('more of this page below');
  // At the end of the page a pointer that changes nothing is a plain dead end: there is nowhere left to send it.
  await point(walk, { x: 40, y: 40 });
  const still = await point(walk, { x: 40, y: 40 });
  expect(still.text).toContain('Nothing on the page seemed to change.');
  expect(still.text).not.toContain('more of this page below');
  await walk.finish({ outcome: 'done' });
  const log = await readLog(slugDir);
  expect(log.steps[0].notes).toEqual([MORE]);
  expect(log.steps[5]).toMatchObject({ tool: 'pointer', changed: true });
  expect(log.steps[5].notes).toBeUndefined();
});

for (const [selector, heldAtStart] of [['.sr', false], ['#hidden-box', false], ['#shown', true]]) {
  test(`doneWhen selector ${selector} means a visible element`, async () => {
    const { plan, slugDir } = await probePlan('hidden-done', { doneWhen: { selector } });
    const walk = await open(plan);
    await walk.look();
    await walk.finish({ outcome: 'done' });
    const log = await readLog(slugDir);
    expect(log.doneWhen.metAtStart).toBe(heldAtStart);
    expect(log.doneWhen.met).toBe(heldAtStart ? null : false);
  });
}

test('saving then leaving the page is still done', async () => {
  const { plan, slugDir } = await planFor('clean');
  const walk = await open(plan);
  const script = (await json(W('clean.script.json'))).slice(0, -1);
  script.push({ tool: 'click', find: { role: 'link', name: 'Inventory' }, why: 'leave', sure: 'yes' }, { tool: 'finish', outcome: 'done' });
  await runScript(walk, script);
  const log = await readLog(slugDir);
  expect(log.doneWhen).toEqual({ given: true, metAtStart: false, metAtStep: 4, metAtEnd: false, met: true });
  expect(log.summary.steps).toBe(5);
});

test('saving something other than the task is not done', async () => {
  const flawed = await planFor('flawed');
  const w1 = await open(flawed.plan);
  await w1.look();
  await click(w1, 'link', 'Settings');
  await click(w1, 'link', 'Desk rules');
  await act(w1, 'type', 'spinbutton', 'Grace days before a late fee', { text: '5' });
  const saved = await click(w1, 'button', 'Save');
  expect(saved.text).toContain('status "Saved. Overdue alerts: text messages and email."');
  await w1.finish({ outcome: 'done' });
  expect(await readLog(flawed.slugDir)).toMatchObject({ doneWhen: { metAtStep: null, met: false } });

  const clean = await planFor('clean');
  const w2 = await open(clean.plan);
  await w2.look();
  await toNotifications(w2);
  await click(w2, 'switch', 'Email');
  const saved2 = await click(w2, 'button', 'Save');
  expect(saved2.text).toContain('status "Saved. Overdue alerts: text messages only."');
  await w2.finish({ outcome: 'done' });
  expect(await readLog(clean.slugDir)).toMatchObject({ doneWhen: { metAtStep: null, met: false } });
});

test('the clean confirmation names the result', async () => {
  const { plan } = await planFor('clean');
  const walk = await open(plan);
  await walk.look();
  await toNotifications(walk);
  await click(walk, 'switch', 'Text messages');
  const saved = await click(walk, 'button', 'Save');
  expect(saved.text).toContain(`status "${DONE_TEXT}"`);
  await walk.close();
});

// ---- focus, changed, backtracks ----
test('Tab is not a dead end and the outline shows where focus is', async () => {
  const { plan, slugDir } = await planFor('clean');
  const walk = await open(plan);
  expect((await walk.look()).text).toContain('Focus: nowhere in particular.');
  const r = await walk.press({ key: 'Tab', why: 'move on', sure: 'yes' });
  expect(r.text).toContain('Focus: [e1] link "Inventory" (current)');
  expect(r.text).toContain('[e1] link "Inventory" (current, focused)');
  const r2 = await walk.press({ key: 'Tab', why: 'move on', sure: 'yes' });
  expect(r2.text).toContain('Focus: [e2] link "Settings"');
  await walk.close();
  const log = await readLog(slugDir);
  expect(log.steps.map((s) => s.changed)).toEqual([true, true]);
  expect(log.summary).toMatchObject({ steps: 2, deadEnds: 0, backtracks: 0 });
});

test('scrolling down then up is no backtrack, and a scroll that cannot move is a dead end that says so', async () => {
  const { plan, slugDir } = await probePlan('outline');
  const walk = await open(plan);
  await walk.look();
  await walk.scroll({ direction: 'down', why: 'more', sure: 'yes' });
  await walk.scroll({ direction: 'up', why: 'back to the top', sure: 'yes' });
  const stuck = await walk.scroll({ direction: 'up', why: 'again', sure: 'unsure' });
  expect(stuck.text).toContain('The page cannot scroll any further up.');
  await walk.close();
  const log = await readLog(slugDir);
  expect(log.steps.map((s) => s.changed)).toEqual([true, true, false]);
  expect(log.steps[1]).toMatchObject({ revisit: true, backtrack: false });
  expect(log.summary).toEqual({ steps: 3, unsure: 1, backtracks: 0, deadEnds: 1, errors: 0, rejected: 0, rejectedAfterEnd: 0 });
});

test('a switch on then off is no backtrack', async () => {
  const { plan, slugDir } = await planFor('clean');
  const walk = await open(plan);
  await walk.look();
  await toNotifications(walk);
  await click(walk, 'switch', 'Text messages');
  await click(walk, 'switch', 'Text messages');
  await walk.close();
  const log = await readLog(slugDir);
  expect(log.steps[3]).toMatchObject({ changed: true, revisit: true, backtrack: false });
  expect(log.summary).toEqual({ steps: 4, unsure: 0, backtracks: 0, deadEnds: 0, errors: 0, rejected: 0, rejectedAfterEnd: 0 });
});

test('Settings, Notifications, then Settings again by its link is one backtrack', async () => {
  const { plan, slugDir } = await planFor('clean');
  const walk = await open(plan);
  await walk.look();
  await toNotifications(walk);
  await click(walk, 'link', 'Settings');
  await walk.close();
  const log = await readLog(slugDir);
  expect(log.steps.map((s) => s.backtrack)).toEqual([false, false, true]);
  expect(log.steps[2]).toMatchObject({ tool: 'click', urlAfter: '/settings.html' });
  expect(log.summary).toMatchObject({ steps: 3, backtracks: 1, deadEnds: 0 });
});

// ---- hangs ----
test('a page that stops responding is logged as a step error and the walk goes on', async () => {
  const { plan, slugDir } = await probePlan('busy');
  const walk = await open(plan);
  await walk.look();
  const r = await click(walk, 'button', 'Freeze');
  expect(r.isError).toBe(true);
  expect(r.text).toContain('stopped responding');
  expect(r.text).toContain('button "Freeze"');
  const next = await click(walk, 'link', 'Next page');
  expect(next.isError).toBe(false);
  expect(next.text).toContain('Page: /next.html');
  await walk.close();
  const log = await readLog(slugDir);
  expect(log.steps[0].error).toContain('stopped responding');
  expect(log.summary).toMatchObject({ steps: 2, errors: 1, deadEnds: 1 });
});

test('SIGTERM with an action in flight exits within a few seconds and leaves the log', async () => {
  const p = await probePlan('busy');
  const file = await planFileFrom(p.plan, p.dir);
  const s = mcp(file);
  await s.rpc('initialize', { protocolVersion: '2025-06-18' });
  const look = await s.call('look', {});
  const ref = refOf(text(look), 'button', 'Freeze');
  s.call('click', { ref, why: 'press it', sure: 'yes' });
  await sleep(500);
  const t0 = Date.now();
  s.child.kill('SIGTERM');
  const { code } = await s.exited;
  expect(code).toBe(0);
  expect(Date.now() - t0).toBeLessThan(10000);
  const log = await readLog(p.slugDir);
  expect(log.outcome).toBe('abandoned');
  expect(log.steps).toEqual([]);
  // the dropped action is not silent
  expect(log.note).toContain('still in flight');
  expect(log.note).toContain('click');
});

test('Enter on a control that freezes the page is a stopped-responding step, and the walk goes on', async () => {
  const { plan, slugDir } = await probePlan('busy');
  const walk = await open(plan);
  await walk.look();
  const tab = await walk.press({ key: 'Tab', why: 'reach the button', sure: 'yes' });
  expect(tab.text).toContain('Focus: [e1] button "Freeze"');
  const enter = await walk.press({ key: 'Enter', why: 'press it', sure: 'yes' });
  expect(enter.isError).toBe(true);
  expect(enter.text).toContain('stopped responding');
  expect(enter.text).toContain('Anything entered on the page was lost.');
  const next = await click(walk, 'link', 'Next page');
  expect(next.isError).toBe(false);
  await walk.close();
  const log = await readLog(slugDir);
  expect(log.steps.map((s) => s.tool)).toEqual(['press', 'press', 'click']);
  expect(log.steps[1].error).toContain('stopped responding');
  expect(log.summary).toMatchObject({ steps: 3, errors: 1 });
});

// ---- text that changes by itself, clipping, hash routes ----
test('text that changes by itself does not hide a dead end', async () => {
  const { plan, slugDir } = await probePlan('clock');
  const walk = await open(plan);
  await walk.look();
  // a real agent takes seconds between calls; the clock has moved on by the time it acts
  await sleep(1300);
  const dead = await click(walk, 'button', 'Dead');
  expect(dead.text).toContain('Nothing on the page seemed to change.');
  await sleep(1300);
  const work = await click(walk, 'button', 'Work');
  expect(work.isError).toBe(false);
  await walk.close();
  const log = await readLog(slugDir);
  expect(log.steps.map((s) => s.changed)).toEqual([false, true]);
  expect(log.steps.map((s) => s.liveText)).toEqual([true, true]);
  expect(log.summary).toMatchObject({ steps: 2, deadEnds: 1 });
});

test('text clipped by an ancestor is not visible until it is shown', async () => {
  const { plan, slugDir } = await probePlan('hidden-done', { doneWhen: { text: 'Panel text' } });
  const walk = await open(plan);
  const first = await walk.look();
  expect(first.text).toContain('button "Expand"');
  await click(walk, 'button', 'Expand');
  await walk.finish({ outcome: 'done' });
  const log = await readLog(slugDir);
  expect(log.doneWhen).toEqual({ given: true, metAtStart: false, metAtStep: 1, metAtEnd: true, met: true });
});

test('a hash route is a place for backtracks', async () => {
  const { plan, slugDir } = await probePlan('hash');
  const walk = await open(plan);
  await walk.look();
  await click(walk, 'link', 'Settings view');
  await click(walk, 'link', 'Profile view');
  await click(walk, 'link', 'Settings view');
  await walk.close();
  const log = await readLog(slugDir);
  expect(log.steps.map((s) => s.backtrack)).toEqual([false, false, true]);
  expect(log.steps[0].urlAfter).toBe('/#/settings');
  expect(log.summary).toMatchObject({ steps: 3, backtracks: 1 });
});

test('a plain in-page anchor is not a place', async () => {
  const { plan, slugDir } = await probePlan('hash');
  const walk = await open(plan);
  await walk.look();
  await click(walk, 'link', 'Top anchor');
  await click(walk, 'link', 'Bottom anchor');
  await walk.close();
  const log = await readLog(slugDir);
  expect(log.steps.map((s) => s.backtrack)).toEqual([false, false]);
  expect(log.summary.backtracks).toBe(0);
});

test('two walks starting together on a stale lock: exactly one gets it', async () => {
  const { plan, slugDir } = await planFor('clean');
  await mkdir(slugDir, { recursive: true });
  await writeFile(path.join(slugDir, 'walk.lock'), '4194300');
  const results = await Promise.allSettled([prepareWalk(plan, { allowOutside: true }), prepareWalk(plan, { allowOutside: true })]);
  const won = results.filter((r) => r.status === 'fulfilled');
  const lost = results.filter((r) => r.status === 'rejected');
  expect(won.length).toBe(1);
  expect(lost.length).toBe(1);
  expect(String(lost[0].reason.message)).toContain('Another walk is already using');
  await won[0].value.close();
});

// ---- containment ----
test('window.open and a target=_blank form stay in the one tab, and nothing leaves', async () => {
  const { plan, slugDir } = await probePlan('escape');
  const walk = await open(plan);
  const answered = [];
  walk.context.on('response', (res) => answered.push({ url: res.url(), status: res.status() }));
  await walk.look();
  const w = await click(walk, 'button', 'Open window');
  expect(w.isError).toBe(true);
  expect(w.text).toContain('another site');
  expect(walk.blocked.some((b) => b.nav && b.url === 'https://other.example/w.html')).toBe(true);
  const f = await click(walk, 'button', 'Send form');
  expect(f.text).toContain('another site');
  expect(walk.blocked.some((b) => b.nav && b.url === 'https://other.example/submit')).toBe(true);
  const same = await click(walk, 'button', 'Send same-site form');
  expect(same.isError).toBe(false);
  expect(same.text).toContain('Page: /next.html');
  await walk.back({ why: 'again', sure: 'yes' });
  const link = await click(walk, 'link', 'Next in a new tab');
  expect(link.text).toContain('Page: /next.html');
  expect(walk.context.pages().length).toBe(1);
  expect(answered.filter((a) => a.url.includes('other.example') && a.status !== 204)).toEqual([]);
  await walk.close();
  const log = await readLog(slugDir);
  expect(log.steps[0]).toMatchObject({ changed: false, urlAfter: '/', blocked: ['https://other.example/w.html'] });
});

test('a service worker registration and a socket to another origin are blocked', async () => {
  const { plan } = await probePlan('escape');
  const walk = await open(plan);
  await expect.poll(async () => (await walk.look()).text, { timeout: 8000 }).toContain('socket closed');
  const t = (await walk.look()).text;
  expect(t).toContain('worker blocked');
  expect(t).not.toContain('socket open');
  expect(walk.context.serviceWorkers().length).toBe(0);
  expect(walk.blocked.some((b) => !b.nav && b.url.startsWith('wss://other.example/socket'))).toBe(true);
  await walk.close();
});

test('a redirect from the base origin to another origin is refused and the page stays', async () => {
  const { plan, slugDir } = await probePlan('origin');
  const walk = await open(plan);
  await walk.context.route('**/redirect.html', (route) => route.fulfill({ status: 302, headers: { location: 'https://other.example/landing' } }));
  await walk.look();
  const r = await click(walk, 'link', 'Redirecting link');
  expect(r.isError).toBe(true);
  expect(r.text).toContain('another site');
  expect(r.text).toContain('Page: /\n');
  // The fulfilled 302 here stands in for a live server redirecting off the origin: the browser follows it, the
  // origin check after the action sees the page left, and the walk goes back to where it was.
  expect(walk.blocked.some((b) => b.nav && b.url.startsWith('https://other.example/landing'))).toBe(true);
  await walk.close();
  expect((await readLog(slugDir)).steps[0]).toMatchObject({ changed: false, urlAfter: '/', blocked: [expect.stringContaining('https://other.example/landing')] });
});

test('redirectLeaves says where a redirect would go only when it leaves the origin', () => {
  const o = 'http://a.test';
  expect(redirectLeaves(302, 'https://b.test/x', 'http://a.test/p', o)).toBe('https://b.test/x');
  expect(redirectLeaves(301, '//b.test/x', 'http://a.test/p', o)).toBe('http://b.test/x');
  expect(redirectLeaves(302, '/y', 'http://a.test/p', o)).toBe(null);
  expect(redirectLeaves(200, 'https://b.test/x', 'http://a.test/p', o)).toBe(null);
  expect(redirectLeaves(302, undefined, 'http://a.test/p', o)).toBe(null);
});

test('a click that starts a slow navigation is not an error', async () => {
  const { plan, slugDir } = await probePlan('origin');
  const walk = await open(plan);
  await walk.context.route('**/next.html', async (route) => {
    await sleep(3500);
    await route.fallback();
  });
  await walk.look();
  const r = await click(walk, 'link', 'Next page');
  expect(r.isError).toBe(false);
  expect(r.text).toContain('Page: /next.html');
  await walk.close();
  const log = await readLog(slugDir);
  expect(log.steps[0]).toMatchObject({ urlAfter: '/next.html', changed: true });
  expect(log.steps[0].error).toBeUndefined();
});

// ---- the folder: lock, early log, quiet errors ----
test('a second walk on the same folder refuses and leaves the first alone; a stale lock is taken over', async () => {
  const { plan, slugDir } = await planFor('clean');
  const first = await open(plan);
  await expect(open(plan)).rejects.toThrow(/Another walk is already using/);
  expect(await exists(path.join(slugDir, 'step-00.png'))).toBe(true);
  expect((await readLog(slugDir)).outcome).toBe('abandoned');
  await first.close();
  expect(await exists(path.join(slugDir, 'walk.lock'))).toBe(false);

  await mkdir(slugDir, { recursive: true });
  await writeFile(path.join(slugDir, 'walk.lock'), '4194300');
  const again = await open(plan);
  expect(again.steps.length).toBe(0);
  await again.close();
});

test('the server claims the folder and writes the log before any tool call, and a second server refuses', async () => {
  const { plan, dir, slugDir } = await planFor('clean', { doneWhen: { text: 'Gear Desk' } });
  const file = await planFileFrom(plan, dir);
  const s1 = mcp(file);
  await expect.poll(() => exists(path.join(slugDir, 'log.json'))).toBe(true);
  const early = await readLog(slugDir);
  expect(early).toMatchObject({ outcome: 'abandoned', steps: [], rejected: [] });
  expect(await exists(path.join(slugDir, 'step-00.png'))).toBe(false);
  const s2 = mcp(file);
  const r2 = await s2.exited;
  expect(r2.code).toBe(2);
  expect(s2.stderr()).toContain('Another walk is already using');
  expect((await readLog(slugDir)).outcome).toBe('abandoned');
  // The browser opens on the first call, and the held doneWhen is said on stderr then.
  await s1.rpc('initialize', { protocolVersion: '2025-06-18' });
  await s1.call('look', {});
  await expect.poll(() => s1.stderr()).toContain('doneWhen already held');
  s1.end();
  expect((await s1.exited).code).toBe(0);
});

test('a start failure reaches the agent as one plain sentence, with the cause on stderr only', async () => {
  const cases = [
    [{ doneWhen: { selector: 'div[' } }, 'doneWhen.selector'],
    [{ baseUrl: 'http://127.0.0.1:1', fixturesDir: undefined }, 'Nothing answering'],
  ];
  for (const [over, cause] of cases) {
    const { plan, dir } = await planFor('clean', over);
    const file = await planFileFrom(plan, dir);
    const s = mcp(file);
    await s.rpc('initialize', { protocolVersion: '2025-06-18' });
    const r = await s.call('look', {});
    expect(r.result.isError).toBe(true);
    expect(text(r)).toBe('The prototype could not be opened, so there is nothing to walk.');
    await expect.poll(() => s.stderr()).toContain(cause);
    s.end();
    expect((await s.exited).code).toBe(0);
  }
});

// The walk never opens a port.
test('walk source never creates a server', async () => {
  for (const f of [path.join(root, 'src', 'walk.mjs'), cliFile, mcpFile]) {
    expect(await readFile(f, 'utf8'), f).not.toMatch(/createServer|\.listen\(|webServer/);
  }
});

// U56: the walk checks itself before its first step, and its own failures go to the tool-bugs note.
test.describe('preflight', () => {
  const bugsFile = async () => {
    const f = path.join(await mkTmp(), 'tool-bugs.md');
    process.env.ATELIER_TOOL_BUGS = f;
    return f;
  };
  test.afterEach(() => { delete process.env.ATELIER_TOOL_BUGS; });

  test('a request the first page makes passes, and the log says so', async () => {
    const { plan, slugDir } = await probePlan('preflight', { preflight: { requests: ['/api/suggested'] } });
    const walk = await open(plan);
    await walk.close();
    expect((await readLog(slugDir)).preflight).toEqual({ ok: true, requests: ['/api/suggested'] });
  });

  test('a request the first page never makes stops the walk with a named reason and a tool bug, not an owed line', async () => {
    const f = await bugsFile();
    const { plan, slugDir } = await probePlan('preflight', { preflight: { requests: ['/api/questions'] } });
    await expect(open(plan)).rejects.toThrow('the first page never asked for /api/questions');
    const log = await readLog(slugDir);
    expect(log).toMatchObject({ outcome: 'preflight-failed', preflight: { ok: false } });
    expect(await exists(path.join(slugDir, 'step-00.png'))).toBe(false);
    expect(await readFile(f, 'utf8')).toMatch(/^- \d{4}-\d\d-\d\d \d\d:\d\d \| walk \| probe-preflight \| the first page never asked for \/api\/questions/);
  });

  test('a planted 429 stops at preflight, and the walker is told not to try again', async () => {
    const f = await bugsFile();
    const { plan } = await probePlan('preflight', { start: '/limited.html' });
    const walk = await prepareWalk(plan, { allowOutside: true });
    const r = await walk.look();
    await walk.close();
    expect(r.isError).toBe(true);
    expect(r.text).toContain('429 (rate limited) at /api/answer');
    expect(r.text).toContain('do not try again');
    expect(await readFile(f, 'utf8')).toContain('| walk | probe-preflight | the app answered 429');
  });

  test('doneWhen.any is met by any one fair route, and asks for two or more', async () => {
    expect(() => validateWalkPlan({ slug: 'ok', baseUrl: 'http://x.test', task: 'T.', doneWhen: { any: ['Saved'] } })).toThrow('two or more');
    expect(() => validateWalkPlan({ slug: 'ok', baseUrl: 'http://x.test', task: 'T.', doneWhen: { text: 'A', any: ['B', 'C'] } })).toThrow('one of text, all or any');
    const { plan, slugDir } = await probePlan('preflight', { doneWhen: { any: ['Nothing like this', 'Can I carry over PTO?'] } });
    const walk = await open(plan);
    await walk.close();
    // the second route's text is on the first page, so the walk warns that it held at the start
    expect((await readLog(slugDir)).doneWhen).toMatchObject({ metAtStart: true, invalid: 'held before the first step' });
  });

  test('a bad preflight block is refused', () => {
    expect(() => validateWalkPlan({ slug: 'ok', baseUrl: 'http://x.test', task: 'T.', preflight: { requests: ['api'] } })).toThrow('"preflight" must be');
    expect(() => validateWalkPlan({ slug: 'ok', baseUrl: 'http://x.test', task: 'T.', preflight: { wait: 3 } })).toThrow('"preflight" must be');
  });
});
