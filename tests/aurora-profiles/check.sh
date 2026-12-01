#!/usr/bin/env bash
# aurora-usage/profiles.json is the one place Aurora's lines and pause points
# are set. The billboard tests can't import JSON or reach outside the plugin
# folder, so they read a generated copy. This fails if the copy is out of step.
#
#   bash tests/aurora-profiles/check.sh           check
#   bash tests/aurora-profiles/check.sh --write   regenerate the copy
#
# After editing profiles.json: run with --write, then
#   claude plugin test aurora-usage/aurora-billboard
set -euo pipefail

root="$(cd "$(dirname "$0")/../.." && pwd)"
profiles="$root/aurora-usage/profiles.json"
copy="$root/aurora-usage/aurora-billboard/tests/profiles.generated.ts"

command -v jq >/dev/null 2>&1 || { echo "aurora-profiles check needs jq: brew install jq" >&2; exit 1; }

generate() {
  echo "// Generated from aurora-usage/profiles.json. Don't edit by hand."
  echo "// Regenerate: bash tests/aurora-profiles/check.sh --write"
  printf 'export default '
  jq . "$profiles"
}

if [[ "${1:-}" == "--write" ]]; then
  generate > "$copy"
  echo "aurora-profiles: wrote ${copy#"$root"/}"
  exit 0
fi

if [[ ! -f "$copy" ]]; then
  echo "FAIL: ${copy#"$root"/} is missing. Run: bash tests/aurora-profiles/check.sh --write"
  exit 1
fi

if diff <(generate) "$copy" >/dev/null; then
  echo "aurora-profiles: 1 pass, 0 fail"
else
  echo "FAIL: ${copy#"$root"/} is out of step with aurora-usage/profiles.json"
  diff <(generate) "$copy" || true
  echo "Run: bash tests/aurora-profiles/check.sh --write"
  echo "aurora-profiles: 0 pass, 1 fail"
  exit 1
fi
