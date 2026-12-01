# The SPEC was deleted. The message must name THIS marker by its full path, and the one command it
# prints must really clear the block. ../stderr is what the gate just printed (see tests/lib.sh).
here=$(pwd -P)
grep -qF "the build marker $here/.atelier/session.json names the SPEC" ../stderr || { echo "the message does not name the marker file by its full path"; exit 1; }
want="mv '$here/.atelier/session.json' '$here/.atelier/session.closed.json'"
grep -qF "$want" ../stderr || { echo "the message does not carry the command: $want"; exit 1; }
# Run exactly what was printed.
eval "$want" || { echo "the printed command failed"; exit 1; }
[ ! -e .atelier/session.json ] && [ -f .atelier/session.closed.json ] || { echo "the marker was not renamed"; exit 1; }
# Nothing was deleted, and the gate no longer acts on this session.
jq -e '.sessionId == "sess-build"' .atelier/session.closed.json >/dev/null || { echo "the closed marker lost its contents"; exit 1; }
out=$(printf '{"cwd":"%s","session_id":"sess-build","hook_event_name":"Stop","stop_hook_active":false}' "$here" | bash "$(dirname "$0")/../../../../dod-gate.sh" 2>&1); rc=$?
[ "$rc" -eq 0 ] && [ -z "$out" ] || { echo "after the command the gate still acts: exit $rc, $out"; exit 1; }
