// One parity test per shared control: a control that lives on several pages shows the same states on each.
// Copy this function into the host's test for the control. It needs no library, so it runs in any test runner.
//
//   test('the publish bar is the same on every page', async ({ page }) => {
//     await parity({
//       control: 'PublishBar',
//       pages: ['/', '/about', '/work'],              // every page it lives on, written out
//       states: ['exit', 'saving', 'save failed'],    // from States to cover in the SPEC
//       check: async (url, state) => {                // puts the real page in the state, throws when it isn't shown
//         await openInState(page, url, state);
//         await expect(page.getByTestId(`publish-bar-${state}`)).toBeVisible();
//       },
//     });
//   });
//
// Check the real pages, never the component on its own: the component has every state, the page is what forgot one.
// It goes through every page and state before it fails, so one run names every gap.
export async function parity({ control, pages, states, check }) {
  if (new Set(pages).size < 2) throw new Error(`${control}: parity needs two pages or more`);
  if (!states.length) throw new Error(`${control}: parity needs the states every page has to show`);
  const gaps = [];
  for (const page of pages) {
    for (const state of states) {
      try {
        await check(page, state);
      } catch (err) {
        gaps.push(`  ${page} | ${state} | ${String(err?.message ?? err).split('\n')[0]}`);
      }
    }
  }
  if (gaps.length) throw new Error(`${control} is missing states on some pages:\n${gaps.join('\n')}`);
}
