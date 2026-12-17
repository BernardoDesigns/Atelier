. "$(dirname "$0")/../done-when-base.sh"
# One string proven, the other owed with a real reason: it passes. Canon's own "and" wording works too.
spec_done '"Quoted from source" and "Answering as of January 10, 2026" are both in the result.'
commit_at 2026-12-01T09:00:00Z
walk_log true 2026-12-01T10:00:00.000Z '["Quoted from source"]'
body "## Done when, proven" "" "$PROVE_1" "" "## Owed" "" \
    '- "Answering as of January 10, 2026": the past-date fixture is not wired up yet. Owner: Bernardo, this lane.'
