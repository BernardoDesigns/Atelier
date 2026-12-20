import { execFile } from 'node:child_process';
import { access, mkdtemp, readFile, rm, writeFile } from 'node:fs/promises';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
export const cli = path.resolve(here, '..', 'cli.mjs');
export const fixtures = (name) => path.join(here, 'fixtures', name);

// Runs the CLI. Tests write to mktemp dirs, so --allow-outside is added unless strictOut is set.
// No deadline of its own (#117): the test's timeout is the one guard against a hang. A wall-clock kill here
// fired on slow runners, and it was silent: execFile closes the pipes before it signals, and Playwright in
// the CLI traps SIGTERM to close its browser, so the run failed as "exit 2" with no output at all.
const running = new Set();
process.on('exit', () => { for (const child of running) child.kill('SIGKILL'); });
// The reach check is on by default (U47) and clicks every control, which costs about a second a control. A test
// of something else does not pay for it: a render here gets --no-reach unless the test passes reach: true.
export function runCli(args, { strictOut = false, env = {}, cwd, reach = false } = {}) {
  const render = args.includes('--plan') && !args.includes('--no-reach');
  const withReach = render && !reach ? [...args, '--no-reach'] : args;
  const full = strictOut ? withReach : [...withReach, '--allow-outside'];
  return new Promise((resolve) => {
    const child = execFile(process.execPath, [cli, ...full], { env: { ...process.env, ...env }, cwd }, (err, stdout, stderr) => {
      running.delete(child);
      const code = err ? (typeof err.code === 'number' ? err.code : 1) : 0;
      resolve({ code, stdout, stderr: err?.signal ? `${stderr}[killed by ${err.signal}]` : stderr });
    });
    running.add(child);
  });
}

// Renders motion fixtures through the CLI. `targets` is the plan's target list. Returns the manifest and file helpers.
export async function renderMotion(slug, targets, { tokens, fixtureDir = 'motion', env, spec, reach, host, cwd } = {}) {
  const dir = await mkTmp();
  const planFile = path.join(dir, `plan-${slug}.json`);
  await writeFile(planFile, JSON.stringify({ baseUrl: 'http://fixture.test', slug, targets }));
  const out = path.join(dir, 'renders');
  const args = ['--plan', planFile, '--out', out, '--fixtures-dir', fixtures(fixtureDir)];
  if (tokens) args.push('--motion-tokens', tokens);
  if (spec) args.push('--spec', spec);
  // On by default in the CLI (U47); a test asks for it with reach: true, and gets --no-reach otherwise.
  if (reach !== true) args.push('--no-reach');
  if (host) args.push('--host', host);
  const res = await runCli(args, { env, cwd, reach: reach === true });
  const read = async (f) => JSON.parse(await readFile(path.join(out, slug, f), 'utf8').catch(() => 'null'));
  return {
    res, dir, out, manifest: await read('manifest.json'),
    file: (f) => readFile(path.join(out, slug, f)),
    exists: (f) => access(path.join(out, slug, f)).then(() => true, () => false),
  };
}

const made = [];
export async function mkTmp() {
  const dir = await mkdtemp(path.join(os.tmpdir(), 'atelier-render-'));
  made.push(dir);
  return dir;
}

// Call from afterAll. Node's fs.rm on directories this test run created itself.
export async function cleanupTmp() {
  while (made.length) await rm(made.pop(), { recursive: true, force: true });
}
