. "$(dirname "$0")/../done-when-base.sh"
# The SPEC has a Core task but no done-when line, and the body has no Done when section: it passes.
printf '# SPEC: demo\n\n## Goal\n\nA demo.\nCore task: Find the return window.\n\n## Motion to cover\n\nnone, no motion\n' > SPEC.md
commit_at 2026-12-01T09:00:00Z
body "## Critique" "" "Fine."
