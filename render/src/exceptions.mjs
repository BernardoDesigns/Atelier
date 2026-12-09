// SPEC gate exceptions, for the motion checks (motion-lab findings 21 and 22).
//
// A SPEC may carry "- G11 Motion | exception: <reason>" under Definition of done. The one reader for that line
// is guardrails/spec-exceptions.sh: the stop hook, the PR gate and the critique check call the same file, so the
// harness asks it too and never parses a SPEC itself. An exception covers only the check its reason names.
// A check it covers keeps status "fail" and gains "excepted": the SPEC's reason. Nothing else changes.
import { execFile } from 'node:child_process';
import { access } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { promisify } from 'node:util';
import { PlanError } from './plan.mjs';

const READER = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..', 'guardrails', 'spec-exceptions.sh');

// [{ check, reason }] for the SPEC at specPath. A SPEC or a reader that is not there is a usage error: the
// caller named a SPEC, so "no exceptions" would be a guess.
export async function motionExceptions(specPath, reader = READER) {
  await access(specPath).catch(() => { throw new PlanError(`--spec: no readable file at ${specPath}`); });
  await access(reader).catch(() => { throw new PlanError(`--spec needs ${reader}, which is not there`); });
  const { stdout } = await promisify(execFile)('bash', [reader, specPath, '--motion']);
  return stdout.split('\n').filter(Boolean).map((l) => {
    const [check, ...rest] = l.split('\t');
    return { check, reason: rest.join('\t') };
  });
}

// Marks every failed check an exception covers, in place. Returns one line per marked check for the CLI.
export function applyExceptions(shots, exceptions) {
  const lines = [];
  for (const shot of shots) {
    for (const entry of Array.isArray(shot.motion) ? shot.motion : []) {
      for (const { check, reason } of exceptions) {
        const c = entry.checks && entry.checks[check];
        if (!c || c.status !== 'fail' || c.excepted) continue;
        c.excepted = reason;
        lines.push(`${shot.state}.${shot.theme}.${shot.bp} ${entry.name}: the ${check} check fails, and the SPEC's G11 line accepts it (${reason})`);
      }
    }
  }
  return lines;
}
