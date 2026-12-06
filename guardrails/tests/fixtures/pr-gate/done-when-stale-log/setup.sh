. "$(dirname "$0")/../done-when-base.sh"
# The walk log says met: true, but it ended an hour before the last commit: it blocks (the tests.json rule).
spec_done '"Quoted from source" + "Answering as of January 10, 2026"'
commit_at 2026-12-01T09:00:00Z
walk_log true 2026-12-01T08:00:00.000Z
body "## Done when, proven" "" "$PROVE_1" "$PROVE_2"
