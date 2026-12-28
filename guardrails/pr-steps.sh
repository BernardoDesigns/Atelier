#!/bin/bash
# pr-steps.sh: does this PR say that the gap test and the Critic ran? (U98)
#
#   pr-steps.sh <file with the PR body>
#
# For a host with a PR check of its own. Such a host leaves Atelier's paperwork check out, and nothing
# asked it: 12 portfolio PRs merged between 285 and 305 with no word on either step, then four more.
# So this reads only the lines about the steps, with the reader pr-paperwork.sh uses, and leaves the
# rest of the description to the host. The lane is read from the host's own words ("Lane: site and
# cms, logic"). A quick fix is asked for nothing.
# The CI kit brings it with --tests-only (templates/ci/install.py), and pr-steps.yml runs it.
# Exit 0: "steps: ok". Exit 1: one line per thing missing. Exit 2: no such file. Reads only.
#
# What it cannot see: whether a step it names really ran, whether the lane is the right one, and a
# quick fix in a locked folder (pr-files.sh asks there, in a host with the whole kit).
# Tests: bash guardrails/tests/pr-steps.sh.

ACCEPTS="Accepts: a line 'Lane:' that names a quick fix, logic, sketch first, or sketch first, heavy. In every lane but a quick fix: 'Steps run: <steps>' and 'Steps not run: <steps>. Why: <three words or more>' that name each of the lane's steps once between them, with the gap test and the Critic run unless a line 'Nothing built: <three words or more>' or 'Skipped on the owner's word: \"<their words>\"' says otherwise, 'Gap test: <n> gaps, <n> answered', 'Last fix: read by a fresh Critic, <what it said>' or 'Last fix: none, <three words or more>', 'Critic read up to: <commit>' (read-up-to.py reads that one), and 'Assumptions: <n> logged' with one line '- A1: <the choice>' each. Edit the PR description and the check runs again."
f=${1:-}
[ -n "$f" ] && [ -r "$f" ] || { printf '%s\n' "pr-steps: no file with the PR body at '$f'." "Accepts: pr-steps.sh <a file that holds the PR body>." >&2; exit 2; }
# shellcheck source=paperwork-lib.sh
. "$(dirname "$0")/paperwork-lib.sh" || { printf '%s\n' "pr-steps: paperwork-lib.sh is not beside this script." "Accepts: the same command once paperwork-lib.sh is back. In a host repo, re-run the CI kit's installer with --tests-only." >&2; exit 2; }
# What a reader of the PR sees: a line inside an HTML comment says nothing to anybody.
body=$(python3 -I -B -c 'import re, sys; sys.stdout.buffer.write(re.sub(rb"<!--.*?(-->|\Z)", b"", sys.stdin.buffer.read().replace(b"\r", b""), flags=re.S))' <"$f") \
    || { printf '%s\n' "pr-steps: couldn't read the PR body." "Accepts: the same command once python3 runs here." >&2; exit 2; }
lane=$(dod_loose_lane "$body")
if [ -z "$lane" ]; then missing="- lane: no 'Lane:' line that names a quick fix, logic or sketch first, so nothing says which steps this PR owes"
else missing=$(dod_bad_steps "$lane" "$body"); fi
[ -z "$missing" ] || { printf '%s\n' "This PR doesn't say which of its steps ran:" "$missing" "$ACCEPTS"; exit 1; }
dod_warn_test_proof "$lane" "$body" # a warning, never a refusal (U97)
echo "steps: ok"
