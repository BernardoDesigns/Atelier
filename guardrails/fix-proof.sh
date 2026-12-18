#!/bin/bash
# Show the bug first (U19). A bug is proven before it is fixed, and the fix has to flip that same proof.
# Run from the repo root, as the only command on the line.
#
#   fix-proof.sh before <name> test <command> [args...]     the command has to fail now
#   fix-proof.sh before <name> shot <png> <what is wrong>   a render of the bad state, under .atelier/renders/
#   fix-proof.sh before <name> line <file> <text>           the faulty text, for what only a reader can see
#   fix-proof.sh after <name>            the same proof again: passes, looks different, or the text is gone
#   fix-proof.sh check [<name>...]       every fix named, or every one recorded, has both halves
#   fix-proof.sh show <commit>           the before and after of every fix, as Markdown for the PR
#
# Records .atelier/fixes/<name>/proof.json. The two shots of a visual fix also go to docs/fixes/<name>/, to
# commit with the fix, because a PR can only show a picture that is in the repo.
# Exit 0 when it holds, 1 when it doesn't (it says why), 2 for bad usage.

# no <what went wrong> <what it would accept>; stop is the same for bad usage (exit 2)
no() { printf '%s\n' "fix proof: $1" "Accepts: $2" >&2; exit 1; }
stop() { printf '%s\n' "fix proof: $1" "Accepts: $2" >&2; exit 2; }
usage() {
    sed -n 's/^#   fix-proof.sh/usage: fix-proof.sh/p' "$0" >&2
    echo "Accepts: one of the six forms above, with a name in lower case words and dashes." >&2
    exit 2
}
command -v jq >/dev/null 2>&1 || stop "needs jq" "the same command once jq is installed."
[ -d .atelier ] || stop "no .atelier/ in $PWD. Run it from the repo root of an open build." "the same command from a folder that has an .atelier/ directory."
. "$(dirname "$0")/tree-lib.sh" || exit 2

named() { [[ "$1" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]] || stop "a name is lower case words with dashes, not '$1'" "a name such as save-button-dead."; }
get() { jq -r "$2 // empty" ".atelier/fixes/$1/proof.json" 2>/dev/null; }
save() { # <name> <jq filter> [jq args]: edits the record in place
    local f=".atelier/fixes/$1/proof.json" filter=$2; shift 2
    jq "$@" "$filter" "$f" >"$f.tmp" && mv "$f.tmp" "$f" || { rm -f "$f.tmp"; stop "couldn't write $f" "the same command once that file can be written."; }
}
sums() { (cd "$1" && shasum ./*.png); }
rendered() { jq -r '.generatedAt // empty' "$(dirname "$1")/manifest.json" 2>/dev/null; }

before() {
    local name=$1 kind=$2 dir=".atelier/fixes/$1" code what; shift 2
    [ ! -e "$dir/proof.json" ] || no "$name already has its before. Never replace it: run after, or pick another name." "fix-proof.sh after $name, or a before under a name not used yet."
    [ ! -e "docs/fixes/$name" ] || no "docs/fixes/$name/ is taken by an earlier fix. Pick another name." "a name with no folder under docs/fixes/."
    case "$kind" in
    test)
        "$@"; code=$?
        [ "$code" -ne 0 ] || no "that passes, so it doesn't show the bug. Write the test that fails first." "a command that fails while the bug is there."
        [ "$code" -ne 126 ] && [ "$code" -ne 127 ] || no "that command didn't run (exit $code), which shows nothing." "a command that runs, and fails because of the bug."
        what=$(jq -n '$ARGS.positional' --args -- "$@") ;;
    shot)
        local png=$1; shift
        case "$png" in .atelier/renders/*.png) ;; *) no "a shot is a .png the render made, under .atelier/renders/" "a path such as .atelier/renders/<plan>/<shot>.png." ;; esac
        [ -f "$png" ] || no "there is no $png. Render the bad state first." "a .png the render has already made."
        [ -n "$(rendered "$png")" ] || no "there is no manifest beside $png, so it isn't from a render." "a .png with the render's manifest.json in the same folder."
        [ $# -gt 0 ] && [ "$(wc -w <<<"$*")" -ge 3 ] || no "say what is wrong in the shot, in three words or more." "the shot's path, then three words or more on what is wrong in it."
        what=$(jq -n --arg png "$png" --arg wrong "$*" --arg at "$(rendered "$png")" '{png: $png, wrong: $wrong, renderedAt: $at}') ;;
    line)
        [ $# -eq 2 ] && [ -n "$2" ] || usage
        grep -Fq -- "$2" "$1" 2>/dev/null || no "'$2' isn't in $1, so there is nothing to show." "a file, then text that is in that file now, word for word."
        what=$(jq -n --arg file "$1" --arg text "$2" '{file: $file, text: $text}') ;;
    *) usage ;;
    esac
    mkdir -p "$dir" || exit 2
    if [ "$kind" = shot ]; then cp "$png" "$dir/before.png" && sums "$(dirname "$png")" >"$dir/sums.txt" || exit 2; fi
    jq -n --arg kind "$kind" --argjson what "$what" --argjson code "${code:-null}" --arg tree "$(atelier_tree)" \
        '{kind: $kind, what: $what, exitCode: $code, tree: $tree}' >"$dir/proof.json" || exit 2
    echo "before: $name is shown. Fix it, then run: fix-proof.sh after $name"
}

after() {
    local name=$1 dir=".atelier/fixes/$1" png file text tree word also cmd=()
    [ -f "$dir/proof.json" ] || no "$name has no before, so nothing shows the fix fixed it. Undo the fix, show the bug, then fix it." "a name that fix-proof.sh before was run for."
    tree=$(atelier_tree)
    [ -z "$tree" ] || [ "$tree" != "$(get "$name" .tree)" ] || no "nothing has changed since the before, so a different result is luck." "the same command once the fix is in the files."
    case "$(get "$name" .kind)" in
    test)
        while IFS= read -r -d '' word; do cmd+=("$word"); done < <(jq -j '.what[] + "\u0000"' "$dir/proof.json")
        "${cmd[@]}" || no "$name still fails the test that showed it." "the before's command passing: ${cmd[*]}" ;;
    shot)
        png=$(get "$name" .what.png)
        [ -f "$png" ] && [ "$(rendered "$png")" != "$(get "$name" .what.renderedAt)" ] || no "$png hasn't been rendered since the before. Render the same plan again." "that shot from a render made after the fix."
        ! cmp -s "$png" "$dir/before.png" || no "$png looks exactly as it did, so the fix doesn't show." "a shot that differs from the before."
        mkdir -p "docs/fixes/$name" && cp "$dir/before.png" "docs/fixes/$name/before.png" && cp "$png" "docs/fixes/$name/after.png" || exit 2
        also=$(sums "$(dirname "$png")" | diff "$dir/sums.txt" - | sed -n 's|^>.*\./||p' | grep -vFx "$(basename "$png")")
        [ -z "$also" ] || printf 'These shots changed too. Look at each one, so the fix broke nothing:\n%s\n' "$also"
        echo "Commit docs/fixes/$name/before.png and after.png with the fix." ;;
    line)
        file=$(get "$name" .what.file); text=$(get "$name" .what.text)
        ! grep -Fq -- "$text" "$file" 2>/dev/null || no "'$text' is still in $file." "that file with the text gone." ;;
    *) no "$dir/proof.json can't be read." "a record fix-proof.sh before wrote. Start again under another name." ;;
    esac
    save "$name" '. + {after: $tree}' --arg tree "${tree:-done}"
    echo "after: $name is fixed, by the same proof that showed it"
}

names() { local d; for d in .atelier/fixes/*/; do [ -d "$d" ] && basename "$d"; done; }

check() {
    local n bad=0
    [ $# -gt 0 ] || set -- $(names)
    for n in "$@"; do
        named "$n"
        if [ ! -f ".atelier/fixes/$n/proof.json" ]; then echo "  $n: no before, so nothing shows the bug was there"; bad=1
        elif [ -z "$(get "$n" .after)" ]; then echo "  $n: no after, so nothing shows it is fixed"; bad=1; fi
    done
    [ "$bad" -eq 0 ] || { printf '%s\n' "fix proof: not proven, so not ready to commit" "Accepts: every fix with both halves, fix-proof.sh before <name> while the bug is there and fix-proof.sh after <name> once it is fixed."; exit 1; }
    echo "fix proof: ok"
}

show() {
    local n url
    check >/dev/null || no "a fix is missing a half. Run check to see which." "every recorded fix with a before and an after."
    url=$(gh repo view --json url -q .url 2>/dev/null)
    for n in $(names); do
        case "$(get "$n" .kind)" in
        test) printf -- '- **%s**: `%s` exited %s before the fix and 0 after it.\n' "$n" "$(jq -r '.what | join(" ")' ".atelier/fixes/$n/proof.json")" "$(get "$n" .exitCode)" ;;
        line) printf -- '- **%s**: `%s` said `%s`, and no longer does. Read, not tested.\n' "$n" "$(get "$n" .what.file)" "$(get "$n" .what.text)" ;;
        shot)
            [ -n "$url" ] || no "couldn't read the repo's address with gh, so the pictures would have no link." "the same command once gh repo view works here."
            git cat-file -e "$1:docs/fixes/$n/after.png" 2>/dev/null || no "docs/fixes/$n/ isn't in commit $1, so the PR can't show it." "a commit that holds docs/fixes/$n/before.png and after.png."
            printf -- '- **%s**: %s\n\n  | Before | After |\n  |---|---|\n  | ![before](%s) | ![after](%s) |\n\n' "$n" "$(get "$n" .what.wrong)" \
                "$url/blob/$1/docs/fixes/$n/before.png?raw=true" "$url/blob/$1/docs/fixes/$n/after.png?raw=true" ;;
        esac
    done
}

verb=${1:-}; shift
case "$verb" in
before) [ $# -ge 3 ] || usage; named "$1"; before "$@" ;;
after) [ $# -eq 1 ] || usage; named "$1"; after "$1" ;;
check) check "$@" ;;
show) [ $# -eq 1 ] || usage; show "$1" ;;
*) usage ;;
esac
