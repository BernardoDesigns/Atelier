#!/bin/bash
# Shared by the warning and new-parts fixtures (dod-gate/warning-*, dod-gate/new-parts-*,
# pr-gate/warning-*). Source it from a case's setup.sh. It builds on overflow-base.sh: a build
# session with everything in place, so only what the case changes can block.
#
#   warn_manifest [<warnings json>]   a clean manifest that carries one render warning, or the
#                                     "warnings" value given
#   log_line <text>                   appends one line to .atelier/assumptions.md

. "$(dirname "${BASH_SOURCE[0]}")/overflow-base.sh"

WARN='default loads with a focus ring on input#search, before anyone touched the page (2 shots, first default.light.sm.png).'

warn_manifest() {
    write_manifest '{"slug":"demo","shots":[{"state":"default","theme":"light","bp":"sm","path":"default.light.sm.png","status":"ok","overflowX":0}],"warnings":'"${1:-[\"$WARN\"]}"'}'
}
log_line() { printf '%s\n' "$1" >> .atelier/assumptions.md; }
