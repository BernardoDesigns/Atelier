// The host's setup file (docs/atelier-host.md), read through Atelier's own checker so the render and the
// checker never disagree about what the file says. Gives the three widths to shoot at and the spacing
// scale the spacing checks hold the page to. A file the checker refuses is refused here, with its words.
import { execFileSync } from 'node:child_process';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { PlanError } from './plan.mjs';

export const HOST_CHECK = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../../guardrails/host-check.py');

export function loadHost(file, { check = HOST_CHECK } = {}) {
  let out;
  try {
    out = execFileSync('python3', ['-I', '-B', check, file, '--json'], { encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] });
  } catch (err) {
    // One line: the CLI prints only the first line of an error.
    const said = String(err.stdout || err.stderr || err.message).trim().split('\n').map((l) => l.replace(/^host: /, '')).join(' ');
    throw new PlanError(`--host ${file} was refused by host-check.py: ${said}`);
  }
  const data = JSON.parse(out);
  const widths = Object.fromEntries(data.breakpoints.map((b) => [b.name, b.px]));
  const spacing = { scale: data.spacing.scale, unit: data.spacing.unit, source: data.spacing.source };
  // The design system's own parts (their class prefix, such as cds--) are left out of the spacing checks.
  if (data.spacing.partsPrefix) spacing.partsPrefix = data.spacing.partsPrefix;
  // U52: a host that started in Figma. Its frames list and the stills beside it were checked with the file.
  return { file, widths, spacing, ...(data.figma ? { figma: data.figma } : {}) };
}
