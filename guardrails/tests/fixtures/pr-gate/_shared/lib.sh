#!/bin/bash
# Shared by the PR body cases (setup.sh files). Source it, then call start.
# Not a case itself: the runner only enters dirs that hold an input.json.
here="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# A copy of the complete case's repo, with no PR body in it. The definition of done is
# met, so only the body can fail.
start() {
    cp -R "$here/complete/repo/." .
    rm -f .atelier/pr-body.md
}

# A body that carries both lines, filled.
good_body() {
    printf '%s\n' "Critique: ship." "" "Merge danger: two-way door. A revert restores the old screen." "How to undo: revert the merge commit." "Lessons: none to offer, nothing new came up"
}
