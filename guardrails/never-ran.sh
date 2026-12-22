#!/bin/bash
# never-ran.sh: which GitHub checks on a commit passed, which failed, and which never ran? (U60)
#
#   never-ran.sh [--rerun] <owner/repo> <commit>
#
# GitHub cancels a job it finds no machine for (on macOS that can take 15 minutes), and shows it
# like any other red check. It isn't a failure, because nothing was tested, and it isn't a pass.
# Such a job ended with no machine and no steps. A job that is skipped on purpose isn't counted.
#
# Prints one line per check that failed or never ran, then one line of counts.
# --rerun asks GitHub to run the ones that never ran again, one job at a time per workflow run,
# since GitHub refuses a second while the first is going. The rest wait for the next night.
# In a workflow, the run it is called from is left out of the count.
#
# Exit 0: everything passed, or is still running. Exit 1: something failed. Exit 3: nothing failed,
# but something never ran. With --rerun, exit 3 becomes 0 once GitHub took at least one of them.
# Exit 2: usage, or GitHub gave no answer.
# Needs gh and jq. Reads only, apart from --rerun.

usage() {
    printf '%s\n' "$1" "Accepts: never-ran.sh [--rerun] <owner/repo> <commit>, with gh signed in." >&2
    exit 2
}
rerun=0
if [ "$1" = --rerun ]; then rerun=1; shift; fi
[ $# -eq 2 ] || usage "never-ran: give a repo and a commit"
[[ "$1" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] || usage "never-ran: \"$1\" is not owner/repo"
[[ "$2" =~ ^[0-9a-f]{40}$ ]] || usage "never-ran: \"$2\" is not a full commit id"
repo=$1 sha=$2

runs=$(gh api "repos/$repo/actions/runs?head_sha=$sha&per_page=100" 2>/dev/null) \
    || usage "never-ran: GitHub did not list the runs of $sha"
# The newest run of each workflow and event is the one that counts. An older one was replaced.
ids=$(jq -r --arg own "${GITHUB_RUN_ID:-}" '
    [.workflow_runs[] | select((.id | tostring) != $own)]
    | group_by([.workflow_id, .event])[] | max_by(.id).id' <<<"$runs") \
    || usage "never-ran: GitHub's list of runs could not be read"

passed=0 failed=0 never=0 going=0 asked=0
for id in $ids; do
    jobs=$(gh api "repos/$repo/actions/runs/$id/jobs?per_page=100" 2>/dev/null) \
        || usage "never-ran: GitHub did not list the jobs of run $id"
    rows=$(jq -r '.jobs[] | [
        (if .status != "completed" then "going"
         elif .conclusion == "success" or .conclusion == "neutral" then "passed"
         elif .conclusion == "skipped" then "skipped"
         elif (.runner_id // 0) == 0 and ((.steps // []) | length) == 0 then "never"
         else "failed" end), .id, .name] | @tsv' <<<"$jobs") \
        || usage "never-ran: GitHub's list of jobs could not be read"
    took=0
    while IFS=$'\t' read -r state job name; do
        case "$state" in
            passed) passed=$((passed + 1)) ;;
            going) going=$((going + 1)) ;;
            failed) failed=$((failed + 1)); echo "failed: $name" ;;
            never)
                never=$((never + 1))
                note="GitHub had no machine for it"
                if [ "$rerun" -eq 1 ]; then
                    if [ "$took" -eq 0 ] && gh api -X POST "repos/$repo/actions/jobs/$job/rerun" >/dev/null 2>&1 </dev/null; then
                        took=1 asked=$((asked + 1)) note="$note, asked for it again"
                    else
                        note="$note, not asked again yet"
                    fi
                fi
                echo "never ran: $name ($note)" ;;
        esac
    done <<<"$rows"
done
echo "checks: $passed passed, $failed failed, $never never ran, $going still running"

[ "$failed" -eq 0 ] || exit 1
[ "$never" -eq 0 ] || [ "$asked" -gt 0 ] || exit 3
exit 0
