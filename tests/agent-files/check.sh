#!/usr/bin/env bash
# The files Claude loads stay small and calm (U65). check.py says what it checks and why.
#   bash tests/agent-files/check.sh            the real files, then the check's own tests
#   bash tests/agent-files/check.sh --write    lower each ceiling to today's size and add new files
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
if [ "${1:-}" = --write ]; then exec python3 -I -B "$here/check.py" --write; fi
python3 -I -B "$here/check.py"
python3 -I -B "$here/test_check.py"
