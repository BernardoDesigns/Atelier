#!/bin/bash
# guardrails/promise-check.sh <SPEC>
#
# Runs every `Check:` under the SPEC's promises (U21, U26) and records the result. No Critic is involved: a
# check is a command, and a promise holds only while its command exits 0. The commands come from the SPEC the
# user agreed to. Run from the host repo's root, on the committed files, as the only command on the line.
#
# Writes .atelier/promises.json: { "spec", "ranAt", "tree", "checks": [{ "promise", "command", "against", "exitCode" }] }
# Prints one line per check, then `promises: ok` (exit 0), `promises: broken` (exit 1), or
# `promises: nothing to run` (exit 0) for a SPEC whose promises are all read. Exit 2 for bad usage.

spec=${1:-}
[ $# -eq 1 ] && [ -f "$spec" ] || { printf '%s\n' "usage: promise-check.sh <SPEC>" "Accepts: the path of one SPEC file that is there, and nothing else on the line." >&2; exit 2; }
[ -d .atelier ] || { printf '%s\n' "promise-check: no .atelier/ in $PWD. Run it from the repo root of an open build." "Accepts: the same command from a folder that has an .atelier/ directory." >&2; exit 2; }
command -v jq >/dev/null 2>&1 || { printf '%s\n' "promise-check: needs jq" "Accepts: the same command once jq is installed." >&2; exit 2; }
here=$(cd "$(dirname "$0")" && pwd)
. "$here/tree-lib.sh" || exit 2
checks=$(python3 -I -B "$here/../skills/spec/tests/spec_gate.py" --promises "$spec") || { printf '%s\n' "promise-check: couldn't read $spec" "Accepts: a SPEC the spec gate can read, with each promise's 'Check:' line in the shape disciplines/spec-writing.md gives." >&2; exit 2; }

tree=$(atelier_tree)
n=$(jq length <<<"$checks"); bad=0; i=0
while [ "$i" -lt "$n" ]; do
    command=$(jq -r ".[$i].command" <<<"$checks")
    bash -c "$command" </dev/null; code=$?
    checks=$(jq --argjson i "$i" --argjson c "$code" '.[$i].exitCode = $c' <<<"$checks")
    [ "$code" -eq 0 ] && word=holds || { word="BROKEN (exit $code)"; bad=1; }
    jq -r --argjson i "$i" --arg w "$word" '.[$i] | "\($w): \(.promise) | `\(.command)` | against: \(.against)"' <<<"$checks"
    i=$((i + 1))
done
jq -n --arg spec "$spec" --arg at "$(date -u +%Y-%m-%dT%H:%M:%SZ)" --arg tree "$tree" --argjson checks "$checks" \
    '{spec: $spec, ranAt: $at, tree: $tree, checks: $checks}' >.atelier/promises.json || { printf '%s\n' "promise-check: couldn't write .atelier/promises.json" "Accepts: the same command once .atelier/ can be written." >&2; exit 2; }
if [ "$bad" -ne 0 ]; then
    echo "Accepts: every 'Check:' command under the SPEC's promises exiting 0 on the committed files. Fix the build until each BROKEN line above holds; changing a check is the user's call."
    echo "promises: broken"
    exit 1
fi
if [ "$n" -eq 0 ]; then echo "promises: nothing to run"; else echo "promises: ok"; fi
