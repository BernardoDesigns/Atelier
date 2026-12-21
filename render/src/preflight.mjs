// U56: the proof tools check themselves first, and their own failures are Atelier's bugs, never the owner's.
// Canon's S1b and S1c walks failed on the tool's side three times (a request the first page never made, a done
// text that matched one of two fair routes) and its motion film lost about 40 minutes to the demo's rate limit.
// Each ended as an owed line with the owner's name. Here such a failure stops with a named reason and is written
// to .atelier/tool-bugs.md, which /build hands to the Atelier build thread instead of the PR's Owed list.
import { appendFile, mkdir } from 'node:fs/promises';
import path from 'node:path';

export class PreflightError extends Error {
  constructor(reason) {
    super(`Preflight stopped the walk: ${reason}`);
    this.reason = reason;
  }
}

export const TOOL_BUGS = '.atelier/tool-bugs.md';

// Records every answer a browser context gets: { url, path, status }. Rate-limited answers (429) are kept apart.
export function watchResponses(context, sink = { responses: [], limited: [] }) {
  context.on('response', (res) => {
    let p = '';
    try {
      p = new URL(res.url()).pathname;
    } catch {}
    const entry = { url: res.url(), path: p, status: res.status() };
    if (sink.responses.length < 2000) sink.responses.push(entry);
    if (entry.status === 429) sink.limited.push(entry);
  });
  return sink;
}

// The walk's checks before its first step. Returns the reason the walk cannot measure anything, or null.
// requests: paths (or parts of one) the first page must ask for and get a good answer to.
// blocked: requests the walk refused because they leave the prototype's origin.
export function preflightReason({ responses = [], limited = [], blocked = [], requests = [] }) {
  if (limited.length) {
    return `the app answered 429 (rate limited) at ${limited[0].path || limited[0].url}, so the walk would measure the limit, not the design. Wait for the limit to reset or raise it for local runs`;
  }
  for (const want of requests) {
    const hits = responses.filter((r) => r.path.includes(want));
    if (!hits.length) {
      const away = blocked.find((b) => String(b.url).includes(want));
      if (away) return `the first page asked for ${want} on another origin (${away.url}), which the walk refuses. Serve it from the prototype's own origin or give the walk the origin it needs`;
      return `the first page never asked for ${want}, which the task needs. Check that the walk's browser loads the page the way a person's does (signed in, same data, scripts allowed)`;
    }
    const good = hits.find((r) => r.status < 400);
    if (!good) return `the first page asked for ${want} and got HTTP ${hits[0].status}`;
  }
  return null;
}

// One line per tool failure, appended, so nothing earlier is lost: "- <when> | <tool> | <slug> | <reason>".
export async function noteToolBug({ tool, slug, reason, file = process.env.ATELIER_TOOL_BUGS || TOOL_BUGS, now = new Date() }) {
  const when = now.toISOString().slice(0, 16).replace('T', ' ');
  const line = `- ${when} | ${tool} | ${slug} | ${String(reason).replace(/\s+/g, ' ').replace(/\|/g, '/').trim()}\n`;
  try {
    await mkdir(path.dirname(path.resolve(file)), { recursive: true });
    await appendFile(file, line);
    return line;
  } catch {
    return null;
  }
}
