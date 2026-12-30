#!/bin/bash
# Tests for check-times.py (U81): a job past 80% of its limit is named, with its slowest files.
# Prints PASS/FAIL lines for run.sh. A stand-in for gh answers from files, so no network.

G="$(cd "$(dirname "$0")/.." && pwd)"
D=$(mktemp -d); trap 'rm -rf "$D"' EXIT; export D
pass=0; fail=0; mkdir "$D/bin"
cat >"$D/bin/gh" <<'GH'
#!/bin/sh
case "$*" in
    *check-runs*) printf '%s\n' "$*" >"$D/posted"; echo '{"id":1}' ;;
    *contents*) cat "$D/flow.yml" ;;
    *jobs/*/logs*)
        case "${GH_NEW:-}$*" in newapi\ repos*) echo "the response contains terminal escape sequences; pass --allow-escape-sequences to output it anyway" >&2; exit 1 ;; esac
        cat "$D/log" ;;
    */jobs*) cat "$D/jobs" ;;
    *runs/7*) echo '{"id":7,"name":"Gate e2e","head_sha":"abc","path":".github/workflows/gate.yml@refs/heads/x"}' ;;
    *) exit 1 ;;
esac
GH
chmod +x "$D/bin/gh"; PATH="$D/bin:$PATH"
cat >"$D/flow.yml" <<'Y'
name: Gate e2e
on: [push]
jobs:
  # the long one
  gate:
    name: gate e2e (${{ matrix.browser }}, ${{ matrix.part }}) # in parts
    runs-on: ubuntu-latest
    timeout-minutes: 20 # a guard
    steps:
      - name: other
        timeout-minutes: 1
        run: x
  free:
    runs-on: ubuntu-latest
  bare:
    timeout-minutes: 10
    strategy: {}
  sum:
    timeout-minutes: ${{ inputs.t }}
Y
printf '2026-12-26T06:48:05.4Z   \xe2\x9c\x93   1 [chromium] \xe2\x80\xba tests/storybook/network.spec.ts:40:3 \xe2\x80\xba every story (13.0m)\n2026-12-26T06:48:05.4Z   \xe2\x9c\x93   2 [chromium] \xe2\x80\xba tests/storybook/a.spec.ts:4:3 \xe2\x80\xba one (12.5s)\n2026-12-26T06:48:05.4Z  \xe2\x9c\x93 lib/b.test.ts (3 tests) 40ms\n' >"$D/log"
job() { printf '{"id":%s,"name":"%s","conclusion":"%s","started_at":"2026-12-26T06:00:00Z","completed_at":"2026-12-26T06:%02d:00Z"}' "$1" "$2" "${4:-success}" "$3"; }
try() { # <name> <text that has to be there, or ! and one that must not> <job...>
    local name=$1 want=$2; shift 2; rm -f "$D/posted"
    printf '{"jobs":[%s]}' "$(IFS=,; echo "$*")" >"$D/jobs"; out=$(python3 -I -B "$G/check-times.py" --post o/r 7 2>&1); code=$?
    if [ "$code" -eq 0 ] && if [ "${want#!}" != "$want" ]; then ! grep -Fq -- "${want#!}" <<<"$out"; else grep -Fq -- "$want" <<<"$out"; fi
    then echo "PASS check-times/$name"; pass=$((pass + 1)); else echo "FAIL check-times/$name: exit $code: $out"; fail=$((fail + 1)); fi
}
A="gate e2e (chromium, 1/2)"; B="gate e2e (chromium, 2/2)"
try "17 of 20 minutes warns" "$A used 17.0 of its 20 minutes." "$(job 1 "$A" 17)"
grep -Fq 'tests/storybook/network.spec.ts 13 min, tests/storybook/a.spec.ts 12 s' <<<"$out"; [ $? -eq 0 ] && { echo "PASS check-times/with the slowest files"; pass=$((pass + 1)); } || { echo "FAIL check-times/files: $out"; fail=$((fail + 1)); }
GH_NEW=new try "a newer gh wants a flag for a log with colours, and the files are still named" "tests/storybook/network.spec.ts 13 min" "$(job 1 "$A" 17)"
grep -Fq 'conclusion=neutral' "$D/posted" && grep -Fq 'name=time limit: Gate e2e' "$D/posted"; [ $? -eq 0 ] && { echo "PASS check-times/on the commit, and neutral"; pass=$((pass + 1)); } || { echo "FAIL check-times/post"; fail=$((fail + 1)); }
try "15 of 20 doesn't" "check-times: ok" "$(job 1 "$A" 15)"
[ ! -e "$D/posted" ] && { echo "PASS check-times/and nothing goes on the commit"; pass=$((pass + 1)); } || { echo "FAIL check-times/posted"; fail=$((fail + 1)); }
try "a job with no limit is left alone" "check-times: ok" "$(job 1 free 55)"
try "a limit that is an expression is left alone" "check-times: ok" "$(job 1 sum 55)"
try "a job with no name goes by its id" "bare used 9.0 of its 10 minutes" "$(job 1 bare 9)"
try "and with a matrix after it" "bare (a, b) used 9.0" "$(job 1 "bare (a, b)" 9)"
try "one that ran out says so" "and was cut off" "$(job 1 "$A" 20 cancelled)"
try "uneven parts are named" "The parts are uneven: $B took 17.0 minutes and $A took 7.0" "$(job 1 "$A" 7)" "$(job 2 "$B" 17)"
try "even parts aren't" "!uneven" "$(job 1 "$A" 16)" "$(job 2 "$B" 17)"
out=$(python3 -I -B "$G/check-times.py" o/r 8 2>&1); code=$?; [ $code -eq 2 ] && grep -q '^Accepts:' <<<"$out" && { echo "PASS check-times/no answer from GitHub is never an ok"; pass=$((pass + 1)); } || { echo "FAIL check-times/no answer: $code $out"; fail=$((fail + 1)); }
echo "check-times: $pass passed, $fail failed"; [ "$fail" -eq 0 ]
