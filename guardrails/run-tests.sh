#!/bin/bash
# Run the host's tests and RECORD the result in .atelier/tests.json.
#
#   ~/.claude/atelier/guardrails/run-tests.sh <command> [args...]
#
# The command is the test command as separate arguments and runs as "$@" in the
# current directory. There is no eval of a string. A command that needs && or a
# pipe is passed as `bash -lc '...'` by the caller. Its output goes through
# untouched. Afterwards .atelier/tests.json is written (temp file, then mv) as
#
#   {"pass": <true when the exit code is 0>, "command": "<the command as given>",
#    "ranAt": "<UTC time from date, e.g. 2026-11-19T14:03:27Z>", "exitCode": <n>,
#    "tree": "<git tree of the files the tests ran on, when in a git repo>"}
#
# and this script exits with the command's own exit code. dod-check.sh reads that
# file, and treats one with no exitCode as typed by hand, not recorded.
#
# `run-tests.sh --as <e2e|build|carry> <command> [args...]` records a floor check the same way,
# in .atelier/floor/<name>.json, and leaves tests.json alone (disciplines/lanes.md, "The floor").
#
# Needs an existing .atelier/ directory in the current directory and refuses
# otherwise (exit 2, nothing run). It does not need the session marker, so /wrap
# can re-run the tests through it too. Run it from the repo root.

out=.atelier/tests.json
if [ "${1:-}" = --as ]; then
    case "${2:-}" in e2e|build|carry) out=.atelier/floor/$2.json; shift 2 ;; *) set -- ;; esac
fi
if [ $# -eq 0 ]; then
    echo "usage: run-tests.sh [--as e2e|build|carry] <command> [args...]" >&2
    exit 2
fi
if [ ! -d .atelier ]; then
    echo "run-tests.sh: no .atelier/ directory in $PWD, so there is nowhere to record the result. Run it from the repo root of an open build." >&2
    exit 2
fi
command -v jq >/dev/null 2>&1 || { echo "run-tests.sh: needs jq to write .atelier/tests.json." >&2; exit 2; }

"$@"
code=$?

ran=$(date -u +%Y-%m-%dT%H:%M:%SZ)
pass=false
[ "$code" -eq 0 ] && pass=true
# The files the tests ran on, as one git tree: everything a commit from here would hold, less
# Atelier's own (.atelier/, the status and findings files). Built in a throwaway index, so nothing is
# staged. Left out when this is not a git repo or the tree can't be made.
tree=$(
    top=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0
    idx=$(mktemp) || exit 0
    cp "$(git rev-parse --git-path index)" "$idx" 2>/dev/null || rm -f "$idx"
    export GIT_INDEX_FILE="$idx"
    git -C "$top" add -A . >/dev/null 2>&1 \
        && git -C "$top" rm -r -f -q --cached --ignore-unmatch -- ':(top,glob)**/.atelier/**' ':(top,glob)**/docs/atelier-*.md' >/dev/null 2>&1 \
        && git -C "$top" write-tree 2>/dev/null
    rm -f "$idx"
)
mkdir -p "$(dirname "$out")"
tmp=$(mktemp "$out.XXXXXX") || { echo "run-tests.sh: couldn't write $out." >&2; exit "$code"; }
if jq -n --argjson pass "$pass" --arg cmd "$*" --arg ran "$ran" --argjson code "$code" --arg tree "$tree" \
    '{pass: $pass, command: $cmd, ranAt: $ran, exitCode: $code} + (if $tree == "" then {} else {tree: $tree} end)' >"$tmp" \
    && mv "$tmp" "$out"; then
    :
else
    echo "run-tests.sh: couldn't write $out." >&2
    rm -f "$tmp"
fi
exit "$code"
