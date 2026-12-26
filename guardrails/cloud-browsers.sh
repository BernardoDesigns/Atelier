#!/bin/bash
# cloud-browsers.sh: run a repo's browser tests in a cloud container, before the push (U88).
#
# The container has Playwright browsers of another build than the repo's Playwright asks for, and nothing
# can be downloaded there. This makes a folder that offers the installed builds under the names it looks
# for, and prints the folder:
#
#   PLAYWRIGHT_BROWSERS_PATH="$(bash .github/atelier/cloud-browsers.sh)" npm run e2e
#
# Where the right builds are already there (a laptop, GitHub), it prints the folder in use and changes nothing.
# The browser is then a little older or newer than the pinned one, so GitHub stays the check that counts.
# Say in the PR's Floor that the run used the container's browser.
# The portfolio's own (PR 280), now in the host CI kit. Tests: bash guardrails/tests/cloud-browsers.sh.

stop() { printf '%s\n' "cloud-browsers: $1" "Accepts: $2" >&2; exit 2; }
root=$(git rev-parse --show-toplevel 2>/dev/null) || stop "this isn't a git repo." "the same command inside the host repo."
list="$root/node_modules/playwright-core/browsers.json"
[ -r "$list" ] || stop "Playwright isn't installed in $root." "the same command after the repo's install (npm ci)."

have="${PLAYWRIGHT_BROWSERS_PATH:-}"
if [ -z "$have" ] || [ ! -d "$have" ]; then
    printf '%s\n' "$have"
    exit 0
fi

want=$(python3 -I -c '
import json, sys
for b in json.load(open(sys.argv[1]))["browsers"]:
    if b["name"] in ("chromium", "chromium-headless-shell", "ffmpeg"):
        print(b["name"].replace("-", "_"), b["revision"])' "$list") || stop "can't read $list." "a repo whose Playwright is installed whole."

out="${TMPDIR:-/tmp}/pw-cloud-browsers"
mkdir -p "$out" || stop "can't make $out." "a TMPDIR that can be written to."
lent=0
while read -r name revision; do
    dir="$name-$revision"
    if [ -d "$have/$dir" ]; then
        ln -sfn "$have/$dir" "$out/$dir"
        continue
    fi
    # Any installed build of the same browser stands in, the newest first.
    found=$(for d in "$have/$name"-[0-9]*; do [ -d "$d" ] && printf '%s\n' "${d##*-}"; done | sort -n | tail -n 1)
    [ -n "$found" ] || stop "there is no build of $name in $have." "a container with a Playwright $name installed."
    ln -sfn "$have/$name-$found" "$out/$dir"
    lent=1
done <<<"$want"
if [ "$lent" = 0 ]; then printf '%s\n' "$have"; else printf '%s\n' "$out"; fi
