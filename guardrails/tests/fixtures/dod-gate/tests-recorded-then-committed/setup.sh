# The Builder's order (motion-lab finding 15): record the tests, then commit exactly those files. The commit
# is dated years after the record, so the clock alone would call it stale. The record's tree is HEAD's.
bash "$(dirname "$0")/../../../../run-tests.sh" true
git add SPEC.md
GIT_AUTHOR_DATE=2037-01-01T10:00:00Z GIT_COMMITTER_DATE=2037-01-01T10:00:00Z \
    git -c user.name=fixture -c user.email=fixture@example.invalid commit -q -m "the build, committed after its tests ran"
