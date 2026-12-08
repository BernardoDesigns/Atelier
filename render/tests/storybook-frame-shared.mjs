// Shared by the storybook-frame-* spec files. The suite is split by topic so its slow capture tests
// don't all land in one of Playwright's per-worker chunks (#110). Not a spec file itself.
import { runCli, mkTmp, fixtures } from './helpers.mjs';
import { writeFile, readFile } from 'node:fs/promises';
import path from 'node:path';

export async function render(slug, targets, { env } = {}) {
  const dir = await mkTmp();
  const planFile = path.join(dir, `plan-${slug}.json`);
  await writeFile(planFile, JSON.stringify({ baseUrl: 'http://fixture.test', slug, targets }));
  const out = path.join(dir, 'renders');
  const res = await runCli(['--plan', planFile, '--out', out, '--fixtures-dir', fixtures('storybook')], { env });
  const read = async (f) => JSON.parse(await readFile(path.join(out, slug, f), 'utf8').catch(() => 'null'));
  return { res, out, manifest: await read('manifest.json'), axe: await read('axe.json') };
}
export const story = (state, id) => ({ state, url: `/iframe.html?id=${id}&viewMode=story` });
export const png = async (out, slug, file) => readFile(path.join(out, slug, file));
export const size = (buf) => ({ w: buf.readUInt32BE(16), h: buf.readUInt32BE(20) });
export const byState = (manifest, state) => manifest.shots.filter((s) => s.state === state);
