// What the reduced-motion content check looks at (motion-lab findings 28 and 29).
//   28: a film a key, drag, pointer or click starts is compared inside its target's section. Text of another
//       section is not its content. A load film has no target and still compares the whole page.
//   29: after a drag, content that is still there in the dragged control's container is not lost, wherever the
//       strip came to rest. Content that reduced motion really hides still fails.
import { test, expect } from '@playwright/test';
import { renderMotion, cleanupTmp } from './helpers.mjs';

test.describe.configure({ mode: 'serial' });
test.afterAll(cleanupTmp);

const RIGHT = { press: ['#strip', 'ArrowRight'] };
const DRAG = { drag: ['#strip', [-200, 0]] };
const shots = [{ theme: 'light', bp: 'sm' }];
let S;
const check = (state, name) => S.manifest.shots.find((s) => s.state === state && s.motion).motion.find((m) => m.name === name).checks['reduced-motion'];
const named = (c) => (c.details.violations || []).map((v) => v.element);

test.beforeAll(async () => {
  test.setTimeout(300000);
  S = await renderMotion('reduced-scope', [
    {
      state: 'default', url: '/page.html',
      motion: {
        shots,
        transitions: [
          { name: 'key-step', trigger: [RIGHT], windowMs: 400 },
          { name: 'drag-snap', trigger: [DRAG], windowMs: 400 },
          { name: 'drag-follow', trigger: { drag: '#strip', by: [-200, 0] } },
        ],
      },
    },
    { state: 'hide', url: '/page.html?hide', motion: { shots, transitions: [{ name: 'drag-snap', trigger: [DRAG], windowMs: 400 }, { name: 'key-step', trigger: [RIGHT], windowMs: 400 }] } },
    { state: 'reveal', url: '/reveal.html', motion: { shots, transitions: [{ name: 'entrance', trigger: 'load', windowMs: 800 }] } },
  ], { fixtureDir: 'reduced-scope' });
});

test('the run exits 0 and every shot is ok', () => {
  expect(S.res.code, S.res.stdout + S.res.stderr).toBe(0);
  expect(S.manifest.shots.filter((s) => s.status !== 'ok')).toEqual([]);
});

test('finding 28: scroll-linked text of another section does not fail a key film', () => {
  // The story's lines are in the section above the strip's. Held at their start they are hidden under reduced
  // motion and not in the normal run. The film's subject is the strip's own section, not main and not the page.
  const c = check('default', 'key-step');
  expect(c.status, JSON.stringify(c)).toBe('pass');
  expect(c.details.normalMovingElements).toBeGreaterThanOrEqual(1);
  expect(c.details.contentScope).toMatch(/^section#cards/);
});

test('a load film still compares the whole page: an entrance left hidden below the fold fails', () => {
  // The line is two screens down, in neither run's frames. Reduced motion leaves it at opacity 0.
  const c = check('reveal', 'entrance');
  expect(c.status, JSON.stringify(c)).toBe('fail');
  expect(c.details.contentScope).toBe('page');
  expect(named(c)).toEqual(['text:Cure for two days']);
});

test('finding 29: a strip that stops where it is released passes, on a drag step and on a drag path', () => {
  // Normal: the release glides to the second card. Reduced: the track stays 200px along, so the third card,
  // which the normal run ends with at the viewport edge, is further right. It is still in the strip.
  for (const name of ['drag-snap', 'drag-follow']) {
    const c = check('default', name);
    expect(c.status, `${name}: ${JSON.stringify(c)}`).toBe('pass');
  }
});

test('a card that reduced motion really hides still fails, by name, after a drag and after a key', () => {
  for (const name of ['drag-snap', 'key-step']) {
    const c = check('hide', name);
    expect(c.status, `${name}: ${JSON.stringify(c)}`).toBe('fail');
    expect(named(c), name).toEqual(['text:Noon']);
    expect(c.reason).toContain('Noon is missing at the end of the reduced run');
  }
});

test.describe('issue 148: a layer the trigger opens outside its own section', () => {
  let P;
  const verdict = (state) => P.manifest.shots.find((s) => s.state === state && s.motion).motion[0].checks['reduced-motion'];
  const film = (state, query) => ({
    state, url: `/portal.html${query}`,
    motion: { shots, transitions: [{ name: 'open', trigger: [{ click: '#open' }], windowMs: 400 }] },
  });
  test.beforeAll(async () => {
    test.setTimeout(300000);
    P = await renderMotion('reduced-portal', [
      film('good', ''), film('body', '?body'), film('title', '?title'), film('parked', '?parked'), film('never', '?never'),
      film('menu', '?body&role=menu'), film('notice', '?notice'),
    ], { fixtureDir: 'reduced-scope' });
    expect(P.res.code, P.res.stdout + P.res.stderr).toBe(0);
  });

  test('a dialog that opens whole under reduced motion passes, and the check names it', () => {
    const c = verdict('good');
    expect(c.status, JSON.stringify(c)).toBe('pass');
    expect(c.details.contentScope).toMatch(/^section#project/);
    expect(c.details.openedLayers).toEqual([expect.stringMatching(/^div#confirm/)]);
  });

  test('a dialog whose words stay at opacity 0 fails, by name, and so does a menu', () => {
    for (const state of ['body', 'menu']) {
      const c = verdict(state);
      expect(c.status, `${state}: ${JSON.stringify(c)}`).toBe('fail');
      expect(named(c), state).toEqual(['text:This cannot be undone']);
      expect(c.reason).toContain('This cannot be undone is missing from what the trigger opened');
    }
  });

  test('the button does not stand in for a hidden title that says the same', () => {
    const c = verdict('title');
    expect(c.status, JSON.stringify(c)).toBe('fail');
    expect(named(c)).toEqual(['text:Delete project']);
  });

  test('a sheet left below the screen and a dialog that never opens fail', () => {
    for (const state of ['parked', 'never']) {
      const c = verdict(state);
      expect(c.status, `${state}: ${JSON.stringify(c)}`).toBe('fail');
      expect(named(c), state).toEqual(['text:Delete project', 'text:This cannot be undone']);
    }
  });

  test('a dialog that was open before the click is not this film\'s content', () => {
    const c = verdict('notice');
    expect(c.status, JSON.stringify(c)).toBe('pass');
    expect(c.details.openedLayers).toBeUndefined();
  });
});
