#!/usr/bin/env node
// Freeze a passed walk into a Playwright replay. Run it from the host repo's root:
//   node ~/.claude/atelier/render/freeze.mjs <slug> [--log <file>] [--serve <built folder>]
// Writes e2e/frozen/<slug>.spec.ts, plus the shared frozen.ts and playwright.config.ts. Exit 0 when written,
// 1 when the log can't be frozen (it says why), 2 for bad usage.
import { parseArgs } from 'node:util';
import { freeze, FreezeError } from './src/freeze.mjs';

let args;
try {
  args = parseArgs({ options: { log: { type: 'string' }, serve: { type: 'string' } }, allowPositionals: true });
} catch (err) {
  process.stderr.write(`Usage error: ${err.message}. See render/README.md\n`);
  process.exit(2);
}
const [slug] = args.positionals;
if (!slug && !args.values.log) {
  process.stderr.write('Usage: freeze.mjs <slug> [--log <file>] [--serve <built folder>]\n');
  process.exit(2);
}
try {
  const r = await freeze({ slug, log: args.values.log, serve: args.values.serve });
  process.stdout.write(`Froze "${r.slug}": ${r.steps} steps, done-when met at step ${r.metAtStep}.\n`);
  if (r.skipped.length) process.stdout.write(`Not repeated, they errored in the walk: steps ${r.skipped.join(', ')}.\n`);
  process.stdout.write(`Wrote ${r.spec}. Commit e2e/frozen/.\n`);
} catch (err) {
  if (!(err instanceof FreezeError)) throw err;
  process.stderr.write(`Not frozen: ${err.message}\n`);
  process.exit(1);
}
