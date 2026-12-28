#!/bin/bash
# Tests for test-proof.sh (U97): a good test goes red on a break, one that checks nothing is caught, and the
# finished code always comes back. Prints PASS/FAIL lines for run.sh. Runs in mktemp dirs, no network.

G="$(cd "$(dirname "$0")/.." && pwd)"
ROOT=$(mktemp -d); ROOT=$(cd "$ROOT" && pwd -P)
trap 'rm -rf "$ROOT"' EXIT
fail=0
ok() { echo "PASS test-proof/$1"; }
no() { echo "FAIL test-proof/$1: $2"; fail=$((fail + 1)); }
tp() { out=$(cd "$R" && "$G/test-proof.sh" "$@" 2>&1); code=$?; }
want() { # <name> <exit code> <text the output must hold>
    if [ "$code" -eq "$2" ] && grep -Fq -- "$3" <<<"$out"; then ok "$1"; else no "$1" "exit $code: $out"; fi
}
same() { if cmp -s "$R/gate.sh" "$ROOT/gate.was" && [ -x "$R/gate.sh" ]; then ok "$1"; else no "$1" "$(cat "$R/gate.sh")"; fi; }
break_it() { sed 's/svg) exit 1/svg) exit 0/' "$ROOT/gate.was" >"$R/gate.sh"; }

R="$ROOT/repo"; mkdir -p "$R/.atelier"; git -C "$R" init -q; echo .atelier >"$R/.gitignore"
printf '#!/bin/bash\ncase "$1" in svg) exit 1 ;; esac\n' >"$R/gate.sh"
printf '! bash gate.sh svg\n' >"$R/good.test"          # hands it an svg
printf 'bash gate.sh png\n' >"$R/weak.test"            # says it refuses an svg, and never tries one
chmod +x "$R/gate.sh"; git -C "$R" add -A; git -C "$R" -c user.name=t -c user.email=t@example.com commit -qm one
echo '# not committed yet' >>"$R/gate.sh"; cp "$R/gate.sh" "$ROOT/gate.was"   # work in the folder survives too

tp show; want "with nothing tried it says none" 0 "Test proof: none, "
tp start good good.test false; want "a test that fails on the finished code proves nothing" 1 "nothing to prove yet"
tp start good nosuch.test true; want "the test file has to be there" 1 "there is no nosuch.test"
tp broken good gate.sh takes an svg; want "a break with no start is refused" 1 "never started"

tp start good good.test bash good.test; want "a test that passes is the start" 0 "start: good passes"
tp show; want "a test left without its break is named" 1 "good was started and never tried"
tp broken good gate.sh takes an svg; want "no change is no break" 1 "nothing has changed"
break_it; tp broken good gate.sh svg; want "it says what was broken" 1 "three words or more"
echo x >"$R/other.txt"; tp broken good gate.sh takes an svg; want "a second file that changed is refused" 1 "gate.sh,other.txt"
if [ -f "$R/other.txt" ]; then ok "and somebody else's file is left alone"; else no "and somebody else's file is left alone" gone; fi
rm "$R/other.txt"
tp broken good gate.sh takes an svg; want "a good test goes red" 0 "red: good noticed"
same "the code comes back, uncommitted work and mode included"
tp broken good gate.sh takes an svg; want "a result is never replaced by a second break" 1 "already has its result"

tp start weak weak.test bash weak.test; break_it; tp broken weak gate.sh takes an svg
want "a test that checks nothing is caught, as a warning" 0 "WARNING, green: weak did not notice"
same "the code comes back after a green run too"
tp show; want "show: the counts" 0 "Test proof: 2 tests, 1 went red, 1 stayed green."
want "show: the one that stayed green, with what was broken" 0 '- Stayed green: weak (`weak.test`), with this broken: takes an svg.'

tp start load good.test bash -c 'bash good.test && { grep -q esac gate.sh || { echo "SyntaxError: x"; exit 1; }; }'
printf '#!/bin/bash\nexit 1\n' >"$R/gate.sh"; tp broken load gate.sh the case is cut
want "a break that stops the code from loading doesn't count" 1 "didn't load"
same "and the code comes back"
tp show; want "so that test still owes a fair break" 1 "load was started and never tried"
rm "$R/.atelier/test-proof/load.json"

tp start good good.test bash good.test; echo '# x' >>"$R/good.test"; tp broken good good.test the test is changed
want "a break in the test itself is refused" 1 "the break is in the test itself"
git -C "$R" checkout -q good.test
rm "$R/gate.sh"; tp broken good gate.sh the file is gone; want "a deleted file is a break" 0 ": good "; same "and it comes back"

tp start slow good.test bash -c '[ ! -e .atelier/slow ] || sleep 20'; touch "$R/.atelier/slow"; break_it
(cd "$R" && exec "$G/test-proof.sh" broken slow gate.sh takes an svg) >/dev/null 2>&1 & pid=$!
sleep 2; pkill -P "$pid" sleep 2>/dev/null; kill -TERM "$pid"; pkill -P "$pid" 2>/dev/null; wait "$pid" 2>/dev/null
same "a run that is stopped halfway puts the code back"

[ "$fail" -eq 0 ]
