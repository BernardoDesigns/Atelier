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
[ -r "$f" ] || { echo "floor-check: no file at $f. Write the Floor section there first." >&2; exit 2; }
command -v jq >/dev/null 2>&1 || { echo "floor-check: needs jq" >&2; exit 2; }
# shellcheck source=dod-check.sh
. "$(dirname "$0")/dod-check.sh" || exit 2
dod_floor "$PWD" "$(cat "$f")"
[ -z "$FLOOR_MISSING" ] || { printf '%s\n' "$FLOOR_MISSING"; exit 1; }
echo "floor: ok"
