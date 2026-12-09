#!/bin/bash
# Shared by the motion fixtures (dod-gate/motion-* and pr-gate/motion-*).
# Source it from a case's setup.sh. It builds on overflow-base.sh: a build session where
# everything the definition of done needs is in place and the one shot has no overflow, so the
# only thing that can block is the motion check. Run inside the temp repo.
#
#   write_manifest '<json>'    the manifest under .atelier/renders/demo/ (from overflow-base.sh)
#   write_baseline '<json>'    the baseline under .atelier/motion-baseline/demo/
#   manifest_of <entry>...     a manifest with one shot (default.light.sm) carrying these motion entries
#   entry <name> <tokens> <reduced-motion> <layout-shift> <load-budget>
#                              one motion entry with frames, and these four check results
#   ok                         a passing check
#   nc                         a not-checked check
#   bad <reason>               a failing check with no violation list (layout-shift, load-budget)
#   fail <violation>...        a failing check with these violations (tokens, reduced-motion)
#   viol <key> <element> <property> <value>
#   many_viols <n>             n failing violations v1 .. vn on one element

. "$(dirname "${BASH_SOURCE[0]}")/overflow-base.sh"

RENDER_AT=2026-12-01T10:00:00.000Z
BASE_AT=2026-12-01T09:00:00.000Z

# write_baseline '<json>' [<generatedAt>]: the render's generatedAt is swapped for BASE_AT (earlier
# than the render) unless a second argument gives another one.
write_baseline() {
    local at=${2:-$BASE_AT}
    mkdir -p .atelier/motion-baseline/demo
    printf '%s\n' "${1/$RENDER_AT/$at}" > .atelier/motion-baseline/demo/manifest.json
}

# write_spec '<Motion to cover body>': a SPEC whose Motion to cover block is this text.
write_spec() {
    printf '# SPEC: demo\n\n## Goal\n\nA demo.\n\n## Motion to cover\n\n%s\n\n## Visual baseline\n\nnone, first build\n' "$1" > SPEC.md
}

# write_spec_dod '<Motion to cover body>' '<Definition of done lines>': the same, with gate lines.
write_spec_dod() {
    printf '# SPEC: demo\n\n## Goal\n\nA demo.\n\n## Motion to cover\n\n%s\n\n## Definition of done\n\n%s\n\n## Visual baseline\n\nnone, first build\n' "$1" "$2" > SPEC.md
}
FOLLOW='- follow | state: default | starts: pointer over the section'
G11_REDUCED='- G11 Motion | exception: the reduced-motion check fails on the marker following the pointer, which criterion 8 asks for'

ok() { printf '%s' '{"status":"pass","reason":"fine","details":{"violations":[]}}'; }
nc() { printf '%s' '{"status":"not-checked","reason":"no motion.primary selector in the plan","details":{}}'; }
bad() { printf '{"status":"fail","reason":"%s","details":{}}' "$1"; }
viol() { printf '{"key":"%s","element":"%s","property":"%s","value":"%s"}' "$1" "$2" "$3" "$4"; }
fail() {
    local joined="" v
    for v in "$@"; do joined="$joined${joined:+,}$v"; done
    printf '{"status":"fail","reason":"%s off-token value(s)","details":{"violations":[%s]}}' "$#" "$joined"
}
many_viols() {
    local i out=""
    for i in $(seq 1 "$1"); do out="$out${out:+,}$(viol "el$i|prop|v" "div.el$i" prop "v$i")"; done
    printf '%s' "$out"
}

entry() {
    printf '{"name":"%s","trigger":"load","windowMs":800,"frameTimes":[0,800],"frames":["default.light.sm.motion-%s.f0.png","default.light.sm.motion-%s.f1.png"],"contactSheet":"default.light.sm.motion-%s.sheet.png","deterministic":true,"checks":{"tokens":%s,"reduced-motion":%s,"layout-shift":%s,"load-budget":%s}}' \
        "$1" "$1" "$1" "$1" "$2" "$3" "$4" "$5"
}

manifest_of() {
    local joined="" e
    for e in "$@"; do joined="$joined${joined:+,}$e"; done
    printf '{"slug":"demo","baseUrl":"http://x","generatedAt":"2026-12-01T10:00:00.000Z","shots":[{"state":"default","theme":"light","bp":"sm","path":"default.light.sm.png","status":"ok","overflowX":0,"motion":[%s]}],"axe":null,"overflow":0}' "$joined"
}
