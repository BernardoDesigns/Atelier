#!/bin/bash
# Tests for promise-check.sh (U21, U26): a build that breaks a promise fails that promise's own check, with
# no Critic involved. Prints PASS/FAIL lines for run.sh. Runs in mktemp dirs, no browser and no network.

G="$(cd "$(dirname "$0")/.." && pwd)"
ROOT=$(mktemp -d); ROOT=$(cd "$ROOT" && pwd -P)
trap 'rm -rf "$ROOT"' EXIT
pass=0; fail=0
ok() { echo "PASS promise-check/$1"; pass=$((pass + 1)); }
no() { echo "FAIL promise-check/$1: $2"; fail=$((fail + 1)); }
pc() { out=$(cd "$R" && "$G/promise-check.sh" "$@" 2>&1); code=$?; }
want() { # <name> <exit code> <text the output must hold>
    if [ "$code" -eq "$2" ] && grep -Fq -- "$3" <<<"$out"; then ok "$1"; else no "$1" "exit $code: $out"; fi
}
rec() { # <name> <jq test on the record>
    if jq -e "$2" "$R/.atelier/promises.json" >/dev/null 2>&1; then ok "$1"; else no "$1" "$(cat "$R/.atelier/promises.json" 2>&1)"; fi
}
spec() { # <lines under Promises:>
    printf '# SPEC: Returns\n\n## User and core tension\n\nSpeed wins.\n\nPromises:\n\n%s\n\n## Acceptance criteria\n\n- [ ] x\n' "$1" >"$R/SPEC.md"
}

R="$ROOT/host"; mkdir -p "$R/.atelier"; git -C "$R" init -q
# A rental desk: a save that fails has to leave the return on the list.
cat >"$R/desk.py" <<'PY'
def close(rentals, item, save):
    if save(item):
        rentals.remove(item)
    return rentals
PY
cat >"$R/check_returns.py" <<'PY'
from desk import close
assert "tent" in close(["tent"], "tent", lambda item: False), "a failed save lost the return"
PY
LOST='- a return can never be lost
  Check: `python3 -B check_returns.py` | against: fake'

spec "$LOST"
pc SPEC.md; want "a build that keeps the promise is ok" 0 "promises: ok"
want "the line names the promise and what it ran against" 0 'holds: a return can never be lost | `python3 -B check_returns.py` | against: fake'
rec "the record holds the result, the tree and the against" '.tree != "" and .checks == [{promise: "a return can never be lost", command: "python3 -B check_returns.py", against: "fake", exitCode: 0}]'

# the planted break: the save's answer is ignored, so a failed save drops the row
cat >"$R/desk.py" <<'PY'
def close(rentals, item, save):
    save(item)
    rentals.remove(item)
    return rentals
PY
pc SPEC.md; want "a planted break fails the promise's own check, with no Critic" 1 "BROKEN (exit 1): a return can never be lost"
want "a broken promise is never ok" 1 "promises: broken"
rec "the record keeps the failure" '.checks[0].exitCode == 1'

spec "$LOST
- the desk file is there
  Check: \`test -f desk.py\` | against: real"
pc SPEC.md; want "one broken promise doesn't hide the next" 1 "holds: the desk file is there"
spec '- a return can never be lost
  Check: `no-such-command-here` | against: fake'
pc SPEC.md; want "a check that can't run is broken, not skipped" 1 "BROKEN (exit 127)"
spec '- it never feels like a scolding
  Check: read, not checked'
pc SPEC.md; want "a promise that is only read has nothing to run" 0 "promises: nothing to run"
spec '- a return can never be lost'
pc SPEC.md; want "an older SPEC with no Check line has nothing to run" 0 "promises: nothing to run"
pc; want "no SPEC is a usage error" 2 "usage:"
mv "$R/.atelier" "$R/gone"; pc SPEC.md; want "outside a build it says so" 2 "no .atelier/"

echo "promise-check: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
