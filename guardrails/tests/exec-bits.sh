#!/bin/bash
# Every guardrails/*.sh that is run by path ships with its exec bit (motion-lab finding 1, and
# the same class as #101). Only the sourced libraries are exempt: *-lib.sh and session-claim.sh.
# Checks the mode git records, which is what a clone gets, and the file on disk.
# Prints PASS/FAIL lines for run.sh.

G="$(cd "$(dirname "$0")/.." && pwd)"
pass=0; fail=0
ok() { echo "PASS exec-bits/$1"; pass=$((pass + 1)); }
no() { echo "FAIL exec-bits/$1: $2"; fail=$((fail + 1)); }

sourced() { case "$1" in *-lib.sh | session-claim.sh) return 0 ;; esac; return 1; }

# missing <dir>: the run-by-path scripts in <dir> without an exec bit, one per line.
missing() {
    local f name mode
    for f in "$1"/*.sh; do
        name=${f##*/}
        sourced "$name" && continue
        [ -x "$f" ] || { echo "$name (mode on disk)"; continue; }
        mode=$(git -C "$1" ls-files -s -- "$name" 2>/dev/null | cut -d' ' -f1)
        [ -z "$mode" ] || [ "$mode" = 100755 ] || echo "$name (git mode $mode)"
    done
}

out=$(missing "$G")
if [ -z "$out" ]; then ok "every run-by-path guardrails/*.sh is executable"
else no "every run-by-path guardrails/*.sh is executable" "chmod 755 and git update-index --chmod=+x: $(tr '\n' ' ' <<<"$out")"; fi

# The check itself catches a 644 script and leaves the libraries alone.
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT
printf '#!/bin/bash\n' >"$tmp/new-check.sh"; printf '#!/bin/bash\n' >"$tmp/x-lib.sh"; printf '#!/bin/bash\n' >"$tmp/session-claim.sh"
chmod 644 "$tmp"/*.sh
out=$(missing "$tmp")
if [ "$out" = "new-check.sh (mode on disk)" ]; then ok "a new 644 script is caught; *-lib.sh and session-claim.sh are not"
else no "a new 644 script is caught; *-lib.sh and session-claim.sh are not" "got: $out"; fi

echo "exec-bits: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
