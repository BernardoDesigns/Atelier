. "$(dirname "$0")/../motion-base.sh"
# This checkout has a complete build with a readable SPEC. A SECOND git worktree of the same repo
# holds a marker bound to the same session id whose SPEC is gone. The gate runs here, so the other
# worktree's marker must not block this one, and must not make any noise.
write_manifest '{"slug":"demo","generatedAt":"2026-12-01T10:00:00.000Z","shots":[{"state":"default","theme":"light","bp":"sm","path":"default.light.sm.png","status":"ok","overflowX":0}],"axe":null,"overflow":0}'
git -c user.name=test -c user.email=test@example.invalid commit --allow-empty -q -m init
git worktree add -q ../other-wt -b other
mkdir -p ../other-wt/.atelier
printf '%s\n' '{"spec":"GONE.md","branch":"feat/elsewhere","sessionId":"sess-build"}' > ../other-wt/.atelier/session.json
