. "$(dirname "$0")/../../dod-gate/motion-base.sh"
# The SPEC was deleted after the build opened. The PR gate is the hard gate: it must block, name the
# marker and give the way out.
rm -f SPEC.md
write_manifest '{"slug":"demo","generatedAt":"2026-12-01T10:00:00.000Z","shots":[{"state":"default","theme":"light","bp":"sm","path":"default.light.sm.png","status":"ok","overflowX":0}],"axe":null,"overflow":0}'
