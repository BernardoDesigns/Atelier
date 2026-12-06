. "$(dirname "$0")/../done-when-base.sh"
# /wrap commits docs/atelier-status.md at 11:00, after the tests (09:30) and the walk (10:00). That
# commit ships nothing, so neither record goes stale and it passes.
spec_done '"Quoted from source" + "Answering as of January 10, 2026"'
commit_at 2026-12-01T09:00:00Z
walk_log true 2026-12-01T10:00:00.000Z
body "## Done when, proven" "" "$PROVE_1" "$PROVE_2"
mkdir -p docs
printf '%s\n' "# Atelier status" > docs/atelier-status.md
git add docs/atelier-status.md
GIT_AUTHOR_DATE=2026-12-01T11:00:00Z GIT_COMMITTER_DATE=2026-12-01T11:00:00Z \
    git -c user.name=fixture -c user.email=fixture@example.invalid commit -q -m "Project status"
