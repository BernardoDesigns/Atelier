# Sourced by run-tests.sh and fix-proof.sh. Not run directly. Stages nothing.

# atelier_tree: the files as they stand, as one git tree: everything a commit from here would hold, less
# Atelier's own (.atelier/, the status and findings files). Built in a throwaway index. Prints nothing
# when this is not a git repo or the tree can't be made.
atelier_tree() (
    top=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0
    idx=$(mktemp) || exit 0
    # -p keeps the index's own time, which git needs to notice a file rewritten in the same second at the same size
    cp -p "$(git rev-parse --git-path index)" "$idx" 2>/dev/null || rm -f "$idx"
    export GIT_INDEX_FILE="$idx"
    git -C "$top" add -A . >/dev/null 2>&1 \
        && git -C "$top" rm -r -f -q --cached --ignore-unmatch -- ':(top,glob)**/.atelier/**' ':(top,glob)**/docs/atelier-*.md' >/dev/null 2>&1 \
        && git -C "$top" write-tree 2>/dev/null
    rm -f "$idx"
)
