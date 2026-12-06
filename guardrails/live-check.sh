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
if [ "${1:-}" = --where ]; then
    echo "$dir"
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
if ! GIT_TERMINAL_PROMPT=0 git -C "$dir" -c http.lowSpeedLimit=1000 -c http.lowSpeedTime=15 fetch --quiet origin main >/dev/null 2>&1; then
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
