#!/bin/bash
# merge-order.sh: would merging this PR now send a bigger one, in its final checks, round again? (U117)
#
#   merge-order.sh <PR number>     run from the host repo, before you ask for the merge
#
# A long build waits on its last checks. A small PR merges first, both changed one file, and the long
# one has to catch up with main and run everything again. Portfolio PR 317 did that twice in an hour.
#
# It looks at the open PRs into the same branch that change more lines than this one, were touched in the last three
# days, and whose newest commit has checks that are running or all passed. A red one is still being
# worked on, so it isn't counted. Then, for each:
#   warning   both change a file, or the branch only takes a PR that is up to date with it
#   ok        they share no file, so the merge costs it nothing
#
# A warning, never a block: exit 0 either way, also when GitHub can't answer, with a line that starts
# "merge-order: not checked". Exit 2: usage, or not a git repo.
# What it can't see: two PRs that share no file and still break each other, and an up to date rule set
# as classic branch protection that this sign-in may not read.
# Needs gh and jq. Reads only.
DAYS=3
usage() { printf '%s\n' "merge-order: $1" "Accepts: merge-order.sh <the number of the PR about to merge>, run from inside the host repo." >&2; exit 2; }
{ [ $# -eq 1 ] && [[ "$1" =~ ^[0-9]+$ ]]; } || usage "give one PR number"
[ -n "${GITHUB_REPOSITORY:-}" ] || git rev-parse --show-toplevel >/dev/null 2>&1 || usage "not a git repo"
own=$1 repo=${GITHUB_REPOSITORY:-"{owner}/{repo}"}
skip() { echo "merge-order: not checked, $1. Look at the open pull requests by hand before merging."; exit 0; }
get() { gh api "$1" 2>/dev/null </dev/null; }

pages() { # <path with a ?> <jq filter>: every page's rows
    local page=1 got
    while :; do
        got=$(get "$1&per_page=100&page=$page") && jq -e 'type == "array"' <<<"$got" >/dev/null 2>&1 || return 1
        jq -r "$2" <<<"$got"
        [ "$(jq length <<<"$got")" -eq 100 ] || return 0
        page=$((page + 1))
    done
}
files_of() { pages "repos/$repo/pulls/$1/files?" '.[] | .filename, (.previous_filename // empty)' | sort -u; }

IFS=$'\t' read -r base mine < <(get "repos/$repo/pulls/$own" | jq -r '[.base.ref, .additions + .deletions] | @tsv' 2>/dev/null)
[ -n "$base" ] && [ -n "$mine" ] || skip "couldn't read PR $own"
ours=$(files_of "$own"); [ -n "$ours" ] || skip "couldn't read the files of PR $own"
rows=$(pages "repos/$repo/pulls?state=open" '.[] | [.number, .base.ref, .head.sha, ((now - (.updated_at | fromdateiso8601)) / 86400 | floor), .title] | @tsv') \
    || skip "GitHub didn't list the open PRs"
strict=$(get "repos/$repo/rules/branches/$base" | jq -r 'any(.[]?; .parameters.strict_required_status_checks_policy == true)' 2>/dev/null)
[ "$strict" = true ] || strict=$(get "repos/$repo/branches/$base/protection/required_status_checks" | jq -r '.strict // false' 2>/dev/null)

warned=0; read_n=0
while IFS=$'\t' read -r n into sha idle title; do
    [ -n "$n" ] && [ "$n" -ne "$own" ] && [ "$into" = "$base" ] && [ "$idle" -lt "$DAYS" ] || continue
    size=$(get "repos/$repo/pulls/$n" | jq -r '.additions + .deletions' 2>/dev/null)
    [[ "$size" =~ ^[0-9]+$ ]] || { echo "merge-order: not checked, couldn't read #$n ($title)"; continue; }
    read_n=$((read_n + 1))
    [ "$size" -gt "$mine" ] || continue
    # The newest run of each check counts. An older one was replaced.
    IFS=$'\t' read -r state took < <(get "repos/$repo/commits/$sha/check-runs?per_page=100" | jq -r '
        [.check_runs | group_by([.app.slug, .name])[] | max_by(.id)]
        | (if length == 0 then "none"
          elif any(.[]; .status == "completed" and (.conclusion | IN("success", "neutral", "skipped") | not)) then "red"
          elif any(.[]; .status != "completed") then "running"
          else "passed" end) as $s
        | ([.[] | select(.status == "completed") | .completed_at | fromdateiso8601] | max) as $end
        | ([.[] | .started_at // empty | fromdateiso8601] | min) as $start
        | [$s, (if $s == "passed" and $end and $start then (($end - $start) / 60 | ceil) else 0 end)] | @tsv' 2>/dev/null)
    case "$state" in
        running) say="is in its final checks" ;;
        passed) say="has passed its checks and waits to merge" ;;
        "") echo "merge-order: not checked, GitHub didn't list the checks of #$n ($title)"; continue ;;
        *) continue ;;
    esac
    theirs=$(files_of "$n"); [ -n "$theirs" ] || { echo "merge-order: not checked, couldn't read the files of #$n ($title)"; continue; }
    both=$(comm -12 <(echo "$ours") <(echo "$theirs") | paste -sd' ' -)
    again="run its checks again"; [ "${took:-0}" -lt 2 ] || again="$again, about $took minutes"
    if [ "$strict" = true ]; then
        why="$base only takes a pull request that is up to date with it, so merging #$own first makes #$n catch up and $again."
    elif [ -n "$both" ]; then
        why="Both change $both, so merging #$own first may make #$n catch up with $base and $again."
    else
        echo "merge-order: ok, #$n ($title) $say and shares no file with #$own, so merging #$own costs it nothing"
        warned=2; continue
    fi
    echo "merge-order: WARNING, #$n ($title) $say. $why Let #$n in first, or ask the owner."
    [ "$warned" -eq 2 ] || warned=1
done < <(sort -n <<<"$rows")
[ "$warned" -ne 0 ] || echo "merge-order: ok, no bigger pull request is in its final checks ($read_n other open ones read)"
