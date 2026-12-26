#!/bin/bash
# Tests for host-check.py (v2.8.0 host setup): a host file that says something Atelier can't use is
# refused with the reason, and --write lands the AGENTS.md block and the lane rules without losing
# what was there. Prints PASS/FAIL lines for run.sh. Runs in mktemp dirs, no network.

G="$(cd "$(dirname "$0")/.." && pwd)"
F="$G/tests/fixtures/host-check"
ROOT=$(mktemp -d); ROOT=$(cd "$ROOT" && pwd -P)
trap 'rm -rf "$ROOT"' EXIT
pass=0; fail=0
ok() { echo "PASS host-check/$1"; pass=$((pass + 1)); }
no() { echo "FAIL host-check/$1: $2"; fail=$((fail + 1)); }
hc() { out=$(cd "$R" && python3 -I -B "$G/host-check.py" "$@" 2>&1); code=$?; }
want() { # <name> <exit code> <text the output must hold>
    if [ "$code" -eq "$2" ] && grep -Fq -- "$3" <<<"$out"; then ok "$1"; else no "$1" "exit $code: $out"; fi
}

R="$ROOT/host"; mkdir -p "$R/src/ui" "$R/src/old-forms" "$R/docs"; git -C "$R" init -q
echo 'export const space = [0, 4, 8]' >"$R/src/theme.ts"
use() { cp "$F/$1" "$R/docs/atelier-host.md"; }

use good-package.md; hc docs/atelier-host.md
want "a package host is ok" 0 "host: ok"
want "a host name that is another Atelier name gets a note" 0 "Atelier's md (768px) is this repo's sm"
want "a pending contradiction is counted in a note, never refused" 0 "1 contradiction waiting on the owner's ruling: Border grey"
use good-in-repo.md; hc docs/atelier-host.md
want "an in-repo host with no protected paths is ok" 0 "host: ok"

use good-package.md; hc docs/atelier-host.md --json
if [ "$code" -eq 0 ] && jq -e '.breakpoints[1] == {name: "md", px: 768, host: "sm"} and .spacing.scale == [0,4,8,12,16,24,32]
    and .commands.e2e == null and .commands.lint == "npm run lint" and .protected[0].path == "billing/"' <<<"$out" >/dev/null; then
    ok "--json says what the file says, backticks off and none as null"
else no "--json says what the file says" "$out"; fi
if jq -e '.approved[0] == {part: "src/ui", why: "the wrappers every new screen uses"} and .legacy == [{part: "src/old-forms", instead: "src/ui"}]
    and .tokens == {use: "semantic", source: "src/theme.ts", never: "raw hex values"} and (.glossary | length) == 2
    and .contradictions[1] == {topic: "Border grey", found: "#E5E5E5 and #E6E6E6 in src/theme.ts", ruling: "pending"}
    and .review == {major: ["a payment total that can be misread"], quiet: [{path: "src/generated/**", why: "written by the API client generator"}], minorCap: 5}' <<<"$out" >/dev/null; then
    ok "--json carries approved, legacy, tokens, glossary, contradictions and review (U9, U28, U16)"
else no "--json carries U9 and U28" "$out"; fi
sed 's/^- Scale: 0, 4, 8, 12, 16, 24, 32$/&\n- Parts prefix: mantine-/' "$F/good-package.md" >"$R/docs/atelier-host.md"; hc docs/atelier-host.md --json
if [ "$code" -eq 0 ] && jq -e '.spacing.partsPrefix == "mantine-"' <<<"$out" >/dev/null; then
    ok "--json carries the parts prefix the spacing checks leave out"
else no "--json carries the parts prefix" "exit $code: $out"; fi
use good-package.md; hc docs/atelier-host.md --json
if jq -e '.spacing | has("partsPrefix") | not' <<<"$out" >/dev/null; then ok "no parts prefix line, no partsPrefix"
else no "no parts prefix line, no partsPrefix" "$out"; fi
use good-in-repo.md; hc docs/atelier-host.md --json
if jq -e '.spacing.scale == [0, 0.25, 0.5, 1, 1.5] and .protected == [] and .team == [] and .glossary == [] and .contradictions == [] and .tokens.never == null and .review == {major: [], quiet: [], minorCap: 3}' <<<"$out" >/dev/null; then
    ok "--json keeps rem steps and None. as empty lists"
else no "--json keeps rem steps" "$out"; fi

# U84: where previews save. Optional, last, and a shared store is a gap and never a refusal.
use good-package.md; hc docs/atelier-host.md
want "a file from before Saved data still passes, with a note" 0 'no "## Saved data" section'
saved() { { cat "$F/good-package.md"; printf '\n## Saved data\n\n- Live site: a blob store\n- Previews: %s\n' "$1"; } >"$R/docs/atelier-host.md"; hc docs/atelier-host.md; }
saved "shared"; want "previews that share the live store are named as a gap" 0 "host: gap: previews save where the live site reads"
saved "unknown"; want "not knowing is a gap too" 0 "host: gap: nobody has said"
saved "own store | drafts go under preview/"
if [ "$code" -eq 0 ] && ! grep -q 'gap\|Saved data' <<<"$out"; then ok "previews with a store of their own are no gap"; else no "own store" "$out"; fi
saved "probably fine"; want "anything else is refused" 1 "Previews starts with one of"

# U52: a host that started in Figma names its file and the frames a build is held to.
mkdir -p "$R/docs/figma"
printf '\x89PNG\r\n\x1a\n' >"$R/docs/figma/card.png"
frames() { printf '%s' "$1" >"$R/docs/figma/frames.json"; }
CARD='{"name":"card","node":"12:34","still":"card.png","width":320,"height":240,"theme":"light","bp":"lg"}'
figma() { # <lines to add under Design system>
    awk -v add="$1" '{print} /^- Look up parts:/ {print add}' "$F/good-package.md" >"$R/docs/atelier-host.md"
}
BOTH=$'- Source of truth: figma AbCdEf123456\n- Frames: docs/figma/frames.json'
frames "{\"frames\":[$CARD]}"; figma "$BOTH"; hc docs/atelier-host.md --json
if [ "$code" -eq 0 ] && jq -e '.figma.file == "AbCdEf123456" and .figma.list == "docs/figma/frames.json" and .figma.limit == 1 and .figma.frames[0].node == "12:34"' <<<"$out" >/dev/null; then
    ok "--json carries the Figma file, its frames and a limit of 1 by default"
else no "--json carries the Figma file" "exit $code: $out"; fi
hc docs/atelier-host.md --write
if grep -Fq 'Source of truth: the Figma file AbCdEf123456. Build a part from its frame in docs/figma/frames.json' "$R/AGENTS.md"; then ok "--write names the Figma file"
else no "--write names the Figma file" "$out"; fi
rm -f "$R/AGENTS.md" "$R/.claude/lane-rules.json"
use good-package.md; hc docs/atelier-host.md --json
if jq -e 'has("figma") | not' <<<"$out" >/dev/null; then ok "no source of truth line, no figma"; else no "no source of truth line, no figma" "$out"; fi
figbad() { hc docs/atelier-host.md; want "refuses $1" 1 "$2"; }
figma '- Source of truth: figma AbCdEf123456'; figbad "Figma with no frames list" 'needs a "- Frames: <path to frames.json>" line'
figma '- Frames: docs/figma/frames.json'; figbad "a frames list with no Figma file" 'Source of truth is "figma <file key>"'
figma $'- Source of truth: the code\n- Frames: docs/figma/frames.json'; figbad "another source of truth" 'Source of truth is "figma <file key>"'
figma "$BOTH"
frames '{"frames":[]}'; figbad "an empty frames list" "with one frame or more"
frames "{\"limit\":80,\"frames\":[$CARD]}"; figbad "a limit past 50" "limit is a percent from 0 to 50"
frames "{\"frames\":[$CARD,$CARD]}"; figbad "two frames with one name" "needs a name of its own"
frames "{\"frames\":[${CARD/card.png/gone.png}]}"; figbad "a still that is not there" "still docs/figma/gone.png is not a PNG in this repo"
frames "{\"frames\":[${CARD/card.png/..\/..\/..\/x.png}]}"; figbad "a still outside the repo" "is not a PNG in this repo"
frames "{\"frames\":[${CARD/\"bp\":\"lg\"/\"bp\":\"xl\"}]}"; figbad "an unknown breakpoint" "a bp of sm, md or lg"
frames "{\"frames\":[${CARD/320/\"320\"}]}"; figbad "a width that is not a number" "needs exactly name, node, still"

bad() { # <fixture> <text the refusal must hold>
    use "$1.md"; hc docs/atelier-host.md
    if [ "$code" -eq 1 ] && grep -Fq -- "$2" <<<"$out" && grep -q '^Accepts: ' <<<"$out"; then ok "refuses $1"
    else no "refuses $1" "exit $code: $out"; fi
}
bad bad-template "the template comment is still in it"
bad bad-placeholder "a <placeholder> is still in it"
bad bad-kind "Kind is one of package, in-repo, none, not library"
bad bad-widths "each width is wider than the one before it"
bad bad-two-breakpoints "one line each for sm, md and lg"
bad bad-scale "three steps or more, smallest first"
bad bad-source "Source src/nope.ts is not a file in this repo"
bad bad-parts-prefix "Parts prefix is the class prefix the design system's own parts carry, one word with no dot"
bad bad-parts-prefix-in-repo "Parts prefix is only for a package design system"
bad bad-approved-missing-path "Approved and legacy: src/old-tables is not a path in this repo"
bad bad-protected-outside "../other/ leads out of the repo"
bad bad-protected-no-why "Protected paths: a line it doesn't know: - billing/"
bad bad-build-none "Build is never none"
bad bad-no-commands "the sections have to be, in this order"
bad bad-in-repo-no-folder "an in-repo system names its folder under Wrappers"
bad bad-no-approved 'at least one "- approved: <part> | why: <reason>" line'
bad bad-legacy-no-instead "Approved and legacy: a line it doesn't know: - legacy: src/old-forms"
bad bad-token-layer "Tokens: Use is semantic or primitive, not both"
bad bad-contradiction-no-ruling "Contradictions: a line it doesn't know: - Border grey | found: two greys"
bad bad-glossary "Glossary: a line it doesn't know: - Settle: mark a payment as cleared"
bad bad-no-cap 'Review: one "- Minor cap: <n>" line'
bad bad-quiet-outside "Review: quiet path ../shared/ leads out of the repo"
hc docs/nosuch.md; want "a missing file is refused" 1 "can't read docs/nosuch.md"
hc; want "no file is refused with the usage" 1 "host: usage:"

# --write: a new AGENTS.md block, then a second run that changes nothing, then an edit that replaces it.
printf '# House rules\n\nKeep it small.\n' >"$R/AGENTS.md"
mkdir -p "$R/.claude"; printf '{"protected": ["payments/"], "note": "mine"}\n' >"$R/.claude/lane-rules.json"
use good-package.md; hc docs/atelier-host.md --write
want "--write updates AGENTS.md" 0 "host: AGENTS.md updated"
want "--write adds the protected paths" 0 "gained billing/, src/legacy/**"
if grep -q '^Keep it small.$' "$R/AGENTS.md" && grep -Fq 'Atelier md = 768px (here: sm)' "$R/AGENTS.md" \
    && grep -Fq 'A part the package has is not missing' "$R/AGENTS.md" && grep -Fq 'build `npm run build`' "$R/AGENTS.md" \
    && grep -Fq 'Never copy these, even though they exist: src/old-forms, use src/ui instead.' "$R/AGENTS.md" \
    && grep -Fq 'Tokens: use the semantic layer, from src/theme.ts. Never use raw hex values directly.' "$R/AGENTS.md" \
    && grep -Fq 'Settle means mark a payment as cleared' "$R/AGENTS.md" \
    && grep -Fq 'Card radius: 8px, the newer cards' "$R/AGENTS.md" \
    && grep -Fq 'Border grey: pending, ask the owner before a build touches it' "$R/AGENTS.md" \
    && grep -Fq 'Review: list at most 5 minor findings, the rest as a count. Major here also means: a payment total that can be misread. No minor or major findings on: src/generated/** (written by the API client generator).' "$R/AGENTS.md"; then
    ok "the block keeps the house rules and names the package, legacy, tokens, breakpoints, words, rulings and commands"
else no "the block" "$(cat "$R/AGENTS.md")"; fi
if jq -e '.protected == ["payments/", "billing/", "src/legacy/**"] and .note == "mine"' "$R/.claude/lane-rules.json" >/dev/null \
    && ls "$R/.claude/" | grep -q 'lane-rules.json.bak.*-host-setup'; then
    ok "lane rules keep what was there, add the rest and leave a backup"
else no "lane rules" "$(cat "$R/.claude/lane-rules.json")"; fi
before=$(cat "$R/AGENTS.md")
hc docs/atelier-host.md --write
want "a second --write changes nothing" 0 "host: AGENTS.md already up to date"
want "a second --write adds no paths" 0 "already has every path"
mkdir -p "$R/.github/atelier"; : >"$R/.github/atelier/pr-check.sh"; : >"$R/.github/atelier/cloud-browsers.sh"
hc docs/atelier-host.md --write
if grep -Fq 'bash .github/atelier/pr-check.sh' "$R/AGENTS.md" && grep -Fq 'cloud-browsers.sh)"' "$R/AGENTS.md" && ! grep -Fq 'pr-check.sh' <<<"$before"
then ok "a host with the CI kit is told to check a description before the PR opens, and to run browser tests in the cloud"
else no "the kit's two lines" "$(cat "$R/AGENTS.md")"; fi
sed -i.tmp 's/- Build: npm run build/- Build: pnpm build/' "$R/docs/atelier-host.md"; rm -f "$R/docs/atelier-host.md.tmp"
hc docs/atelier-host.md --write
if [ "$(grep -c 'atelier:host start' "$R/AGENTS.md")" -eq 1 ] && grep -Fq 'build `pnpm build`' "$R/AGENTS.md" \
    && [ "$before" != "$(cat "$R/AGENTS.md")" ]; then ok "an edited host file replaces the block, never adds a second"
else no "replace the block" "$(cat "$R/AGENTS.md")"; fi
printf 'not json' >"$R/.claude/lane-rules.json"
hc docs/atelier-host.md --write
want "a broken lane-rules.json is left alone" 1 "left it alone"
use bad-kind.md; rm -f "$R/AGENTS.md"; hc docs/atelier-host.md --write
if [ "$code" -eq 1 ] && [ ! -e "$R/AGENTS.md" ]; then ok "a refused file writes nothing"; else no "a refused file writes nothing" "$out"; fi

echo "host-check: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
