#!/bin/bash
# guardrails/direction-check.sh <file>
#
# Checks the shape of a host project's docs/direction.md before Rand calls it final (N7).
# The shape, from templates/direction.md:
#   - a "# Direction: <project>" title, then ## Mood, ## Palette, ## Type, ## Light and motion,
#     ## Motifs, ## Never, in that order;
#   - Mood is one line holding exactly one sentence;
#   - every Palette line is "- #RRGGBB <name> | only on: <places>", so every color has a place;
#   - Type has at least one line, each "- <face> | job: <what it sets> | limits: <limits>"
#     (motion-lab finding 3: type had no home and spent a motif and two Never lines);
#   - Light and motion has at least one line;
#   - Motifs holds exactly three "- " lines, Never exactly five "- Never: " lines of three words or more;
#   - no template comment or <placeholder> is left.
# Whether a line would sit on a generic moodboard, or reads two ways, is Rand's two passes, not this.
# Prints "direction: ok", or one "direction: <problem>" line each and exits 1.
# Tests: bash agents/tests/check.sh (the direction-check cases).

f=${1:-}
if [ -z "$f" ] || [ ! -r "$f" ]; then
    echo "direction: cannot read '$f'. Usage: direction-check.sh docs/direction.md"
    exit 1
fi
out=$(awk '
function bad(m) { print "direction: " m; nbad++ }
function words(s,   a) { return split(s, a, /[ \t]+/) }
BEGIN { want = "Mood|Palette|Type|Light and motion|Motifs|Never"; nh = 0; nbad = 0 }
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
  } else if (sec == "Motifs") {
    if (line !~ /^- [^ ]/) bad("line " NR ": a motif is one \"- \" line: \"" line "\".")
  } else if (sec == "Never") {
    rest = line; sub(/^- Never: /, "", rest)
    if (line !~ /^- Never: / || words(rest) < 3) bad("line " NR ": \"" line "\" must be \"- Never: <three words or more>\".")
  }
}
END {
  if (title != 1) bad("the file needs exactly one \"# Direction: <project>\" title.")
  if (heads != want) { bad("the sections are \"" heads "\"; they must be ## Mood, ## Palette, ## Type, ## Light and motion, ## Motifs, ## Never, in that order."); exit 1 }
  if (n["Mood"] != 1) bad("## Mood has " n["Mood"] + 0 " lines; it holds one sentence on one line.")
  else {
    m = mood; ends = gsub(/[.!?]+([ \t]|$)/, "&", m)
    if (ends != 1 || mood !~ /[.!?][ \t]*$/) bad("## Mood holds " ends " sentences; it is exactly one: \"" mood "\".")
  }
  if (n["Palette"] < 1) bad("## Palette has no colors.")
  if (n["Type"] < 1) bad("## Type has no faces.")
  if (n["Light and motion"] < 1) bad("## Light and motion is empty.")
  if (n["Motifs"] != 3) bad("## Motifs has " n["Motifs"] + 0 " lines; it holds exactly three.")
  if (n["Never"] != 5) bad("## Never has " n["Never"] + 0 " lines; it holds exactly five.")
  exit nbad > 0
}' "$f")
code=$?
if [ "$code" -eq 0 ]; then echo "direction: ok"; else printf '%s\n' "$out"; fi
exit "$code"
