#!/bin/bash
# Shared by the pr-gate/done-when-* fixtures. Source it from a case's setup.sh. It builds on
# motion-base.sh with no motion, so the only thing that can block is the done-when check.
#
#   spec_done '<text after Core task done when:>'   a SPEC whose Goal has this line
#   walk_log <met> <endedAt> [<all json>]          the walk plan and its log (all defaults to both strings)
#   commit_at <time>                               commit SPEC.md at this time (the last commit)
#   body <line>...                                 the PR body: these lines, then the merge lines

. "$(dirname "${BASH_SOURCE[0]}")/../dod-gate/motion-base.sh"
write_manifest "$(manifest_of)"
# Every case commits at 09:00, so the tests run lands after it and only the walk log can be stale.
printf '%s\n' '{"pass":true,"command":"npm test","ranAt":"2026-12-01T09:30:00Z","exitCode":0}' > .atelier/tests.json
BOTH='["Quoted from source","Answering as of January 10, 2026"]'

spec_done() {
    printf '# SPEC: demo\n\n## Goal\n\nA demo.\nCore task: Find the return window on a past date.\nCore task done when: %s\n\n## Motion to cover\n\nnone, no motion\n' "$1" > SPEC.md
}
walk_log() {
    mkdir -p .atelier/walk/demo
    printf '{"slug":"demo","baseUrl":"http://x","task":"t","doneWhen":{"all":%s}}\n' "${3:-$BOTH}" > .atelier/walk-plan.json
    printf '{"slug":"demo","endedAt":"%s","outcome":"done","doneWhen":{"given":true,"metAtStart":false,"metAtStep":1,"metAtEnd":%s,"met":%s}}\n' "$2" "$1" "$1" > .atelier/walk/demo/log.json
}
commit_at() {
    git add SPEC.md
    GIT_AUTHOR_DATE=$1 GIT_COMMITTER_DATE=$1 git -c user.name=fixture -c user.email=fixture@example.invalid commit -q -m "build"
}
body() {
    printf '%s\n' "Critique: ship." "" "$@" "" "Merge danger: two-way door. A revert restores the old screen." \
        "How to undo: revert the merge commit." "Lessons: none to offer, nothing new came up" > .atelier/pr-body.md
}
PROVE_1='- "Quoted from source": `node render/walk.mjs --plan .atelier/walk-plan.json --script walk.json` printed `"met":true`'
PROVE_2='- "Answering as of January 10, 2026": `node render/walk.mjs --plan .atelier/walk-plan.json --script walk.json` printed `"met":true`'
