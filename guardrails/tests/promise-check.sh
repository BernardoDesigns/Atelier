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

# U41: the answer comes from the SPEC. The test the command names has to hold each Kept when string, word for word.
KEPT='- a return can never be lost
  Check: `python3 -B check_returns.py` | against: fake
  Kept when: "a failed save lost the return"'
cat >"$R/desk.py" <<'PY'
def close(rentals, item, save):
    if save(item):
        rentals.remove(item)
    return rentals
PY
spec "$KEPT"
pc SPEC.md; want "a test that holds the SPEC's answer is ok" 0 "promises: ok"
rec "the record says the test holds the SPEC's answer" '.checks[0].kept == true and .checks[0].keptWhen == ["a failed save lost the return"]'
spec "${KEPT/a failed save lost the return/the tent is still listed}"
pc SPEC.md; want "a test that doesn't hold the SPEC's answer is loose, even when it passes" 1 'LOOSE (the test doesn'"'"'t hold "the tent is still listed")'
rec "the record keeps the loose check" '.checks[0].exitCode == 0 and .checks[0].kept == false'
spec '- a return can never be lost
  Check: `true` | against: fake
  Kept when: "a failed save lost the return"'
pc SPEC.md; want "a check that names no file can't hold the SPEC's answer" 1 "UNTIED (names no file)"
spec '- a return can never be lost
  Check: `grep -q return SPEC.md` | against: fake
  Kept when: "a failed save lost the return"'
pc SPEC.md; want "the SPEC never counts as the test that holds its own answer" 1 "UNTIED (names no file)"

# U41: the checks are held as they read when the build opened. The Builder can't add, change or loosen one.
spec "$KEPT"
python3 -I -B "$G/../skills/spec/tests/spec_gate.py" --promises "$R/SPEC.md" >"$R/.atelier/promise-lock.json"
pc SPEC.md; want "the SPEC's own checks pass the lock" 0 "promises: ok"
spec "$KEPT
- the desk file is there
  Check: \`test -f desk.py\` | against: real"
pc SPEC.md; want "a check added after the build opened is refused" 1 "promises: changed"
want "the refusal names the added check" 1 '- now: the desk file is there | `test -f desk.py` | against: real'
want "the refusal ends with what it accepts" 1 "Accepts: the SPEC's checks as they read when the build opened"
spec "${KEPT/against: fake/against: real}"
pc SPEC.md; want "a changed check is refused, with what it was" 1 '- was: a return can never be lost | `python3 -B check_returns.py` | against: fake'
spec '- a return can never be lost
  Check: `python3 -B check_returns.py` | against: fake'
pc SPEC.md; want "dropping the SPEC's answer is refused too" 1 "promises: changed"
pc --relock SPEC.md; want "the user can move the lock" 0 "promises: locked to the SPEC's 1 check(s)"
pc SPEC.md; want "after the user's relock the same SPEC runs" 0 "promises: ok"
rm -f "$R/.atelier/promise-lock.json"

pc; want "no SPEC is a usage error" 2 "usage:"
mv "$R/.atelier" "$R/gone"; pc SPEC.md; want "outside a build it says so" 2 "no .atelier/"

echo "promise-check: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
