. "$(dirname "$0")/../done-when-base.sh"
# Both strings proven, against a walk log that met its check and ended after the last commit: it passes.
spec_done '"Quoted from source" + "Answering as of January 10, 2026"'
commit_at 2026-12-01T09:00:00Z
walk_log true 2026-12-01T10:00:00.123Z
body "## Done when, proven" "" "$PROVE_1" "$PROVE_2"
