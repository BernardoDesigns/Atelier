. "$(dirname "$0")/../motion-base.sh"
# A marker left by an OLDER session, whose SPEC is gone. The session asking now is sess-build
# (see input.json). The stale marker must not block it, and must not make any noise.
rm -f SPEC.md
printf '%s\n' '{"spec":"SPEC.md","branch":"feat/old","sessionId":"sess-older"}' > .atelier/session.json
write_manifest '{"slug":"demo","generatedAt":"2026-12-01T10:00:00.000Z","shots":[{"state":"default","theme":"light","bp":"sm","path":"default.light.sm.png","status":"ok","overflowX":0}],"axe":null,"overflow":0}'
