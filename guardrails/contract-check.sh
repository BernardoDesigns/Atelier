#!/bin/bash
# contract-check.sh: does this branch take a prop, a slot or a variant away from a shared component?
#
#   contract-check.sh [--body <file with the PR body>] [--base <ref>] [--folder <dir>] [--list]
#
# The removal half of conventions.md C107 (U65). Run from the host repo's root, on committed files.
# contract-check.py does the work and says what it reads and what it can't see. The PR gate runs
# this on every build PR (dod-check.sh, _dod_contract).
# Exit 0: ok, or not checked with the reason. Exit 1: a drop with no yes from the owner. Exit 2: usage.
command -v python3 >/dev/null 2>&1 || { echo "contract: not checked: python3 is not installed. C107 still holds, so read the diff for a prop, slot or variant that went."; exit 0; }
exec python3 -I -B "$(dirname "$0")/contract-check.py" "$@"
