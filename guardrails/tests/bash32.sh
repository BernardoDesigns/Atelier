#!/bin/bash
# Every shell script Atelier ships runs on macOS's own bash, 3.2. It has no mapfile or readarray,
# no associative arrays, no ${x,,} or ${x^^} case changes, no [[ -v ]], no negative array index and
# no &>>. On a Mac those fail at the line and the script goes on, so a check can quietly pass with
# an empty list (agents/tests/check.sh's Library lines, Canon, v2.8.0). This reads every tracked
# *.sh, comments left out, and names each such line. Prints PASS/FAIL lines for run.sh.

R="$(cd "$(dirname "$0")/../.." && pwd)"
pass=0; fail=0
ok() { echo "PASS bash32/$1"; pass=$((pass + 1)); }
no() { echo "FAIL bash32/$1: $2"; fail=$((fail + 1)); }

BASH4='(^|[^[:alnum:]_-])(mapfile|readarray|coproc)([^[:alnum:]_-]|$)|(declare|local|typeset) -[a-zA-Z]*A|\$\{[A-Za-z_][A-Za-z0-9_]*(,,?|\^\^?)\}|\[\[ -v |\$\{[A-Za-z_][A-Za-z0-9_]*\[-[0-9]+\]\}|&>>'

# scan <file>...: file:line: text for each bash 4 line, comment lines left out.
scan() {
    local f
    for f in "$@"; do
        grep -nE "$BASH4" "$f" 2>/dev/null | grep -vE '^[0-9]+:[[:space:]]*#' | sed "s|^|$f:|"
    done
}

files=()
while IFS= read -r f; do
    case "$f" in */node_modules/* | guardrails/tests/bash32.sh) continue ;; esac
    files+=("$R/$f")
done < <(git -C "$R" ls-files '*.sh')
out=$(scan "${files[@]}")
if [ "${#files[@]}" -gt 0 ] && [ -z "$out" ]; then ok "the ${#files[@]} shipped .sh files use nothing bash 3.2 lacks"
else no "the shipped .sh files use nothing bash 3.2 lacks" "use a while read loop or a plain array instead: $(sed "s|$R/||" <<<"$out" | tr '\n' ' ')"; fi

# The scan itself catches each construct and leaves comments and longer words alone.
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT
printf '%s\n' '#!/bin/bash' 'mapfile -t a < f' 'declare -A m' 'echo "${x,,}"' '[[ -v y ]]' 'echo "${a[-1]}"' 'cmd &>> log' \
    '# mapfile in a comment' 'my_mapfile_count=1' 'local -a fine=()' >"$tmp/x.sh"
got=$(scan "$tmp/x.sh" | sed "s|^$tmp/x.sh:||" | cut -d: -f1 | tr '\n' ' ')
if [ "$got" = "2 3 4 5 6 7 " ]; then ok "the scan names mapfile, declare -A, \${x,,}, [[ -v, \${a[-1]} and &>>, and leaves comments and plain arrays alone"
else no "the scan names each bash 4 construct" "lines found: $got"; fi

echo "bash32: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
