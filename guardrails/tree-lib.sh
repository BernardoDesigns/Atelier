# Sourced by run-tests.sh, fix-proof.sh, sketch-pair.sh and dod-check.sh. Not run directly. Stages nothing.

# atelier_tree: the files as they stand, as one git tree: everything a commit from here would hold, less
# Atelier's own (.atelier/, the status and findings files, a sketch's built.png). Built in a throwaway index. Prints nothing
# when this is not a git repo or the tree can't be made.
atelier_tree() (
    top=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0
    idx=$(mktemp) || exit 0
    # -p keeps the index's own time, which git needs to notice a file rewritten in the same second at the same size
    cp -p "$(git rev-parse --git-path index)" "$idx" 2>/dev/null || rm -f "$idx"
    export GIT_INDEX_FILE="$idx"
    git -C "$top" add -A . >/dev/null 2>&1 \
        && git -C "$top" rm -r -f -q --cached --ignore-unmatch -- ':(top,glob)**/.atelier/**' ':(top,glob)**/docs/atelier-*.md' ':(top,glob)**/docs/atelier-findings/**' ':(top,glob)**/docs/sketches/*/built.png' >/dev/null 2>&1 \
        && git -C "$top" write-tree 2>/dev/null
    rm -f "$idx"
)

# atelier_rough_walk <log.json>: the line a walk that struggled adds to the PR body (U58), or nothing. Rough is
# a dead end, two unsure steps or two backtracks, also when the task got done in the end.
atelier_rough_walk() {
    jq -r '.summary | select((.deadEnds // 0) >= 1 or (.unsure // 0) >= 2 or (.backtracks // 0) >= 2)
        | "- Rough walk: \(.steps) steps, \(.unsure) unsure, \(.backtracks) backtracks, \(.deadEnds) dead ends. <where it struggled>"' "$1" 2>/dev/null
    return 0 # no log is no rough walk
}
