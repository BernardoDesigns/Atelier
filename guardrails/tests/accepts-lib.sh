#!/bin/bash
# A refusal says what it would accept (conventions.md C101). Sourced by run.sh and accepts.sh.
#
# The fixed form is one line in the refusal that starts "Accepts:", after any indent, and says
# something. It may stand anywhere in the refusal. A gate that is not converted yet is listed in
# accepts.allow, one name per line (# starts a comment). The list only shrinks: a gate on it whose
# refusals all carry the line fails until it is taken off.
#
#   accepts_note <gate> <case> <file>   record one refusal: <file> holds the words the gate said
#   accepts_report                      one PASS or FAIL line per gate recorded so far

ACCEPTS_HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ACCEPTS_ALLOW=${ACCEPTS_ALLOW:-$ACCEPTS_HERE/accepts.allow}
ACCEPTS_DIR=$(mktemp -d) || exit 1

accepts_allowed() { # <gate>
    sed -e 's/[[:space:]]*#.*$//' -e 's/[[:space:]]*$//' "$ACCEPTS_ALLOW" 2>/dev/null | grep -qxF -- "$1"
}

accepts_names() { # the gates on the allowlist, one per line
    sed -e 's/[[:space:]]*#.*$//' -e 's/[[:space:]]*$//' "$ACCEPTS_ALLOW" 2>/dev/null | grep -v '^$'
}

accepts_has_line() { # <file>
    grep -Eq '^[[:space:]]*Accepts:[[:space:]]*[^[:space:]]' "$1"
}

accepts_note() { # <gate> <case> <file>
    mkdir -p "$ACCEPTS_DIR/$1"
    if accepts_has_line "$3"; then
        echo "$2" >>"$ACCEPTS_DIR/$1/with"
    else
        echo "$2" >>"$ACCEPTS_DIR/$1/without"
    fi
}

accepts_report() {
    local d gate with without total first
    for d in "$ACCEPTS_DIR"/*/; do
        [ -d "$d" ] || continue
        gate=$(basename "$d")
        with=0; without=0
        [ -f "$d/with" ] && with=$(grep -c '' "$d/with")
        [ -f "$d/without" ] && without=$(grep -c '' "$d/without")
        total=$((with + without))
        if [ "$without" -eq 0 ]; then
            if accepts_allowed "$gate"; then
                echo "FAIL accepts: $gate is converted (all $total refusals say what they accept). Take it off accepts.allow."
            else
                echo "PASS accepts: $gate, all $total refusals say what they accept"
            fi
        elif accepts_allowed "$gate"; then
            echo "PASS accepts: $gate is not converted yet, $without of $total refusals have no Accepts: line (on accepts.allow)"
        else
            first=$(head -n 5 "$d/without" | tr '\n' ' ')
            echo "FAIL accepts: $gate, $without of $total refusals have no line that starts 'Accepts:'. First ones: $first"
        fi
    done
}
