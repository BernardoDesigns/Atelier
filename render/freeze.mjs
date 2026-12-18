#!/usr/bin/env node
// Freeze a passed walk into a Playwright replay. Run it from the host repo's root:
//   node ~/.claude/atelier/render/freeze.mjs <slug> --against real|preview|fake [--log <file>] [--serve <built folder> | --serve start|preview [--url <origin>]] [--refreeze]
// Writes e2e/frozen/<slug>.replay.ts, plus the shared frozen.ts and playwright.config.ts. --refreeze replaces
// an existing replay, only from a newer passed walk. Exit 0 when written, 1 when the log can't be frozen
// (it says why), 2 for bad usage.
import { parseArgs } from 'node:util';
import { freeze, FreezeError } from './src/freeze.mjs';

const USAGE = 'Usage: freeze.mjs <slug> --against real|preview|fake [--log <file>] [--serve <built folder> | --serve start|preview [--url <origin>]] [--refreeze]';
let args;
try {
  args = parseArgs({
    options: { log: { type: 'string' }, serve: { type: 'string' }, url: { type: 'string' }, against: { type: 'string' }, refreeze: { type: 'boolean', default: false } },
    allowPositionals: true,
  });
} catch (err) {
  process.stderr.write(`Usage error: ${err.message}. See render/README.md\n`);
  process.exit(2);
}
const [slug] = args.positionals;
if (!slug && !args.values.log) {
  process.stderr.write(USAGE + '\n');
  process.exit(2);
}
try {
  const r = await freeze({ slug, ...args.values });
  process.stdout.write(`${args.values.refreeze ? 'Re-froze' : 'Froze'} "${r.slug}": ${r.steps} steps, done-when met at step ${r.metAtStep}, against: ${args.values.against}.\n`);
  process.stdout.write('It can fail: with what done-when looks for hidden, the replay went red.\n');
  if (r.server) process.stdout.write(`Server mode: the replay runs "${r.server}" first.\n`);
  if (r.skipped.length) process.stdout.write(`Not repeated, they errored in the walk: steps ${r.skipped.join(', ')}.\n`);
  process.stdout.write(`Wrote ${r.spec}. Commit e2e/frozen/.\n`);
} catch (err) {
  if (!(err instanceof FreezeError)) throw err;
  process.stderr.write(`Not frozen: ${err.message}\n`);
  process.exit(1);
}
