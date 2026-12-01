# render

Screenshots every target of a render plan at 2 themes x 3 breakpoints, runs axe on each shot, writes a manifest. It never starts a server: it takes a base URL that something else is already serving.

Install (self-contained, touches nothing outside `render/`):
`cd render && npm install && npx playwright install chromium`

## Render plan
`.atelier/render-plan.json`
```json
{ "baseUrl": "http://localhost:6006", "slug": "button",
  "targets": [ { "state": "default", "url": "/iframe.html?id=button--primary&viewMode=story",
                 "setup": [ { "click": "#open" }, { "fill": ["#name", "Ada"] }, { "wait": 200 } ] } ] }
```
- `slug`: letters, digits, `-`, `_`. `state`: file-name-safe after slugging (anything else becomes `-`, dots included); unique per plan.
- `setup` (optional) runs in order after load, before axe and the screenshot. Each step has exactly one key: `{"click": "<css>"}`, `{"fill": ["<css>", "<value>"]}`, `{"hover": "<css>"}`, `{"wait": <ms 0..30000>}`. A step that fails marks the target's shots `error`. A `click` that opens something animated may need a `{"wait"}` after it (transitions and animations are switched off before the shot, but content a script mounts late is not awaited).
- Themes `light`, `dark`; breakpoints `sm` 375, `md` 768, `lg` 1280 (height 800). Each context is created with that viewport before navigation, so the page lays out at the right width from the first paint (nothing is resized afterwards). Every shot sets `colorScheme` emulation and `data-theme="<theme>"` on `<html>`.
- Theme on plain app URLs: also a `dark` class on `<html>` (light removes it), put there as soon as `<html>` exists, before page scripts run, and re-applied after setup.
- Theme on Storybook frames (path ends in `iframe.html`): the harness does not touch the theme class (it only sets `data-theme`, see above), because theme decorators such as `withThemeByClassName` strip an externally set class on mount, story switch and theme change. It loads `iframe.html?id=<story>&viewMode=story&globals=theme:dark` (`theme:light` for light; other globals already in the URL are kept), so the host must expose a `theme` global with `light` and `dark`. After the story finishes rendering and again right before the shot, it asserts `<html>` shows the requested theme. By default that means the `dark` class is present if and only if the theme is dark (the shadcn and Tailwind convention). A mismatch (for example story-level `globals` overriding the URL global) marks the shot `error` with `Theme mismatch: requested dark but ...`, naming the class or attribute it checked and what it found; it is never shot silently.
- `parameters.harness.theme` changes what that check looks at. Set it once for all stories in `.storybook/preview`. Storybook deep-merges object parameters, key by key (checked in Storybook 10.6.8, `combineParameters`), so a story-level value is merged into the preview one: a story that sets `class` on top of a preview `attribute` ends up with both keys and errors, and a story that changes `attribute` keeps the preview's `values`. Only `theme: null` at story level replaces the whole value, and it falls back to the default `dark` class check. Do not use story-level overrides to switch kind. It reads the same `parameters.harness` object as `hover`.
  - Absent: the `dark` class, as above.
  - `{ "class": "<name>" }`: that class on `<html>` is present if and only if the theme is dark.
  - `{ "attribute": "<name>" }`: that attribute on `<html>` must equal `light` or `dark`. Add `"values": { "light": "<v>", "dark": "<v>" }` when the system uses other words.
  - Mantine, which sets `data-mantine-color-scheme` and never a `dark` class: `parameters: { harness: { theme: { attribute: 'data-mantine-color-scheme' } } }`. No shim needed.
  - `data-theme` (any case) is rejected as the attribute. The harness writes it on every frame itself, so checking it would only check the harness's own write. Point the check at the class or attribute your host's theme code sets.
  - There is no way to turn the check off. A malformed value (not an object, both keys, neither key, unknown keys, non-string, empty or whitespace-padded names, a class name with whitespace, `values` with `class`, a bad `values`, equal `light` and `dark` values) marks the shot `error` with a line naming `parameters.harness.theme`.
- Screenshot mode is full page, always exactly the viewport width (375, 768 or 1280) and the full document height (`fullPage: true` with a `clip` of `{ x: 0, y: 0, width: <viewport width>, height: <document height> }`; Playwright applies the clip in document coordinates). Without the clip, a page that overflows horizontally would give a PNG as wide as the document's scroll width, a desktop-looking image labelled `sm`. Horizontal overflow is measured just before the shot (after setup, hover and motion settling) as `document.documentElement.scrollWidth` against the viewport width, and reported in the manifest as `overflowX`; the part of the page beyond the viewport is cut off in the image, so `overflowX` is how you know it was there. A difference of 1px or less counts as 0. An element inside its own scrolling or clipping container (`overflow` other than `visible`) does not widen the document and is not counted. A page that fits in 800px gives an 800px-tall PNG, so a `position: fixed; height: 100vh` overlay or sheet is captured as exactly one viewport tall. On a longer page Chromium keeps fixed elements at viewport size at the top rather than stretching them; a fixed bar therefore shows once, at the top.
- The harness never clicks and never presses the mouse button before shooting, so `:focus-visible` from a Focus story's play function survives. Only an explicit `{"click"}` setup step clicks.
- Hover: a real pointer move (`:hover` applies; Storybook's `userEvent.hover` is synthetic and does not trigger it). Order of choice: a `{"hover": "<css>"}` setup step; else a Storybook story's `parameters.harness.hover` (a selector string, or `true` for the first interactive element), read from the live preview; `false` turns hover off for that story, name fallback included, and `""` is an error; else, when the state name contains `hover` or `hovered` as a `-`/`_` separated word, the first interactive element (`a[href]`, enabled `button`/`input`/`select`/`textarea`, `summary`, `[role=button|link|tab|menuitem]`, focusable `[tabindex]`), looked up inside `#storybook-root` first. If a hover is requested and nothing matches, the shot is `error`; if an element matches but the pointer cannot reach it (covered by an overlay, not visible), the error says `Hover on <selector> failed:` followed by Playwright's first line. `ATELIER_RENDER_STEP_TIMEOUT_MS` (default 5000) bounds a setup step or hover.
- Timing on Storybook frames (internals checked against Storybook 10.6.7): besides the story content check below, the harness waits for the preview's render phase to rest on `finished`, which in Storybook 10 comes after the play function and `afterEach` (`completed` and `errored` last microseconds; `completed` and `errored` also end the wait for Storybook 8, where `completed` is the last phase, with up to 500ms of extra grace for `finished`). The shot is `error` when: the phase is `aborted`; `body` has `sb-show-errordisplay` (a render error, or a play function that throws with the default `throwPlayFunctionExceptions`); or the addons channel reported an error. The channel is listened to from before the page scripts run: `playFunctionThrewException`, `storyThrewException`, `storyErrored`, `unhandledErrorsWhilePlaying` and `storyFinished` with `status: "error"`. That last route is what catches a play error when `parameters.throwPlayFunctionExceptions` is `false`, where Storybook only logs it and still ends on `finished` with no error display. A phase that never rests within the story timeout is `error`.
- Motion: settled after the finished phase and after hover, not removed. Finite CSS animations and transitions are finished, so a `forwards` animation (sheet slide-in) is shot at its end state; infinite ones (skeleton pulse, spinner) cannot finish and are paused at their first keyframe (`currentTime` 0). Transitions are then switched off. The harness does not use `animation: none` (that reverts to the base style, which is not the end state), and the screenshot uses Playwright's `animations: 'allow'` so the held frame is not cancelled.
- Order on Storybook frames: story content, finished phase, error checks, theme check, setup, hover, settle motion, theme check, shot, axe. The page also waits for network idle (2s cap, never fails a shot).

## Motion mode (opt-in)
Stills settle every animation, so motion is never looked at. A target that carries a `motion` key gets a frame strip per transition and four mechanical checks. A target without the key behaves exactly as before: same shots, same manifest, no `motion` fields.
```json
{ "state": "welcome", "url": "/welcome",
  "motion": { "primary": "#cta",
              "shots": [ { "theme": "light", "bp": "sm" }, { "theme": "light", "bp": "lg" } ],
              "transitions": [ { "name": "entrance", "trigger": "load", "windowMs": 800, "frames": 6 },
                               { "name": "open-menu", "trigger": [ { "click": "#menu" } ] } ] } }
```
- `transitions` (required, at least one): `name` (letters, digits, `-`, `_`, unique per target), `trigger`, `windowMs` (100 to 3000, default 1000), `frames` (5 to 8, default 6).
- `trigger`: `"load"` (the page load itself, an entrance) or a non-empty array of setup steps (`click`, `fill`, `hover`; `wait` is not allowed) that start it. For a step trigger the target's own `setup` runs first to reach the starting state, with all motion settled, then the trigger steps run and the window starts. Animations the trigger creates start at 0, whichever step created them.
- `primary` (optional): CSS selector of the primary action, used by the load-budget check.
- `shots` (optional): which theme and breakpoint combinations get a strip. Default light at `sm` and light at `lg`, to keep volume and time down. Other shots of the target are still taken as usual, without motion.
- Storybook frame targets are not supported yet: every check on them is `not-checked` with the reason `motion mode does not support Storybook targets yet`, and no strip is written.

Tokens file, passed with `--motion-tokens <file>` (conventionally `atelier.motion.json` at the host repo root):
```json
{ "durations": [150, 250, 400], "easings": ["ease-out", "cubic-bezier(0.4, 0, 0.2, 1)"], "loadBudgetMs": 600, "layoutShiftMax": 0.05 }
```
`durations` (ms) and `easings` (CSS strings) are required. `0` is always allowed. Easings are compared after normalising: `ease-out` equals `cubic-bezier(0, 0, .58, 1)`, and `0.40` equals `.4`. Accepted: `linear`, `ease`, `ease-in`, `ease-out`, `ease-in-out`, `cubic-bezier(x1, y1, x2, y2)` with x in 0..1, `steps(...)`, `linear(...)`. `loadBudgetMs` defaults to 600, `layoutShiftMax` to 0.05 (a unitless layout-shift score, summed over the whole transition). A bad tokens file or a bad `motion` block is a harness error: exit 2, one stderr line, like a bad plan.

Output per transition, next to the stills:
```
<state>.<theme>.<bp>.motion-<name>.f0.png ... f5.png     one frame each
<state>.<theme>.<bp>.motion-<name>.sheet.png             contact sheet: frames left to right, time in ms under each (open this one)
<state>.<theme>.<bp>.motion-<name>.reduced-first.png / .reduced-last.png   the prefers-reduced-motion run
```
Frames are evenly spaced across the window, the first at 0 and the last at `windowMs`. The sheet is composed in a blank browser page, so there is no extra dependency.

Manifest: each shot that has motion gets a `motion` list, and the manifest gets a top-level `motion` summary:
```json
{ "state": "welcome", "theme": "light", "bp": "sm", "path": "welcome.light.sm.png", "status": "ok",
  "motion": [ { "name": "entrance", "trigger": "load", "windowMs": 800,
    "frameTimes": [0, 160, 320, 480, 640, 800],
    "frames": ["welcome.light.sm.motion-entrance.f0.png", "..."],
    "contactSheet": "welcome.light.sm.motion-entrance.sheet.png",
    "reducedFrames": { "first": "welcome.light.sm.motion-entrance.reduced-first.png", "last": "welcome.light.sm.motion-entrance.reduced-last.png" },
    "deterministic": true,
    "checks": {
      "tokens": { "status": "fail", "reason": "1 off-token value(s) in 1 animation(s)",
                  "details": { "animations": 1, "violations": [ { "key": "div.card|rise|easing ease-in", "kind": "easing", "element": "div.card", "property": "rise", "value": "ease-in" } ] } },
      "reduced-motion": { "status": "pass", "reason": "...", "details": { "normalMovingElements": 4 } },
      "layout-shift": { "status": "pass", "reason": "layout shift 0 is at or under the ceiling 0.05", "details": { "total": 0, "ceiling": 0.05, "entries": 0 } },
      "load-budget": { "status": "pass", "reason": "#cta was usable at 200ms, budget 600ms", "details": { "primary": "#cta", "budgetMs": 600, "measuredMs": 200, "resolutionMs": 25 } } } } ] }
```
Top level: `"motion": { "transitions": 1, "checks": { "tokens": { "pass": 0, "fail": 1, "not-checked": 0 }, "reduced-motion": {...}, "layout-shift": {...}, "load-budget": {...} } }`. A violation has a stable `key` (`<element>|<property>|<value>`), so two runs can be compared. Check failures are data: they never change the exit code, as with axe and overflow.

The four checks (status `pass`, `fail` or `not-checked`, always with a `reason`):
- `tokens`: every CSS animation, CSS transition and Web Animation seen during the transition has a duration and an easing from the tokens file. Delay is not checked. A CSS animation's easing is read from its keyframes (the `animation-timing-function`), a transition's from its timing function. A violation names the element (same description as `overflowBy`, pseudo-elements add `::before`), the animation name or transition property, and the value. No tokens file: `not-checked`, never `pass`. Motion that changed an element's style with no Animation object on it or on an ancestor is JS-driven and cannot be checked: it is listed under `details.unchecked.jsDriven` with a count. If nothing checkable was seen, the status is `not-checked` (JS-driven motion alone never gives `pass`).
- `reduced-motion`: the transition is run again with `prefers-reduced-motion: reduce`. `pass` when the normal run has movement (an element's box moved, resized or got a new transform between samples, more than 0.5px) and the reduced run has none (opacity and colour changes are allowed) and the content the normal run ends with (visible text, images, controls) is present and visible at the end of the reduced run. `fail` when the same movement still happens, or content is missing. No movement in the normal run: `not-checked`.
- `layout-shift`: the sum of the browser's `layout-shift` entries from the start of the window to 500ms after its end (for a load transition, including the load itself) against `layoutShiftMax` (default 0.05, also used without a tokens file). Transforms do not shift layout, which is right. Entries are counted even when they follow an input, so a click that pushes content is caught.
- `load-budget`: only for a `load` transition with `motion.primary`. Samples every 25ms until `max(windowMs, budget + 1000)` (at most 12s) and takes the first time the primary is usable: in the viewport, not `visibility: hidden`, effective opacity (the product up the ancestor chain) at least 0.9, `pointer-events` not `none`, and a hit test at the centre of its visible part returns it or a descendant. `pass` when that time is at or under `loadBudgetMs` (default 600, also used without a tokens file). `measuredMs` has 25ms resolution. A primary that is never usable in the scan is `fail`. Otherwise `not-checked`.

How time is controlled, and what is deterministic. Two mechanisms run together, checked on Chromium under Playwright 1.65.1:
- CSS animations, CSS transitions and Web Animations are paused and stepped by setting each Animation's `currentTime` from `document.getAnimations()`. A page rule `animation-play-state: paused` holds CSS animations from the first frame, a `transitionrun` listener pauses transitions as they appear, and `Element.animate` is wrapped so a script-created animation starts paused.
- JavaScript-driven motion (`setTimeout`, `setInterval`, `requestAnimationFrame`, `Date.now`, `performance.now`) runs on Playwright's `page.clock`, installed before navigation, paused at once and advanced with `runFor` between samples. The clock does not control `document.timeline`, CSS or Web Animation playback, video, workers or the network, which is why the first mechanism exists. Playwright's clock leaves `performance.now()` and the fake `requestAnimationFrame` 0 or 1ms off from run to run (real milliseconds between its install and pause leak in), so the harness rebases `performance.now()` on the fake `Date` and rebuilds `requestAnimationFrame` on the fake `setTimeout`, on 16ms boundaries. Without that, a tween read 1ms apart between two runs.
- `layout-shift` entries do fire while stepping, because a real frame is rendered after each step (a 1x1 screenshot between strip frames). So they are measured in the same pass, not in a separate real-time pass.
- Each capture runs in its own browser context: the fake clock belongs to the context and would freeze timers (axe, the next target) in any page that shared it.
- `deterministic` is `true` for CSS and Web Animation motion, and for JS motion that only uses the fake clock. A transition with JS-driven motion is captured a second time and compared (every sample and frame), so for those the flag is measured. It is `false` when the page reads something the clock does not control, for example `document.timeline.currentTime`; those frames are best effort and `determinismNote` says so. `null`: nothing was captured. CSS-only transitions are not re-run to verify; the test suite checks that two runs of a fixture give byte-identical frames.
- Limits: an animation is assumed to start when it is first seen, at the sample where it appears (50ms resolution, 25ms for a load transition with `primary`); a late-started animation can be off by up to that. Animations present before the trigger of a step transition are settled (finite ones finished, infinite ones held at their first frame) and not part of it. Keyframe easings that differ per keyframe are each checked. Samples cover at most 800 elements.

Cost: each transition per shot is a normal capture, a reduced-motion capture, and for JS-driven motion a verification capture. A sample is about 30ms, so expect roughly 2 to 6 seconds per transition per shot.

## Commands
```
node render/cli.mjs [--plan .atelier/render-plan.json] [--out .atelier/renders] [--fixtures-dir <dir>] [--motion-tokens <file>]
node render/cli.mjs storybook --index <storybook-static/index.json | http://localhost:6006/index.json> \
     --base-url <url> --slug <slug> [--out .atelier/render-plan.json] [--include <glob>]... [--exclude <glob>]...
```
`storybook` reads the Storybook 10 index shape `{"v":5,"entries":{"<id>":{type,subtype,id,title,name,importPath,componentPath,tags,exportName}}}`. It keeps `type: "story"` entries, drops `type: "docs"` and `subtype: "test"` (component tests that re-render their parent story), filters on story id (`*` and `?` globs), and writes targets with `state` = slugged id and `url` = `/iframe.html?id=<id>&viewMode=story`. An http index must be on localhost and is fetched without following redirects.
Targets whose path ends in `iframe.html` (Storybook frames) also wait for story content (rule below); if the story never renders within 10s (`ATELIER_RENDER_STORY_TIMEOUT_MS` overrides) the shot is `error`, not `ok`.
A story counts as rendered when `#storybook-root` has a child element, or `<body>` has a direct child that is not `#storybook-root`/`#storybook-docs`, a script/style/link, or an `sb-` wrapper (portal-only dialogs and toasts); `sb-show-preparing-story` and `sb-show-preparing-docs` must also be gone.
Pages run with CSP bypassed (the harness injects a style that disables animations). The out dir and slug folder must not be symbolic links (exit 2).
`--out` must be relative with no `..` in both commands unless `--allow-outside` is passed.

## Output
```
.atelier/renders/<slug>/<state>.<theme>.<bp>.png
.atelier/renders/<slug>/manifest.json
.atelier/renders/<slug>/axe.json
```
`manifest.json`: `{ "slug", "baseUrl", "generatedAt": "<ISO>", "shots": [ { "state", "theme", "bp", "path": "<state>.<theme>.<bp>.png" (relative to this folder), "status": "ok" | "missing" | "error", "error"?: "<reason>", "overflowX"?: <px>, "overflowBy"?: "<element>" } ], "axe": { "minor", "moderate", "serious", "critical" }, "overflow": <count> }`. Every target gets 6 shot entries. `missing`: navigation failed or HTTP >= 400 (no PNG written). `error`: setup or axe threw (no PNG).
- `overflowX`: how many pixels the document is wider than the viewport, `0` when it fits (1px or less counts as fitting). Present on every shot that was measured, i.e. whenever a PNG was taken; absent on `missing` shots and on `error` shots that failed before the shot. The PNG itself is always exactly the viewport wide, so this number is the only trace of the overflow.
- `overflowBy`: only when `overflowX` is above 0. A short description of the element whose right edge goes furthest past the viewport (first in document order on a tie, so the outermost): tag, `#id`, first class, `[data-slot="..."]`, for example `table#grid.data-grid[data-slot="table"]`. Fixed-position elements and elements inside a clipping or scrolling ancestor are not considered. Best effort: left out when no single element is found (for example overflow caused only by a transform or a pseudo-element).
- Measurement details: width is the scrolling element's `scrollWidth` (the page's real scrollable width), so `body{overflow-x:hidden}` under a scrolling `html` gives 0, as the page cannot scroll sideways. Content cut off by `html{overflow-x:hidden}` is still reported, because the document is still that wide. The culprit search adds `scrollX` to each right edge, so a setup step that scrolled sideways does not skew it (chosen over scrolling to x=0, which could end a hover). `overflowBy` is capped at 120 characters. Fixed elements and their descendants are skipped.
- A shot with a PNG but no `overflowX` means the measurement itself threw (a page that patches `getComputedStyle` or `getBoundingClientRect`, say); the shot is still taken, at the viewport width and full height.
- Right-to-left pages are not handled: the clip starts at the document's left edge, so content overflowing to the left is neither reported nor shown.
- `overflow` (top level, next to `axe`): the number of shots with `overflowX` above 0.
- Overflow is information for a reviewer and never changes the exit code. Each overflowing shot also prints one stdout line, `OVERFLOW <state>.<theme>.<bp>: page is <n>px wider than <width>`, before any `FAIL` lines.

`axe.json`: `{ "slug", "shots": [ { "state", "theme", "bp", "violations": [ { "id", "impact": "minor|moderate|serious|critical", "help", "nodes": <count> } ] } ], "totals": { "minor", "moderate", "serious", "critical" } }`. Only shots that loaded are listed. `manifest.axe` equals `totals`. Both files are written even when the run fails.

## Exit codes
- `0` ok (some missing targets are reported in the manifest, not failed)
- `1` axe found serious or critical violations; stdout has one `FAIL <state>.<theme>.<bp>: <rule id> (<impact>)` line per violation
- `2` usage error, bad plan, nothing answering at the base URL (one stderr line starting `Nothing answering at <baseUrl>`), no shot rendered `ok` (manifest and axe.json are still written), or the run could not complete

## Reruns
At the start of a run, `*.png`, `manifest.json` and `axe.json` inside that one slug folder are deleted, so a renamed or dropped state never leaves a stale PNG beside the new manifest. Nothing else is touched.

## Fixtures and tests
`--fixtures-dir` answers every request to the base URL's origin from that folder through Playwright route interception (`/` maps to `index.html`, a missing file is a 404, other origins are blocked). No port is opened and the base URL probe is skipped, so the host can be a made-up one like `http://fixture.test`.
`cd render && npm test` runs all specs in `tests/`; fixtures live in `tests/fixtures/`.
