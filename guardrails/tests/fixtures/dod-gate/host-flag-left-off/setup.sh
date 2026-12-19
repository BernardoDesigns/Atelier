. "$(dirname "$0")/../overflow-base.sh"
# N6: the host has a setup file, and the render was made without --host.
mkdir -p docs && printf '# Atelier host: demo\n' > docs/atelier-host.md
write_manifest '{"slug":"demo","shots":[{"state":"default","theme":"light","bp":"sm","path":"default.light.sm.png","status":"ok","overflowX":0}]}'
