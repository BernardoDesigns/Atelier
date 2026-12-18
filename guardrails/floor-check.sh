#!/bin/bash
# floor-check.sh: does this build stand on the floor every lane shares?
#
#   ~/.claude/atelier/guardrails/floor-check.sh [<file>]     default .atelier/floor.md
#
# <file> holds the "## Floor" section (disciplines/lanes.md). /build runs this before it calls a
# build ready, and /wrap copies the section into the PR body, where pr-gate.sh checks it again with
# the same function, dod_floor in dod-check.sh. Run it from the host repo's root.
# Exit 0: "floor: ok". Exit 1: one line per thing missing. Exit 2: no such file, or no jq.
# Reads only.

f=${1:-.atelier/floor.md}
ACCEPTS="Accepts: a file with a '## Floor' section that has six lines, '- Gate e2e:', '- Production build:', '- Throwaway content:', '- Sketch:', '- Carry:' and '- Could not test:'. Each says what was done, or 'none' and why in three words or more. A line that names a command names the one run-tests.sh --as recorded passing on what ships."
[ -r "$f" ] || { printf '%s\n' "floor-check: no file at $f. Write the Floor section there first." "$ACCEPTS" >&2; exit 2; }
command -v jq >/dev/null 2>&1 || { printf '%s\n' "floor-check: needs jq" "Accepts: the same command once jq is installed." >&2; exit 2; }
# shellcheck source=dod-check.sh
. "$(dirname "$0")/dod-check.sh" || exit 2
dod_floor "$PWD" "$(cat "$f")"
[ -z "$FLOOR_MISSING" ] || { printf '%s\n' "$FLOOR_MISSING" "$ACCEPTS"; exit 1; }
echo "floor: ok"
