#!/bin/bash
# kit-check.sh: does this project carry old copies of Atelier's checks? (U115)
#
#   kit-check.sh [<folder in the project>]
#
# A project gets the checks as copies, in .github/atelier/ and .github/workflows/, and nothing told
# anyone when Atelier moved on: Canon went three releases without a refresh. This compares them with
# the last released Atelier and, when they are older, prints one line for the user and one that starts
# 'For Claude:'. live-check.sh runs it, so both /build and a new session say it. It writes nothing in
# the project. The refresh is a pull request the owner says yes to, each time.
#
# Only a release makes a project old, not a merge: about 30 merges a week touch these files, and an
# offer that comes most days gets ignored. Copies are current when they match the last release (the
# newest v* tag in this checkout's history) or any Atelier commit after it, because a refresh between
# two releases copies what is on main that day. templates/ci/install.py --stale does the comparing,
# each version with its own installer.
#
# Run from a folder that isn't in a git repo, it checks each project directly inside it, one line or
# none for each: a cloud session starts in the folder that holds its repos, not in one of them.
#
# Says nothing for: a project with no .github/atelier/, a project
# with a build open (the refresh would land in the middle of it), a branch that is only behind a main
# that is up to date, and a project the installer can't read. Nor when it can't tell: no release tag
# here, or a release from before --stale (2.18.0 and older).
# The caller makes sure Atelier itself is level with origin/main. Always exits 0.
# Tests: bash guardrails/tests/session-start.sh.

here=$(cd "$(dirname "$0")" && pwd)
if ! top=$(git -C "${1:-.}" rev-parse --show-toplevel 2>/dev/null); then
    for d in "${1:-.}"/*/.github/atelier; do
        d=${d%/.github/atelier}
        # A repo of its own, or this would call itself again.
        [ -e "$d/.git" ] && git -C "$d" rev-parse --show-toplevel >/dev/null 2>&1 && bash "$here/kit-check.sh" "$d"
    done
    exit 0
fi
[ -d "$top/.github/atelier" ] && [ ! -f "$top/.atelier/session.json" ] || exit 0
home=$(cd "$here/.." && pwd)
old=$(python3 -I -B "$home/templates/ci/install.py" "$top" --stale 2>/dev/null)
[ $? -eq 3 ] || exit 0
# It differs from the newest Atelier. Is it older than the last release too?
# shellcheck source=fetch-lib.sh
. "$here/fetch-lib.sh"
atelier_fetch_main "$home" 'refs/tags/v*:refs/tags/v*' # fetching main alone brings no tags
release=$(git -C "$home" describe --tags --abbrev=0 --match 'v[0-9]*' HEAD 2>/dev/null) || exit 0
tmp=$(mktemp -d) || exit 0
trap 'rm -rf "$tmp"' EXIT

# as_of <commit> [<ref>]: 0 when the project's copies, on disk or at ref, are that Atelier's. 3 when not.
as_of() {
    if [ ! -d "$tmp/$1" ]; then
        mkdir "$tmp/$1"
        git -C "$home" archive "$1" guardrails templates/ci 2>/dev/null | tar -x -C "$tmp/$1" 2>/dev/null
    fi
    python3 -I -B "$tmp/$1/templates/ci/install.py" "$top" --stale "${2:-}" >/dev/null 2>&1
}
# current [<ref>]: 0 when the copies are the release's or newer, or when the release can't say.
current() {
    local c
    as_of "$release" "${1:-}"
    [ $? -eq 3 ] || return 0
    for c in $(git -C "$home" rev-list --first-parent "$release..HEAD" -- guardrails templates/ci); do
        as_of "$c" "${1:-}" && return 0
    done
    return 1
}
current && exit 0
# Old here. The project's main may have the refresh already, so look there before saying anything.
atelier_fetch_main "$top"
if git -C "$top" rev-parse --verify -q origin/main >/dev/null 2>&1; then
    current origin/main && exit 0
    old=$(python3 -I -B "$home/templates/ci/install.py" "$top" --stale origin/main 2>/dev/null)
fi
how=$(sed -n 1p <<<"$old")
n=$(sed 1d <<<"$old" | wc -l | tr -d ' ')
names=$(sed 1d <<<"$old" | sed 's|.*/||' | head -n 3 | paste -sd, - | sed 's/,/, /g')
[ "$n" -gt 3 ] && names="$names and $((n - 3)) more"
files="$n files"; [ "$n" -eq 1 ] && files="1 file"
echo "kit-check: the Atelier checks in $(basename "$top") are older than the last release, $release. A refresh changes $files ($names). Say yes and Claude opens the refresh pull request, and you merge it."
echo "For Claude: offer that once, in one line, and start only on the user's yes. Look for a refresh pull request that is open already. Then, on a branch of its own from origin/main, run python3 ~/.claude/atelier/templates/ci/install.py $how in the project. Never in the middle of a build."
exit 0
