import { test, expect } from '@playwright/test';
import { execFileSync } from 'node:child_process';
import path from 'node:path';
import { pathToFileURL } from 'node:url';
import { fixtures } from './helpers.mjs';
import { behavior } from '../../templates/behavior.mjs';

// U50: the pattern in templates/behavior.mjs, on a toast built to its SPEC and the same toast with a planted break.
const dir = fixtures('behavior');
const gate = path.resolve(dir, '..', '..', '..', '..', 'skills', 'spec', 'tests', 'spec_gate.py');
const lines = JSON.parse(execFileSync('python3', ['-I', '-B', gate, '--behavior', path.join(dir, 'SPEC.md')], { encoding: 'utf8' }));
const site = pathToFileURL(path.join(dir, 'index.html'));

const run = async (page, query = '') => {
  await page.clock.install();
  return behavior({
    name: 'Saved toast',
    seconds: lines[0].seconds,
    open: async () => { await page.goto(`${site}${query}`); await page.click('#save'); },
    shown: () => page.locator('#toast').isVisible(),
    wait: (ms) => page.clock.runFor(ms),
    ways: { Escape: () => page.keyboard.press('Escape'), 'the Close button': () => page.click('#close') },
  });
};

test('the gate hands a test the SPEC lines: seconds for a toast, none for a dialog that waits', () => {
  expect(lines.map((l) => [l.dismissed_by, l.seconds])).toEqual([['Escape, or the Close button', 4], ['Escape', null]]);
  expect(lines[1].haptic).toBe('Delete buzzes once on a touch device');
});

test('a toast built to its SPEC passes', async ({ page }) => {
  await run(page);
});

test('the same toast staying 6 seconds and deaf to Escape fails, and both gaps are named', async ({ page }) => {
  const err = await run(page, '?slow').then(() => null, (e) => e);
  expect(err?.message).toBe([
    'Saved toast does not do what its SPEC says:',
    '  still there at 4.25s, the SPEC says 4s',
    '  Escape does not close it',
  ].join('\n'));
});
