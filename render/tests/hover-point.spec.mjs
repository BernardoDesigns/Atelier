// A hover step at a point of an element's box (motion-lab finding 19): {"hover": ["<css>", {"x": 100, "y": 50}]}.
import { test, expect } from '@playwright/test';
import { chromium } from 'playwright';
import { validatePlan, PlanError } from '../src/plan.mjs';
import { hoverStep } from '../src/motion.mjs';

// A section 400px wide starting at 100,200, a neighbour right after it, and a readout of where the pointer is.
const PAGE = `<body style="margin:0"><div style="height:200px"></div>
  <div style="display:flex;margin-left:100px"><section id="field" style="width:400px;height:200px;background:#ddd"></section>
  <aside id="next" style="width:100px;height:200px"></aside></div><output id="at"></output>
  <script>addEventListener('pointermove', (e) => { at.textContent = e.target.id + ' ' + e.clientX + ',' + e.clientY; });</script></body>`;

test('plan: a hover step takes a selector, or a selector and a point in percent', () => {
  const t = (setup) => ({ baseUrl: 'http://x.test', slug: 's', targets: [{ state: 'a', url: '/a', setup }] });
  const trigger = (steps) => ({ baseUrl: 'http://x.test', slug: 's', targets: [{ state: 'a', url: '/a', motion: { transitions: [{ name: 'h', trigger: steps }] } }] });
  expect(() => validatePlan(t([{ hover: ['#field', { x: 100, y: 50 }] }]))).not.toThrow();
  expect(() => validatePlan(t([{ hover: ['#field', { x: 0, y: 0 }] }]))).not.toThrow();
  expect(() => validatePlan(trigger([{ hover: ['#field', { x: 12.5, y: 50 }] }]))).not.toThrow();
  for (const bad of [['#field'], ['#field', { x: 101, y: 50 }], ['#field', { x: 50 }], ['#field', { x: '100%', y: '50%' }], ['', { x: 1, y: 1 }], ['#field', { x: 1, y: 1, z: 1 }]]) {
    expect(() => validatePlan(t([{ hover: bad }])), JSON.stringify(bad)).toThrow(PlanError);
  }
  expect(() => validatePlan(t([{ hover: ['#field', { x: 101, y: 50 }] }]))).toThrow(/\[selector, \{"x": percent, "y": percent\}\] with both from 0 to 100/);
});

test('a hover step lands on the point it names, and 100 stays inside the element', async () => {
  const browser = await chromium.launch();
  try {
    const page = await browser.newPage({ viewport: { width: 768, height: 800 } });
    await page.setContent(PAGE);
    const at = () => page.locator('#at').textContent();
    await hoverStep(page, '#field');
    expect(await at()).toBe('field 300,300');
    await hoverStep(page, ['#field', { x: 100, y: 50 }]);
    expect(await at()).toBe('field 499,300');
    await hoverStep(page, ['#field', { x: 0, y: 0 }]);
    expect(await at()).toBe('field 100,200');
    await hoverStep(page, ['#field', { x: 25, y: 75 }]);
    expect(await at()).toBe('field 200,350');
    await expect(hoverStep(page, ['#gone', { x: 50, y: 50 }])).rejects.toThrow();
  } finally {
    await browser.close();
  }
});
