#!/bin/bash
# Shared by the overflow fixtures (dod-gate/overflow-* and pr-gate/overflow-*).
# Source it from a case's setup.sh. It builds a build session where everything
# the definition of done needs is in place except what the case changes, so the
# only thing that can block is the manifest. Run inside the temp repo.
#
#   write_manifest '<json>'   the manifest the overflow check reads

mkdir -p .atelier/renders/demo
printf '%s\n' '{"spec":"SPEC.md","branch":"feat/x","sessionId":"sess-build"}' > .atelier/session.json
printf '%s\n' '- Chose a 2-column layout; spec was silent.' > .atelier/assumptions.md
printf '%s\n' '{"pass":true,"command":"npm test","ranAt":"2026-11-18T10:00:00Z","exitCode":0}' > .atelier/tests.json
printf 'Findings...\n\nVerdict: ship with fixes\n' > .atelier/critique.md
printf 'PNG\n' > .atelier/renders/demo/default.light.sm.png
# An older SPEC: no Motion to cover heading, so the motion check has no SPEC cross-check to make.
printf '# SPEC: demo\n\n## Goal\n\nA demo.\n' > SPEC.md

write_manifest() { printf '%s\n' "$1" > .atelier/renders/demo/manifest.json; }
