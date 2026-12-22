#!/bin/bash
# The picked sketch beside the built page (U58), so the owner sees both before the merge.
# Run from the repo root, as the only command on the line.
#
#   sketch-pair.sh make <sketch folder> <still> <render png>   keeps the render of the state the still shows
#   sketch-pair.sh show <commit>                               the section for the PR body, as Markdown
#
# <still> is one of the pick's "- Shot:" files in the folder's sketch.md. <render png> is under .atelier/renders/.
# make copies the render to <sketch folder>/built.png, to commit, because a PR can only show a picture that is
# in the repo, and records .atelier/sketch-pair.json, which the PR gate reads.
# Exit 0 when it holds, 1 when it doesn't (it says why), 2 for bad usage.

no() { printf '%s\n' "sketch pair: $1" "Accepts: $2" >&2; exit 1; }
stop() { printf '%s\n' "sketch pair: $1" "Accepts: $2" >&2; exit 2; }
usage() {
    sed -n 's/^#   sketch-pair.sh/usage: sketch-pair.sh/p' "$0" >&2
    echo "Accepts: one of the two forms above." >&2
    exit 2
}
command -v jq >/dev/null 2>&1 || stop "needs jq" "the same command once jq is installed."
[ -d .atelier ] || stop "no .atelier/ in $PWD. Run it from the repo root of an open build." "the same command from a folder that has an .atelier/ directory."
. "$(dirname "$0")/tree-lib.sh" || exit 2
rec=.atelier/sketch-pair.json

make() {
    local folder=${1%/} still=$2 png=$3 at tree
    [[ $folder =~ ^docs/sketches/[a-z0-9-]+$ ]] && [ -f "$folder/sketch.md" ] || no "$folder isn't a sketch folder with a sketch.md." "the folder the SPEC's Sketch: line names, such as docs/sketches/edit-bar."
    tr -d '\r' <"$folder/sketch.md" | awk '/^## /{ on = ($0 ~ /^## Pick[ \t]*$/); next } on' | grep -Fqx -- "- Shot: $still" \
        || no "$still isn't one of the pick's stills in $folder/sketch.md." "a file named on a '- Shot:' line under its Pick."
    [ -f "$folder/$still" ] || no "there is no $folder/$still." "a still that is in the folder."
    case "$png" in *..*) png="" ;; .atelier/renders/*.png) ;; *) png="" ;; esac
    [ -n "$png" ] && [ -f "$png" ] || no "the built side is a .png the render made, under .atelier/renders/." "a path such as .atelier/renders/<plan>/<shot>.png."
    at=$(jq -r '.generatedAt // empty' "$(dirname "$png")/manifest.json" 2>/dev/null)
    [ -n "$at" ] || no "there is no manifest beside $png, so it isn't from a render." "a .png with the render's manifest.json in the same folder."
    tree=$(atelier_tree)
    if [ -f "$rec" ] && [ "$(jq -r '.renderedAt // empty' "$rec")" = "$at" ] && [ "$(jq -r '.tree // empty' "$rec")" != "$tree" ]; then
        no "the build changed since $png was rendered. Render the same plan again." "that shot from a render of what ships."
    fi
    cp "$png" "$folder/built.png" \
        && jq -n --arg folder "$folder" --arg still "$still" --arg png "$png" --arg at "$at" --arg tree "$tree" \
            '{folder: $folder, still: $still, png: $png, renderedAt: $at, tree: $tree}' >"$rec" || exit 2
    echo "sketch pair: ok. Look at $folder/$still beside $folder/built.png, then commit built.png."
}

show() {
    local folder still url slug
    folder=$(jq -r '.folder // empty' "$rec" 2>/dev/null); still=$(jq -r '.still // empty' "$rec" 2>/dev/null)
    [ -n "$folder" ] && [ -n "$still" ] || no "no pair was made." "a build that sketch-pair.sh make was run for."
    for f in "$still" built.png; do
        git cat-file -e "$1:$folder/$f" 2>/dev/null || no "$folder/$f isn't in commit $1, so the PR can't show it." "a commit that holds the still and built.png."
    done
    url=$(gh repo view --json url -q .url 2>/dev/null)
    [ -n "$url" ] || no "couldn't read the repo's address with gh, so the pictures would have no link." "the same command once gh repo view works here."
    printf '## Sketch beside build\n\n| The sketch you picked | What was built |\n|---|---|\n| ![sketch](%s) | ![built](%s) |\n\n' \
        "$url/blob/$1/$folder/$still?raw=true" "$url/blob/$1/$folder/built.png?raw=true"
    echo "- Changed since the pick: <what a person would notice, colour, line weight, size and density included>"
    slug=$(jq -r '.slug // empty' .atelier/walk-plan.json 2>/dev/null)
    atelier_rough_walk ".atelier/walk/$slug/log.json"
}

verb=${1:-}; shift
case "$verb" in
make) [ $# -eq 3 ] || usage; make "$@" ;;
show) [ $# -eq 1 ] || usage; show "$1" ;;
*) usage ;;
esac
