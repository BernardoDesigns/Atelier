#!/bin/bash
# The one reader for a SPEC's gate exceptions (motion-lab findings 21, 22 and 24). The stop hook and the
# PR gate (dod-check.sh), the critique check (agents/tests/check.sh) and the render harness
# (render/cli.mjs) all call this file, so an exception the owner accepted means the same thing in
# every one of them.
#
#   spec-exceptions.sh <SPEC>            one line per exception: G<n><TAB><reason>
#   spec-exceptions.sh <SPEC> --motion   one line per motion check an exception on G11 names:
#                                        <check><TAB><reason>
#
# An exception is a line under "## Definition of done" in this shape, with a reason of three words
# or more: - G11 Motion | exception: <reason>. It is the shape the SPEC gate accepts
# (skills/spec/tests/spec_gate.py, gate_exceptions), and a test holds the two to the same answers.
# A G11 exception covers only the motion check its reason names, as the harness spells it, with a
# hyphen or a space: tokens, reduced-motion, layout-shift, load-budget. One that names none covers
# none. A SPEC that is missing or can't be read gives no lines. Always exits 0.
spec=${1:?usage: spec-exceptions.sh <SPEC> [--motion]}
[ -f "$spec" ] && [ -r "$spec" ] || exit 0
awk -v mode="${2-}" '
  BEGIN { nck = split("tokens|reduced-motion|layout-shift|load-budget", CK, "|") }
  {
    line = $0; sub(/\r$/, "", line); out = ""
    # HTML comments are not SPEC text, on one line or across several.
    while (1) {
      if (inc) { e = index(line, "-->"); if (!e) { line = ""; break } line = substr(line, e + 3); inc = 0 }
      s = index(line, "<!--"); if (!s) { out = out line; break }
      out = out substr(line, 1, s - 1); line = substr(line, s + 4); inc = 1
    }
    line = out
  }
  line ~ /^## / { h = substr(line, 4); sub(/[ \t]+$/, "", h); indod = (h == "Definition of done"); next }
  !indod { next }
  {
    gsub(/^[ \t]+|[ \t]+$/, "", line)
    if (line !~ /^- G[0-9]/) next
    n = substr(line, 4); sub(/[^0-9].*$/, "", n); rest = substr(line, 4 + length(n))
    if (rest ~ /^[A-Za-z0-9_]/ || rest !~ /^[^|]* \| exception: ?/ || n + 0 < 1 || n + 0 > 11) next
    reason = rest; sub(/^[^|]* \| exception: ?/, "", reason)
    words = 0; m = split(reason, W, /[ \t]+/)
    for (i = 1; i <= m; i++) if (W[i] ~ /[A-Za-z]/) words++
    if (words < 3) next
    if (mode == "") { print "G" (n + 0) "\t" reason; next }
    if (mode != "--motion" || n + 0 != 11) next
    low = tolower(reason)
    for (i = 1; i <= nck; i++) {
      spaced = CK[i]; gsub(/-/, " ", spaced)
      if (index(low, CK[i]) || index(low, spaced)) print CK[i] "\t" reason
    }
  }
' "$spec"
exit 0
