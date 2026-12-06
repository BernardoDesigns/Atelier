. "$(dirname "$0")/../done-when-base.sh"
# The 11:00 commit carries the status file and a source change, so it counts: the tests (09:30) and
# the walk (10:00) are both stale and it blocks.
spec_done '"Quoted from source" + "Answering as of January 10, 2026"'
commit_at 2026-12-01T09:00:00Z
walk_log true 2026-12-01T10:00:00.000Z
body "## Done when, proven" "" "$PROVE_1" "$PROVE_2"
mkdir -p docs
printf '%s\n' "# Atelier status" > docs/atelier-status.md
printf '%s\n' "export const x = 1;" > app.ts
git add docs/atelier-status.md app.ts
GIT_AUTHOR_DATE=2026-12-01T11:00:00Z GIT_COMMITTER_DATE=2026-12-01T11:00:00Z \
    git -c user.name=fixture -c user.email=fixture@example.invalid commit -q -m "Project status and a fix"
