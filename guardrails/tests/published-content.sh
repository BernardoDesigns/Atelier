#!/bin/bash
# Tests for published-content.py (U112): a build never changes what the owner publishes from the CMS.
# Prints PASS/FAIL lines for run.sh. Runs in a mktemp repo, no network.

unset GITHUB_ACTIONS   # only on GitHub may the base be left out, so each case sets its own
G="$(cd "$(dirname "$0")/.." && pwd)"
ROOT=$(mktemp -d); trap 'rm -rf "$ROOT"' EXIT
R="$ROOT/repo"; B="$ROOT/body.md"
pass=0; fail=0
g() { git -C "$R" -c user.name=t -c user.email=t@example.com "$@"; }
put() { mkdir -p "$R/$(dirname "$1")"; printf '%b' "$2" >"$R/$1"; }
commit() { g add -A; g commit -qm x; }
start() { g checkout -q -f -B pr main; } # a fresh PR branch
ok() { echo "PASS published-content/$1"; pass=$((pass + 1)); }
no() { echo "FAIL published-content/$1: exit $code: $out"; fail=$((fail + 1)); }
try() { # <name> <exit code> <text the output must hold> <body>
    printf '%b\n' "${4:-nothing}" >"$B"
    out=$(cd "$R" && python3 -I -B "$G/published-content.py" "$B" "${BASE-main}" 2>&1); code=$?
    if [ "$code" -eq "$2" ] && grep -Fq -- "$3" <<<"$out"; then ok "$1"; else no "$1"; fi
}
says() { if grep -Fq -- "$2" <<<"$out"; then ok "$1"; else no "$1"; fi; }
hushed() { if grep -Fq -- "$2" <<<"$out"; then no "$1"; else ok "$1"; fi; }
LIST=.github/published-content.json
PAGE=content/case-studies/atelier.json
NEW='{"slug":"atelier","root":{"title":"Agentic Design studio","client":"Open source","role":"custom cms","words":["one","two"]}}\n'
OLD='{"slug":"atelier","root":{"title":"One Designer A Whole Team","client":"personal R&D","role":"2027","words":["one","two"]}}\n'

mkdir -p "$R"; git -C "$R" init -q -b main
put app/a.ts 'a\n'; put "$PAGE" "$OLD"; commit
start; put "$PAGE" "$NEW"; commit
try "a repo that names no published content is asked nothing" 0 "names none"
put $LIST '{"published":["content/"]}\n'; commit
try "the PR that brings the list is read by its own copy" 1 "$PAGE: changed"

g checkout -q -f main
put $LIST '{"published":["content/","public/media/","site.json"],"except":["content/case-studies/sample-*","content/fixtures/"]}\n'
put "$PAGE" "$NEW"; put content/case-studies/humble.json '{"title":"Humble"}\n'
put content/case-studies/sample-a.json '{}\n'; put content/fixtures/f.json '{}\n'; put site.json '{"line":"Hello"}\n'
put public/media/a.png 'a\0377b'; commit

start; put app/a.ts 'a2\n'; commit; try "code alone passes" 0 "published content: ok"
start; put content/case-studies/sample-a.json '{"t":1}\n'; put content/fixtures/f.json '{"t":1}\n'; commit
try "the tests' own samples pass" 0 "published content: ok"
start; put contents.md 'x\n'; put docs/content/a.md 'x\n'; put site.json.bak 'x\n'; commit
try "a name that only looks the same passes" 0 "published content: ok"

# Portfolio PR 314: the code came with the page as it was before the publish.
start; put app/a.ts 'a3\n'; put "$PAGE" "$OLD"; commit
try "PR 314: an old copy of a page is refused" 1 "This change touches 1 published file, "
says "and shows the title, now and after" 'root.title: "Agentic Design studio" -> "One Designer A Whole Team"'
says "and the client" 'root.client: "Open source" -> "personal R&D"'
says "and the role" 'root.role: "custom cms" -> "2027"'
hushed "and nothing that stayed the same" "slug"
says "and how to put it back" "git checkout origin/main -- <file>"

W='| 2026-12-28 07:26'
LINE() { printf 'Published files: %s | asked: "%s" | "%s" %s' "$1" "$2" "${3:-yes, those}" "$W"; }
try "the owner's yes that names the page passes" 0 "published content: ok" "$(LINE "$PAGE" "May I change $PAGE for the new field?")"
try "its file name alone will do" 0 "published content: ok" "$(LINE "\`$PAGE\`" "May I change atelier.json?")"
try "a yes to the build as a whole doesn't count" 1 "the question on its line doesn't name '$PAGE'" "$(LINE "$PAGE" "Shall I go build it?")"
try "a longer name that holds this one isn't this one" 1 "doesn't name" "$(LINE "$PAGE" "May I change old-atelier.json?")"
try "a line with no question is refused" 1 "nothing quotes" "Published files: $PAGE | \"yes\" $W"
try "a line with no time is refused" 1 "nothing quotes" "Published files: $PAGE | asked: \"Change atelier.json?\" | \"yes\""
try "the template's placeholders are no yes" 1 "nothing quotes" "$(LINE "$PAGE" "Change atelier.json?" "<the owner's words>")"
try "a line in a comment is no yes" 1 "nothing quotes" "<!--\n$(LINE "$PAGE" "Change atelier.json?")\n-->"
try "a yes for another page is no yes" 1 "nothing quotes" "$(LINE content/case-studies/humble.json "Change humble.json?")"
try "saying so in the description is no yes" 1 "nothing quotes" "This also changes $PAGE."

put content/case-studies/humble.json '{"title":"Bundle"}\n'; commit
try "two pages, one yes: the other is still refused" 1 "humble.json: changed" "$(LINE "$PAGE" "Change atelier.json?")"
hushed "and only the other" "atelier.json: changed"
try "a folder the question names covers both" 0 "published content: ok" "$(LINE content/case-studies/ "May I add a field to every study in content/case-studies/?")"
try "a folder the question doesn't name covers none" 1 "doesn't name 'content/case-studies/'" "$(LINE content/case-studies/ "May I add a field to every study?")"
try "the word content doesn't name the folder content/" 1 "doesn't name 'content/'" "$(LINE content/ "Shall I build the content check?")"
try "content/ with its slash does" 0 "published content: ok" "$(LINE content/ "May I move everything in content/?")"
try "a file inside it is not the folder" 1 "doesn't name 'content/'" "$(LINE content/ "May I change content/site.json?")"
try "no body yet: the same check before the push" 1 "2 published files"
out=$(cd "$R" && python3 -I -B "$G/published-content.py" - main 2>&1); code=$?
if [ "$code" -eq 1 ] && grep -Fq "2 published files" <<<"$out"; then ok "- stands for no description"; else no "- stands for no description"; fi

start; g rm -q "$PAGE"; commit; try "a deleted page is refused" 1 "$PAGE: deleted"
says "and shows the words that would go" 'taken out: root.title: "Agentic Design studio"'
start; put content/case-studies/new.json '{"title":"Brand new"}\n'; commit; try "an added page is refused" 1 "new.json: added"
says "and shows its words" 'put in: title: "Brand new"'
long=$(printf 'word %.0s' $(seq 80))
start; put site.json "{\"line\":\"$long\"}\n"; commit; g checkout -q -f main; g merge -q pr
start; put site.json "{\"line\":\"${long}and a new end\"}\n"; commit
try "a change at the end of a long paragraph shows" 1 'word and a new end"'
start; put site.json "{\"line\":[\"${long}and a third end\",\"one more\"]}\n"; commit; g checkout -q -f main; g merge -q pr
start; put site.json "{\"line\":[\"${long}and a fourth end\",\"and more\",\"one more\"]}\n"; commit
try "and with a paragraph put in right after it" 1 'and a third end" -> ...'
says "the new one is shown as new" 'put in: line[]: "and more"'
start; put site.json '{"b":"B","a":"A"}\n'; commit; g checkout -q -f main; g merge -q pr
start; put site.json '{"a":"A","b":"B"}\n'; commit; try "names in another order aren't lost words" 1 "written out differently"
hushed "and nothing is taken out" "taken out"
start; chmod +x "$R/site.json"; commit; try "a change of mode changes no words" 0 "published content: ok"
g checkout -q -f main; put site.json '{"line":"Hello"}\n'; commit
start; g mv "$PAGE" content/fixtures/atelier.json; commit; try "a page moved out to a folder that is let through is refused" 1 "$PAGE: deleted"
start; put public/media/a.png 'a\0377bc'; commit; try "a photo is refused, with its size" 1 "3 bytes -> 4 bytes"
start; put site.json '{"line":"Hello",}\n'; commit; try "a page that no longer reads as JSON shows its lines" 1 'line 1:'
start; put site.json '{ "line": "Hello" }\n'; commit; try "the same words written out differently says that" 1 "written out differently"
start; put site.json '{"line":"##[group]\\n::error::x"}\n'; commit; try "words that GitHub reads as orders are defused" 1 "# #[group]"
start; put content/case-studies/humble.json '{"title":"Humble","doc":[{"t":"one"},{"t":""},{"t":"two"}]}\n'; commit; g checkout -q -f main; g merge -q pr
start; put content/case-studies/humble.json '{"title":"Humble","doc":[{"t":"one"},{"t":"two"}]}\n'; commit
try "a part taken out of a list is shown as that" 1 'taken out: doc[].t: ""'
hushed "and what came after it hasn't changed" 'two'
start; put "content/a b\"c.md" 'x\n'; commit; try "a file with an odd name is still seen" 1 'content/a b"c.md: added'
start; put site.json '{"a":1,"b":1,"c":1,"d":1,"e":1,"f":1,"g":1,"h":1,"i":1}\n'; commit; try "a long list is cut, and says so" 1 "and 2 more"

start; put $LIST '{"published":["app/"]}\n'; put "$PAGE" "$OLD"; commit
try "a PR can't drop a folder from the list and edit it" 1 "$PAGE: changed"
says "and the list itself is refused" "$LIST: changed"
start; g rm -q $LIST; commit; try "nor delete the list" 1 "$LIST: deleted"

# A publish on main after the branch split is the owner's, and none of the PR's.
start; put app/a.ts 'a4\n'; commit
g checkout -q -f main; put site.json '{"line":"Hello again"}\n'; commit; g checkout -q -f pr
try "a publish made while the build ran isn't the build's" 0 "published content: ok"
g checkout -q -f -B merged main; g merge -q --no-ff -m merge pr
BASE="" try "a merge commit off GitHub isn't trusted to say where the PR starts" 2 "Accepts:"
export GITHUB_ACTIONS=true
BASE="" try "on GitHub's merge commit it reads the same" 0 "published content: ok"
start; put "$PAGE" "$OLD"; commit; g checkout -q -f -B merged main; g merge -q --no-ff -m merge pr
BASE="" try "and refuses the same" 1 "$PAGE: changed"
start; put app/a.ts 'a5\n'; commit
BASE="" try "even there, with no merge commit and no base it can't tell" 2 "Accepts:"
BASE=nowhere try "nor with a base that isn't there" 2 "can't find the base"
unset GITHUB_ACTIONS

# The owner publishes after the branch split, and the build puts its stale copy back as main has it now.
start; put "$PAGE" "$OLD"; commit
g checkout -q -f main; put "$PAGE" "${NEW/custom cms/designer}"; commit; g checkout -q -f pr
try "a stale copy is refused" 1 "$PAGE: changed"
g checkout -q main -- "$PAGE"; commit; try "put back as the refusal says, it passes" 0 "published content: ok"

g checkout -q -f main; keep=$(cat "$R/$LIST")
for odd in content ./content/ /content/ contnet/; do
    start; put $LIST "{\"published\":[\"site.json\",\"$odd\"]}\n"; commit
    try "an entry that protects nothing is an error, never an ok ($odd)" 2 "'$odd' in $LIST matches no file"
done
# The owner deletes the last photo from the CMS: an ordinary day, and no reason to stop every build.
g checkout -q -f main; g rm -q -r public/media; commit
start; put app/a.ts 'a7\n'; commit; try "a folder the owner emptied stops nobody" 0 "published content: ok"
put public/media/b.png 'b'; commit; try "and is still theirs" 1 "public/media/b.png: added"
start; put $LIST '{"published":["content/"]}\n'; commit
try "the owner's yes changes the list" 0 "published content: ok" "$(LINE $LIST "May I take public/media/ out of $LIST?")"
g checkout -q -f main; put $LIST 'not json\n'; commit; start; put app/a.ts 'a8\n'; commit
try "a list nobody can read is an error, never an ok" 2 "can't be read on the base"
put $LIST "$keep"; put public/media/c.png 'c'; commit
try "and the PR that mends it needs the owner" 1 "$LIST: changed"
try "and passes with their yes" 0 "published content: ok" "$(LINE "$LIST, public/media/" "May I mend $LIST and put a photo in public/media/?")"
g checkout -q -f main; g merge -q pr
start; if (cd "$R/content" && printf x >"$(printf 'b\377d.json')") 2>/dev/null; then commit; try "a name that isn't UTF-8 is still seen" 1 "1 published file,"; else ok "a name that isn't UTF-8 is still seen (this disk takes none)"; fi
g checkout -q -f main; put 'app/[slug]/copy.json' '{"a":1}\n'; put $LIST '{"published":["app/[slug]/copy.json"]}\n'; commit
start; put 'app/[slug]/copy.json' '{"a":2}\n'; commit; try "brackets in a path are only brackets" 1 "copy.json: changed"
start; put $LIST '{"published":[]}\n'; commit
try "a list that names nothing is an error, never an ok" 2 "can't be read"

echo "published-content: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
