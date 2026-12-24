#!/bin/bash
# pr-files.sh: do the files this PR changes need something its description doesn't say? (U70)
#
#   pr-files.sh <file with the PR body> [<base>]     run from the host repo's root
#
# Three rules the owner set, read off the files themselves, so it doesn't matter how an edit was made.
# The lane guard only sees Claude's Write and Edit tools, and a script went around it (Canon PR 104).
#
# 1. A locked file changed: every rule it falls under has a line in the body with the owner's yes.
#      Locked files: <rule, rule> | "<the owner's words>" | <yyyy-mm-dd hh:mm>
#    The rules are the "protected" list of .claude/lane-rules.json as the base has it, so a PR can't
#    drop a rule and edit what it covered, plus Atelier's four defaults, plus what does the
#    checking: that file, .github/atelier/ and the paperwork workflow.
#    A host with no such file has no locks here.
# 2. A new folder under docs/sketches/ names the real components it is drawn from, or says that
#    everything in it is new (P47), and walks the house: ## Life and ## Jobs (U72). Both come from
#    sketch-check.py --new. Older sketches are left alone.
#
# 3. "Nothing built:" (U69) holds only when the PR changes no code. Stories and docs/ don't count.
#
# <base> can be left out on a merge commit, where it is HEAD^1: GitHub checks out a PR merged into
# its base. Anywhere else name the base branch, and the comparison starts where the two split.
# Exit 0: "files: ok". Exit 1: one line per problem. Exit 2: it can't tell, which is never an ok.
# Reads only. The host CI kit copies it beside lane-lib.sh and sketch-check.py (templates/ci/install.py).
#
# What it cannot see: a PR that edits the paperwork workflow to skip this check, whether the owner really said the quoted words, and whether a component a
# sketch names was used or redrawn by hand.

stop() { printf '%s\n' "pr-files: $1" "Accepts: $2" >&2; exit 2; }
here=$(cd "$(dirname "$0")" && pwd)
f=${1:-}; base=${2:-}
[ -n "$f" ] && [ -r "$f" ] || stop "no file with the PR body at '$f'." "pr-files.sh <a file that holds the PR body> [<base>]."
# shellcheck source=lane-lib.sh
. "$here/lane-lib.sh" 2>/dev/null || stop "lane-lib.sh is not beside this script." "the same command once it is back. In a host repo, re-run the CI kit's installer with --keep-checks."
command -v jq >/dev/null 2>&1 || stop "needs jq." "the same command once jq is installed."
if [ -z "$base" ]; then
    git rev-parse -q --verify 'HEAD^2^{commit}' >/dev/null 2>&1 || stop "HEAD is not a merge commit here, so it can't tell where this PR starts." "a checkout of the merged PR with its base in it (fetch-depth: 2 on GitHub), or the base branch as the second word, such as origin/main."
    base='HEAD^1'
else
    git rev-parse -q --verify "$base^{commit}" >/dev/null 2>&1 || stop "can't find the base '$base'." "a branch or commit that is in this checkout, such as origin/main."
    base=$(git merge-base "$base" HEAD 2>/dev/null) || stop "can't find where this branch split from the base." "a checkout with the history back to that point (git fetch --unshallow)."
fi
changed=$(git -c core.quotePath=false diff --no-renames --name-only "$base" HEAD 2>/dev/null) || stop "git couldn't compare HEAD with '$base'." "the same command once 'git diff $base HEAD' works here."
# Git still quotes a name that holds a quote, a backslash, a tab or a line break, and no rule would match it.
odd=$(printf '%s\n' "$changed" | grep '^"' | head -n 1)
[ -z "$odd" ] || stop "a changed file has a name it can't read: $odd" "file names with no quote, backslash, tab or line break in them."

# What a reader of the PR sees: a line inside an HTML comment says nothing to anybody.
body=$(python3 -I -B -c 'import re, sys; sys.stdout.buffer.write(re.sub(rb"<!--.*?(-->|\Z)", b"", sys.stdin.buffer.read().replace(b"\r", b""), flags=re.S))' <"$f") \
    || stop "couldn't read the PR body." "the same command once python3 runs here."
missing=""
add() { missing="$missing- $1
"; }

RULES=.claude/lane-rules.json
if git cat-file -e "$base:$RULES" 2>/dev/null; then
    rules=$(git show "$base:$RULES" | jq -er 'if (.protected | type) == "array" and all(.protected[]; type == "string") then .protected | join("\n") else error end' 2>/dev/null) \
        || stop "$RULES on the base can't be read." "a base whose $RULES is {\"protected\": [\"path/\", ...]}."
    rules="$RULES
.github/atelier/
.github/workflows/paperwork.yml
$LANE_DEFAULT_RULES
$rules"
    yes_re='^(- )?Locked files: [^|]*[^|[:space:]] [|] ["“][^<>]*[^<>[:space:]"”][^<>]*["”] [|] [0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2}[[:space:]]*$'
    said=$(printf '%s\n' "$body" | grep -E "$yes_re" | sed -E 's/^(- )?Locked files: //; s/ [|] .*//' | awk '{ print; gsub(/,/, "\n"); print }' | sed 's/^[[:space:]`]*//; s/[[:space:]`]*$//')
    while IFS= read -r rule; do
        [ -n "$rule" ] || continue
        hit=""; n=0
        while IFS= read -r file; do
            [ -n "$file" ] && lane_rule_matches "$file" "$rule" && { n=$((n + 1)); hit=${hit:-$file}; }
        done <<<"$changed"
        [ "$n" -gt 0 ] || continue
        grep -Fqx -- "$rule" <<<"$said" || add "locked: this PR changes $hit$([ "$n" -eq 1 ] || printf ' and %s more' "$((n - 1))") under '$rule', and nothing quotes the owner's yes. Add: Locked files: $rule | \"<the owner's words>\" | <yyyy-mm-dd hh:mm>"
    done < <(printf '%s\n' "$rules" | awk '!seen[$0]++')
fi

while IFS= read -r folder; do
    [ -n "$folder" ] || continue
    git cat-file -e "$base:$folder" 2>/dev/null && continue
    git cat-file -e "HEAD:$folder" 2>/dev/null || continue
    out=$(python3 -I -B "$here/sketch-check.py" --new "$folder" 2>&1); code=$?
    [ "$code" -eq 0 ] && continue
    { [ "$code" -eq 1 ] && grep -q '^sketch: ' <<<"$out"; } || stop "sketch-check.py couldn't run: $out" "the same command once sketch-check.py is beside this script and python3 is installed."
    while IFS= read -r line; do
        case "$line" in "sketch: "*) add "sketch: $folder: ${line#sketch: }" ;; esac
    done <<<"$out"
done < <(printf '%s\n' "$changed" | sed -nE 's#^(docs/sketches/[^/]+)/.*#\1#p' | sort -u)

code_files=$(printf '%s\n' "$changed" | grep -Ev '^docs/|[.](stories|story)[.][a-z]+$' | grep -E '[.](ts|tsx|js|jsx|mjs|cjs|vue|svelte|css|scss|py|sh|rb|go|rs|sql)$' | head -n 1)
if [ -n "$code_files" ] && grep -q '^Nothing built:' <<<"$body"; then
    add "steps: the description says 'Nothing built:', and this PR changes $code_files. Run the gap test and the Critic, or quote the owner: Skipped on the owner's word: \"<their words>\""
fi

[ -z "$missing" ] || { printf '%s\n' "The files this PR changes need more than its description says:" "${missing%$'\n'}" \
    "Accepts: for a locked file, a line 'Locked files: <rule, rule> | \"<the owner's words>\" | <yyyy-mm-dd hh:mm>' in the PR body that names each rule. For a new sketch, a '- Real components:' line and one '- <name> | from: <path or link> | states: <..>' line for each under '## Existing UI', or 'none, everything is new' in both, and '## Life' and '## Jobs' from templates/sketch.md (the walk, U72). For 'Nothing built:', a PR with no code in it. Edit the PR description, or push the sketch's record, and the check runs again."; exit 1; }
echo "files: ok"
