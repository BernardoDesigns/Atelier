#!/usr/bin/env node
// Stdio MCP server for the task walk. Newline-delimited JSON-RPC 2.0 on stdin and stdout, written by hand
// (no SDK). Nothing but protocol messages goes to stdout; diagnostics go to stderr.
//   node render/walk-mcp.mjs [--plan .atelier/walk-plan.json] [--allow-outside]
// With no --plan it walks the worktree whose build this session opened, wherever the server was started.
// The plan is read and checked at start (exit 2 if it is bad). The browser opens on the first tool call.
// When stdin closes the browser is shut down and the log is left on disk.
import { createInterface } from 'node:readline';
import { parseArgs } from 'node:util';
import { loadWalkPlan, prepareWalk, KEYS, WALK_DEFAULTS } from './src/walk.mjs';
import { buildRoot } from './src/worktree.mjs';

// Anything that prints by habit must not corrupt the protocol stream.
console.log = (...a) => console.error(...a);
console.info = (...a) => console.error(...a);

const SUPPORTED = ['2025-11-25', '2025-06-18', '2025-03-26', '2024-11-05'];
const SERVER_INFO = { name: 'atelier-walk', version: '0.1.0' };

const WHY = { type: 'string', description: 'One short line: what you expect this to do for the task.' };
const SURE = { type: 'string', enum: ['yes', 'unsure'], description: 'How sure you are that this is the right move.' };
const REF = { type: 'string', description: 'A ref such as "e3" from the latest view.' };
const schema = (properties, required) => ({ type: 'object', properties, required, additionalProperties: false });

const TOOLS = [
  {
    name: 'look',
    description: 'See the screen as it is now: a screenshot and a list of what is visible and can be acted on. Does not change the page and does not use a step. The first look also gives you the task.',
    inputSchema: schema({}, []),
  },
  {
    name: 'click',
    description: 'Click a control from the latest view.',
    inputSchema: schema({ ref: REF, why: WHY, sure: SURE }, ['ref', 'why', 'sure']),
  },
  {
    name: 'type',
    description: 'Type into a text field (replaces what is there), or choose an option by its visible label in a select.',
    inputSchema: schema(
      { ref: REF, text: { type: 'string', description: 'What to type.' }, submit: { type: 'boolean', description: 'Press Enter afterwards.' }, why: WHY, sure: SURE },
      ['ref', 'text', 'why', 'sure'],
    ),
  },
  {
    name: 'press',
    description: 'Press one key.',
    inputSchema: schema({ key: { type: 'string', enum: KEYS }, why: WHY, sure: SURE }, ['key', 'why', 'sure']),
  },
  {
    name: 'scroll',
    description: 'Scroll the page by about one screen. Where the page changes as it scrolls, the scroll is a quarter of a screen and costs half a step: scroll again to see the next part.',
    inputSchema: schema({ direction: { type: 'string', enum: ['down', 'up'] }, why: WHY, sure: SURE }, ['direction', 'why', 'sure']),
  },
  {
    name: 'pointer',
    description: 'Move the pointer without clicking, so what answers to a hover or follows the pointer shows. Give a control from the latest view, or a point on the screenshot: x and y in percent of the screen, across and down. The pointer stays where you put it.',
    inputSchema: schema(
      { ref: REF, x: { type: 'number', minimum: 0, maximum: 100, description: 'Percent across the screen, from the left.' }, y: { type: 'number', minimum: 0, maximum: 100, description: 'Percent down the screen, from the top.' }, why: WHY, sure: SURE },
      ['why', 'sure'],
    ),
  },
  {
    name: 'drag',
    description: 'Press on something, move it and let go, as a hand drags a carousel or a slider. Start on a control from the latest view, or on a point on the screenshot: x and y in percent of the screen, across and down. "by" is how far to move, in pixels: [across, down], so [-200, 0] drags 200 pixels to the left. The next view is taken once the page has come to rest.',
    inputSchema: schema(
      { ref: REF, x: { type: 'number', minimum: 0, maximum: 100, description: 'Percent across the screen, from the left.' }, y: { type: 'number', minimum: 0, maximum: 100, description: 'Percent down the screen, from the top.' }, by: { type: 'array', items: { type: 'integer', minimum: -2000, maximum: 2000 }, minItems: 2, maxItems: 2, description: 'How far to move, in pixels: [across, down].' }, why: WHY, sure: SURE },
      ['by', 'why', 'sure'],
    ),
  },
  {
    name: 'back',
    description: 'Go back one page, like the browser back button.',
    inputSchema: schema({ why: WHY, sure: SURE }, ['why', 'sure']),
  },
  {
    name: 'finish',
    description: 'End the walk. Say "done" if you finished the task, or "stuck" if you cannot. After this every tool returns an error.',
    inputSchema: schema(
      { outcome: { type: 'string', enum: ['done', 'stuck'] }, note: { type: 'string', description: 'What happened, in a sentence or two.' } },
      ['outcome'],
    ),
  },
];
const TOOL_NAMES = new Set(TOOLS.map((t) => t.name));

let args;
try {
  args = parseArgs({ options: { plan: { type: 'string' }, 'allow-outside': { type: 'boolean', default: false } }, allowPositionals: false }).values;
} catch (err) {
  process.stderr.write(`Usage error: ${err.message}\n`);
  process.exit(2);
}
let plan;
try {
  // With no --plan, the plan, the folder it serves and the log are all the build's own worktree's.
  if (!args.plan) process.chdir(await buildRoot({ planFile: WALK_DEFAULTS.plan }));
  plan = await loadWalkPlan(args.plan || WALK_DEFAULTS.plan, { allowOutside: args['allow-outside'] });
} catch (err) {
  process.stderr.write(String(err.message).split('\n')[0] + '\n');
  process.exit(2);
}

// The log folder is claimed and the first log (abandoned, no steps) is written now, before any tool call.
// A second server on the same <out>/<slug> refuses to start. Details of every failure go to stderr only.
let walk;
try {
  walk = await prepareWalk(plan, { allowOutside: args['allow-outside'] });
} catch (err) {
  process.stderr.write(String(err.message).split('\n')[0] + '\n');
  process.exit(2);
}

const send = (msg) => process.stdout.write(JSON.stringify(msg) + '\n');
const reply = (id, result) => send({ jsonrpc: '2.0', id, result });
const replyError = (id, code, message) => send({ jsonrpc: '2.0', id, error: { code, message } });

async function callTool(name, toolArgs) {
  let result;
  try {
    result = await walk[name](toolArgs || {});
  } catch (err) {
    // The agent gets no cause: paths, URLs and exception text stay on stderr.
    process.stderr.write(`walk-mcp: ${name} failed: ${String((err && err.message) || err).split('\n')[0]}\n`);
    return { content: [{ type: 'text', text: 'The walk could not run that.' }], isError: true };
  }
  const content = [];
  if (result.png) content.push({ type: 'image', data: result.png.toString('base64'), mimeType: 'image/png' });
  content.push({ type: 'text', text: result.text });
  return { content, ...(result.isError ? { isError: true } : {}) };
}

async function handle(msg) {
  if (!msg || typeof msg !== 'object' || Array.isArray(msg) || msg.jsonrpc !== '2.0' || typeof msg.method !== 'string') {
    if (msg && typeof msg === 'object' && !Array.isArray(msg) && ('result' in msg || 'error' in msg)) return; // a reply to us; we never ask
    return replyError(msg && msg.id !== undefined ? msg.id : null, -32600, 'Invalid request');
  }
  const isRequest = msg.id !== undefined && msg.id !== null;
  const { method, params } = msg;
  if (!isRequest) return; // notifications/initialized, notifications/cancelled and the rest need no answer
  switch (method) {
    case 'initialize': {
      const asked = params && params.protocolVersion;
      return reply(msg.id, {
        protocolVersion: SUPPORTED.includes(asked) ? asked : SUPPORTED[0],
        capabilities: { tools: {} },
        serverInfo: SERVER_INFO,
      });
    }
    case 'ping':
      return reply(msg.id, {});
    case 'tools/list':
      return reply(msg.id, { tools: TOOLS });
    case 'tools/call': {
      if (!params || typeof params.name !== 'string') return replyError(msg.id, -32602, 'tools/call needs params.name');
      if (!TOOL_NAMES.has(params.name)) return replyError(msg.id, -32602, `Unknown tool: ${params.name}`);
      if (params.arguments !== undefined && (params.arguments === null || typeof params.arguments !== 'object' || Array.isArray(params.arguments))) {
        return replyError(msg.id, -32602, 'params.arguments must be an object');
      }
      return reply(msg.id, await callTool(params.name, params.arguments));
    }
    default:
      return replyError(msg.id, -32601, `Method not found: ${method}`);
  }
}

// One line at a time, in order, so a slow tool call never lets a later reply overtake it.
let chain = Promise.resolve();
const rl = createInterface({ input: process.stdin, crlfDelay: Infinity });
rl.on('line', (line) => {
  if (!line.trim()) return;
  chain = chain.then(async () => {
    let msg;
    try {
      msg = JSON.parse(line);
    } catch {
      return replyError(null, -32700, 'Parse error');
    }
    try {
      await handle(msg);
    } catch (err) {
      process.stderr.write(`walk-mcp: ${err && err.stack ? err.stack : err}\n`);
      if (msg && msg.id !== undefined && msg.id !== null) replyError(msg.id, -32603, 'Internal error');
    }
  });
});

let closing = false;
async function shutdown(code) {
  if (closing) return;
  closing = true;
  // An action still in flight gets a few seconds (walk.close waits for it), then the browser is closed under it.
  await walk.close().catch((e) => process.stderr.write(`walk-mcp: close failed: ${e.message}\n`));
  process.exit(code);
}
rl.on('close', () => shutdown(0));
process.on('SIGTERM', () => shutdown(0));
process.on('SIGINT', () => shutdown(0));
