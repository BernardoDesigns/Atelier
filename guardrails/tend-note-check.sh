#!/bin/bash
# guardrails/tend-note-check.sh <file>
#
# /tend runs this on .atelier/tend-note.md before posting it (commands/tend.md, step 4). The note
# goes up before the checks on the new head have run, so it says nothing about their state:
# passing, failing, missing, or a repo with no CI. That goes in the Report, after the read.
# It flags check-state phrases ("checks pass", "the check failed", "checks are green", "no CI",
# "CI is", "workflow passed", "pipeline is"), never the bare word "check": "double-check the
# copy" and "the size check" pass.
# Prints "tend note: ok", or "tend note: the note talks about checks before they were read" and
# the lines that do, and exits 1.
# Tests: bash agents/tests/check.sh (the tend-note cases).

f=${1:-}
if [ -z "$f" ] || [ ! -r "$f" ]; then
    echo "tend note: cannot read '$f'. Usage: tend-note-check.sh .atelier/tend-note.md"
    echo "Accepts: the path of a note that is there, such as .atelier/tend-note.md."
    exit 1
fi
hits=$(awk '
{
  sub(/\r$/, ""); low = " " tolower($0) " "
  if (low ~ /[^a-z-]checks? (pass|passes|passed|passing|fail|fails|failed|failing|green|red)[^a-z]/ \
      || low ~ /[^a-z](checks?|ci|build) (is|are|was|were|turned|went|stays?) (green|red|passing|failing)[^a-z]/ \
      || low ~ /[^a-z]no ci[^a-z]/ || low ~ /[^a-z]ci (is|was|are|passes|passed|fails|failed)[^a-z]/ \
      || low ~ /[^a-z]workflows? (pass|passes|passed|fail|fails|failed|is|are|was)[^a-z]/ \
      || low ~ /[^a-z]pipelines? (pass|passes|passed|fail|fails|failed|is|are|was)[^a-z]/)
    print "  line " NR ": " $0
}' "$f")
if [ -z "$hits" ]; then
    echo "tend note: ok"
    exit 0
fi
echo "tend note: the note talks about checks before they were read. Say what changed and what it answers, and put check state in the Report after step 5:"
printf '%s\n' "$hits"
echo "Accepts: a note that says what changed and which comment it answers, with no word on whether checks or CI pass, fail or exist. 'Double-check the copy' and 'the size check' are fine."
exit 1
