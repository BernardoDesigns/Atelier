#!/bin/bash
# open-pr-check.sh: does an open PR already touch the files this build is about to touch?
#
#   open-pr-check.sh <path>...     paths in the host repo, files or folders, from the current folder
#   open-pr-check.sh --pr <n>      the files PR n changes, against the PRs opened before it. For CI
#
# Two threads answering the same question on the same file cost more than anything inside a PR did
# on Dec 16 (T2). So a file keeps one owner, the first open PR that touches it, until it merges.
# With cloud threads that can happen in any folder, so it holds for every file, not per lane (U86).
#
# Four things hold nothing: the current branch's own PR; a PR this one is stacked on; a PR nobody has touched for three days,
# since a forgotten draft mustn't lock a file for good; and the ledgers below, which every build
# adds a line to.
#
# Exit 1: at least one open PR touches a path. One line per PR, the first opened on top.
# Exit 0: none does, and it says how many PRs it read. Also exit 0, with a line that starts
#         "open-pr-check: not checked", when GitHub or gh can't answer: never a block, never silent.
# Exit 2: usage, or not a git repo.
# Needs gh and jq. Reads only, through GitHub's REST API, the one a cloud container can reach.

LEDGERS="CHANGELOG.md docs/atelier-findings.md docs/atelier-findings/ docs/atelier-status.md docs/atelier-try-it.md docs/eyeball-list.md
package-lock.json pnpm-lock.yaml yarn.lock bun.lock bun.lockb"
DAYS=3

usage() { printf '%s\n' "usage: open-pr-check.sh <path>..., or --pr <number>" "Accepts: one path or more in the host repo, files or folders, such as components/editor app/edit/page.tsx, or --pr and a PR's number." >&2; exit 2; }
[ $# -gt 0 ] || usage
own=""
if [ "$1" = --pr ]; then [ $# -eq 2 ] && [[ "$2" =~ ^[0-9]+$ ]] || usage; own=$2; fi
root=$(git rev-parse --show-toplevel 2>/dev/null) || { printf '%s\n' "open-pr-check: not a git repo" "Accepts: the same command run from inside the host repo." >&2; exit 2; }
prefix=$(git rev-parse --show-prefix)
repo=${GITHUB_REPOSITORY:-"{owner}/{repo}"}

pages() { # <path with a ?> <jq filter>: every page's rows. Not --paginate, which can stop after one page in a cloud container.
    local page=1 got
    while :; do
        got=$(gh api "$1&per_page=100&page=$page" 2>/dev/null </dev/null) && jq -e 'type == "array"' <<<"$got" >/dev/null 2>&1 || return 1
        jq -r "$2" <<<"$got"
        [ "$(jq length <<<"$got")" -eq 100 ] || return 0
        page=$((page + 1))
    done
}
files_of() { pages "repos/$repo/pulls/$1/files?" '.[] | .filename, (.previous_filename // empty)'; }

want=""
if [ -n "$own" ]; then
    base=$(gh api "repos/$repo/pulls/$own" --jq .base.ref 2>/dev/null </dev/null)
    want=$(files_of "$own") || { echo "open-pr-check: not checked, couldn't read the files of PR $own"; exit 0; }
    given=$(grep -c . <<<"$want")
else
    for p in "$@"; do
        case "$p" in
            "$root"/*) p=${p#"$root"/} ;;
            *) p="$prefix${p#./}" ;;
        esac
        want="$want${p%/}"$'\n'
    done
    given=$#
fi

rows=$(pages "repos/$repo/pulls?state=open" '.[] | [.number, .head.ref, (.head.repo.full_name != .base.repo.full_name),
    .base.ref, .head.sha, ((now - (.updated_at | fromdateiso8601)) / 86400 | floor), .html_url, .title] | @tsv') \
    || { echo "open-pr-check: not checked, gh couldn't list the open PRs. Look at them by hand before building."; exit 0; }
mine=$(git branch --show-current)

# A stack: the PRs under this one, by branch, down to the main branch.
under=" "
while [ -n "$own" ] && next=$(awk -F'\t' -v b="$base" '$2 == b && $3 == "false" { print $4; exit }' <<<"$rows") && [ -n "$next" ]; do
    case "$under" in *" $base "*) break ;; esac
    under="$under$base "; base=$next
done

hit=0; read_n=0
while IFS=$'\t' read -r n branch fork _ sha idle url title; do
    [ -n "$n" ] || continue
    if [ -n "$own" ]; then
        [ "$n" -lt "$own" ] || continue
        case "$fork$under" in "false"*" $branch "*) continue ;; esac
    elif [ "$branch" = "$mine" ] && [ "$fork" = false ]; then continue
    elif git merge-base --is-ancestor "$sha" HEAD 2>/dev/null; then continue; fi
    files=$(files_of "$n") || { echo "open-pr-check: not checked, couldn't read the files of $url"; continue; }
    read_n=$((read_n + 1))
    both=$(WANT="$want" FREE="$LEDGERS" awk '
        BEGIN { k = split(ENVIRON["WANT"], w, "\n"); m = split(ENVIRON["FREE"], f, /[ \n]+/); }
        { for (i = 1; i <= m; i++) if ($0 == f[i] || (f[i] ~ /\/$/ && index($0, f[i]) == 1)) next }
        { for (i = 1; i <= k; i++) if (w[i] != "" && ($0 == w[i] || index($0, w[i] "/") == 1)) { print; next } }' <<<"$files" \
        | sort -u | paste -sd' ' -)
    [ -n "$both" ] || continue
    if [ "$idle" -ge "$DAYS" ]; then
        echo "open-pr-check: note: $url ($title) touches $both, but nobody has touched it for $idle days, so it holds nothing"
        continue
    fi
    hit=1
    echo "open-pr-check: $url ($title) already touches: $both"
done < <(sort -n <<<"$rows")

[ "$hit" -eq 0 ] || { printf '%s\n' "The first PR above owns those files until it merges. Take the ask there, or ask the user." "Accepts: paths that no open PR touches. That is these paths once the PR above has merged, or other paths now.${own:+ On a PR, edit the description to run this again.}"; exit 1; }
echo "open-pr-check: none of the $read_n open PRs read touches these paths ($given given)"
