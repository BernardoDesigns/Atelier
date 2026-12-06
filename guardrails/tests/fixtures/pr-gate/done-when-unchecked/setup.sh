. "$(dirname "$0")/../done-when-base.sh"
# Both strings claimed proven, but the walk plan only checked the first: it blocks and names the second.
spec_done '"Quoted from source" + "Answering as of January 10, 2026"'
commit_at 2026-12-01T09:00:00Z
walk_log true 2026-12-01T10:00:00.000Z '["Quoted from source"]'
body "## Done when, proven" "" "$PROVE_1" "$PROVE_2"
