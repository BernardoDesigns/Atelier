#!/bin/bash
# open-pr-check.sh: does an open PR already touch the files this build is about to touch?
#
#   open-pr-check.sh <path>...     paths in the host repo, files or folders, from the current folder
#
# Two threads answering the same question on the same file cost more than anything inside a PR did
# on Dec 16 (T2). So a file keeps one owner, the first open PR that touches it, until it merges.
# The current branch's own PR is left out.
#
# Exit 1: at least one open PR touches a path. One line per PR, the first opened on top.
# Exit 0: none does, and it says how many PRs it read. Also exit 0, with a line that starts
#         "open-pr-check: not checked", when GitHub or gh can't answer: never a block, never silent.
# Exit 2: usage, or not a git repo.
# Needs gh and jq. Reads only.

[ $# -gt 0 ] || { printf '%s\n' "usage: open-pr-check.sh <path>..." "Accepts: one path or more in the host repo, files or folders, such as components/editor app/edit/page.tsx." >&2; exit 2; }
root=$(git rev-parse --show-toplevel 2>/dev/null) || { printf '%s\n' "open-pr-check: not a git repo" "Accepts: the same command run from inside the host repo." >&2; exit 2; }
prefix=$(git rev-parse --show-prefix)
want=""
for p in "$@"; do
    case "$p" in
        "$root"/*) p=${p#"$root"/} ;;
        *) p="$prefix${p#./}" ;;
    esac
    want="$want${p%/}"$'\n'
done

prs=$(gh pr list --state open --limit 200 --json number,title,headRefName,isCrossRepository,url 2>/dev/null) \
    || { echo "open-pr-check: not checked, gh couldn't list the open PRs. Look at them by hand before building."; exit 0; }
rows=$(jq -r --arg b "$(git branch --show-current)" \
    'sort_by(.number)[] | select(.headRefName != $b or .isCrossRepository) | [.number, .url, .title] | @tsv' <<<"$prs")

hit=0; read_n=0
while IFS=$'\t' read -r n url title; do
    [ -n "$n" ] || continue
    # Not `gh pr list --json files`: that stops at 100 files per PR and says nothing about the rest.
    files=$(gh api --paginate "repos/{owner}/{repo}/pulls/$n/files?per_page=100" \
        --jq '.[] | .filename, (.previous_filename // empty)' 2>/dev/null </dev/null) \
        || { echo "open-pr-check: not checked, couldn't read the files of $url"; continue; }
    read_n=$((read_n + 1))
    both=$(WANT="$want" awk '
        BEGIN { k = split(ENVIRON["WANT"], w, "\n") }
        { for (i = 1; i <= k; i++) if (w[i] != "" && ($0 == w[i] || index($0, w[i] "/") == 1)) { print; next } }' <<<"$files" \
        | sort -u | paste -sd' ' -)
    [ -n "$both" ] || continue
    hit=1
    echo "open-pr-check: $url ($title) already touches: $both"
done <<<"$rows"

[ "$hit" -eq 0 ] || { printf '%s\n' "The first PR above owns those files until it merges. Take the ask there, or ask the user." "Accepts: paths that no open PR touches. That is these paths once the PR above has merged, or other paths now."; exit 1; }
echo "open-pr-check: none of the $read_n open PRs read touches these paths ($# given)"
