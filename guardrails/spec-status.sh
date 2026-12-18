#!/bin/bash
# spec-status.sh: is this SPEC still a plan, or is it history? (N13)
#
#   spec-status.sh <SPEC>                  say which. Run from the host repo's root
#   spec-status.sh --ship <SPEC> <PR>      stamp it shipped, with today's date and the PR number,
#                                          and stamp every SPEC it replaces as superseded by it
#
# The stamp is one line under the SPEC's title, above its first ## heading:
#   Status: shipped 2026-12-17, PR #12
#   Status: superseded by docs/specs/edit-bar-2.md, 2026-12-17, PR #12
# A SPEC says what it replaces in the same place, one line each: "Replaces: docs/specs/edit-bar.md".
#
# /wrap stamps on the build's own branch, right after it opens the PR, so the stamp reaches main only
# if that PR merges. Until then the SPEC is still the plan its review works from, and /tend opens it
# again. So a shipped stamp counts only when the commit this branch started from already has it. With
# no main or master to compare with, the stamp counts.
#
# Exit 0: a plan, build from it. Exit 1: history, don't. Exit 2: couldn't read or stamp it, and
# nothing was written. session-open.sh refuses to open a build on exit 1.

# die <what went wrong> <what it would accept>
die() { printf '%s\n' "spec-status: $1" "Accepts: $2" >&2; exit 2; }
# The Status and Replaces lines above the first heading, guidance comments left out.
top() { tr -d '\r' | awk '/^## /{ exit } !c && /^(Status|Replaces): /{ sub(/[ \t]+$/, ""); print } /<!--/{ c = 1 } /-->/{ c = 0 }'; }
status_of() { top | sed -n 's/^Status: //p' | head -n 1; }

# Is the stamp already in the commit this branch started from?
merged() { # <file>
    local d b base old
    d=$(dirname "$1")
    for b in origin/main origin/master main master; do
        base=$(git -C "$d" merge-base HEAD "$b" 2>/dev/null) && break
    done
    [ -n "$base" ] || return 0
    old=$(git -C "$d" show "$base:./$(basename "$1")" 2>/dev/null | status_of)
    [ -n "$old" ]
}

# Put the Status line under the title, or in place of the one that is there.
stamp() { # <file> <status>
    local tmp has=0
    [ -n "$(status_of <"$1")" ] && has=1
    tmp=$(mktemp) || return 1
    awk -v s="Status: $2" -v has="$has" '
        /^## /{ h = 1 }
        !h && !c && /^Status: /{ if (!d) print s; d = 1; next }
        !h && /<!--/{ c = 1 }
        !h && /-->/{ c = 0 }
        { print }
        !has && !d && /^# /{ print ""; print s; d = 1 }' "$1" >"$tmp" && cat "$tmp" >"$1"
    local code=$?
    rm -f "$tmp"
    [ $code -eq 0 ] && echo "stamped: $1"
}

if [ "${1:-}" = --ship ]; then
    spec=${2:-}; pr=${3#\#}
    [ $# -eq 3 ] && [[ $pr =~ ^[0-9]+$ ]] || die "usage: spec-status.sh --ship <SPEC> <PR number>" "--ship, the SPEC's path and the PR number, such as --ship docs/specs/edit-bar.md 12."
    [ -r "$spec" ] || die "cannot read $spec, so nothing was stamped." "the path of a SPEC that is there, from the host repo's root."
    case "$(status_of <"$spec")" in "superseded by "*) die "$spec is already superseded, so it can't ship. Nothing was stamped." "a SPEC with no 'Status: superseded by' line under its title." ;; esac
    olds=$(top <"$spec" | sed -n 's/^Replaces: //p')
    while IFS= read -r f; do
        [ -n "$f" ] || continue
        [ -r "$f" ] || die "$spec says it replaces $f, which isn't there. Nothing was stamped." "a 'Replaces:' line that names a SPEC file that is there, as a path from the host repo's root."
        [ "$f" -ef "$spec" ] && die "$spec says it replaces itself. Nothing was stamped." "a 'Replaces:' line that names another SPEC."
    done <<<"$olds"
    while IFS= read -r f; do
        [ -z "$f" ] || awk '/^## /{ exit } /^# /{ t = 1 } END { exit !t }' "$f" || die "$f has no title line to stamp under. Nothing was stamped." "a SPEC with a '# ' title line above its first '## ' heading."
    done <<<"$spec"$'\n'"$olds"
    when="$(date +%F), PR #$pr"
    stamp "$spec" "shipped $when" || die "couldn't write $spec." "the same command once that file can be written."
    while IFS= read -r f; do
        [ -z "$f" ] || stamp "$f" "superseded by $spec, $when" || die "couldn't write $f." "the same command once that file can be written."
    done <<<"$olds"
    exit 0
fi

[ $# -eq 1 ] || die "usage: spec-status.sh <SPEC>, or spec-status.sh --ship <SPEC> <PR number>" "one SPEC path, or --ship with the SPEC's path and the PR number."
spec=$1
case "$spec" in "~/"*) spec="$HOME/${spec#\~/}" ;; esac
[ -r "$spec" ] || die "cannot read $1." "the path of a SPEC that is there, from the host repo's root."
is=$(status_of <"$spec")
next="If something has to change, write a new SPEC that says \"Replaces: $1\" under its title. To build this one again anyway, the user takes its Status line out."
case "$is" in
    "superseded by "*)
        new=${is#superseded by }; new=${new%%, *}
        echo "spec-status: $1 is superseded by $new. It is history, so don't build from it. Read $new, then the code and its checks."
        echo "Accepts: a SPEC with no Status line that says shipped or superseded. Here that is $new."
        exit 1 ;;
    shipped*)
        if merged "$spec"; then
            echo "spec-status: $1 is $is. It is history, so don't build from it: the code and its checks are the truth now. $next"
            echo "Accepts: a SPEC with no Status line that says shipped or superseded, such as a new one that says \"Replaces: $1\"."
            exit 1
        fi
        echo "spec-status: $1 ships with this branch's own PR, which isn't merged here yet, so it is still the plan." ;;
    *) echo "spec-status: $1 is a plan, not shipped." ;;
esac
exit 0
