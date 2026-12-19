. "$(dirname "$0")/../overflow-base.sh"
# N6: the host has a setup file, and the render used it.
mkdir -p docs && printf '# Atelier host: demo\n' > docs/atelier-host.md
write_manifest '{"slug":"demo","host":{"file":"docs/atelier-host.md","widths":{"sm":375,"md":768,"lg":1280},"spacing":{"scale":[0,4,8],"unit":"px","source":"src/theme.ts"}},"shots":[{"state":"default","theme":"light","bp":"sm","path":"default.light.sm.png","status":"ok","overflowX":0}]}'
