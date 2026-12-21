// U56: a rate-limited render is the tool's failure: named in the manifest and noted for Atelier, never owed.
import { test, expect } from '@playwright/test';
import { readFile } from 'node:fs/promises';
import path from 'node:path';
import { renderMotion, mkTmp, cleanupTmp } from './helpers.mjs';

test.afterAll(cleanupTmp);

test('a 429 during a render is a tool failure: a warning, toolFailures and a tool-bugs line', async () => {
  const bugs = path.join(await mkTmp(), 'tool-bugs.md');
  const { res, manifest } = await renderMotion('limited', [{ state: 'default', url: '/limited.html' }], {
    fixtureDir: 'walk/preflight', env: { ATELIER_TOOL_BUGS: bugs },
  });
  expect(res.code, res.stdout + res.stderr).toBe(0); // the shots are taken; the warning says they show the limit
  expect(manifest.toolFailures).toHaveLength(1);
  expect(manifest.toolFailures[0].reason).toContain('429 (rate limited) 6 times during the render (/api/answer)');
  expect(manifest.warnings.some((w) => w.startsWith('Tool failure:') && w.includes('never to Owed'))).toBe(true);
  expect(await readFile(bugs, 'utf8')).toMatch(/^- .* \| render \| limited \| the app answered 429/);
});

test('a render with no 429 has no toolFailures and writes no note', async () => {
  const bugs = path.join(await mkTmp(), 'tool-bugs.md');
  const { manifest } = await renderMotion('calm', [{ state: 'default', url: '/index.html' }], {
    fixtureDir: 'walk/preflight', env: { ATELIER_TOOL_BUGS: bugs },
  });
  expect('toolFailures' in manifest).toBe(false);
  await expect(readFile(bugs, 'utf8')).rejects.toThrow();
});
