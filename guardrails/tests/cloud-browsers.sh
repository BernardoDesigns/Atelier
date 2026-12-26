#!/bin/bash
# Tests for cloud-browsers.sh (U88): the installed browser builds under the names a repo's Playwright wants.
# Prints PASS/FAIL lines for run.sh. Runs in a mktemp repo, no network, no real browser.

G="$(cd "$(dirname "$0")/.." && pwd)"
ROOT=$(cd "$(mktemp -d)" && pwd -P); trap 'rm -rf "$ROOT"' EXIT
export TMPDIR="$ROOT/tmp"; mkdir -p "$TMPDIR" "$ROOT/repo/sub" "$ROOT/have" "$ROOT/bare"
pass=0; fail=0
is() { if [ "$2" = "$3" ]; then echo "PASS cloud-browsers/$1"; pass=$((pass + 1)); else echo "FAIL cloud-browsers/$1: got '$2', not '$3'"; fail=$((fail + 1)); fi; }
ask() { out=$(cd "$ROOT/${1:-repo/sub}" && bash "$G/cloud-browsers.sh" 2>&1); code=$?; }
git -C "$ROOT/repo" init -q
export PLAYWRIGHT_BROWSERS_PATH="$ROOT/have"
ask; is "no Playwright installed: refused" "$code" 2; grep -q '^Accepts:' <<<"$out"; is "and says what would work" "$?" 0
ask bare; is "outside a repo: refused" "$code" 2
mkdir -p "$ROOT/repo/node_modules/playwright-core"
echo '{"browsers":[{"name":"chromium","revision":"1200"},{"name":"chromium-headless-shell","revision":"1200"},{"name":"firefox","revision":"1"},{"name":"ffmpeg","revision":"1011"}]}' \
    >"$ROOT/repo/node_modules/playwright-core/browsers.json"
ask; is "a browser that isn't there at all: refused" "$code" 2; grep -q 'no build of chromium' <<<"$out"; is "by name" "$?" 0
mkdir -p "$ROOT/have"/{chromium-990,chromium-1194,chromium_headless_shell-1194,ffmpeg-1011}
ask; is "another build: a folder of its own" "$code $out" "0 $TMPDIR/pw-cloud-browsers"
is "the newest build stands in" "$(readlink "$out/chromium-1200")" "$ROOT/have/chromium-1194"
is "the headless one too" "$(readlink "$out/chromium_headless_shell-1200")" "$ROOT/have/chromium_headless_shell-1194"
is "a build that is right is used as it is" "$(readlink "$out/ffmpeg-1011")" "$ROOT/have/ffmpeg-1011"
mkdir -p "$ROOT/have"/{chromium-1200,chromium_headless_shell-1200}
ask; is "every right build there: the folder in use" "$out" "$ROOT/have"
unset PLAYWRIGHT_BROWSERS_PATH
ask; is "no folder set, as on a laptop: nothing changes" "$code $out" "0 "
echo "cloud-browsers: $pass passed, $fail failed"; [ "$fail" -eq 0 ]
