# The other way out, keeping the build: correct "spec" in the marker to where the SPEC went.
# After that the gate has nothing to say. ../stderr is what the gate printed (see tests/lib.sh).
here=$(pwd -P)
grep -qF "there is no readable file at $here/SPEC.md" ../stderr || { echo "the message does not say where it looked"; exit 1; }
jq '.spec = "docs/SPEC.md"' .atelier/session.json > .atelier/session.json.tmp || exit 1
mv .atelier/session.json.tmp .atelier/session.json || exit 1
out=$(printf '{"cwd":"%s","session_id":"sess-build","hook_event_name":"Stop","stop_hook_active":false}' "$here" | bash "$(dirname "$0")/../../../../dod-gate.sh" 2>&1); rc=$?
[ "$rc" -eq 0 ] && [ -z "$out" ] || { echo "with the marker corrected the gate still blocks: exit $rc, $out"; exit 1; }
[ -f .atelier/session.json ] || { echo "the build marker should still be there"; exit 1; }
