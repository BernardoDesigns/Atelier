#!/bin/bash
# kit-check.sh: does this project carry old copies of Atelier's checks? (U115)
#
#   kit-check.sh [<folder in the project>]
#
# A project gets the checks as copies, in .github/atelier/ and .github/workflows/, and nothing told
# anyone when Atelier moved on: Canon went three releases without a refresh. This asks the installer
# what a refresh would change (templates/ci/install.py --stale) and when that is anything prints one line
# for the user and one that starts 'For Claude:'. live-check.sh runs it, so both /build and a new session say it. It writes nothing in the
# project. The refresh is a pull request the owner says yes to, each time.
#
# Says nothing for: a folder that isn't in a git repo, a project with no .github/atelier/, a project
# with a build open (the refresh would land in the middle of it), a branch that is only behind a main
# that is up to date, and a project the installer can't read.
# The caller makes sure Atelier itself is level with origin/main. Always exits 0.
# Tests: bash guardrails/tests/live-check.sh and session-start.sh.

here=$(cd "$(dirname "$0")" && pwd)
top=$(git -C "${1:-.}" rev-parse --show-toplevel 2>/dev/null) || exit 0
[ -d "$top/.github/atelier" ] && [ ! -f "$top/.atelier/session.json" ] || exit 0
kit="$here/../templates/ci/install.py"
old=$(python3 -I -B "$kit" "$top" --stale 2>/dev/null)
[ $? -eq 3 ] || exit 0
# Old here. The project's main may have the refresh already, so look there before saying anything.
# shellcheck source=fetch-lib.sh
. "$here/fetch-lib.sh"
atelier_fetch_main "$top"
if git -C "$top" rev-parse --verify -q origin/main >/dev/null 2>&1; then
    old=$(python3 -I -B "$kit" "$top" --stale origin/main 2>/dev/null)
    [ $? -eq 3 ] || exit 0
fi
how=$(sed -n 1p <<<"$old")
n=$(sed 1d <<<"$old" | wc -l | tr -d ' ')
names=$(sed 1d <<<"$old" | sed 's|.*/||' | head -n 3 | paste -sd, - | sed 's/,/, /g')
[ "$n" -gt 3 ] && names="$names and $((n - 3)) more"
files="$n files"; [ "$n" -eq 1 ] && files="1 file"
echo "kit-check: the Atelier checks in $(basename "$top") are old. A refresh changes $files ($names). Say yes and Claude opens the refresh pull request, and you merge it."
echo "For Claude: offer that once, in one line, and start only on the user's yes. Look for a refresh pull request that is open already. Then, on a branch of its own from origin/main, run python3 ~/.claude/atelier/templates/ci/install.py $how in the project. Never in the middle of a build."
exit 0
