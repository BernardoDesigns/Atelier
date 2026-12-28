#!/bin/bash
# pr-check.sh: will GitHub's paperwork check pass on this draft? Ask before the PR opens (U91).
#
#   pr-check.sh <file with the PR body> [<base>]     from the host repo's root, with the work committed
#
# Runs the scripts the "paperwork" job runs, in the same order (U113 is the third), and the published content check in
# a host that has it (U112), so nothing is learned from a red mark. Canon had 15 red paperwork runs over 7 branches, four in a row on one.
# <base> is origin/main when left out. Fetch it first: the files are compared with it.
# In a host it is .github/atelier/pr-check.sh, put there by the CI kit (templates/ci/install.py).
# Exit 0: all pass. Exit 1: what is missing, from each. Exit 2: it can't tell, never an ok.

here=$(cd "$(dirname "$0")" && pwd)
f=${1:-}; base=${2:-origin/main}
[ -n "$f" ] && [ -r "$f" ] || { printf '%s\n' "pr-check: no file with the PR body at '$f'." "Accepts: pr-check.sh <a file that holds the PR body> [<base>]." >&2; exit 2; }
bash "$here/pr-paperwork.sh" "$f"; words=$?
bash "$here/pr-files.sh" "$f" "$base"; files=$?
read=0
if [ -f "$here/read-up-to.py" ]; then python3 -I -B "$here/read-up-to.py" "$f" "$base"; read=$?; fi
pages=0
if [ -f "$here/published-content.py" ]; then python3 -I -B "$here/published-content.py" "$f" "$base"; pages=$?; fi
[ "$words" -le 1 ] && [ "$files" -le 1 ] && [ "$read" -le 1 ] && [ "$pages" -le 1 ] || exit 2
[ "$words" -eq 0 ] && [ "$files" -eq 0 ] && [ "$read" -eq 0 ] && [ "$pages" -eq 0 ]
