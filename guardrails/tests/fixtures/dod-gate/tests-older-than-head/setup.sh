# The last commit lands a day after tests.json's ranAt (2026-11-18T10:00:00Z), so the record is stale (F44).
git add SPEC.md
GIT_AUTHOR_DATE=2026-11-19T10:00:00Z GIT_COMMITTER_DATE=2026-11-19T10:00:00Z \
    git -c user.name=fixture -c user.email=fixture@example.invalid commit -q -m "comment fix after the run"
