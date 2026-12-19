// Whose checkout is it? The render's server check (F83) and the walk's own-worktree rule (F84).
// No test opens a port: a stand-in `lsof` on PATH says what "listens" there, and real git worktrees are on disk.
import { test, expect } from '@playwright/test';
import { execFileSync, spawn } from 'node:child_process';
import { access, mkdir, readFile, realpath, writeFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { buildRoot, checkServer } from '../src/worktree.mjs';
import { cleanupTmp, cli, fixtures, mkTmp } from './helpers.mjs';

test.afterAll(cleanupTmp);

const PORT = 'http://localhost:1';
const mcpFile = fileURLToPath(new URL('../walk-mcp.mjs', import.meta.url));
const exists = (f) => access(f).then(() => true, () => false);
const git = (dir, ...args) => execFileSync('git', ['-C', dir, '-c', 'user.name=t', '-c', 'user.email=t@example.com', ...args], { stdio: 'pipe' });

// A repo with a main checkout and one worktree, plus a folder outside git.
async function repo() {
  const top = await realpath(await mkTmp());
  const main = path.join(top, 'main');
  const build = path.join(top, 'build');
  const outside = path.join(top, 'outside');
  await mkdir(main);
  await mkdir(outside);
  git(main, 'init', '-q');
  git(main, 'commit', '-q', '--allow-empty', '-m', 'first');
  git(main, 'worktree', 'add', '-q', '-b', 'build', build);
  return { top, main, build, outside };
}

// PATH with an lsof that reports one process per folder, each running from that folder.
async function listening(top, folders) {
  const bin = path.join(top, 'bin');
  await mkdir(bin, { recursive: true });
  const pids = folders.map((_, i) => `p${100 + i}`).join('\\n');
  const cwds = folders.map((f, i) => `p${100 + i}\\nfcwd\\nn${f}`).join('\\n');
  await writeFile(path.join(bin, 'lsof'), `#!/bin/sh\ncase "$*" in *LISTEN*) printf '${pids}\\n' ;; *) printf '${cwds}\\n' ;; esac\n${folders.length ? '' : 'exit 1\n'}`, { mode: 0o755 });
  return `${bin}${path.delimiter}${process.env.PATH}`;
}

// Run in this process with another PATH. Tests in one file run one at a time in a worker, so this is safe.
async function withPath(PATH, fn) {
  const was = process.env.PATH;
  process.env.PATH = PATH;
  try {
    return await fn();
  } finally {
    process.env.PATH = was;
  }
}

test('server check: refuses another checkout, passes its own, and says when it cannot tell', async () => {
  const r = await repo();
  const check = async (folders, url = PORT) => withPath(await listening(r.top, folders), () => checkServer(url, r.build));

  await expect(check([r.main])).rejects.toThrow(`runs from another checkout: ${r.main}, not ${r.build}`);
  expect(await check([r.build])).toBeNull();
  // A server started in a subfolder of the checkout is still its own.
  await mkdir(path.join(r.build, 'apps', 'web'), { recursive: true });
  expect(await check([path.join(r.build, 'apps', 'web')])).toBeNull();
  // Two servers on one port (IPv4 and IPv6): either may answer, so one wrong one is enough.
  await expect(check([r.build, r.main])).rejects.toThrow('another checkout');
  // No telling is a warning, never a refusal. Nothing listening is left to the probe.
  expect(await check([r.outside])).toContain('does not run from a git checkout');
  expect(await check([r.main], 'https://preview.example.com')).toContain('not on this machine');
  expect(await check([])).toBeNull();
});

test('render: a server from another checkout is refused before anything is asked of it, exit 2, nothing written', async () => {
  const r = await repo();
  await writeFile(path.join(r.build, 'plan.json'), JSON.stringify({ baseUrl: PORT, slug: 'own', targets: [{ state: 'default', url: '/' }] }));
  const render = async (folder) => {
    const PATH = await listening(r.top, [folder]);
    try {
      execFileSync(process.execPath, [cli, '--plan', 'plan.json'], { cwd: r.build, env: { ...process.env, PATH }, stdio: 'pipe' });
    } catch (err) {
      return { code: err.status, stderr: String(err.stderr) };
    }
    return { code: 0, stderr: '' };
  };
  const wrong = await render(r.main);
  expect(wrong.code).toBe(2);
  expect(wrong.stderr).toContain('runs from another checkout');
  expect(wrong.stderr.trim().split('\n')).toHaveLength(1);
  expect(await exists(path.join(r.build, '.atelier'))).toBe(false);
  // The same plan with the build's own server gets past the check, to the probe.
  expect((await render(r.build)).stderr).toContain('Nothing answering at');
});

async function openBuild(dir, sessionId, slug) {
  await mkdir(path.join(dir, '.atelier'), { recursive: true });
  await writeFile(path.join(dir, '.atelier', 'session.json'), JSON.stringify({ spec: 'SPEC.md', branch: 'b', sessionId }));
  if (slug) {
    await writeFile(path.join(dir, '.atelier', 'walk-plan.json'), JSON.stringify({ slug, baseUrl: 'http://fixture.test', fixturesDir: fixtures('walk'), task: 'Try it.' }));
  }
}

// Starts the walk server in `cwd` as Claude Code does, and closes it once it has answered or given up.
function walkServer(cwd, session, buildsDir) {
  const env = { ...process.env, CLAUDE_CODE_SESSION_ID: session, ATELIER_BUILDS_DIR: buildsDir || path.join(cwd, '.no-builds-list') };
  const child = spawn(process.execPath, [mcpFile], { cwd, env, stdio: ['pipe', 'pipe', 'pipe'] });
  let stderr = '';
  child.stderr.on('data', (d) => { stderr += d; });
  child.stdin.on('error', () => {});
  child.stdout.on('data', () => child.stdin.end());
  child.stdin.write('{"jsonrpc":"2.0","id":1,"method":"ping"}\n');
  return new Promise((resolve) => child.on('exit', (code) => resolve({ code, stderr })));
}

test('walk: started in the main checkout, it reads the plan and writes the log of the build\'s own worktree', async () => {
  const r = await repo();
  await openBuild(r.main, 'last-night', 'old-task');
  await openBuild(r.build, 'this-session', 'new-task');
  const res = await walkServer(r.main, 'this-session');
  expect(res).toEqual({ code: 0, stderr: '' });
  const log = JSON.parse(await readFile(path.join(r.build, '.atelier', 'walk', 'new-task', 'log.json'), 'utf8'));
  expect(log.slug).toBe('new-task');
  expect(await exists(path.join(r.main, '.atelier', 'walk'))).toBe(false);
});

test('walk: a build in another repo is found through the session\'s list of builds, and an unlisted one is not', async () => {
  // Canon, v2.8.0: the session ran from an Atelier worktree, the build sat in a worktree of Canon, outside it.
  const atelier = await repo();
  const host = await repo();
  await openBuild(host.build, 'this-session', 'host-task');
  const builds = path.join(atelier.top, 'builds');
  await mkdir(builds);
  const unlisted = await walkServer(atelier.main, 'this-session', builds);
  expect(unlisted.code).toBe(2);
  expect(unlisted.stderr).toContain('or in any folder session-open.sh listed for it');

  await writeFile(path.join(builds, 'this-session'), `${host.build}\n`);
  const res = await walkServer(atelier.main, 'this-session', builds);
  expect(res).toEqual({ code: 0, stderr: '' });
  const log = JSON.parse(await readFile(path.join(host.build, '.atelier', 'walk', 'host-task', 'log.json'), 'utf8'));
  expect(log.slug).toBe('host-task');
  expect(await exists(path.join(atelier.main, '.atelier', 'walk'))).toBe(false);

  // A listed folder whose marker is another session's, or closed, is not this session's build.
  await openBuild(host.build, 'someone-else', 'host-task');
  expect((await walkServer(atelier.main, 'this-session', builds)).code).toBe(2);
});

test('walk: a session with no build open in any worktree walks nobody\'s plan', async () => {
  const r = await repo();
  await openBuild(r.main, 'last-night', 'old-task');
  const res = await walkServer(r.main, 'this-session');
  expect(res.code).toBe(2);
  expect(res.stderr).toContain('no build open in any worktree');
  expect(await exists(path.join(r.main, '.atelier', 'walk'))).toBe(false);
});

test('buildRoot: with two builds open the one with a walk plan wins, two plans are refused, and outside a session it stays put', async () => {
  const r = await repo();
  const root = (session = 's') => buildRoot({ dir: r.main, session, planFile: '.atelier/walk-plan.json' });
  await openBuild(r.main, 's');
  await openBuild(r.build, 's', 'new-task');
  expect(await root()).toBe(r.build);
  await openBuild(r.main, 's', 'old-task');
  await expect(root()).rejects.toThrow('2 of them have');
  expect(await root('')).toBe(r.main);
  expect(await buildRoot({ dir: r.outside, session: 's', planFile: 'x' })).toBe(r.outside);
});
