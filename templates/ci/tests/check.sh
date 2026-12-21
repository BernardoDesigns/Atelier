#!/usr/bin/env bash
# Host CI kit: fixture package.json files in, expected workflows out; and the required-checks
# step, against a stand-in for gh.
set -euo pipefail
python3 -I "$(dirname "$0")/test_install.py"
exec python3 -I "$(dirname "$0")/test_require.py"
