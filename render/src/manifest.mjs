// manifest.json writer.
//
// {
//   "slug": "<slug>",
//   "baseUrl": "<baseUrl>",
//   "generatedAt": "<ISO time>",
//   "shots": [
//     { "state": "<slugged state>", "theme": "light|dark", "bp": "sm|tablet|md|lg|wide",
//       "path": "<state>.<theme>.<bp>.png",   // relative to the manifest's folder
//       "status": "ok|missing|error",
//       "error": "<reason, only when status is not ok>",
//       "overflowX": n,          // only on shots with a PNG: px the document is wider than the viewport, 0 when none
//       "overflowBy": "<desc>",   // only when overflowX > 0 and an element could be named
//       "focusOnLoad": "<desc>",  // only when the page loaded with this element showing as focused; never on a story
//       "unreachable": [ { "element": "<desc>", "why": "covered by <desc>" | "no size" | "off screen" | "cut off by <desc>" } ],
//                                // only when a control is drawn and cannot be reached (reach.mjs); at most 20,
//                                // with "unreachableMore": n for the rest. A warning, never a failure.
//       "path2x": "<state>.<theme>.<bp>@2x.png",  // only for a target with "scale": 2 whose 2x still was taken
//       "error2x": "<reason>",   // only when that 2x still failed; status stays as the 1x shot set it
//       "spacing": { "offScale": [ { "element", "property", "value" } ], "proximity": [ { "element", "container",
//                    "inside", "what": "padding" | "gap", "outside" } ], "offScaleMore": n, "proximityMore": n },
//                                // only with --host, and only on a shot that found something. A warning, never a failure.
//       "offCenter": [ { "element", "left": <px of room>, "right": <px of room> } ],
//                                // only on a window under 900px, when a part that stands alone is off center
//                                // (centering.mjs); at most 12, "offCenterMore": n for the rest. A warning.
//       "frames": [ { "name", "node", "selector", "limit", "drift": <percent of blocks that differ>, "where"?: { x, y, right, bottom },
//                    "size"?: { "frame": [w, h], "built": [w, h] }, "picture"?: "<...>.frame-<name>.png", "error"?: "<reason>" } ],
//                                // only on a host whose source of truth is Figma, on the shot a frame was drawn for
//                                // (frames.mjs). A warning, never a failure.
//       "motion": [ <transition>, ... ] }  // only on shots of a target with a `motion` key, for the theme and bp it lists
//   ],
//   "axe": null | { "minor": n, "moderate": n, "serious": n, "critical": n },
//   "overflow": n,               // number of shots with overflowX > 0
//   "crossState": "cross-state.md",  // the cross-state table beside this file (see elements.mjs)
//   "warnings": ["<a>.png is pixel-identical to <b>.png: ..."],  // only when two states of one theme and bp gave the same PNG,
//                                // or "<state> loads with a focus ring on <desc>, ...", one per state and element
//                                // or "<state>: <desc> is drawn but cannot be reached at <bps>: <why> ...", one per
//                                // state, control and reason, 12 at most and then a count of the rest
//                                // a shot whose setup scrolled also carries "scrollY": n, where the page stood
//   "motion": { "transitions": n, "checks": { "<check>": { "pass": n, "fail": n, "not-checked": n } } }
//                                // only when the plan has a target with a `motion` key
// }
//
// "axe" is the per-impact violation totals from axe.json (same four counts); null only if no axe pass ran.
//
// <transition> (opt-in motion mode, see motion.mjs):
//   { "name": "<transition name>", "trigger": "load" | "steps", "windowMs": n,
//     "frameTimes": [0, 160, ...],            // ms from the start of the transition, first = 0, last = windowMs
//     "frames": ["<state>.<theme>.<bp>.motion-<name>.f0.png", ...],   // one PNG per frame time
//     "contactSheet": "<state>.<theme>.<bp>.motion-<name>.sheet.png", // frames left to right, time under each
//     "reducedFrames": { "first": "<...>.reduced-first.png", "last": "<...>.reduced-last.png" },  // prefers-reduced-motion run
//     "deterministic": true | false | null,   // null: no capture (Storybook target, failed still, failed transition) or the re-run failed
//     "determinismNote": "<why>",             // when anything was flagged JS-driven (re-run result), or the re-run failed
//     "jsDriven": { "count": n, "elements": ["<desc>", ...] },        // only when motion without an Animation to explain it was seen
//     "pagePaused": [ { "element": "<desc>", "property": "<name>" } ], // animations the page keeps paused: checked, not stepped
//     "scrollDriven": ["<desc> <name>", ...], // animations on a scroll or view timeline: not stepped
//     "stepErrors": n,                        // animations whose time could not be set
//     "positions": [0, 10, ...],              // a scrub: the percentages filmed; with ranges, each range's start, middle and end
//     "ranges": [ { "from": 0, "to": 20, "frames": [0, 1, 2], "changed": true } ],  // a ranged scrub: frame indexes, and whether start and end differ
//     "contactSheetNote" | "framesNote": "<why>",  // when the sheet or the frames could not be written; frames/contactSheet are then empty/null
//     "error": "transition failed: <reason>", // only when the capture threw; every check is then not-checked
//     // A shot whose still failed, or a Storybook target, gets entries with empty frames, a null contactSheet and every check
//     // not-checked with the reason ("still shot failed: <status> (<error>)", "motion mode does not support Storybook targets yet").
//     "checks": {
//       "tokens" | "reduced-motion" | "layout-shift" | "load-budget": {
//         "status": "pass" | "fail" | "not-checked", "reason": "<one line>",
//         "details": { ... },                  // per check; failures carry "violations"
//       } } }
// A violation is { "key": "<path>|<property>|<value>", "element": "<desc>", "path": "<where it sits>", "property": "<name>", "value": "<v>" }
// for tokens and reduced-motion (the key uses the element's path, so two plain divs differ; see README), and
// { "key": "<element>|<property>|<value>", "element": "<desc>", "property": "<name>", "value": "<v>" } for the rest,
// where the key is stable between runs so a later gate can compare them. tokens adds "kind": "duration" | "easing".
// Frames of a target without the `motion` key are never written, and its shots carry no `motion` field.
import { mkdir, writeFile } from 'node:fs/promises';
import path from 'node:path';
import { summarizeMotion } from './motion.mjs';

export function buildManifest({ plan, shots, axe = null, crossState = null, warnings = [], generatedAt = new Date().toISOString() }) {
  const manifest = { slug: plan.slug, baseUrl: plan.baseUrl, generatedAt, shots, axe, overflow: shots.filter((s) => s.overflowX > 0).length };
  if (crossState) manifest.crossState = crossState;
  if (warnings.length) manifest.warnings = warnings;
  // Only a plan with a motion target gets the summary, so a plan without one gives the manifest it always did.
  if (plan.targets.some((t) => t.motion)) manifest.motion = summarizeMotion(shots);
  return manifest;
}

export async function writeManifest(dir, manifest) {
  await mkdir(dir, { recursive: true });
  const file = path.join(dir, 'manifest.json');
  await writeFile(file, JSON.stringify(manifest, null, 2) + '\n');
  return file;
}
