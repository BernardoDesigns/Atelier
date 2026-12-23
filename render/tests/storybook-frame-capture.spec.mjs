// Storybook frames, capture: waiting for the finished phase, play errors and hangs, hover, no clicks,
// animation end states and full-page sizes. Theme checks are in storybook-frame-theme.
import { test, expect } from '@playwright/test';
import { cleanupTmp } from './helpers.mjs';
import { validatePlan, PlanError } from '../src/plan.mjs';
import { render, story, png, size, byState } from './storybook-frame-shared.mjs';

test.afterAll(cleanupTmp);

test('waits for the finished phase: content added when play completes is in the shot and axe', async () => {
  const { res, axe } = await render('slowplay', [story('slow', 'slowplay--story')]);
  expect(res.code).toBe(1);
  expect(res.stdout).toContain('FAIL slow.dark.sm: image-alt (critical)');
  expect(axe.shots.length).toBe(8);
});

test('a play function error is a failed capture (status error), not a shot', async () => {
  const { res, manifest } = await render('playerr', [story('bad', 'playerr--story'), story('fine', 'fine--story')]);
  expect(res.code, res.stdout + res.stderr).toBe(0);
  for (const s of byState(manifest, 'bad')) {
    expect(s.status).toBe('error');
    expect(s.error).toMatch(/error display is showing/);
  }
  expect(byState(manifest, 'fine').every((s) => s.status === 'ok')).toBe(true);
});

test('a play error with no error display (throwPlayFunctionExceptions:false) is still error, via the channel', async () => {
  const { manifest } = await render('quiet', [story('q', 'quiet--story'), story('fine', 'fine--story')]);
  for (const s of byState(manifest, 'q')) {
    expect(s.status).toBe('error');
    expect(s.error).toMatch(/play function threw: quiet boom in play/);
  }
  expect(byState(manifest, 'fine').every((s) => s.status === 'ok')).toBe(true);
});

test('storyFinished with status error and nothing on screen is error', async () => {
  const { manifest } = await render('finerr', [story('f', 'finerr--story')]);
  for (const s of manifest.shots) {
    expect(s.status).toBe('error');
    expect(s.error).toMatch(/storyFinished reported status "error"/);
  }
});

test('a render that ends on the aborted phase is error', async () => {
  const { manifest } = await render('abort', [story('ab', 'abort--story'), story('fine', 'fine--story')]);
  for (const s of byState(manifest, 'ab')) {
    expect(s.status).toBe('error');
    expect(s.error).toMatch(/aborted/);
  }
  expect(byState(manifest, 'fine').every((s) => s.status === 'ok')).toBe(true);
});

test('a play function that never finishes is error with a reason after the story timeout', async () => {
  const { manifest } = await render('hang', [story('stuck', 'hang--story'), story('fine', 'fine--story')], {
    env: { ATELIER_RENDER_STORY_TIMEOUT_MS: '700' },
  });
  for (const s of byState(manifest, 'stuck')) {
    expect(s.status).toBe('error');
    expect(s.error).toMatch(/did not finish: render phase is "playing"/);
  }
});

test('hover is a real pointer move: named state, story parameter, and setup step each pick their element', async () => {
  const { res, manifest } = await render('hover', [
    story('btn-hover', 'hover--story'), // state name token "hover": first interactive element (#b1)
    story('param', 'hoverparam--story'), // parameters.harness.hover = "#b2"
    { ...story('stepped', 'hover--story'), setup: [{ hover: '#b2' }] },
    story('plain', 'hover--story'), // no hover requested
  ]);
  expect(manifest.shots.every((s) => s.status === 'ok'), JSON.stringify(manifest.shots)).toBe(true);
  expect(res.code).toBe(1);
  const lines = res.stdout.split('\n');
  expect(lines).toContain('FAIL btn-hover.dark.sm: image-alt (critical)');
  expect(lines.some((l) => l.startsWith('FAIL btn-hover.') && l.includes('label'))).toBe(false);
  expect(lines.some((l) => l.startsWith('FAIL param.dark.sm: label'))).toBe(true);
  expect(lines.some((l) => l.startsWith('FAIL param.') && l.includes('image-alt'))).toBe(false);
  expect(lines.some((l) => l.startsWith('FAIL stepped.dark.sm: label'))).toBe(true);
  expect(lines.some((l) => l.startsWith('FAIL plain.'))).toBe(false);
});

test('parameters.harness.hover = false turns the state-name fallback off; "" is an error', async () => {
  const { res, manifest } = await render('hoveroff', [
    story('x-hover', 'hovernone--story'),
    story('y-hover', 'hoverempty--story'),
  ]);
  expect(res.stdout).not.toContain('FAIL x-hover');
  expect(byState(manifest, 'x-hover').every((s) => s.status === 'ok')).toBe(true);
  for (const s of byState(manifest, 'y-hover')) {
    expect(s.status).toBe('error');
    expect(s.error).toMatch(/parameters\.harness\.hover is an empty string/);
  }
});

test('a hover that cannot be performed keeps the cause (covered by an overlay), not "no element matched"', async () => {
  const { manifest } = await render('hovercover', [story('c-hover', 'hovercover--story')], {
    env: { ATELIER_RENDER_STEP_TIMEOUT_MS: '400' },
  });
  for (const s of manifest.shots) {
    expect(s.status).toBe('error');
    expect(s.error).toMatch(/^Hover on .* failed: /);
    expect(s.error).not.toMatch(/no hoverable element matched/);
  }
});

test('hover requested but nothing to hover is error, not a silent un-hovered shot', async () => {
  const { manifest } = await render('nohover', [story('x-hover', 'plain--story')]);
  for (const s of manifest.shots) {
    expect(s.status).toBe('error');
    expect(s.error).toMatch(/Hover requested but no hoverable element/);
  }
});

test('the capture path never clicks or presses the mouse (frame adds an empty button on mousedown or click)', async () => {
  const { res } = await render('noclick', [story('a', 'plain--story'), story('b-hover', 'hover--story')]);
  expect(res.stdout).not.toContain('button-name');
});

test('finite animations show their END state (not the base style); an infinite one is held at its first frame', async () => {
  const { res, out } = await render('anim', [
    story('end', 'endblue--box'), story('blue', 'solidblue--box'),
    story('loop', 'loopgreen--box'), story('green', 'solidgreen--box'),
  ]);
  expect(res.code, res.stdout + res.stderr).toBe(0);
  const same = async (x, y) => (await png(out, 'anim', `${x}.light.sm.png`)).equals(await png(out, 'anim', `${y}.light.sm.png`));
  expect(await same('end', 'blue')).toBe(true);
  expect(await same('loop', 'green')).toBe(true);
});

test('full-page shots at the requested width; a fixed 100vh element stays viewport sized', async () => {
  const { res, out } = await render('fixedpos', [story('sheet', 'fixed--sheet'), story('long', 'tall--page')]);
  expect(res.code, res.stdout + res.stderr).toBe(0);
  for (const [file, w] of [['sm', 375], ['tablet', 744], ['md', 768], ['lg', 1280]]) {
    expect(size(await png(out, 'fixedpos', `sheet.light.${file}.png`))).toEqual({ w, h: file === 'tablet' ? 1133 : 800 });
    const tall = size(await png(out, 'fixedpos', `long.light.${file}.png`));
    expect(tall.w).toBe(w);
    expect(tall.h).toBeGreaterThan(2000);
  }
});

test('plan accepts a hover setup step and rejects an empty one', () => {
  const t = (setup) => ({ baseUrl: 'http://x.test', slug: 's', targets: [{ state: 'a', url: '/a', setup }] });
  expect(() => validatePlan(t([{ hover: '#b' }]))).not.toThrow();
  expect(() => validatePlan(t([{ hover: '' }]))).toThrow(PlanError);
});
