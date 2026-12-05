# The last commit lands a day before tests.json's ranAt (2026-11-18T10:00:00Z), so the record describes what ships.
git add SPEC.md
GIT_AUTHOR_DATE=2026-11-17T10:00:00Z GIT_COMMITTER_DATE=2026-11-17T10:00:00Z \
    git -c user.name=fixture -c user.email=fixture@example.invalid commit -q -m "last change before the run"
