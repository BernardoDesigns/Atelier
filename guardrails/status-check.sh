#!/bin/bash
# guardrails/status-check.sh <file>
#
# Checks a host project's docs/atelier-status.md before /wrap commits it (docs/PLAN.md, P1).
# The file holds only what GitHub can't tell you, so it rejects:
#   - a commit hash: a run of 7 or more hex characters with at least one digit and at least one
#     a-f letter (so "defaced" and the date 2026-12-06 pass);
#   - a PR state or a branch head: "#12 merged", "#12 is open", "open PR", "PR #12 is", "head is",
#     "branch head" (the bare word "merged" passes: "merged the two tickets" is a decision);
#   - more than 40 lines, the ones under ## Owed not counted, since each debt gets its own line;
#   - an ## Owed line that doesn't end "Owner: <who>, <lane> lane.", or one addressed to another
#     lane than this file's (its title says which: "# Atelier status, cms lane");
#   - sections other than ## Next, ## Owed, ## Decisions, ## Splits, in that order;
#   - a ## Next that is not exactly one line;
#   - an ## Owed line that hands a lesson to the Atelier project ("goes to the Atelier project",
#     "carry it to Atelier"): the audit carries kept findings now (U53).
# Prints "status: ok", or one "status: <problem>" line each and exits 1.
# Tests: bash agents/tests/check.sh (the status-check cases).

f=${1:-}
if [ -z "$f" ] || [ ! -r "$f" ]; then
    echo "status: cannot read '$f'. Usage: status-check.sh docs/atelier-status.md"
    echo "Accepts: the path of a status file that is there, such as docs/atelier-status.md."
    exit 1
fi
out=$(awk '
function bad(m) { print "status: " m; nbad++ }
BEGIN { want = "Next|Owed|Decisions|Splits"; nh = 0; nbad = 0 }
{
  sub(/\r$/, ""); line = $0; low = tolower(line)
  if (line ~ /^## / || sec != "Owed") kept++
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
  if (sec == "Owed" && (low ~ /atelier (project|repo)/ || low ~ /(go|goes|carry|take|send|bring|move|port)[a-z]* (it |them |this |these |the [a-z]+ )?(in)?to (the )?atelier([^a-z-]|$)/))
    bad("line " NR ": \"" line "\" hands a lesson to the Atelier project. Drop it: the next audit carries every finding marked Kept by the owner into Atelier (U53).")
}
END {
  if (kept > 40) bad("the file has " kept " lines outside ## Owed; keep it to 40 or fewer.")
  if (heads != want) bad("the sections are \"" heads "\"; they must be ## Next, ## Owed, ## Decisions, ## Splits, in that order.")
  else if (nextn != 1) bad("## Next has " nextn + 0 " lines; it holds exactly one: the next ticket or step, and who moves.")
  exit nbad > 0
}' "$f")
code=$?
# shellcheck source=dod-check.sh
. "$(dirname "$0")/dod-check.sh" || exit 1
own=$(tr -d '\r' < "$f" | sed -n 's/^# Atelier status, \([a-z0-9-]*\) lane[[:space:]]*$/\1/p' | head -n 1)
while IFS="$(printf '\037')" read -r lane line; do
    case "$lane" in
        ""|this) continue ;;
        BAD) say="doesn't say who owes it. End it with: Owner: <who>, this lane." ;;
        "$own") continue ;;
        *) say="is addressed to the $lane lane. Move it to that lane's file, docs/atelier-status-$lane.md." ;;
    esac
    code=1
    out="$out${out:+
}status: the Owed line \"$line\" $say"
done < <(dod_owed_rows "$(cat "$f")")
if [ "$code" -eq 0 ]; then
    echo "status: ok"
else
    printf '%s\n' "$out"
    echo "Accepts: ## Next (one line), ## Owed, ## Decisions and ## Splits in that order, 40 lines or fewer outside ## Owed, no commit hash, no PR state or branch head, no Owed line that hands a lesson to the Atelier project, and every Owed line ending 'Owner: <who>, <lane> lane.' for this file's own lane."
fi
exit "$code"
