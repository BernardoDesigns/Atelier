#!/usr/bin/env node
// Scripted task walk, for tests and for a deterministic check of a prototype.
//   node render/walk.mjs --plan <file> --script <file> [--allow-outside]
// The script is a JSON list of actions run through the same core the MCP server uses (see README).
// Exit codes: 0 the walk ran (whatever its outcome), 1 an action in the script was rejected, 2 bad usage,
// bad plan, nothing answering at the base URL, or the walk could not run.
import { readFile } from 'node:fs/promises';
import { parseArgs } from 'node:util';
import { loadWalkPlan, startWalk, runScript, ScriptError, WALK_DEFAULTS, PlanError, UnreachableError } from './src/walk.mjs';

function fail(message, code = 2) {
  process.stderr.write(String(message).split('\n')[0] + '\n');
  process.exit(code);
}

let args;
try {
  args = parseArgs({
    options: { plan: { type: 'string', default: WALK_DEFAULTS.plan }, script: { type: 'string' }, 'allow-outside': { type: 'boolean', default: false } },
    allowPositionals: false,
  }).values;
} catch (err) {
  fail(`Usage error: ${err.message}. See render/README.md`);
}
if (!args.script) fail('Usage error: --script <file> is required. See render/README.md');

let walk = null;
let code = 0;
try {
  const plan = await loadWalkPlan(args.plan, { allowOutside: args['allow-outside'] });
  let actions;
  try {
    actions = JSON.parse(await readFile(args.script, 'utf8'));
  } catch {
    throw new ScriptError(`Cannot read a JSON script at ${args.script}`);
  }
  walk = await startWalk(plan, { allowOutside: args['allow-outside'] });
  try {
    await runScript(walk, actions);
  } catch (err) {
    if (!(err instanceof ScriptError)) throw err;
    process.stderr.write(err.message.split('\n')[0] + '\n');
    code = 1;
  }
  await walk.close();
  const log = JSON.parse(await readFile(walk.logPath, 'utf8'));
  process.stdout.write(JSON.stringify({ slug: log.slug, outcome: log.outcome, doneWhen: log.doneWhen, summary: log.summary, log: walk.logPath }) + '\n');
} catch (err) {
  if (walk) await walk.close().catch(() => {});
  if (err instanceof ScriptError) fail(err.message, 2);
  if (err instanceof PlanError || err instanceof UnreachableError) fail(err.message, 2);
  fail(`Walk failed: ${err.message}`, 2);
}
process.exit(code);
