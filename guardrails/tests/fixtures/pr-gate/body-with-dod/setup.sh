. "$(dirname "$0")/../_shared/lib.sh"
start
rm -f .atelier/assumptions.md
printf '%s\n' "Critique: ship." > .atelier/pr-body.md
