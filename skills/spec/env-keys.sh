#!/usr/bin/env bash
# skills/spec/env-keys.sh <env file>...
#
# The spec interview's one look inside an env file (disciplines/spec-writing.md, step 9): it
# prints the key names, one per line, as "<file>: <KEY>", or "<file>: <KEY> (empty)" when the
# value is blank or an empty pair of quotes. It never prints a value, so the session never sees
# one. A file that is not there prints "<file>: not found". Comments and blank lines are skipped,
# and "export KEY=..." reads as KEY.
#
# Tests: bash skills/spec/tests/check.sh (the env-keys cases).

set -u
[ "$#" -ge 1 ] || { echo "usage: env-keys.sh <env file>..." >&2; exit 2; }
for f in "$@"; do
    if [ ! -f "$f" ]; then
        printf '%s: not found\n' "$f"
        continue
    fi
    awk -v f="$f" -v q="'" '
        { sub(/\r$/, "") }
        /^[ \t]*(#|$)/ { next }
        match($0, /^[ \t]*(export[ \t]+)?[A-Za-z_][A-Za-z0-9_]*[ \t]*=/) {
            key = substr($0, 1, RLENGTH); val = substr($0, RLENGTH + 1)
            sub(/^[ \t]*(export[ \t]+)?/, "", key); sub(/[ \t]*=$/, "", key)
            gsub(/^[ \t]+|[ \t]+$/, "", val)
            empty = (val == "" || val == "\"\"" || val == q q)
            print f ": " key (empty ? " (empty)" : "")
        }' "$f"
done
