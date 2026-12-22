#!/bin/bash
# Tests for the pick beside the page (U58): sketch-pair.sh, and what the PR gate asks of its section.
# Prints PASS/FAIL lines for run.sh. Runs in mktemp dirs with hand-made pictures, no browser and no network.

G="$(cd "$(dirname "$0")/.." && pwd)"
ROOT=$(mktemp -d); ROOT=$(cd "$ROOT" && pwd -P)
trap 'rm -rf "$ROOT"' EXIT
pass=0; fail=0
ok() { echo "PASS sketch-pair/$1"; pass=$((pass + 1)); }
no() { echo "FAIL sketch-pair/$1: $2"; fail=$((fail + 1)); }
sp() { out=$(cd "$R" && "$G/sketch-pair.sh" "$@" 2>&1); code=$?; }
want() { # <name> <exit code> <text the output must hold>
    if [ "$code" -eq "$2" ] && grep -Fq -- "$3" <<<"$out"; then ok "$1"; else no "$1" "exit $code: $out"; fi
}
commit() { git -C "$R" add -A; git -C "$R" -c user.name=t -c user.email=t@example.com commit -qm "$1"; }
S=docs/sketches/lanes
P=.atelier/renders/s/default.light.lg.png
render() { printf '{"generatedAt":"%s"}' "$1" >"$R/.atelier/renders/s/manifest.json"; printf '%s' "$2" >"$R/$P"; }

R="$ROOT/repo"; mkdir -p "$R/$S" "$R/.atelier/renders/s" "$R/.atelier/walk/graph"; git -C "$R" init -q -b feat/x
echo .atelier >"$R/.gitignore"; echo 'stroke: grey' >"$R/a.css"
printf '# Sketch: lanes\n\n## Options\n\n- Shot: opt-1.png\n\n## Pick\n\n- Pick: opt-4\n- Shot: opt-4.png\n' >"$R/$S/sketch.md"
echo quiet >"$R/$S/opt-4.png"; echo other >"$R/$S/opt-1.png"
printf '# SPEC: graph\n\n## Visual baseline\n\nSketch: docs/sketches/lanes/\n' >"$R/SPEC.md"; commit one

sp show HEAD; want "show: refused with no pair" 1 "no pair was made"
sp make docs/elsewhere opt-4.png $P; want "make: only a sketch folder" 1 "isn't a sketch folder"
sp make $S opt-1.png $P; want "make: a still of a killed option is refused" 1 "isn't one of the pick's stills"
sp make $S opt-4.png a.css; want "make: the built side is a render" 1 "under .atelier/renders/"
sp make $S opt-4.png .atelier/renders/../../a.png; want "make: a path that climbs out is refused" 1 "under .atelier/renders/"
echo loud >"$R/$P"; sp make $S opt-4.png $P; want "make: a picture with no manifest is refused" 1 "no manifest"

# gate <lane> <section line...>: the PR gate's lines about the pair, in err
gate() {
    local lane=$1; shift
    jq -n --arg l "$lane" '{spec: "SPEC.md", lane: $l}' >"$R/.atelier/session.json"
    printf '%s\n' "$@" >"$R/.atelier/pr-body.md"
    out=$( . "$G/dod-check.sh"; dod_pr_body "$R" '{"args":["--body-file",".atelier/pr-body.md"]}'; grep '^- sketch pair:' <<<"$PR_BODY_MISSING")
}
blocked() { if grep -Fq -- "$2" <<<"$out"; then ok "$1"; else no "$1" "${out:-nothing}"; fi; }
clear_() { if [ -z "$out" ]; then ok "$1"; else no "$1" "$out"; fi; }
gate sketch-first-heavy "x"; blocked "gate: no pair is blocked" "nobody put the picked sketch"
gate quick-fix "x"; clear_ "gate: a quick fix owes no pair"
gate logic "x"; clear_ "gate: a logic build owes no pair"

render 1 loud; sp make $S opt-4.png $P; want "make: keeps the render beside the sketch" 0 "sketch pair: ok"
if [ "$(cat "$R/$S/built.png")" = loud ]; then ok "make: built.png is the render"; else no "make: built.png is the render" "wrong file"; fi
gate sketch-first "x"; blocked "gate: an uncommitted built.png is blocked" "isn't committed"
sp show HEAD; want "show: refuses a commit without built.png" 1 "isn't in commit HEAD"
before=$( . "$G/dod-check.sh"; dod_last_code_commit "$R"; dod_head_tree "$R")
sleep 1; commit built
after=$( . "$G/dod-check.sh"; dod_last_code_commit "$R"; dod_head_tree "$R")
if [ "$before" = "$after" ]; then ok "committing built.png leaves the recorded tests good"; else no "committing built.png leaves the recorded tests good" "$before / $after"; fi
gate sketch-first "x"; blocked "gate: a body with no pictures is blocked" "no '## Sketch beside build' section"

mkdir "$ROOT/bin"; printf '#!/bin/sh\necho https://github.com/o/r\n' >"$ROOT/bin/gh"; chmod +x "$ROOT/bin/gh"; PATH="$ROOT/bin:$PATH"
sp show HEAD; want "show: both pictures side by side" 0 "| ![sketch](https://github.com/o/r/blob/HEAD/$S/opt-4.png?raw=true) | ![built](https://github.com/o/r/blob/HEAD/$S/built.png?raw=true) |"
section=$out
gate sketch-first "$section"; blocked "gate: what changed has to be filled in" "say what changed"
filled=$(sed 's/^\(- Changed since the pick:\).*/\1 the thin grey lines are now thick blue ones/' <<<"$section")
gate sketch-first "$filled"; clear_ "gate: both pictures and what changed go through"
gate sketch-first "$(sed 's/^\(- Changed since the pick:\).*/\1 none/' <<<"$section")"; blocked "gate: a bare none is blocked" "say what changed"

echo '{"slug":"graph"}' >"$R/.atelier/walk-plan.json"
walk() { printf '{"summary":{"steps":%s,"unsure":%s,"backtracks":%s,"deadEnds":%s}}' "$@" >"$R/.atelier/walk/graph/log.json"; }
walk 3 1 1 0; gate sketch-first-heavy "$filled"; clear_ "walk: one unsure step and one backtrack is not rough"
walk 10 2 1 1; gate sketch-first-heavy "$filled"; blocked "walk: a dead end has to be said" "10 steps, 2 unsure, 1 backtracks, 1 dead ends"
sp show HEAD; want "show: a rough walk brings its line" 0 "- Rough walk: 10 steps, 2 unsure, 1 backtracks, 1 dead ends."
gate sketch-first-heavy "$filled" "- Rough walk: 10 steps, 2 unsure, 1 backtracks, 1 dead ends."; blocked "walk: the counts alone are not enough" "the blind walk struggled"
gate sketch-first-heavy "$filled" "- Rough walk: 10 steps, 2 unsure, 1 backtracks, 1 dead ends. It opened the rule's own page first."; clear_ "walk: said, with where it struggled, goes through"
walk 4 0 2 0; gate sketch-first-heavy "$filled"; blocked "walk: two backtracks are rough" "the blind walk struggled"
gate sketch-first "$filled"; clear_ "walk: the light lane has no walk to report"
walk 3 0 0 0

echo 'stroke: blue' >"$R/a.css"; commit two
gate sketch-first-heavy "$filled"; blocked "gate: a page changed since the pair is blocked" "the build changed since"
sp make $S opt-4.png $P; want "make: an old render of a changed page is refused" 1 "Render the same plan again"
render 2 louder; sp make $S opt-4.png $P; want "make: a new render is taken" 0 "sketch pair: ok"
commit three; gate sketch-first-heavy "$filled"; clear_ "gate: with the new pair it goes through"
printf '# SPEC: graph\n\nSketch: none, nothing new to see\n' >"$R/SPEC.md"
gate sketch-first "x"; clear_ "gate: a SPEC with no sketch owes no pair"

echo "sketch-pair: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
