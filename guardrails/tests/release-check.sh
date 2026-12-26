#!/bin/bash
# Tests for release-check.py (U79): only a commit GitHub calls green can be tagged.
# Prints PASS/FAIL lines for run.sh. A stand-in for gh answers from files, so no network.

G="$(cd "$(dirname "$0")/.." && pwd)"
D=$(mktemp -d); trap 'rm -rf "$D"' EXIT; export D
pass=0; fail=0; mkdir "$D/bin"
cat >"$D/bin/gh" <<'GH'
#!/bin/sh
case "$*" in
    *check-runs*'&page=1') cat "$D/runs" ;;
    *check-runs*) cat "$D/runs2" ;;
    */status*) cat "$D/status" ;;
    *) exit 1 ;;
esac
GH
chmod +x "$D/bin/gh"; PATH="$D/bin:$PATH"
run() { printf '{"name":"%s","status":"%s","conclusion":%s}' "$1" "${3:-completed}" "$([ "$2" = null ] && echo null || echo "\"$2\"")"; }
try() { # <name> <exit code> <text it has to say> <statuses, JSON> <run...>
    local name=$1 want=$2 says=$3; printf '{"statuses":%s}' "$4" >"$D/status"; shift 4
    printf '{"check_runs":[%s]}' "$(IFS=,; echo "$*")" >"$D/runs"
    out=$(python3 -I -B "$G/release-check.py" ca29cea o/r 2>&1); code=$?
    if [ "$code" -eq "$want" ] && grep -Fq -- "$says" <<<"$out"; then echo "PASS release-check/$name"; pass=$((pass + 1))
    else echo "FAIL release-check/$name: exit $code: $out"; fail=$((fail + 1)); fi
}
try "a green commit passes" 0 "ok, 2 checks passed" '[{"context":"Vercel","state":"success"}]' "$(run test success)" "$(run old skipped)" "$(run "time limit" neutral)"
try "a red one is refused and the check is named, as on Canon 1.0.0" 1 "is red: checks ok (failure), test (failure)" '[]' "$(run "checks ok" failure)" "$(run test failure)" "$(run lint success)"
try "a stopped check is not a pass" 1 "gate e2e (cancelled)" '[]' "$(run "gate e2e" cancelled)" "$(run lint success)"
try "one still running is refused" 1 "is still running: gate e2e" '[]' "$(run "gate e2e" null in_progress)" "$(run lint success)"
try "a commit with no checks is refused" 1 "has no check that passed" '[]'
try "and one where all were skipped" 1 "has no check that passed" '[]' "$(run lint skipped)"
try "a red status counts" 1 "Vercel (failure)" '[{"context":"Vercel","state":"failure"}]' "$(run lint success)"
try "a pending status counts" 1 "still running: Vercel" '[{"context":"Vercel","state":"pending"}]' "$(run lint success)"
many=(); for i in $(seq 100); do many+=("$(run "c$i" success)"); done
printf '{"check_runs":[%s]}' "$(run last failure)" >"$D/runs2"
try "a red check past the first hundred is seen" 1 "last (failure)" '[]' "${many[@]}"
rm "$D/runs"; out=$(python3 -I -B "$G/release-check.py" ca29cea o/r 2>&1); code=$?
[ "$code" -eq 2 ] && grep -q 'not a yes' <<<"$out" && { echo "PASS release-check/no answer is not a yes"; pass=$((pass + 1)); } || { echo "FAIL release-check/no answer: $code $out"; fail=$((fail + 1)); }
echo "release-check: $pass passed, $fail failed"; [ "$fail" -eq 0 ]
