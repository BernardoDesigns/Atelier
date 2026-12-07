#!/usr/bin/env bash
# Host CI kit: fixture package.json files in, expected workflows out.
set -euo pipefail
exec python3 -I "$(dirname "$0")/test_install.py"
