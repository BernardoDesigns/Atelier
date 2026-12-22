#!/usr/bin/env bash
# The Figma seam skill: one file owns all Figma traffic, so it has to say
# both ways of the trip and keep the rules the portfolio paid for.
# Run: bash skills/figma-seam/tests/check.sh
set -euo pipefail

root="$(cd "$(dirname "$0")/../../.." && pwd)"
skill="$root/skills/figma-seam/SKILL.md"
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
check "frontmatter names the skill figma-seam" grep -qx 'name: figma-seam' "$skill"
check "frontmatter has a description" grep -q '^description: .\{40,\}' "$skill"
for h in "## Before any call" "## In: Figma to SPEC" "## When Figma is the source of truth" "## Out: build to canvas" "## Code Connect" "## The host's record" "## Gotchas the portfolio paid for" "## What this skill can't see"; do
  check "has section: $h" has "$h"
done
check "a Figma link alone is not a source" has "A Figma link alone is not a source"
check "the still is committed in the sketch folder" has 'docs/sketches/<surface>/'
check "host tokens beat frame values" has "Values in the frame lose to the host"
check "Figma as the truth is only for a host that says so (U52)" has '`- Source of truth: figma <file key>`, on the owner'
check "a frame that disagrees with a token goes to the owner" has "Never pick one quietly"
check "the Builder, the Critic and the interview know the line" bash -c "for f in agents/builder.md agents/critic.md disciplines/spec-writing.md skills/host-setup/SKILL.md templates/atelier-host.md; do grep -qF 'Source of truth: ' '$root'/\$f || exit 1; done"
check "out: real components only, P47" has "P47"
check "out: never remove and recreate a touched node" has "Never remove and recreate a node the owner has touched"
check "the host record lives in docs/figma.md" has 'docs/figma.md'
check "it names the Figma skills to load first" bash -c "grep -qF 'figma-use' '$skill' && grep -qF 'figma-design-to-code' '$skill'"
check "no em dashes" bash -c "! grep -q $'\u2014' '$skill'"
check "setup.sh links it" in_file setup.sh 'for SKILL in spec taste-review figma-seam'
check "Eames points to it" in_file commands/eames.md 'figma-seam'
check "Rand points to it" in_file commands/rand.md 'figma-seam'
check "the README lists it" in_file README.md 'skills/figma-seam/'

echo "figma-seam: $pass pass, $fail fail"
[ "$fail" -eq 0 ]
