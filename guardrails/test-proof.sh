#!/bin/bash
# Can this test fail? (U97) One line of the finished code is broken on purpose, and the test that guards it has to
# notice. Run from the repo root, as the only command on the line. disciplines/test-proof.md says which tests and who.
#
#   test-proof.sh start <name> <test file> <command> [args...]   the test passes on the finished code
#   test-proof.sh broken <name> <file> <what was broken>         run it on the break, then put that file back
#   test-proof.sh show                                           the lines for the PR
#
# Records .atelier/test-proof/<name>.json. A second start under the same name begins again, so the last run counts.
# Exit 0 when the step was done, also when the test stayed green: that is a warning, never a stop. Exit 1 when it
# proves nothing (it says why), 2 for bad usage.
# What it cannot see: whether the break was a fair one, or whether the right tests were picked.

no() { printf '%s\n' "test proof: $1" "Accepts: $2" >&2; exit 1; }
stop() { printf '%s\n' "test proof: $1" "Accepts: $2" >&2; exit 2; }
usage() {
    sed -n 's/^#   test-proof.sh/usage: test-proof.sh/p' "$0" >&2
    echo "Accepts: one of the three forms above, with a name in lower case words and dashes." >&2
    exit 2
}
command -v jq >/dev/null 2>&1 || stop "needs jq" "the same command once jq is installed."
[ -d .atelier ] || stop "no .atelier/ in $PWD. Run it from the repo root of an open build." "the same command from a folder that has an .atelier/ directory."
. "$(dirname "$0")/tree-lib.sh" || exit 2
D=.atelier/test-proof

named() { [[ "$1" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]] || stop "a name is lower case words with dashes, not '$1'" "a name such as refuses-an-svg."; }
get() { jq -r "$2 // empty" "$D/$1.json" 2>/dev/null; }
# A break that keeps the code from loading turns every test red, so a red like that shows nothing.
LOADS='SyntaxError|Transform failed|Cannot find (module|package)|Module not found|Failed to (load|parse|resolve|compile)|ModuleNotFoundError|ImportError|IndentationError|error TS[0-9]+|Build failed|config\.webServer'

start() {
    local name=$1 test=$2 code tree; shift 2
    [ -f "$test" ] || no "there is no $test" "the path of the test file, from the repo root."
    "$@"; code=$?
    [ "$code" -eq 0 ] || no "that doesn't pass on the finished code (exit $code), so there is nothing to prove yet." "a command that runs this test and passes."
    tree=$(atelier_tree)
    [ -n "$tree" ] || no "couldn't note how the files stand, so a break could not be put back." "the same command in a git repo."
    mkdir -p "$D" || exit 2
    jq -n --arg test "$test" --arg tree "$tree" '{test: $test, command: $ARGS.positional, tree: $tree}' --args -- "$@" >"$D/$name.json" || exit 2
    echo "start: $name passes. Break one line it guards, in one file, then run: test-proof.sh broken $name <file> <what was broken>"
}

# Puts the one broken file back as it stood at the start, byte for byte, its mode included.
restore() { # <tree> <file>
    local idx; idx=$(mktemp) || return 1
    GIT_INDEX_FILE="$idx" git read-tree "$1" && GIT_INDEX_FILE="$idx" git checkout-index -f -- "$2"; local ok=$?
    rm -f "$idx"
    [ "$ok" -eq 0 ] && [ "$(atelier_tree)" = "$1" ]
}

broken() {
    local name=$1 file=$2 test tree now changed word code result log="$D/$1.log" cmd=(); shift 2
    [ -f "$D/$name.json" ] || no "$name was never started, so nothing shows the test passes. Put your break back by hand first." "a name that test-proof.sh start was run for."
    [ -z "$(get "$name" .result)" ] || no "$name already has its result." "test-proof.sh start $name again, then a new break."
    [ "$(wc -w <<<"$*")" -ge 3 ] || no "say what you broke, in three words or more." "the file, then three words or more on what no longer holds in it."
    test=$(get "$name" .test); tree=$(get "$name" .tree); now=$(atelier_tree)
    changed=$(git -c core.quotePath=false diff --name-only --no-renames --relative "$tree" "$now") || no "can't compare the files with the start." "test-proof.sh start $name again."
    [ -n "$changed" ] || no "nothing has changed since the start, so there is no break." "one line of the finished code changed, in $file."
    # Only the named file is ever put back, so anything else that changed is left alone and said.
    [ "$changed" = "$file" ] || no "these files changed since the start, and the break is one change in one file: $(paste -sd, - <<<"$changed"). Nothing was put back." "a change in $file and in no other file."
    [ "$file" != "$test" ] || no "the break is in the test itself. Put it back by hand: a test is never touched here." "a change in the code the test guards."
    git cat-file -e "$tree:./$file" 2>/dev/null || no "$file wasn't there at the start. Take it away by hand." "a change in a file that was there."

    # However this ends, the finished code comes back.
    trap 'restore "$tree" "$file" || echo "test proof: COULD NOT PUT $file BACK. Do it now: git show $tree:./$file" >&2' EXIT
    trap 'exit 1' INT TERM HUP
    while IFS= read -r -d '' word; do cmd+=("$word"); done < <(jq -j '.command[] + "\u0000"' "$D/$name.json")
    "${cmd[@]}" >"$log" 2>&1; code=$?
    trap - EXIT
    restore "$tree" "$file" || no "COULD NOT PUT $file BACK. Do it now: git show $tree:./$file" "$file as it stood at the start."
    if [ "$code" -eq 126 ] || [ "$code" -eq 127 ]; then no "the command didn't run (exit $code), which shows nothing. $file is back as it was." "a command that runs."; fi
    if [ "$code" -ne 0 ] && grep -Eq "$LOADS" "$log"; then
        no "the code didn't load with that break, so every test would go red. It doesn't count, and $file is back as it was. The run is in $log." "a break the code still loads with: a condition flipped, a line dropped, a value changed."
    fi
    result=red; [ "$code" -ne 0 ] || result=green
    jq --arg r "$result" --arg f "$file" --arg w "$*" '. + {result: $r, file: $f, broke: $w}' "$D/$name.json" >"$D/$name.tmp" && mv "$D/$name.tmp" "$D/$name.json" || exit 2
    if [ "$result" = red ]; then echo "red: $name noticed. $file is back as it was. Read why it failed in $log: it has to be what the test checks."
    else echo "WARNING, green: $name did not notice. $file is back as it was. Make the test stronger and start again, or say in the PR why it can't notice."; fi
}

show() {
    local f n total=0 red=0 greens=
    for f in "$D"/*.json; do
        [ -f "$f" ] || continue
        n=$(basename "$f" .json); total=$((total + 1))
        case "$(get "$n" .result)" in
        red) red=$((red + 1)) ;;
        green) greens="$greens- Stayed green: $n (\`$(get "$n" .test)\`), with this broken: $(get "$n" .broke). <why it can't notice>"$'\n' ;;
        *) no "$n was started and never tried on a break." "test-proof.sh broken $n <file> <what was broken>, for every test that was started." ;;
        esac
    done
    if [ "$total" -eq 0 ]; then echo "Test proof: none, no new test says refused, gone or not repeated"; return; fi
    echo "Test proof: $total tests, $red went red, $((total - red)) stayed green."
    printf '%s' "$greens"
}

verb=${1:-}; [ $# -eq 0 ] || shift
case "$verb" in
start) [ $# -ge 3 ] || usage; named "$1"; start "$@" ;;
broken) [ $# -ge 3 ] || usage; named "$1"; broken "$@" ;;
show) [ $# -eq 0 ] || usage; show ;;
*) usage ;;
esac
