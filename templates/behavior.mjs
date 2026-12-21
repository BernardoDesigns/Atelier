// One behavior test per element that comes and goes (U50): a toast, sheet or dialog stays as long as its SPEC
// says and leaves by each way out the SPEC names. Copy this function into the host's test. No library needed.
//
//   const lines = JSON.parse(execFileSync('python3', ['-I', '-B', GATE, '--behavior', 'SPEC.md']));
//   test('the saved toast keeps its word', async ({ page }) => {
//     await page.clock.install();                    // a fake clock, so 4 seconds takes no time
//     await behavior({
//       name: 'Saved toast', seconds: lines[0].seconds,
//       open: async () => { await page.goto('/settings'); await page.getByRole('switch').click(); },
//       shown: () => page.getByRole('status').isVisible(),
//       wait: (ms) => page.clock.runFor(ms),
//       ways: { Escape: () => page.keyboard.press('Escape') },  // each way out the Dismissed by line names
//     });
//   });
//
// seconds is null for "until the person acts": then it must still be there long after, and only a way out closes it.
export async function behavior({ name, seconds, open, shown, wait, ways = {}, slack = 0.25 }) {
  const gaps = [];
  await open();
  if (!(await shown())) throw new Error(`${name}: never shown, so nothing about it can be checked`);
  const stay = seconds == null ? 30 : seconds;
  await wait(Math.max(0, (stay - slack) * 1000));
  if (!(await shown())) gaps.push(`  gone before ${stay - slack}s, the SPEC says ${seconds == null ? 'until acted on' : `${seconds}s`}`);
  if (seconds != null) {
    await wait(2 * slack * 1000);
    if (await shown()) gaps.push(`  still there at ${seconds + slack}s, the SPEC says ${seconds}s`);
  }
  for (const [way, act] of Object.entries(ways)) {
    await open();
    await act();
    await wait(400);
    if (await shown()) gaps.push(`  ${way} does not close it`);
  }
  if (gaps.length) throw new Error(`${name} does not do what its SPEC says:\n${gaps.join('\n')}`);
}
