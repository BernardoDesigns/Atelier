. "$(dirname "$0")/../overflow-base.sh"
write_manifest '{"slug":"demo","shots":[{"state":"default","theme":"light","bp":"sm","path":"default.light.sm.png","status":"ok"},{"state":"open","theme":"light","bp":"sm","status":"error","error":"setup threw"},{"state":"gone","theme":"light","bp":"sm","status":"missing"}],"axe":{"minor":0,"moderate":0,"serious":0,"critical":0},"overflow":0}'
