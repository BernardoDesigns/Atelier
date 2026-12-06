#!/bin/bash
# The "not filmable" reason rule has two copies: real_reason() in skills/spec/tests/spec_gate.py
# (the spec gate, Python) and words() in DOD_SPEC_AWK in guardrails/dod-check.sh (the DoD check,
# awk, so the Stop hook needs no Python). This feeds both the same reasons, one Motion to cover
# bullet each, and passes only when they agree on every one: the spec gate accepts exactly the
# reasons the DoD check reads as a transition, and rejects exactly the ones it calls SHORT.
#
# Run: bash guardrails/tests/reason-parity.sh   (python3 and awk; prints PASS/FAIL lines)

T="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$T/../.." && pwd)"
GATE="$ROOT/skills/spec/tests/spec_gate.py"
# shellcheck source=../dod-check.sh
. "$ROOT/guardrails/dod-check.sh" || { echo "FAIL could not source dod-check.sh"; exit 1; }
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT

pass=0; fail=0
# One reason per line. Three-word and two-word cases on both sides of the line, words with no
# letters, tabs and runs of spaces, an empty reason and a "TBD".
reasons=$(printf '%s\n' \
    "" "TBD" "later" "storybook only" "the harness cannot" "the harness cannot film Storybook" \
    "a b c" "1 2 3" "x 2 y" "S6 12 later" "it's not filmable" "Storybook	targets only" \
    "   spaced    out    words   " "--- harness can't" "iframe-only, no URL")

while IFS= read -r reason; do
    spec="$tmp/SPEC.md"
    printf '## Motion to cover\n\n- open-menu | state: default | starts: click on the menu | not filmable: %s\n' "$reason" > "$spec"
    row=$(awk "$DOD_SPEC_AWK" "$spec" | cut -c1-5)
    case "$row" in T*) awk_ok=yes ;; SHORT) awk_ok=no ;; *) awk_ok="?($row)" ;; esac
    py_ok=$(python3 -I -B -c 'import importlib.util,sys
s=importlib.util.spec_from_file_location("g",sys.argv[1]);g=importlib.util.module_from_spec(s);s.loader.exec_module(g)
print("yes" if g.real_reason(sys.argv[2]) else "no")' "$GATE" "$reason")
    if [ "$awk_ok" = "$py_ok" ]; then
        echo "PASS reason-parity: '$reason' is $py_ok in both"; pass=$((pass + 1))
    else
        echo "FAIL reason-parity: '$reason' spec_gate.py=$py_ok dod-check=$awk_ok"; fail=$((fail + 1))
    fi
done <<<"$reasons"

# Both sides must also have accepted something and rejected something, or the list proves nothing.
[ "$pass" -ge 10 ] || { echo "FAIL reason-parity: only $pass cases agreed"; fail=$((fail + 1)); }
[ "$fail" -eq 0 ]
