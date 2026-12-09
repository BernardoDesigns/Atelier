// A frame is a picture of the page, not of how the browser came to draw it.
//
// Chromium redraws only the area that changed (partial raster) when it can reuse the last drawing, and the whole
// tile when it cannot. The two give the same page with anti-aliased corner pixels one level apart. Which one it
// picks depends on timing, so twice on CI the same film gave two different last frames (the motion-a-b
// determinism test, #131 and #142). The harness now switches partial raster off.
import { test, expect } from '@playwright/test';
import { renderMotion, cleanupTmp } from './helpers.mjs';

test.afterAll(cleanupTmp);

const film = (state, query = '') => ({
  state, url: `/card.html${query}`,
  motion: { primary: '#cta', shots: [{ theme: 'light', bp: 'sm' }], transitions: [{ name: 'entrance', trigger: 'load' }] },
});
const motion = (m, state) => m.shots.find((s) => s.state === state && s.motion).motion[0];

test('the last frame is the same whether the browser last redrew the card or the whole page', async () => {
  test.setTimeout(180000);
  const S = await renderMotion('raster-history', [film('card'), film('redrawn', '?redraw')], { fixtureDir: 'raster-history' });
  expect(S.res.code, S.res.stdout + S.res.stderr).toBe(0);
  const [a, b] = [motion(S.manifest, 'card'), motion(S.manifest, 'redrawn')];
  expect(a.frames).toHaveLength(6);
  // The first frame is the card at opacity 0 and the last the card fully shown: the film did run.
  expect((await S.file(a.frames[0])).equals(await S.file(a.frames[5]))).toBe(false);
  // Both films end on the same page. The second one had all of it redrawn just before the last frame.
  for (const [x, y] of [[a.frames[5], b.frames[5]], [a.reducedFrames.last, b.reducedFrames.last]]) {
    expect((await S.file(x)).equals(await S.file(y)), `${x} and ${y}`).toBe(true);
  }
});
