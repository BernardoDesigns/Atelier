// A replay has to be able to fail (U22). Before one is kept it runs once on a broken page: the steps work as
// they did, and what done-when looks for is never seen. Only a replay that fails for that reason is kept.
import { spawn } from 'node:child_process';
import { mkdir, mkdtemp, rm, writeFile } from 'node:fs/promises';
import { createRequire } from 'node:module';
import path from 'node:path';

// Runs in the page before its own scripts. Opacity, because the walk's probe doesn't count it as seen while a
// control can still be found and clicked, so a replay gets all the way to its done check. It changes the page
// and never the check. A done-when that is only an address gets a page with nothing to see on it.
export function plantBreak(done) {
  const squash = (s) => s.replace(/\s+/g, ' ').trim();
  const isHidden = (el) => el.style && el.style.getPropertyValue('opacity') === '0' && el.style.getPropertyPriority('opacity') === 'important';
  const hide = (el) => {
    if (!el.style || isHidden(el)) return;
    el.style.setProperty('transition', 'none', 'important');
    el.style.setProperty('opacity', '0', 'important');
  };
  // Text is joined the way the probe joins it, less what is hidden already.
  const text = (el) => (isHidden(el) ? '' : [...el.childNodes].map((n) => (n.nodeType === 3 ? n.nodeValue + ' ' : n.nodeType === 1 ? text(n) : '')).join(''));
  const hideText = (el, want) => {
    if (!squash(text(el)).includes(want)) return;
    for (const c of el.children) hideText(c, want);
    if (squash(text(el)).includes(want)) hide(el);
  };
  const wanted = [done.text, ...(done.all || [])].filter(Boolean).map(squash);
  const sweep = () => {
    if (!document.body) return;
    for (const want of wanted) hideText(document.body, want);
    if (done.selector) document.querySelectorAll(done.selector).forEach(hide);
    if (!wanted.length && !done.selector && location.pathname === done.urlPath) hide(document.body);
  };
  new MutationObserver(sweep).observe(document, { subtree: true, childList: true, characterData: true, attributes: true });
}

function run(cli, args, cwd) {
  // Freezing from inside a Playwright run would hand this one the outer run's settings.
  const env = Object.fromEntries(Object.entries(process.env).filter(([k]) => !/^(TEST_|PW_|PLAYWRIGHT_(?!BROWSERS_PATH))/.test(k)));
  return new Promise((resolve) => {
    const child = spawn(process.execPath, [cli, 'test', ...args], { cwd, env: { ...env, FORCE_COLOR: '0', ATELIER_PLANTED_BREAK: '1' } });
    let out = '';
    child.stdout.on('data', (d) => (out += d));
    child.stderr.on('data', (d) => (out += d));
    child.on('error', (err) => resolve({ code: 1, out: String(err) }));
    child.on('close', (code) => resolve({ code, out }));
  });
}

// Why this replay can't be kept, or null when it fails on the planted break as it should. It runs in a folder of
// its own beside the real one, so a refused replay leaves nothing behind. files: { name: source }, the config
// among them. url: the host's server, in server mode. It has to be running already: nothing here starts one.
export async function cannotFail({ root, dir, files, cond, url }) {
  if (url && !(await fetch(url, { redirect: 'manual', signal: AbortSignal.timeout(10_000) }).then(() => true, () => false))) {
    return `Nothing answers at ${url}. Before a replay is kept it runs once against the host's server, and freezing never starts one. Ask the user to start it, then freeze again.`;
  }
  let cli;
  try {
    cli = createRequire(path.resolve(root, 'package.json')).resolve('@playwright/test/cli');
  } catch {
    return 'The host has no @playwright/test, and a replay runs once before it is kept. Add it as a dev dependency, then freeze again.';
  }
  await mkdir(path.dirname(dir), { recursive: true });
  const trial = await mkdtemp(`${dir}-try-`);
  try {
    for (const [name, source] of Object.entries(files)) await writeFile(path.join(trial, name), source);
    const { code, out } = await run(cli, ['--config', path.join(trial, 'playwright.config.ts'), '--output', path.join(trial, 'results')], path.resolve(root));
    if (code === 0) {
      const address = cond.urlPath !== undefined && cond.text === undefined && cond.all === undefined && cond.selector === undefined;
      return `The replay still passes when what done-when looks for is hidden, so it checks nothing.${address ? ' Its done-when is only an address, and a blank page there would pass.' : ''} Give done-when text or a selector that shows the task is done, walk again, then freeze.`;
    }
    if (out.includes(`Error: done when ${JSON.stringify(cond)}`)) return null;
    const why = /^\s*Error: .*$/m.exec(out);
    return `The replay never got to its done check, so it can't show that it would fail there. It stopped with: ${(why ? why[0] : out.slice(-600)).trim()}`;
  } finally {
    await rm(trial, { recursive: true, force: true });
  }
}
