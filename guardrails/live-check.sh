#!/bin/bash
# live-check.sh: is the Atelier checkout that /build runs from level with origin/main?
#
# Merged on GitHub is not live until the checkout is pulled (Canon rehearsal finding 14). /build
# runs this first. It checks the installed checkout, ~/.claude/atelier with any link followed,
# never the folder it is called from or the folder this script sits in. ATELIER_HOME overrides
# the path, for tests only.
#
#   live-check.sh           compare, print at most one line
#   live-check.sh --where   print the resolved checkout folder and exit 0
#   live-check.sh --ref     print the ref every Atelier command reads, "Atelier: <branch or tag> @ <hash>",
#                           plus a warning line when it is neither main nor a tag. On main it also
#                           fetches and says how far it is behind or ahead of origin/main, since "on
#                           main" and "has the merged fix" are different facts (motion-lab finding 4).
#                           Exit 0 unless there is no checkout at all.
#
# Every fetch is quiet and capped at ATELIER_FETCH_TIMEOUT seconds (default 5), so an offline or
# hanging remote never blocks: it is reported as not checked.
#
# ~/.claude/atelier should be a checkout that stays on main; development happens in a worktree
# (motion-lab finding 2). Every command runs --ref once at its start, so a session can say which
# Atelier it ran.
#
# Exit 1, stop the build: the checkout is behind origin/main, or there is no checkout.
# Exit 0, go on: level (no output), or a one-line warning that it is ahead of origin/main,
# not on main, not a git checkout, or that origin could not be reached. An unreachable origin
# never blocks, and a stale origin/main from an earlier fetch is never used to judge.

home=${ATELIER_HOME:-$HOME/.claude/atelier}
dir=$(cd "$home" 2>/dev/null && pwd -P)
if [ -z "$dir" ]; then
    echo "live-check: no Atelier checkout at $home. Run setup.sh from the Atelier checkout, then build again."
    exit 1
fi
# fetch_main: fetch origin main quietly, giving up after ATELIER_FETCH_TIMEOUT seconds. Exit 0 only
# when the fetch finished and worked.
fetch_main() {
    local pid i
    GIT_TERMINAL_PROMPT=0 git -C "$dir" -c http.lowSpeedLimit=1000 -c http.lowSpeedTime=5 \
        fetch --quiet origin main >/dev/null 2>&1 &
    pid=$!
    for ((i = 0; i < ${ATELIER_FETCH_TIMEOUT:-5} * 10; i++)); do
        kill -0 "$pid" 2>/dev/null || break
        sleep 0.1
    done
    if kill -0 "$pid" 2>/dev/null; then
        kill "$pid" 2>/dev/null
        return 1
    fi
    wait "$pid"
}
# commits <n>: "1 commit" or "<n> commits".
commits() { if [ "$1" -eq 1 ]; then echo "1 commit"; else echo "$1 commits"; fi; }
if [ "${1:-}" = --where ]; then
    echo "$dir"
    exit 0
fi
if [ "${1:-}" = --ref ]; then
    fix="Put $dir back on main and develop in a worktree (README, New machine setup)."
    if ! git -C "$dir" rev-parse --git-dir >/dev/null 2>&1; then
        echo "Atelier: $dir (not a git checkout)"
        echo "Atelier warning: no branch or tag to name, so this session can't say which Atelier it runs. $fix"
        exit 0
    fi
    hash=$(git -C "$dir" rev-parse --short HEAD 2>/dev/null)
    branch=$(git -C "$dir" branch --show-current)
    tag=$(git -C "$dir" describe --tags --exact-match HEAD 2>/dev/null)
    state=""
    if [ "$branch" = main ]; then
        if ! fetch_main; then
            state=", not checked against origin/main (couldn't reach it)"
        else
            behind=$(git -C "$dir" rev-list --count HEAD..origin/main 2>/dev/null)
            ahead=$(git -C "$dir" rev-list --count origin/main..HEAD 2>/dev/null)
            if [ -z "$behind" ] || [ -z "$ahead" ]; then
                state=", not checked (no origin/main)"
            elif [ "$behind" -gt 0 ] && [ "$ahead" -gt 0 ]; then
                state=", $(commits "$behind") behind and $(commits "$ahead") ahead of origin/main: put it back on origin/main, then run git -C $dir pull"
            elif [ "$behind" -gt 0 ]; then
                state=", $(commits "$behind") behind origin/main: run git -C $dir pull"
            elif [ "$ahead" -gt 0 ]; then
                state=", $(commits "$ahead") ahead of origin/main, so it runs rules that aren't merged"
            fi
        fi
    fi
    echo "Atelier: ${branch:-${tag:-detached HEAD}} @ ${hash:-no commit}$state"
    if [ "$branch" != main ] && [ -z "$tag" ]; then
        echo "Atelier warning: $dir is on ${branch:-a detached HEAD}, not main or a tag, so this session runs rules that aren't released. $fix"
    fi
    exit 0
fi
if ! git -C "$dir" rev-parse --git-dir >/dev/null 2>&1; then
    echo "live-check: $dir is not a git checkout, so it wasn't compared with origin/main. Carrying on."
    exit 0
fi
branch=$(git -C "$dir" branch --show-current)
if [ "$branch" != main ]; then
    echo "live-check: the Atelier checkout at $dir is on ${branch:-a detached HEAD}, not main, so it wasn't compared with origin/main. Carrying on."
    exit 0
fi
if ! fetch_main; then
    echo "live-check: couldn't reach GitHub, so the Atelier checkout at $dir wasn't compared with origin/main. Carrying on."
    exit 0
fi
behind=$(git -C "$dir" rev-list --count HEAD..origin/main 2>/dev/null)
ahead=$(git -C "$dir" rev-list --count origin/main..HEAD 2>/dev/null)
if [ -z "$behind" ] || [ -z "$ahead" ]; then
    echo "live-check: the Atelier checkout at $dir has no origin/main to compare with. Carrying on."
    exit 0
fi
head=$(git -C "$dir" rev-parse --short HEAD)
remote=$(git -C "$dir" rev-parse --short origin/main)
if [ "$behind" -gt 0 ]; then
    s=s; [ "$behind" -eq 1 ] && s=
    echo "live-check: Atelier is $behind commit$s behind origin/main ($dir is at $head, origin/main is at $remote). Pull it before building: git -C $dir pull --ff-only origin main"
    exit 1
fi
if [ "$ahead" -gt 0 ]; then
    s=s; [ "$ahead" -eq 1 ] && s=
    echo "live-check: the Atelier checkout at $dir is $ahead commit$s ahead of origin/main ($head vs $remote), so /build runs on rules that aren't merged. Carrying on."
fi
exit 0
