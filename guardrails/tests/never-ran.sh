#!/bin/bash
# never-ran.sh: a check that got no machine is told apart from one that failed (U60). A stand-in
# gh serves runs and jobs in the shape GitHub gave for Canon's Safari job on 2026-12-22.
# Run: bash guardrails/tests/never-ran.sh
here=$(cd "$(dirname "$0")" && pwd)
S="$here/../never-ran.sh"
d=$(mktemp -d); trap 'rm -rf "$d"' EXIT
mkdir "$d/bin"
cat >"$d/bin/gh" <<'G'
#!/bin/bash
[ "$1" = api ] && shift
if [ "$1" = -X ]; then
    echo "$3" >>"$FAKE/posts"
    [ ! -e "$FAKE/refuse" ]; exit
fi
case "$1" in
    */actions/runs\?*) cat "$FAKE/runs.json" 2>/dev/null ;;
    */jobs\?*) id=${1#*/runs/}; cat "$FAKE/jobs-${id%%/*}.json" 2>/dev/null ;;
    *) exit 1 ;;
esac
G
chmod +x "$d/bin/gh"
export PATH="$d/bin:$PATH" FAKE="$d"
SHA=0123456789abcdef0123456789abcdef01234567
pass=0; fail=0
ok() { if [ "$2" = 1 ]; then pass=$((pass + 1)); echo "PASS never-ran: $1"; else fail=$((fail + 1)); echo "FAIL never-ran: $1: exit $code: $out"; fi; }
go() { out=$(bash "$S" "$@" 2>&1); code=$?; }
yes() { "$@" && echo 1; }
job() { # <id> <name> <conclusion> <runner> <steps>
    jq -nc --argjson id "$1" --arg n "$2" --arg c "$3" --argjson r "$4" --argjson s "$5" \
        '{id:$id,name:$n,status:(if $c=="" then "in_progress" else "completed" end),conclusion:(if $c=="" then null else $c end),runner_id:$r,steps:[range($s)|{}]}'
}
jobs() { local id=$1; shift; printf '%s\n' "$@" | jq -s '{jobs:.}' >"$d/jobs-$id.json"; }
runs() { printf '%s\n' "$@" | jq -s '{workflow_runs:.}' >"$d/runs.json"; }
run() { jq -nc --argjson i "$1" --argjson w "$2" --arg e "${3:-push}" '{id:$i,workflow_id:$w,event:$e}'; }
reset() { rm -f "$d"/*.json "$d/posts" "$d/refuse"; }

W="gate e2e (webkit)"; C="gate e2e (chromium)"
reset; runs "$(run 5 1)"; jobs 5 "$(job 50 "$W" cancelled 0 0)" "$(job 51 "$C" success 9 10)"
go o/r $SHA
ok "no machine and no steps is never ran, exit 3" "$([ $code -eq 3 ] && grep -qx "never ran: $W (GitHub had no machine for it)" <<<"$out" && echo 1)"
ok "it is counted apart from passed and failed" "$(yes grep -qx 'checks: 1 passed, 0 failed, 1 never ran, 0 still running' <<<"$out")"
ok "without --rerun nothing is asked of GitHub" "$(yes test ! -e "$d/posts")"
go --rerun o/r $SHA
ok "--rerun asks for that job alone, exit 0" "$([ $code -eq 0 ] && [ "$(cat "$d/posts")" = repos/o/r/actions/jobs/50/rerun ] && grep -q 'asked for it again' <<<"$out" && echo 1)"
touch "$d/refuse"; go --rerun o/r $SHA
ok "a rerun GitHub refuses is not called asked, exit 3" "$([ $code -eq 3 ] && grep -q 'not asked again yet' <<<"$out" && echo 1)"

reset; runs "$(run 5 1)"; jobs 5 "$(job 50 "$W" cancelled 0 0)" "$(job 51 "$C" failure 9 4)"
go o/r $SHA
ok "a real failure beside it is still a failure, exit 1" "$([ $code -eq 1 ] && grep -qx "failed: $C" <<<"$out" && grep -q '^never ran' <<<"$out" && echo 1)"
reset; runs "$(run 5 1)"; jobs 5 "$(job 50 "$W" cancelled 9 3)"
go o/r $SHA
ok "a job cancelled part way had a machine, so it failed" "$([ $code -eq 1 ] && grep -qx "failed: $W" <<<"$out" && echo 1)"
reset; runs "$(run 5 1)"; jobs 5 "$(job 50 "$W" skipped 0 0)" "$(job 51 "$C" "" 0 0)"
go o/r $SHA
ok "skipped on purpose and still running are neither, exit 0" "$([ $code -eq 0 ] && grep -qx 'checks: 0 passed, 0 failed, 0 never ran, 1 still running' <<<"$out" && echo 1)"
reset; runs "$(run 5 1)" "$(run 6 1)"; jobs 5 "$(job 50 "$W" cancelled 0 0)"; jobs 6 "$(job 60 "$W" success 9 9)"
go o/r $SHA
ok "a run a newer one replaced doesn't count" "$([ $code -eq 0 ] && grep -q '^checks: 1 passed, 0 failed, 0 never' <<<"$out" && echo 1)"
reset; runs "$(run 5 1)"; jobs 5 "$(job 50 "$W" cancelled 0 0)" "$(job 52 other cancelled 0 0)"
go --rerun o/r $SHA
ok "two in one run: one asked tonight, the other named as waiting" "$([ $code -eq 0 ] && [ "$(wc -l <"$d/posts")" -eq 1 ] && grep -q 'not asked again yet' <<<"$out" && echo 1)"
reset; runs "$(run 5 1)" "$(run 7 2 schedule)"; jobs 5 "$(job 50 "$C" success 9 9)"
out=$(GITHUB_RUN_ID=7 bash "$S" o/r $SHA 2>&1); code=$?
ok "the nightly run leaves itself out" "$([ $code -eq 0 ] && grep -q '^checks: 1 passed' <<<"$out" && echo 1)"
reset; go o/r $SHA
ok "no answer from GitHub is exit 2, never a pass" "$([ $code -eq 2 ] && grep -q '^Accepts: ' <<<"$out" && echo 1)"
go o/r main
ok "a branch name is refused, with what it accepts" "$([ $code -eq 2 ] && grep -q '^Accepts: ' <<<"$out" && echo 1)"

echo "never-ran: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
