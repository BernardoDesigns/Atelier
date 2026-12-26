#!/bin/bash
# pr-check.sh: will GitHub's paperwork check pass on this draft? Ask before the PR opens (U91).
#
#   pr-check.sh <file with the PR body> [<base>]     from the host repo's root, with the work committed
#
# Runs the two scripts the "paperwork" job runs, in the same order, so nothing is learned from a red
# mark. Canon had 15 red paperwork runs over 7 branches, four in a row on one.
# <base> is origin/main when left out. Fetch it first: the files are compared with it.
# In a host it is .github/atelier/pr-check.sh, put there by the CI kit (templates/ci/install.py).
# Exit 0: both pass. Exit 1: what is missing, from both. Exit 2: it can't tell, never an ok.

here=$(cd "$(dirname "$0")" && pwd)
f=${1:-}; base=${2:-origin/main}
[ -n "$f" ] && [ -r "$f" ] || { printf '%s\n' "pr-check: no file with the PR body at '$f'." "Accepts: pr-check.sh <a file that holds the PR body> [<base>]." >&2; exit 2; }
bash "$here/pr-paperwork.sh" "$f"; words=$?
bash "$here/pr-files.sh" "$f" "$base"; files=$?
[ "$words" -le 1 ] && [ "$files" -le 1 ] || exit 2
[ "$words" -eq 0 ] && [ "$files" -eq 0 ]
