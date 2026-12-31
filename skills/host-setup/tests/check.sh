#!/usr/bin/env bash
# The host-setup skill: a stranger's repo says what it is once, in one file every Atelier step
# reads, so the Builder never reads house defaults literally (the Mantine trial's F2 and F6).
# Run: bash skills/host-setup/tests/check.sh
set -euo pipefail

root="$(cd "$(dirname "$0")/../../.." && pwd)"
skill="$root/skills/host-setup/SKILL.md"
pass=0
fail=0

check() { # <name> <command...>
  local name="$1"
  shift
  if "$@" >/dev/null 2>&1; then
    echo "PASS $name"
    pass=$((pass + 1))
  else
    echo "FAIL $name"
    fail=$((fail + 1))
  fi
}
has() { grep -qF -- "$1" "$skill"; }
in_file() { grep -qF -- "$2" "$root/$1"; }

check "SKILL.md exists" test -f "$skill"
check "frontmatter names the skill host-setup" grep -qx 'name: host-setup' "$skill"
check "frontmatter has a description" grep -q '^description: .\{40,\}' "$skill"
for h in "## 1. Look before asking" "## 2. Draft" "## 3. Write, only on a yes" "## What reads it"; do
  check "has section: $h" has "$h"
done
check "it drafts from the template" has 'templates/atelier-host.md'
check "it runs the checker" has 'guardrails/host-check.py docs/atelier-host.md'
check "it writes only through --write on a branch" bash -c "grep -qF -- '--write' '$skill' && grep -qF 'Never commit to \`main\`' '$skill'"
check "U128: it offers the checks" has 'disciplines/checks-offer.md'
check "U128: the offer runs the installer and names the GitHub setting" bash -c "grep -qF templates/ci/install.py '$root/disciplines/checks-offer.md' && grep -qF 'Allow GitHub Actions to create and approve pull requests' '$root/disciplines/checks-offer.md' && grep -qF 'Allow GitHub Actions to create and approve pull requests' '$root/templates/ci/README.md'"
check "each value shows its evidence" has 'evidence beside each line'
check "it never asks what a file already says" has 'Never ask for something a file already says'
check "it says what it can't do" has "What it can't do"
check "U9: legacy is never marked on a guess" has "never mark a part legacy on a guess"
check "U28: the skill never rules on a contradiction" has "You never rule on one: each is the owner's call"
check "U28: an unsettled one stays pending" has 'stays `pending`'
check "U16: the review lines come from the owner" has "Ask the owner for the major lines"
check "the Critic holds a build to legacy lines and rulings" in_file agents/critic.md 'docs/atelier-host.md'
check "the Builder never copies a legacy part" in_file agents/builder.md 'a part it marks legacy is never copied'

check "no em dashes" bash -c "! grep -q $'\u2014' '$skill' '$root/templates/atelier-host.md'"
check "it names no slash command" bash -c "! grep -Eq '(^|[[:space:](\`\"])/[a-z]' '$skill'"
check "the template has the eleven sections in order, and the optional last one" bash -c "grep '^## ' '$root/templates/atelier-host.md' | tr '\n' '|' | grep -qx '## Design system|## Approved and legacy|## Tokens|## Breakpoints|## Spacing scale|## Protected paths|## Commands|## Glossary|## Contradictions|## Review|## Team constraints|## Saved data|'"
check "setup.sh links it" in_file setup.sh 'figma-seam host-setup; do'
check "the Builder reads the host file" in_file agents/builder.md 'docs/atelier-host.md'
check "the spec interview reads the host file" in_file disciplines/spec-writing.md 'docs/atelier-host.md'
check "the README lists it" in_file README.md 'skills/host-setup/'

echo "host-setup: $pass pass, $fail fail"
[ "$fail" -eq 0 ]
