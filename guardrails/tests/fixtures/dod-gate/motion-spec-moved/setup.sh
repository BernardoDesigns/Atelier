. "$(dirname "$0")/../motion-base.sh"
# The SPEC was moved into docs/ after the build opened. The marker still says SPEC.md.
mkdir -p docs
mv SPEC.md docs/SPEC.md
write_manifest '{"slug":"demo","generatedAt":"2026-12-01T10:00:00.000Z","shots":[{"state":"default","theme":"light","bp":"sm","path":"default.light.sm.png","status":"ok","overflowX":0}],"axe":null,"overflow":0}'
