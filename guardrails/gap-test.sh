#!/bin/bash
# gap-test.sh: did the gap test's dry run leave the repo alone? (U65)
#
#   gap-test.sh before <SPEC>    run right before the dry run: notes how the repo's files stand
#   gap-test.sh after            run right after it, before the gaps go into the SPEC: compares
#
# The gap test is a fresh Builder that reads everything a build reads and writes no code, only its
# list of questions (agents/builder.md, "Gap test"). /build runs these two around it, each as the
# only command on the line, from the host repo's root. The note is .atelier/gap-test.json, and
# session-open.sh refuses the build while it says the dry run changed something or was never
# compared. It compares the files' content, new ones included, and the branch and commit. It can't
# see a change to a file git ignores.
# Exit 0: noted, or "gap test: no file changed". Exit 1: something changed. Exit 2: usage.
# Writes .atelier/gap-test.json, and nothing in the repo's index.

stop() { printf '%s\n' "gap-test: $2" "Accepts: $3" >&2; exit "$1"; }
command -v jq >/dev/null 2>&1 || stop 2 "needs jq" "the same command once jq is installed."
note=.atelier/gap-test.json
up=$(git rev-parse --show-cdup 2>/dev/null) && [ -z "$up" ] || stop 2 "not the root of a git repo: $PWD" "the same command from the host repo's root."

# files_now: one hash for every file as it is on disk, through a copy of the index
files_now() {
    local tmp tree
    tmp=$(mktemp -d) || return 1
    cp "$(git rev-parse --git-path index)" "$tmp/index" 2>/dev/null
    GIT_INDEX_FILE="$tmp/index" git add -A . >/dev/null 2>&1 \
        && GIT_INDEX_FILE="$tmp/index" git rm -r -q --cached --ignore-unmatch .atelier >/dev/null 2>&1 \
        && tree=$(GIT_INDEX_FILE="$tmp/index" git write-tree 2>/dev/null)
    rm -rf "$tmp"
    [ -n "$tree" ] && printf '%s\n' "$tree"
}
where_now() { printf '%s at %s\n' "$(git symbolic-ref --short -q HEAD || echo "no branch")" "$(git rev-parse --short -q --verify HEAD || echo "no commit")"; }
save() { mkdir -p .atelier && printf '%s\n' "$1" >"$note" || stop 2 "couldn't write $note" "the same command once .atelier/ can be written."; }

case "${1:-} $#" in
    "before 2")
        [ -f "$2" ] || stop 2 "no SPEC at $2" "before, then the path of a SPEC that is there."
        files=$(files_now) || stop 2 "git couldn't read the files here" "the same command once 'git status' works here."
        save "$(jq -n --arg spec "$2" --arg files "$files" --arg at "$(where_now)" '{spec: $spec, files: $files, at: $at, result: "not compared"}')"
        echo "gap test: noted how the files stand. Run the dry run, then gap-test.sh after" ;;
    "after 1")
        was=$(jq -r '.files // empty' "$note" 2>/dev/null)
        [ -n "$was" ] || stop 2 "nothing to compare with, because 'before' was not run" "gap-test.sh before <SPEC> first, then the dry run, then this."
        files=$(files_now) || stop 2 "git couldn't read the files here" "the same command once 'git status' works here."
        changed=$(git diff-tree -r --name-only "$was" "$files" 2>/dev/null | head -20)
        [ "$files" = "$was" ] || [ -n "$changed" ] || changed="files git can't list"
        at=$(jq -r .at "$note")
        [ "$at" = "$(where_now)" ] || changed="$changed${changed:+
}the branch or commit: it was $at and is $(where_now)"
        if [ -n "$changed" ]; then
            save "$(jq --arg c "$changed" '.result = "changed" | .changed = $c' "$note")"
            stop 1 "the dry run changed something, and it may only write its list:
$changed" "a dry run that leaves every file as it was. Show the user what changed, put it back on their word, then run before, the dry run and after again."
        fi
        save "$(jq '.result = "clean"' "$note")"
        echo "gap test: no file changed" ;;
    *) stop 2 "usage: gap-test.sh before <SPEC> | after" "one of those two forms, from the host repo's root." ;;
esac
