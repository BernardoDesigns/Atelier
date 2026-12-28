#!/bin/bash
# Guardrail test runner.
#   bash guardrails/tests/run.sh              every hook, then the extra suites
#   bash guardrails/tests/run.sh <hook-name>  one fixtures dir (or: installer, lane-init, session-scripts, lanes, loop-gaps, live-check, session-start, reason-parity,
#                                             exec-bits, bash32, fast-gate-baseline, fast-gate-real, accepts, new-tests, test-proof, cloud-browsers, pr-steps, read-up-to, merge-order, published-content, wait-check, check-times, release-check)
#
# After the hook fixtures it prints one "accepts:" line per hook that refused something: does
# every refusal say what it would accept (accepts-lib.sh)? accepts.sh asks the same of the gates
# that are plain scripts.
#
# One-time setup: fast-gate-real runs a real TypeScript compiler, new-tests a real Playwright. Install them with
#   cd guardrails/tests && npm ci
# Until then those cases FAIL (they are never skipped).
#
# Adding a hook: add fixtures/<name>/<case>/ dirs and one line to HOOKS_MAP.
# Everything runs against mktemp dirs. Nothing here touches the real ~/.claude.

unset CLAUDE_CODE_REMOTE   # a cloud container sets it, and the paperwork asks for one line more there (U109)
T="$(cd "$(dirname "$0")" && pwd)"
G="$(cd "$T/.." && pwd)"
# shellcheck source=lib.sh
. "$T/lib.sh"
# shellcheck source=accepts-lib.sh
. "$T/accepts-lib.sh"

# <fixtures-dir>=<command run with the hook JSON on stdin>
HOOKS_MAP="
outside-repo-guard=bash '$G/outside-repo-guard.sh'
net-host-guard=python3 -I '$G/net-host-guard.py'
conventions-injector=bash '$G/conventions-injector.sh'
fast-gate=bash '$G/fast-gate.sh'
lane-guard=bash '$G/lane-guard.sh'
dod-gate=bash '$G/dod-gate.sh'
pr-gate=bash '$G/pr-gate.sh'
"

pass=0; fail=0
tally() { if [ "$1" -eq 0 ]; then pass=$((pass + 1)); else fail=$((fail + 1)); fi; }

run_hook_dir() { # <name> <cmd>
    local d
    for d in "$T/fixtures/$1"/*/; do
        [ -f "$d/input.json" ] || continue
        run_case "$2" "${d%/}"; tally $?
        # Every refusal is kept for the Accepts: check (C101): a block speaks on stderr, a deny
        # in its permissionDecisionReason.
        case "$(tr -d '[:space:]' <"$d/expect")" in
            block) accepts_note "$1" "$(basename "$d")" "$LAST_CASE_TMP/stderr" ;;
            deny)
                jq -r '.hookSpecificOutput.permissionDecisionReason // empty' "$LAST_CASE_TMP/stdout" \
                    >"$LAST_CASE_TMP/reason" 2>/dev/null
                accepts_note "$1" "$(basename "$d")" "$LAST_CASE_TMP/reason" ;;
        esac
    done
}

# One line per hook that refused something: does every refusal say what it would accept?
report_accepts() {
    local out p f
    out=$(accepts_report)
    [ -n "$out" ] || return 0
    printf '%s\n' "$out"
    p=$(grep -c '^PASS' <<<"$out"); f=$(grep -c '^FAIL' <<<"$out")
    pass=$((pass + p)); fail=$((fail + f))
}

# Run a standalone suite script that prints PASS/FAIL lines.
run_suite() { # <script> <required: 1|0>
    local out code p f
    if [ ! -f "$T/$1" ]; then
        [ "$2" = 1 ] && echo "SKIP $1 (not written yet)"
        return
    fi
    out=$(bash "$T/$1" 2>&1); code=$?
    printf '%s\n' "$out"
    p=$(grep -c '^PASS' <<<"$out"); f=$(grep -c '^FAIL' <<<"$out")
    pass=$((pass + p)); fail=$((fail + f))
    if [ "$code" -ne 0 ] && [ "$f" -eq 0 ]; then
        echo "FAIL $1 exited $code"; fail=$((fail + 1))
    fi
}

# Installer tests (L3-06 writes installer.sh) and lane-guard init tests (L3-04).
run_installer_tests() { run_suite installer.sh 1; }
run_lane_init_tests() { run_suite lane-init.sh 0; }
run_session_tests() { run_suite session-scripts.sh 1; }
run_loop_gap_tests() { run_suite loop-gaps.sh 1; }
run_live_check_tests() { run_suite live-check.sh 1; }
run_session_start_tests() { run_suite session-start.sh 1; }
run_reason_parity_tests() { run_suite reason-parity.sh 1; }
run_exec_bit_tests() { run_suite exec-bits.sh 1; }
run_gate_baseline_tests() { run_suite fast-gate-baseline.sh 1; }
run_gate_real_tests() { run_suite fast-gate-real.sh 1; }

only=${1:-}
known=0
while IFS='=' read -r name cmd; do
    [ -n "$name" ] || continue
    if [ -z "$only" ] || [ "$only" = "$name" ]; then
        known=1; run_hook_dir "$name" "$cmd"
    fi
done <<<"$HOOKS_MAP"
report_accepts
if [ -z "$only" ] || [ "$only" = accepts ]; then known=1; run_suite accepts.sh 1; fi
if [ -z "$only" ] || [ "$only" = lane-init ]; then known=1; run_lane_init_tests; fi
if [ -z "$only" ] || [ "$only" = session-scripts ]; then known=1; run_session_tests; fi
if [ -z "$only" ] || [ "$only" = lanes ]; then known=1; run_suite lanes.sh 1; fi
if [ -z "$only" ] || [ "$only" = fix-proof ]; then known=1; run_suite fix-proof.sh 1; fi
if [ -z "$only" ] || [ "$only" = test-proof ]; then known=1; run_suite test-proof.sh 1; fi
if [ -z "$only" ] || [ "$only" = conventions-parts ]; then known=1; run_suite conventions-parts.sh 1; fi
if [ -z "$only" ] || [ "$only" = sketch-pair ]; then known=1; run_suite sketch-pair.sh 1; fi
if [ -z "$only" ] || [ "$only" = never-ran ]; then known=1; run_suite never-ran.sh 1; fi
if [ -z "$only" ] || [ "$only" = merge-order ]; then known=1; run_suite merge-order.sh 1; fi
if [ -z "$only" ] || [ "$only" = new-tests ]; then known=1; run_suite new-tests.sh 1; fi
if [ -z "$only" ] || [ "$only" = wait-check ]; then known=1; run_suite wait-check.sh 1; fi
if [ -z "$only" ] || [ "$only" = release-check ]; then known=1; run_suite release-check.sh 1; fi
if [ -z "$only" ] || [ "$only" = check-times ]; then known=1; run_suite check-times.sh 1; fi
if [ -z "$only" ] || [ "$only" = cloud-browsers ]; then known=1; run_suite cloud-browsers.sh 1; fi
if [ -z "$only" ] || [ "$only" = pr-steps ]; then known=1; run_suite pr-steps.sh 1; fi
if [ -z "$only" ] || [ "$only" = read-up-to ]; then known=1; run_suite read-up-to.sh 1; fi
if [ -z "$only" ] || [ "$only" = published-content ]; then known=1; run_suite published-content.sh 1; fi
if [ -z "$only" ] || [ "$only" = pr-files ]; then known=1; run_suite pr-files.sh 1; fi
if [ -z "$only" ] || [ "$only" = promise-check ]; then known=1; run_suite promise-check.sh 1; fi
if [ -z "$only" ] || [ "$only" = contract-check ]; then known=1; run_suite contract-check.sh 1; fi
if [ -z "$only" ] || [ "$only" = host-check ]; then known=1; run_suite host-check.sh 1; fi
if [ -z "$only" ] || [ "$only" = loop-gaps ]; then known=1; run_loop_gap_tests; fi
if [ -z "$only" ] || [ "$only" = live-check ]; then known=1; run_live_check_tests; fi
if [ -z "$only" ] || [ "$only" = session-start ]; then known=1; run_session_start_tests; fi
if [ -z "$only" ] || [ "$only" = reason-parity ]; then known=1; run_reason_parity_tests; fi
if [ -z "$only" ] || [ "$only" = exec-bits ]; then known=1; run_exec_bit_tests; fi
if [ -z "$only" ] || [ "$only" = bash32 ]; then known=1; run_suite bash32.sh 1; fi
if [ -z "$only" ] || [ "$only" = fast-gate-baseline ]; then known=1; run_gate_baseline_tests; fi
if [ -z "$only" ] || [ "$only" = fast-gate-real ]; then known=1; run_gate_real_tests; fi
if [ -z "$only" ] || [ "$only" = installer ]; then known=1; run_installer_tests; fi
[ "$known" -eq 1 ] || { echo "unknown hook: $only"; exit 2; }

echo "---"
echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
