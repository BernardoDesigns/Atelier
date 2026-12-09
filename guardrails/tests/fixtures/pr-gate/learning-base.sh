#!/bin/bash
# Shared by the pr-gate/learning-* fixtures (motion-lab finding 31). Source it from a case's setup.sh.
# It builds on done-when-base.sh: a build session whose SPEC has a done-when line and whose PR body
# proves nothing, so the only thing that can let a PR through is that it is a learning PR.
#
#   branch <name> <file>...     a branch off main that adds these files, then back to main
#   lbody <line>...             the PR body: these lines, then the merge lines, no Done when section

. "$(dirname "${BASH_SOURCE[0]}")/done-when-base.sh"
spec_done '"Quoted from source" + "Answering as of January 10, 2026"'
commit_at 2026-12-01T09:00:00Z
git branch -M main

ITEM='### C1\n\nA draggable control shows the grab cursor.\nSource: demo build\nStatus: draft\n'
STATE='{"version":1,"files":[],"items":{"conventions.md#C1":{"status":"pending","text":null,"updated":null}}}'
branch() {
    local name=$1 f
    shift
    git switch -q -c "$name"
    for f in "$@"; do
        mkdir -p "$(dirname "$f")"
        case "$f" in
            conventions.md) printf "# Conventions\n\n$ITEM" > "$f" ;;
            taste-review/state.json) printf '%s\n' "${STATE_JSON:-$STATE}" > "$f" ;;
            *) printf 'export const x = 1\n' > "$f" ;;
        esac
        git add "$f"
    done
    git -c user.name=fixture -c user.email=fixture@example.invalid commit -q -m "$name"
    git switch -q main
}
lbody() { body "Accepted: C1, the grab cursor." "" "$@"; }
