#!/bin/bash
# pr-paperwork.sh: does this PR body carry its paperwork?
#
#   pr-paperwork.sh <file with the PR body>
#
# Four things, going by the body's words alone: a Lane: line, which of that lane's steps ran and
# which did not (U66, a quick fix needs neither line), with the gap test and the Critic owed by every build (U69), a "## Owed" section where every
# line names its owner (or the one line "none"), and a "## Floor" section with its six lines
# filled. The reading is paperwork-lib.sh, the same one the PR gate uses on the machine that
# built the PR. This script is for the place the gate can't reach: the host repo's CI, on every
# PR, whoever opened it and from wherever. The host CI kit copies this file and paperwork-lib.sh
# into the host (templates/ci/install.py), and the "paperwork" job of checks.yml runs it.
# Exit 0: "paperwork: ok". Exit 1: one line per thing missing. Exit 2: no such file.
# Reads only.
#
# What it cannot see: whether a PR was built in a cloud container (U109: GitHub's machine can't tell, so
# pr-check.sh and the PR gate ask in the container itself), whether a step named on "Steps run:" really ran, whether the lane is the one the build was opened in, whether a command a
# floor line names was run, and whether an owed line addressed to another lane reached that
# lane's status file. The PR gate checks those.

ACCEPTS="Accepts: a PR body with a line 'Lane: <quick fix | logic | sketch first | sketch first, heavy>', in every lane but a quick fix a line 'Steps run: <steps>' and a line 'Steps not run: <steps>. Why: <three words or more>' that name each of the lane's steps once between them, with the gap test and the Critic run unless a line 'Nothing built: <three words or more>' or 'Skipped on the owner's word: \"<their words>\"' says otherwise, a line 'Gap test: <n> gaps, <n> answered' when it ran, a line 'Last fix: read by a fresh Critic, <what it said>' or 'Last fix: none, <three words or more>' and a line 'Critic read up to: <commit>' (read-up-to.py reads that one) when the Critic ran, in a cloud container's sketch first build a line 'Not checked in the cloud: <blind walk, motion check>', a line 'Assumptions: <n> logged' with one line '- A1: <the choice>' for each when the log ran (or 'Assumptions: <n> logged, listed in #<PR>'), a '## Owed' section where each line ends 'Owner: <who>, <this or the other lane's name> lane.' or that holds the one line 'none', and a '## Floor' section with six lines, '- Gate e2e:', '- Production build:', '- Throwaway content:', '- Sketch:', '- Carry:' and '- Could not test:', each saying what was done or 'none' and why in three words or more. Any line that starts 'Claude's call:' ends with Handed over: and the owner's words in quotes. Any line that starts 'Contract change:' reads '<Component> drops <prop> | \"<the owner's words>\" | <yyyy-mm-dd hh:mm>'. Edit the PR description and the check runs again."
f=${1:-}
[ -n "$f" ] && [ -r "$f" ] || { printf '%s\n' "pr-paperwork: no file with the PR body at '${f}'." "Accepts: pr-paperwork.sh <a file that holds the PR body>." >&2; exit 2; }
# shellcheck source=paperwork-lib.sh
. "$(dirname "$0")/paperwork-lib.sh" || { printf '%s\n' "pr-paperwork: paperwork-lib.sh is not beside this script." "Accepts: the same command once paperwork-lib.sh is back. In a host repo, re-run the CI kit's installer with --force." >&2; exit 2; }
dod_paperwork "$(cat "$f")"
[ -z "$PAPERWORK_MISSING" ] || { printf '%s\n' "This PR's description is missing its paperwork:" "$PAPERWORK_MISSING" "$ACCEPTS"; exit 1; }
dod_warn_test_proof "$(dod_loose_lane "$(cat "$f")")" "$(cat "$f")" # a warning, never a refusal (U97)
echo "paperwork: ok"
