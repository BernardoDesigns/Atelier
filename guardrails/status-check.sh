#!/bin/bash
# guardrails/status-check.sh <file>
#
# Checks a host project's docs/atelier-status.md before /wrap commits it (docs/PLAN.md, P1).
# The file holds only what GitHub can't tell you, so it rejects:
#   - a commit hash: a run of 7 or more hex characters with at least one digit and at least one
#     a-f letter (so "defaced" and the date 2026-12-06 pass);
#   - a PR state or a branch head: "#12 merged", "#12 is open", "open PR", "PR #12 is", "head is",
#     "branch head" (the bare word "merged" passes: "merged the two tickets" is a decision);
#   - more than 40 lines;
#   - sections other than ## Next, ## Owed, ## Decisions, ## Splits, in that order;
#   - a ## Next that is not exactly one line.
# Prints "status: ok", or one "status: <problem>" line each and exits 1.
# Tests: bash agents/tests/check.sh (the status-check cases).

f=${1:-}
if [ -z "$f" ] || [ ! -r "$f" ]; then
    echo "status: cannot read '$f'. Usage: status-check.sh docs/atelier-status.md"
    exit 1
fi
out=$(awk '
function bad(m) { print "status: " m; nbad++ }
BEGIN { want = "Next|Owed|Decisions|Splits"; nh = 0; nbad = 0 }
{
  sub(/\r$/, ""); line = $0; low = tolower(line)
  s = line
  while (match(s, /[0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F]+/)) {
    t = substr(s, RSTART, RLENGTH)
    if (t ~ /[0-9]/ && t ~ /[a-fA-F]/) bad("line " NR ": \"" t "\" looks like a commit hash. Leave hashes out; read them from git when you need one.")
    s = substr(s, RSTART + RLENGTH)
  }
  if (low ~ /#[0-9]+ (is |was )?(merged|closed|open)/ || low ~ /(^|[^a-z])open pr([^a-z]|$)/ || low ~ /pr #?[0-9]+ is / \
      || low ~ /(^|[^a-z])head is([^a-z]|$)/ || low ~ /branch head/)
    bad("line " NR ": \"" line "\" states a PR or a branch head, which is stale once the PR merges. Read those from GitHub.")
  if (line ~ /^## /) {
    h = line; sub(/^## /, "", h); sub(/[ \t]+$/, "", h)
    heads = heads (nh++ ? "|" : "") h; sec = h; next
  }
  if (sec == "Next" && line !~ /^[ \t]*$/) nextn++
}
END {
  if (NR > 40) bad("the file has " NR " lines; keep it to 40 or fewer.")
  if (heads != want) bad("the sections are \"" heads "\"; they must be ## Next, ## Owed, ## Decisions, ## Splits, in that order.")
  else if (nextn != 1) bad("## Next has " nextn + 0 " lines; it holds exactly one: the next ticket or step, and who moves.")
  exit nbad > 0
}' "$f")
code=$?
if [ "$code" -eq 0 ]; then echo "status: ok"; else printf '%s\n' "$out"; fi
exit "$code"
