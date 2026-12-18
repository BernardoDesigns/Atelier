#!/bin/bash
# guardrails/direction-check.sh <file>
#
# Checks the shape of a host project's docs/direction.md before Rand calls it final (N7).
# The shape, from templates/direction.md:
#   - a "# Direction: <project>" title, then ## Mood, ## Palette, ## Type, ## Light and motion,
#     ## Motifs, ## Never, ## References, in that order;
#   - Mood is one line holding exactly one sentence;
#   - every Palette line is "- #RRGGBB <name> | only on: <places>", so every color has a place;
#   - Type has at least one line, each "- <face> | job: <what it sets> | limits: <limits>"
#     (motion-lab finding 3: type had no home and spent a motif and two Never lines);
#   - Light and motion has at least one line, and exactly one
#     "- Motion stack: <stack> | checked: <..> | partly checked: <..> | filmed only: <..>" line (U23).
#     A library sits in the tier the motion audit gives it: GSAP, Lenis and other requestAnimationFrame
#     libraries under filmed only, framer-motion under partly checked. A stack with GSAP also needs a
#     "- GSAP skills: ... vetted and pinned before install, Builder only." line;
#   - Motifs holds exactly three "- " lines, Never exactly five "- Never: " lines of three words or more;
#   - References has at least one reference, each
#     "- https://<link> | by: <designer> | take: <..> | not: <..> | seen: still" or "| seen: live" (U25,
#     motion-lab finding 7: a still vouches for look only), and at most one plain note line, one that
#     does not start with "- ";
#   - no template comment or <placeholder> is left.
# Whether a line would sit on a generic moodboard, or reads two ways, is Rand's two passes, not this.
# Prints "direction: ok", or one "direction: <problem>" line each and exits 1.
# Tests: bash agents/tests/check.sh (the direction-check cases).

f=${1:-}
if [ -z "$f" ] || [ ! -r "$f" ]; then
    echo "direction: cannot read '$f'. Usage: direction-check.sh docs/direction.md"
    echo "Accepts: the path of a direction file that is there, such as docs/direction.md."
    exit 1
fi
out=$(awk '
function bad(m) { print "direction: " m; nbad++ }
function words(s,   a) { return split(s, a, /[ \t]+/) }
# The Motion stack line: four fields, and no library in a better tier than the audit gives it.
function stackline(line,   f, full, part, film, raf) {
  raf = "gsap|greensock|lenis|requestanimationframe"
  if (split(line, f, / \| /) != 4 || f[1] !~ /^- Motion stack: [^ ]/ || f[2] !~ /^checked: [^ ]/ || f[3] !~ /^partly checked: [^ ]/ || f[4] !~ /^filmed only: [^ ]/) {
    bad("line " NR ": \"" line "\" is not a motion stack with what the audit checks: \"- Motion stack: <stack> | checked: <what, or none> | partly checked: <what, or none> | filmed only: <what, or none>\".")
    return
  }
  full = tolower(f[2]); part = tolower(f[3]); film = tolower(f[4])
  if (full ~ raf || part ~ raf) bad("line " NR ": GSAP, Lenis and other requestAnimationFrame libraries are filmed only, never checked: name them under \"filmed only:\" alone.")
  else if (tolower(f[1]) ~ raf && film !~ raf) bad("line " NR ": the stack names a requestAnimationFrame library (GSAP, Lenis): name it under \"filmed only:\".")
  if (full ~ /framer/) bad("line " NR ": framer-motion is partly checked (opacity and filter yes, script-driven transforms no): name it under \"partly checked:\", not \"checked:\".")
  else if (tolower(f[1]) ~ /framer/ && part !~ /framer/) bad("line " NR ": the stack names framer-motion: name it under \"partly checked:\".")
  if (tolower(line) ~ /gsap|greensock/) gsap = 1
}
BEGIN { want = "Mood|Palette|Type|Light and motion|Motifs|Never|References"; nh = 0; nbad = 0 }
{
  sub(/\r$/, ""); line = $0
  if (line ~ /<!--/) bad("line " NR ": the template comment is still there; delete it.")
  if (line ~ /<[a-z][^>]*>/) bad("line " NR ": \"" line "\" still has a template placeholder.")
  if (line ~ /^# /) { if (line !~ /^# Direction: [^ ]/) bad("line " NR ": the title must be \"# Direction: <project>\"."); title++; next }
  if (line ~ /^## /) {
    h = line; sub(/^## /, "", h); sub(/[ \t]+$/, "", h)
    heads = heads (nh++ ? "|" : "") h; sec = h; next
  }
  if (line ~ /^[ \t]*$/ || sec == "") next
  n[sec]++
  if (sec == "Mood") {
    mood = line
  } else if (sec == "Palette") {
    if (line !~ /^- #[0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f] [^|]*[^| ] \| only on: [^ ]/)
      bad("line " NR ": \"" line "\" is not a color with its place: \"- #RRGGBB <name> | only on: <places>\".")
  } else if (sec == "Type") {
    if (line !~ /^- [^ |][^|]*[^| ] \| job: [^ |][^|]*[^| ] \| limits: [^ |]/)
      bad("line " NR ": \"" line "\" is not a face with its job and limits: \"- <face> | job: <what it sets> | limits: <limits>\".")
  } else if (sec == "Light and motion") {
    if (line ~ /^- Motion stack:/) { nstack++; stackline(line) }
    else if (line ~ /^- GSAP skills: .*vetted and pinned before install.*Builder only/) skills = 1
  } else if (sec == "References") {
    if (line !~ /^- /) { if (++nnote > 1) bad("line " NR ": ## References holds at most one plain note line; this is the second: \"" line "\".") }
    else if (line !~ /^- https?:\/\/[^ |]+ \| by: [^ |][^|]*[^| ] \| take: [^ |][^|]*[^| ] \| not: [^ |][^|]*[^| ] \| seen: (still|live)[ \t]*$/)
      bad("line " NR ": \"" line "\" is not a cited reference: \"- https://<link> | by: <designer> | take: <its signature> | not: <what we leave> | seen: <still or live>\".")
  } else if (sec == "Motifs") {
    if (line !~ /^- [^ ]/) bad("line " NR ": a motif is one \"- \" line: \"" line "\".")
  } else if (sec == "Never") {
    rest = line; sub(/^- Never: /, "", rest)
    if (line !~ /^- Never: / || words(rest) < 3) bad("line " NR ": \"" line "\" must be \"- Never: <three words or more>\".")
  }
}
END {
  if (title != 1) bad("the file needs exactly one \"# Direction: <project>\" title.")
  if (heads != want) { bad("the sections are \"" heads "\"; they must be ## Mood, ## Palette, ## Type, ## Light and motion, ## Motifs, ## Never, ## References, in that order."); exit 1 }
  if (n["Mood"] != 1) bad("## Mood has " n["Mood"] + 0 " lines; it holds one sentence on one line.")
  else {
    m = mood; ends = gsub(/[.!?]+([ \t]|$)/, "&", m)
    if (ends != 1 || mood !~ /[.!?][ \t]*$/) bad("## Mood holds " ends " sentences; it is exactly one: \"" mood "\".")
  }
  if (n["Palette"] < 1) bad("## Palette has no colors.")
  if (n["Type"] < 1) bad("## Type has no faces.")
  if (n["Light and motion"] < 1) bad("## Light and motion is empty.")
  if (nstack != 1) bad("## Light and motion has " nstack + 0 " \"- Motion stack:\" lines; it holds exactly one: \"- Motion stack: <stack> | checked: <what, or none> | partly checked: <what, or none> | filmed only: <what, or none>\".")
  if (gsap && !skills) bad("the motion stack names GSAP: ## Light and motion needs \"- GSAP skills: GreenSock\047s official skills are vetted and pinned before install, Builder only.\"")
  if (n["References"] - nnote < 1) bad("## References has no reference; it holds at least one from a live gallery.")
  if (n["Motifs"] != 3) bad("## Motifs has " n["Motifs"] + 0 " lines; it holds exactly three.")
  if (n["Never"] != 5) bad("## Never has " n["Never"] + 0 " lines; it holds exactly five.")
  exit nbad > 0
}' "$f")
code=$?
if [ "$code" -eq 0 ]; then
    echo "direction: ok"
else
    printf '%s\n' "$out"
    echo "Accepts: the shape of templates/direction.md with nothing left as a placeholder: a '# Direction:' title, then ## Mood (one sentence), ## Palette, ## Type, ## Light and motion (with one 'Motion stack:' line), ## Motifs (three lines), ## Never (five lines) and ## References (one or more, each with by, take, not and seen)."
fi
exit "$code"
