// Which checkout is this build's? Two questions, asked before a render or a walk trusts anything it finds:
//   checkServer: does the server on the plan's port run from the checkout we are in? (failures.md F83)
//   buildRoot:   which worktree holds the build this session opened? (failures.md F84)
// Reads only. Never starts, stops or signals a process.
import { execFile } from 'node:child_process';
import { readFile, realpath, stat } from 'node:fs/promises';
import os from 'node:os';
import path from 'node:path';
import { PlanError } from './plan.mjs';

// stdout, or null when the command is missing. A non-zero exit still hands back what was printed: lsof exits 1
// when it finds nothing.
const ask = (cmd, args) => new Promise((resolve) => {
  const env = { ...process.env, PATH: `${process.env.PATH || ''}${path.delimiter}/usr/sbin` };
  execFile(cmd, args, { env, timeout: 10000 }, (err, stdout) => resolve(err && typeof err.code !== 'number' ? null : stdout));
});

// The top of the git checkout a folder sits in (each worktree has its own), or null outside git.
async function checkoutOf(dir) {
  const top = ((await ask('git', ['-C', dir, 'rev-parse', '--show-toplevel'])) || '').trim();
  return top ? realpath(top).catch(() => top) : null;
}

const LOCAL = /^(localhost|.+\.localhost|127(\.\d+){3}|0\.0\.0\.0|\[::1?\])$/;

// Throws a PlanError when the server at baseUrl runs from another checkout. Returns null when it runs from
// this one, or when nothing listens there (the probe says so next). Returns a warning when there is no telling.
export async function checkServer(baseUrl, dir = process.cwd()) {
  const url = new URL(baseUrl);
  const unsure = (why) => `Not checked whether the server at ${url.origin} runs this checkout's code: ${why}. Make sure the shots show this build.`;
  if (!LOCAL.test(url.hostname)) return unsure('it is not on this machine');
  const ours = await checkoutOf(dir);
  if (!ours) return unsure(`${dir} is not in a git checkout`);
  const port = url.port || (url.protocol === 'https:' ? '443' : '80');
  const listening = await ask('lsof', ['-nP', `-iTCP:${port}`, '-sTCP:LISTEN', '-Fp']);
  if (listening === null) return unsure('lsof did not run');
  const pids = [...listening.matchAll(/^p(\d+)$/gm)].map((m) => m[1]);
  if (!pids.length) return null;
  const folders = [...((await ask('lsof', ['-a', '-p', pids.join(','), '-d', 'cwd', '-Fn'])) || '').matchAll(/^n(\/.*)$/gm)].map((m) => m[1]);
  let known = 0;
  // Two servers can share a port, one on IPv4 and one on IPv6, and either may answer. So every one has to be ours.
  for (const folder of new Set(folders)) {
    const theirs = await checkoutOf(folder);
    if (theirs && theirs !== ours) {
      throw new PlanError(`The server at ${url.origin} runs from another checkout: ${theirs}, not ${ours}. Start one from this checkout on a free port and put that port in the plan's baseUrl.`);
    }
    if (theirs) known += 1;
  }
  return known ? null : unsure('the process on that port does not run from a git checkout');
}

const ownerOf = async (tree) => {
  try {
    return JSON.parse(await readFile(path.join(tree, '.atelier', 'session.json'), 'utf8')).sessionId || null;
  } catch {
    return null;
  }
};

// Where session-open.sh lists the folders each session opened a build in, one file per session id. A build can
// sit in another repo than the one the session runs from (Canon's builds, walked from an Atelier session), and
// git worktree list only sees the server's own repo. Every folder listed is still checked against its marker.
export const buildsDir = () => process.env.ATELIER_BUILDS_DIR || path.join(os.homedir(), '.claude', 'atelier-builds');

async function listed(session) {
  if (!/^[A-Za-z0-9._-]+$/.test(session)) return [];
  try {
    return (await readFile(path.join(buildsDir(), session), 'utf8')).split('\n').filter((l) => path.isAbsolute(l));
  } catch {
    return [];
  }
}

// The worktree whose open build belongs to this session. Claude Code starts a tool server in the project's main
// checkout, wherever the build is, and hands it the session's id. session-open.sh wrote the same id into the
// build's marker, so the marker that carries it names the worktree. The worktrees of the server's own repo are
// looked at, and every folder session-open.sh listed for this session, in any repo.
export async function buildRoot({ dir = process.cwd(), session = process.env.CLAUDE_CODE_SESSION_ID, planFile } = {}) {
  if (!session) return dir;
  const own = [...((await ask('git', ['-C', dir, 'worktree', 'list', '--porcelain'])) || '').matchAll(/^worktree (.+)$/gm)].map((m) => m[1]);
  const trees = [...new Set([...own, ...(await listed(session))])];
  if (!trees.length) return dir;
  const owners = await Promise.all(trees.map(ownerOf));
  let mine = trees.filter((_, i) => owners[i] === session);
  if (mine.length > 1) {
    const planned = await Promise.all(mine.map((t) => stat(path.join(t, planFile)).then(() => true, () => false)));
    mine = mine.filter((_, i) => planned[i]);
    if (mine.length !== 1) throw new PlanError(`This session has more than one build open, and ${mine.length || 'none'} of them ${mine.length ? 'have' : 'has'} a ${planFile}. Pass --plan to name one.`);
  }
  if (mine.length) return mine[0];
  if (trees.length > 1 || owners[0]) {
    throw new PlanError('This session has no build open in any worktree of this repo, or in any folder session-open.sh listed for it, so there is no telling whose walk plan this is. Open the build with session-open.sh, or pass --plan.');
  }
  return dir;
}
