# Record the tests, change a file, then commit. The record's tree is not HEAD's, and the commit is later, so
# the record is stale as before (F44).
bash "$(dirname "$0")/../../../../run-tests.sh" true
printf '\nA line added after the tests ran.\n' >>SPEC.md
git add SPEC.md
GIT_AUTHOR_DATE=2037-01-01T10:00:00Z GIT_COMMITTER_DATE=2037-01-01T10:00:00Z \
    git -c user.name=fixture -c user.email=fixture@example.invalid commit -q -m "a change after the tests ran"
