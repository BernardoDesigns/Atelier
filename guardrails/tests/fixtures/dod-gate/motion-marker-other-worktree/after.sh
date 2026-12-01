# The setup really made a second worktree with the broken marker (so the silent pass above means
# something), and the block is scoped to the checkout it lives in: run from THAT worktree, the gate
# does block, and it names that worktree's marker, not this one's.
here=$(pwd -P)
other=$(cd ../other-wt && pwd -P) || { echo "the second worktree was not made"; exit 1; }
git worktree list | grep -qF "$other" || { echo "other-wt is not a git worktree of this repo"; exit 1; }
[ -f "$other/.atelier/session.json" ] || { echo "the other worktree has no marker"; exit 1; }
out=$(printf '{"cwd":"%s","session_id":"sess-build","hook_event_name":"Stop","stop_hook_active":false}' "$other" | bash "$(dirname "$0")/../../../../dod-gate.sh" 2>&1); rc=$?
[ "$rc" -eq 2 ] || { echo "from the other worktree the gate should block: exit $rc"; exit 1; }
printf '%s' "$out" | grep -qF "the build marker $other/.atelier/session.json names the SPEC \"GONE.md\"" || { echo "the block does not name the other worktree's marker: $out"; exit 1; }
printf '%s' "$out" | grep -qF "$here/.atelier/session.json" && { echo "the block names this checkout's marker"; exit 1; }
exit 0
