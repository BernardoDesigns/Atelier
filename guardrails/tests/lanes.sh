#!/bin/bash
# Tests for the three lanes (N9, T1 to T3): session-open.sh --lane, what dod-check.sh asks of each
# lane, the Lane line in the PR body, and open-pr-check.sh. Prints PASS/FAIL lines for run.sh.
# Everything runs in mktemp dirs, and gh is a stub on PATH: no network, no real PR is read.

unset CLAUDE_CODE_REMOTE   # a cloud container sets it, and the paperwork asks for one line more there (U109)
G="$(cd "$(dirname "$0")/.." && pwd)"
ROOT=$(mktemp -d); ROOT=$(cd "$ROOT" && pwd -P)
export ATELIER_BUILDS_DIR="$ROOT/builds"   # never the real ~/.claude
trap 'rm -rf "$ROOT"' EXIT
pass=0; fail=0
ok() { echo "PASS lanes/$1"; pass=$((pass + 1)); }
no() { echo "FAIL lanes/$1: $2"; fail=$((fail + 1)); }
expect() { if [ "$2" -eq 0 ]; then ok "$1"; else no "$1" "${3:-condition false}"; fi; }

OPEN="$G/session-open.sh"
newrepo() {
    local r
    r=$(mktemp -d "$ROOT/repo.XXXXXX")
    git -C "$r" init -q -b feat/x
    echo "$r"
}
# hook <repo> <command>: pr-gate.sh sees the Bash call, as in a real session.
hook() {
    jq -n --arg cwd "$1" --arg c "$2" '{cwd: $cwd, session_id: "sess-A", tool_name: "Bash", tool_input: {command: $c}}' \
        | bash "$G/pr-gate.sh" >"$ROOT/hook.out" 2>"$ROOT/hook.err"
}
# open <repo> <args>: the hook, then the script. Sets code and err.
open() {
    local r=$1; shift
    hook "$r" "$OPEN $*"
    (cd "$r" && "$OPEN" "$@") >"$ROOT/out" 2>"$ROOT/err"; code=$?
    err=$(cat "$ROOT/err")
}
mark() { jq -r "$2 // \"\"" "$1/.atelier/session.json" 2>/dev/null; }

# 1. opening in a lane
r=$(newrepo); open "$r" none feat/x --lane quick-fix
expect "open: a quick fix opens with no SPEC and records its lane" "$([ $code -eq 0 ] && [ "$(mark "$r" .lane)" = quick-fix ] && [ "$(mark "$r" .spec)" = none ]; echo $?)" "exit $code: $err"
r=$(newrepo); w=$(newrepo); open "$r" SPEC.md feat/x "$w" --lane logic
expect "open: a lane goes beside a target folder, and the claim lands there" "$([ $code -eq 0 ] && [ "$(mark "$w" .lane)" = logic ]; echo $?)" "exit $code: $err"
r=$(newrepo); open "$r" SPEC.md feat/x
expect "open: no lane still opens, and the marker has none" "$([ $code -eq 0 ] && [ -z "$(mark "$r" .lane)" ]; echo $?)" "exit $code: $err"
for bad in "SPEC.md feat/x --lane light" "SPEC.md feat/x --lane" "SPEC.md feat/x --lane quick-fix" "none feat/x --lane logic" "none feat/x"; do
    r=$(newrepo); open "$r" $bad
    expect "open: refused, no marker: $bad" "$([ $code -ne 0 ] && [ ! -e "$r/.atelier/session.json" ]; echo $?)" "exit $code"
done

# 2. a build moves up a lane, never down (T3)
r=$(newrepo); open "$r" none feat/x --lane quick-fix; open "$r" SPEC.md feat/x --lane logic
expect "grow: a quick fix takes a SPEC and the logic lane" "$([ $code -eq 0 ] && [ "$(mark "$r" .spec) $(mark "$r" .lane)" = "SPEC.md logic" ]; echo $?)" "exit $code: $err"
open "$r" SPEC.md feat/x --lane sketch-first-heavy
expect "grow: logic moves up to sketch first, heavy" "$([ $code -eq 0 ] && [ "$(mark "$r" .lane)" = sketch-first-heavy ]; echo $?)" "exit $code: $err"
open "$r" SPEC.md feat/x --lane logic
expect "grow: moving down is refused and the lane stays" "$([ $code -eq 1 ] && grep -q 'only moves up' <<<"$err" && [ "$(mark "$r" .lane)" = sketch-first-heavy ]; echo $?)" "exit $code: $err"
open "$r" SPEC.md feat/x
expect "grow: a refresh with no lane keeps the one it has" "$([ $code -eq 0 ] && [ "$(mark "$r" .lane)" = sketch-first-heavy ]; echo $?)" "exit $code: $err"
r=$(newrepo); open "$r" SPEC.md feat/x; open "$r" SPEC.md feat/x --lane sketch-first
expect "grow: a build with no lane can't take a lighter one" "$([ $code -eq 1 ] && [ -z "$(mark "$r" .lane)" ]; echo $?)" "exit $code: $err"
r=$(newrepo); open "$r" none feat/x --lane quick-fix; open "$r" SPEC.md feat/x
expect "grow: a quick fix can't take a SPEC and stay a quick fix" "$([ $code -eq 1 ] && [ "$(mark "$r" .spec)" = none ]; echo $?)" "exit $code: $err"
open "$r" none feat/y --lane quick-fix
expect "open: a second quick fix waits for the first to close" "$([ $code -eq 1 ] && [ "$(mark "$r" .branch)" = feat/x ]; echo $?)" "exit $code: $err"

# 3. what each lane owes, read off an empty build
owes() { # <lane> -> the names of the missing requirements
    local r
    r=$(newrepo); mkdir -p "$r/.atelier"
    jq -n --arg l "$1" '{spec: "none", branch: "feat/x", sessionId: "sess-A"} + (if $l != "" then {lane: $l} else {} end)' >"$r/.atelier/session.json"
    ( . "$G/dod-check.sh"; dod_missing "$r/.atelier"; printf '%s\n' "$DOD_MISSING" ) | sed -n 's/^- \([a-z]*\):.*/\1/p' | sort -u | paste -sd' ' -
}
all=$(owes "")
owe() { local got; got=$(owes "$1"); expect "owes: $1 owes $2" "$([ "$got" = "$2" ]; echo $?)" "got $got"; }
owe quick-fix "tests"
owe logic "assumptions critique tests"
expect "owes: sketch first owes renders and a critique" "$(got=$(owes sketch-first); grep -q screenshots <<<"$got" && grep -q assumptions <<<"$got" && grep -q tests <<<"$got" && grep -q critique <<<"$got"; echo $?)" "got $(owes sketch-first)"
expect "owes: heavy owes what a build with no lane owes" "$([ "$(owes sketch-first-heavy)" = "$all" ] && grep -q critique <<<"$all" && grep -q screenshots <<<"$all"; echo $?)" "got $(owes sketch-first-heavy), no lane: $all"
expect "owes: a lane nobody knows owes everything" "$([ "$(owes tiny)" = "$all" ]; echo $?)" "got $(owes tiny)"

# 4. the Lane line in the PR body, through the real gate
# pr <lane> <body line...>: a build whose tests and floor passed, then gh pr create. Sets code and
# err. FLOOR is the section it carries, FOUND its Finding line.
FOUND="Finding: none, nothing new here"
GOOD_FLOOR='
## Floor

- Gate e2e: `npm run e2e` passed
- Production build: `npm run build` passed
- Throwaway content: a page made for the proof, deleted after
- Sketch: none, no sketch for this
- Carry: none, only site files changed
- Could not test: a real phone
'
FLOOR=$GOOD_FLOOR
# record <repo> <name> <command> [<exit code>]: what run-tests.sh --as leaves.
record() {
    mkdir -p "$1/.atelier/floor"
    jq -n --arg c "$3" --argjson e "${4:-0}" '{pass: ($e == 0), command: $c, ranAt: "2026-12-16T10:00:00Z", exitCode: $e}' >"$1/.atelier/floor/$2.json"
}
LESSONS="Lessons: none to offer, nothing new came up"
HC_OK=$'## Hand check\n\nRun first: Claude, 2026-12-19 20:10, in Bernardo\'s browser\nStart: signed out, in a fresh window\n1. [Tab A] Open the desk and close one rental with the save failing.\n2. [Tab A] See the rental still on the list.'
HANDCHECK=$HC_OK
STEPS=$'Steps run: SPEC, gap test, Builder, assumptions log, renders, walk, sketch check, Critic\nSteps not run: none\nGap test: 2 gaps, 2 answered\nLast fix: none, the last pass asked for no change\nAssumptions: 0 logged'
pr() {
    local r lane=$1; shift; set -- "$STEPS" "$@"
    r=$(newrepo); mkdir -p "$r/.atelier"
    record "$r" e2e "npm run e2e"; record "$r" build "npm run build"; set -- "$FOUND" "$@" "$FLOOR" "$LESSONS" "$HANDCHECK"
    jq -n --arg l "$lane" '{spec: (if $l == "quick-fix" then "none" else "SPEC.md" end), branch: "feat/x", sessionId: "sess-A", lane: $l}' >"$r/.atelier/session.json"
    echo '{"pass":true,"command":"npm test","ranAt":"2026-12-16T10:00:00Z","exitCode":0}' >"$r/.atelier/tests.json"
    printf '%s\n' "${ASSUMED:-A1 nothing to log}" >"$r/.atelier/assumptions.md"; echo "Verdict: pass" >"$r/.atelier/critique.md"
    printf '## Goal\n\nCore task: Export the list.\nCore task done when: "42 rows"\n' >"$r/SPEC.md"
    printf '%s\n' "$@" "Merge danger: two-way door. A revert restores it." "How to undo: revert the merge commit." >"$r/.atelier/pr-body.md"
    if [ -n "${CMS:-}" ]; then # the cms lane's status file, committed with $CMS under Owed
        mkdir -p "$r/docs"; printf '# Atelier status, cms lane\n\n## Next\n\nx\n\n## Owed\n\n%s\n\n## Decisions\n' "$CMS" >"$r/docs/atelier-status-cms.md"
        git -C "$r" add docs; git -C "$r" -c user.name=t -c user.email=t@t commit -qm "Project status"
    fi
    if [ -n "${KEPT:-}" ]; then # the findings file, committed unless KEPT_ONLY_ON_DISK
        mkdir -p "$r/docs"; kf="$r/${KEPT_IN:-docs/atelier-findings.md}"; mkdir -p "$(dirname "$kf")"; printf '# Atelier findings\n\n%s\n' "$KEPT" >"$kf"
        [ -n "${KEPT_ONLY_ON_DISK:-}" ] || { git -C "$r" add docs; git -C "$r" -c user.name=t -c user.email=t@t commit -qm "Findings"; }
    fi
    [ -z "${PREP:-}" ] || "$PREP" "$r" # what a section below adds to the repo
    hook "$r" "gh pr create --title x --body-file .atelier/pr-body.md"; code=$?
    err=$(cat "$ROOT/hook.err")
}
pr quick-fix "Lane: quick fix"
expect "pr: a quick fix with its lane named and tests passed goes through" "$([ $code -eq 0 ]; echo $?)" "exit $code: $err"
pr quick-fix "A fix."
expect "pr: no Lane line is blocked, and the message gives it" "$([ $code -eq 2 ] && grep -Fxq -- "- pr body: no line that names this build's lane. Add: Lane: quick fix" <<<"$err"; echo $?)" "exit $code: $err"
KEEP_STEPS=$STEPS; STEPS=""; pr logic "Lane: logic" "## Done when, proven" "$PROOF"
expect "pr: a build that doesn't say which steps ran is blocked, and gets the list (U66)" "$([ $code -eq 2 ] && grep -q "steps: nothing says which of this lane's steps ran.*SPEC, gap test, Builder, assumptions log, Critic" <<<"$err"; echo $?)" "exit $code: $err"
pr quick-fix "Lane: quick fix"
expect "pr: a quick fix has no such steps and owes no line" "$([ $code -eq 0 ]; echo $?)" "exit $code: $err"
STEPS=$KEEP_STEPS
pr logic "Lane: quick fix" '## Owed' '- "42 rows": no seeded data here yet'
expect "pr: a Lane line that isn't the marker's is blocked" "$([ $code -eq 2 ] && grep -q 'Add: Lane: logic$' <<<"$err"; echo $?)" "exit $code: $err"
PROOF='- "42 rows": `npm test -- export` printed `42 rows`'
pr logic "Lane: logic" "## Done when, proven" "$PROOF"
expect "pr: in the logic lane a command and its output prove the done-when, with no walk" "$([ $code -eq 0 ]; echo $?)" "exit $code: $err"
pr logic "Lane: logic" "## Done when, proven" "It works."
expect "pr: in the logic lane an unproven done-when is still blocked" "$([ $code -eq 2 ] && grep -q 'neither proven' <<<"$err"; echo $?)" "exit $code: $err"
pr sketch-first-heavy "Lane: sketch first" "## Done when, proven" "$PROOF"
expect "pr: heavy isn't named as the light one, and still needs its walk" "$([ $code -eq 2 ] && grep -q 'Add: Lane: sketch first, heavy$' <<<"$err" && grep -q 'no walk log' <<<"$err"; echo $?)" "exit $code: $err"

# 4a-0. the wrap-up can't be skipped (U46): every assumption has a verdict, and the lessons were offered
ASSUMED=$'## A1\n- Choice: rows sort by date\n- Verdict: right\n\n## A2\n- Choice: 50 rows a page\n- Verdict:\n\n## A3\n- Choice: no empty state\n- Verdict:'
pr logic "Lane: logic" "## Done when, proven" "$PROOF"
expect "wrap: assumptions with no verdict block the PR, named, with what to do" "$([ $code -eq 2 ] && grep -Fq -- "- wrap: A2, A3 in .atelier/assumptions.md have no verdict. Ask the owner for each one (/wrap step 3)" <<<"$err"; echo $?)" "exit $code: $err"
ASSUMED=$'## A1\n- Choice: rows sort by date\n- Verdict: right\n\n## A2\n- Choice: 50 rows a page\n- Verdict: wrong, 25'
pr logic "Lane: logic" "## Done when, proven" "$PROOF"
expect "wrap: with every verdict and a Lessons line, the PR goes through" "$code" "$err"
LESSONS="Lessons: offered 3 on 2026-12-19"; pr logic "Lane: logic" "## Done when, proven" "$PROOF"
expect "wrap: a Lessons line that counts what was offered goes through" "$code" "$err"
LESSONS=""; pr logic "Lane: logic" "## Done when, proven" "$PROOF"
expect "wrap: no Lessons line blocks the PR, with the line to add" "$([ $code -eq 2 ] && grep -Fq -- "Lessons: offered <n> on <yyyy-mm-dd>, or Lessons: none to offer" <<<"$err"; echo $?)" "exit $code: $err"
LESSONS="Lessons: none to offer"; pr logic "Lane: logic" "## Done when, proven" "$PROOF"
expect "wrap: none to offer needs a reason" "$([ $code -eq 2 ] && grep -q "no Lessons line" <<<"$err"; echo $?)" "exit $code: $err"
LESSONS=""; ASSUMED=$'## A1\n- Verdict:'; pr quick-fix "Lane: quick fix"
expect "wrap: a quick fix owes neither" "$code" "$err"
LESSONS="Lessons: none to offer, nothing new came up"; ASSUMED=""
# 4a-01. a verdict handed to Claude is marked in the PR (U57)
ASSUMED=$'## A1\n- Choice: rows sort by date\n- Verdict: right, Claude\'s call\n\n## A2\n- Choice: 50 rows a page\n- Verdict: right'
CALL=$'Claude\'s call: A1 right. Handed over: "you should have all the context by now"'
pr logic "Lane: logic" "## Done when, proven" "$PROOF" "$CALL"
expect "call: a verdict handed to Claude, marked in the body with the owner's words, goes through" "$code" "$err"
pr logic "Lane: logic" "## Done when, proven" "$PROOF"
expect "call: a verdict handed to Claude with no Claude's call line naming it is blocked, with the line to add" "$([ $code -eq 2 ] && grep -Fq -- "- wrap: A1's verdict is Claude's call, and the body has no 'Claude's call:' line naming A1." <<<"$err"; echo $?)" "exit $code: $err"
pr logic "Lane: logic" "## Done when, proven" "$PROOF" "Claude's call: A1 right."
expect "call: a Claude's call line that doesn't quote the owner is blocked" "$([ $code -eq 2 ] && grep -Fq -- "doesn't quote what the owner said when they handed it over: Claude's call: A1 right." <<<"$err"; echo $?)" "exit $code: $err"
ASSUMED=""; pr logic "Lane: logic" "## Done when, proven" "$PROOF" $'Claude\'s call: went past the 350-line stop line at 377 lines. Handed over: "keep going, I trust you"'
expect "call: a stop line handed to Claude, marked with the owner's words, goes through" "$code" "$err"

# 4a-00. a hand check handed to the owner was run first by Claude, from a named state, with a tab on every step (U42)
OWE_HAND='- "a return can never be lost": only checked against a fake, so close one on a real phone at the live desk by hand. Owner: Bernardo, this lane.'
hand() { pr quick-fix "Lane: quick fix" "## Owed" "" "$OWE_HAND" ""; }
hand
expect "hand: a hand check run first, from a named state, with tabs on its steps, goes through" "$code" "$err"
HANDCHECK=""; hand
expect "hand: owing a hand check with no Hand check section is blocked" "$([ $code -eq 2 ] && grep -Fq "and the body has no '## Hand check' section. Run it yourself first" <<<"$err"; echo $?)" "exit $code: $err"
HANDCHECK=${HC_OK/Run first: Claude, 2026-12-19 20:10, in Bernardo\'s browser$'\n'/}; hand
expect "hand: one that doesn't say who ran it first and when is blocked" "$([ $code -eq 2 ] && grep -Fq "doesn't say it was run first" <<<"$err"; echo $?)" "exit $code: $err"
HANDCHECK=${HC_OK/Start: signed out, in a fresh window$'\n'/}; hand
expect "hand: one that names no starting state is blocked" "$([ $code -eq 2 ] && grep -Fq "doesn't name the state it starts from" <<<"$err"; echo $?)" "exit $code: $err"
HANDCHECK=${HC_OK/2. \[Tab A\] See/2. See}; hand
expect "hand: a step with no tab is blocked, named by number" "$([ $code -eq 2 ] && grep -Fq "step 2 doesn't name its tab" <<<"$err"; echo $?)" "exit $code: $err"
HANDCHECK=""; pr quick-fix "Lane: quick fix" "## Owed" "" "- The grain tile lands with S5. Owner: S5, this lane." ""
expect "hand: an Owed line that hands nobody a check owes no section" "$code" "$err"
HANDCHECK=$HC_OK
# 4a-01. a budget for the owed list (U55): a person gets only a real phone, by ear or real time; Claude logs its run
pr quick-fix "Lane: quick fix" "## Owed" "" '- "a return can never be lost": only checked against a fake, so close one on the live desk by hand. Owner: Bernardo, this lane.' ""
expect "budget: a person handed a check Claude could run in mock mode is blocked" "$([ $code -eq 2 ] && grep -Fq "hands a person a check that isn't on a real phone, by ear or in real time" <<<"$err"; echo $?)" "exit $code: $err"
for kind in "on a real phone" "by ear, with the sound on" "in real time, after the limit lifts at midnight"; do
    pr quick-fix "Lane: quick fix" "## Owed" "" "- Hear the save chime: try it $kind by hand. Owner: Bernardo, this lane." ""
    expect "budget: a person's check $kind goes through" "$code" "$err"
done
HANDCHECK=""
pr quick-fix "Lane: quick fix" "## Owed" "" '- "a return can never be lost": only checked against a fake, so I closed one signed in, mock run 2026-12-21: the rental stayed on the list. Owner: Claude, this lane.' ""
expect "budget: Claude's own run, logged in the line, needs no Hand check section" "$code" "$err"
pr quick-fix "Lane: quick fix" "## Owed" "" '- "a return can never be lost": only checked against a fake, so close one signed in by hand. Owner: Claude, this lane.' ""
expect "budget: Claude's check with no logged run is blocked" "$([ $code -eq 2 ] && grep -Fq "gives Claude a check with no result" <<<"$err"; echo $?)" "exit $code: $err"
HANDCHECK=$HC_OK

# 4a. every Owed line names its owner and lane (U33)
owed() { pr quick-fix "Lane: quick fix" "## Owed" "" "$@"; }
says() { [ $code -eq 2 ] && [ "$(grep -c '^- ' <<<"$err")" -eq 1 ] && grep -Fq -- "$1" <<<"$err"; } # exactly this reason
owed "- A look at the bar on a phone. Owner: Bernardo, this lane." "- The grain tile (Owner: S5, this lane)"
expect "owed: lines that name an owner and this lane go through" "$code" "$err"
owed "- A look at the bar on a phone."
expect "owed: a line with no owner is blocked" "$(says "doesn't say who owes it: - A look at the bar on a phone."; echo $?)" "exit $code: $err"
owed "- A look at the bar on a phone. Owner: Bernardo."
expect "owed: an owner with no lane is blocked" "$(says "doesn't say who owes it"; echo $?)" "exit $code: $err"
owed "- A look at the bar on a phone. Owner: someone, this lane."
expect "owed: someone is nobody" "$(says "doesn't say who owes it"; echo $?)" "exit $code: $err"
owed "The bar still needs a look."
expect "owed: a line that isn't a bullet needs its owner too" "$(says "doesn't say who owes it"; echo $?)" "exit $code: $err"
owed "Nothing."
expect "owed: nothing owed is fine" "$code" "$err"
LINE="- The quote's attribution [1.5] becomes a field. Owner: the next cms build, cms lane."
owed "$LINE"
expect "owed: a line for a lane with no status file is blocked, and names the file to write" "$(says "Write docs/atelier-status-cms.md"; echo $?)" "exit $code: $err"
CMS="- Something else. Owner: Bernardo, this lane."
owed "$LINE"
expect "owed: a line that isn't in the other lane's status file is blocked" "$(says "isn't in docs/atelier-status-cms.md"; echo $?)" "exit $code: $err"
CMS=$LINE
owed "$LINE"
expect "owed: with the line in that file it goes through, and the status commit makes nothing stale" "$code" "$err"
CMS=""
pr logic "Lane: logic" "## Done when, proven" "" "## Owed" '- "42 rows": later. Owner: Bernardo, this lane.'
expect "owed: the owner doesn't stand in for the reason" "$([ $code -eq 2 ] && grep -q 'a reason under three words' <<<"$err"; echo $?)" "exit $code: $err"

# 4a-2. every lane leaves a finding, and it is in the host's file (U31)
WORDS='a fixed bar hides the focused field [on a phone]. Instead: scroll it into view.'
found() { FOUND=$1; pr quick-fix "Lane: quick fix"; FOUND="Finding: none, nothing new here"; }
found "No finding line."
expect "found: a quick fix with no Finding line is blocked" "$(says "no line starting 'Finding:'"; echo $?)" "exit $code: $err"
FOUND="No finding line."
pr logic "Lane: logic" "## Done when, proven" "$PROOF"
expect "found: so is a logic build" "$(says "no line starting 'Finding:'"; echo $?)" "exit $code: $err"
found "Finding: none."
expect "found: a none needs its reason" "$(says "a none needs its reason"; echo $?)" "exit $code: $err"
found "Finding: <what bit>"
expect "found: a placeholder is blocked" "$(says "still holds a <placeholder>"; echo $?)" "exit $code: $err"
found "Finding: fixed it"
expect "found: two words are not a finding" "$(says "say what bit"; echo $?)" "exit $code: $err"
found "Finding: $WORDS"
expect "found: a finding with no file in the repo is blocked, and the message names the file" "$(says "isn't in this branch's findings file"; echo $?)" "exit $code: $err"
KEPT="- 2026-12-17, quick fix: something else bit here."
found "Finding: $WORDS"
expect "found: a file without these words doesn't count" "$(says "isn't in this branch's findings file"; echo $?)" "exit $code: $err"
KEPT="- 2026-12-17, quick fix: $WORDS"; KEPT_ONLY_ON_DISK=1
found "Finding: $WORDS"
expect "found: a line nobody committed doesn't count" "$(says "isn't in this branch's findings file"; echo $?)" "exit $code: $err"
KEPT_ONLY_ON_DISK=""
found "Finding: $WORDS"
expect "found: committed word for word it goes through, and that commit makes nothing stale" "$code" "$err"
found "Finding: $WORDS"$'\n'"Finding: and a second one that was never kept"
expect "found: each of two findings is checked" "$(says "a second one that was never kept': it isn't in"; echo $?)" "exit $code: $err"
KEPT_IN=docs/atelier-findings/feat-x.md
found "Finding: $WORDS"
expect "found: a file of the branch's own counts too, and that commit makes nothing stale either (U116)" "$code" "$err"
KEPT_IN=""
# 4a-3. a reversal is logged in the body and the file (U32)
ROW='| 2026-12-16 10:48 | Photo layout: built B, the owner picked A [centred] | preview, before merge | 2 minutes of CSS |'
flip() { pr quick-fix "Lane: quick fix" "## Reversals" "" "| When | What flipped | Caught at | Cost |" "|---|---|---|---|" "$1"; }
KEPT=""
flip "$ROW"
expect "flip: a row that isn't in the findings file is blocked" "$(says "isn't in this branch's findings file. Add the row"; echo $?)" "exit $code: $err"
KEPT=$ROW
flip "$ROW"
expect "flip: with the same row committed it goes through" "$code" "$err"
KEPT_IN=docs/atelier-findings/feat-x.md
flip "$ROW"
expect "flip: so does the row in a file of the branch's own (U116)" "$code" "$err"
KEPT_IN=""
KEPT='| 2026-12-16 10:48 | Photo layout |  | 2 minutes |'
flip "$KEPT"
expect "flip: a row with an empty cell is blocked" "$(says "needs four filled cells"; echo $?)" "exit $code: $err"
KEPT=""

FLOOR=""
pr quick-fix "Lane: quick fix"
expect "floor: a quick fix with no Floor section is blocked, one reason per line of it" "$([ $code -eq 2 ] && [ "$(grep -c '^- floor: ' <<<"$err")" -eq 6 ]; echo $?)" "exit $code: $err"
FLOOR=$GOOD_FLOOR

# 4a-4. a promise holds on what ships, and one checked only on a fake leaves a hand check (U26)
at() { GIT_COMMITTER_DATE="2026-12-16T$1:00:00Z" git -C "$2" -c user.name=t -c user.email=t@t commit -q --allow-empty -m "$1"; }
LOST="a return can never be lost"
CHECKS="  Check: \`test ! -e broken\` | against: fake"
BREAK="" SKIP="" LATE="" LOCK=""
promised() { # the SPEC's promise, then the real promise-check.sh on the committed files
    printf '## User and core tension\n\nSpeed wins.\n\nPromises:\n\n- %s\n%s\n' "$LOST" "$CHECKS" >>"$1/SPEC.md"
    [ -z "$LOCK" ] || printf '%s\n' "$LOCK" >"$1/.atelier/promise-lock.json"
    [ -z "$BREAK" ] || touch "$1/broken"
    git -C "$1" add SPEC.md; at 09 "$1"
    [ -n "$SKIP" ] || (cd "$1" && "$G/promise-check.sh" SPEC.md) >/dev/null 2>&1
    [ -z "$LATE" ] || { echo x >"$1/later"; git -C "$1" add later; GIT_COMMITTER_DATE="2099-01-01T00:00:00Z" git -C "$1" -c user.name=t -c user.email=t@t commit -qm later
        jq '.ranAt = "2099-01-02T00:00:00Z"' "$1/.atelier/tests.json" >"$ROOT/t" && cp "$ROOT/t" "$1/.atelier/tests.json"
        for n in e2e build; do jq '.ranAt = "2099-01-02T00:00:00Z"' "$1/.atelier/floor/$n.json" >"$ROOT/t" && cp "$ROOT/t" "$1/.atelier/floor/$n.json"; done; }
}
keeps() { PREP=promised; pr logic "Lane: logic" "## Done when, proven" "$PROOF" "$@"; PREP=""; }
HAND="- \"$LOST\": only checked against a fake, so I closed one signed in, mock run 2026-12-16: it stayed. Owner: Claude, this lane."
keeps "## Owed" "$HAND"
expect "promise: one that holds, with its hand check owed, goes through" "$code" "$err"
keeps
expect "promise: checked only on a fake, with nothing owed, is blocked and the line to add is given" "$(says "Add: - \"$LOST\": only checked against a fake"; echo $?)" "exit $code: $err"
keeps "- \"$LOST\": \`npm test\` printed \`1 passed\`"
expect "promise: a green run on a fake doesn't stand in for the hand check" "$(says "has no hand check for it"; echo $?)" "exit $code: $err"
CHECKS="$CHECKS"$'\n'"  Check: \`true\` | against: real"
keeps
expect "promise: one real check is enough, and nothing is owed" "$code" "$err"
BREAK=1; keeps; BREAK=""
expect "promise: a broken one blocks the PR" "$(says "\"$LOST\" is broken, \`test ! -e broken\` exited 1"; echo $?)" "exit $code: $err"
SKIP=1; keeps; SKIP=""
expect "promise: checks nobody ran block the PR" "$(says "nothing recorded the SPEC's checks"; echo $?)" "exit $code: $err"
LATE=1; keeps; LATE=""
expect "promise: checks run before the last commit block the PR" "$(says "promises: the checks were recorded before the last commit"; echo $?)" "exit $code: $err"
CHECKS="  Check: read, not checked"; keeps
expect "promise: one that is only read asks nothing of the gate" "$code" "$err"
CHECKS="  Check: \`test ! -e broken\` | against: real"
LOCK='[{"promise":"a return can never be lost","command":"test ! -e broken","against":"fake"}]'; keeps; LOCK=""
expect "promise: a check changed since the build opened blocks the PR, even when it holds (U41)" "$(says "the SPEC's checks changed since the build opened"; echo $?)" "exit $code: $err"
CHECKS="  Check: \`grep -q ranAt .atelier/tests.json\` | against: real"$'\n''  Kept when: "a failed save keeps the row"'; keeps
expect "promise: a green check whose test doesn't hold the SPEC's answer blocks the PR (U41)" "$(says "is checked by a test that doesn't hold the SPEC's Kept when words"; echo $?)" "exit $code: $err"
CHECKS="  Check: \`grep -q ranAt .atelier/tests.json\` | against: real"$'\n''  Kept when: "ranAt"'; keeps
expect "promise: a test that holds the SPEC's answer goes through (U41)" "$code" "$err"

# 4a-5. touch work owes a real phone, and an emulator isn't one (T4)
TOUCHED="src/bar.tsx" SAYS="el.addEventListener('touchstart', open)"
touched() { # main without the line, then the branch with it
    at 08 "$1"; git -C "$1" branch main
    mkdir -p "$1/$(dirname "$TOUCHED")"; echo "$SAYS" >"$1/$TOUCHED"; git -C "$1" add "$TOUCHED"; at 09 "$1"
}
phone() { PREP=touched; pr quick-fix "Lane: quick fix" "$@"; PREP=""; }
phone
expect "touch: a quick fix that changes touch, with no phone line, is blocked and names the file" "$(says "changes how touch works (src/bar.tsx)"; echo $?)" "exit $code: $err"
phone "## Owed" "- Touch on a real phone: open the bar with a thumb on the preview. against: preview. Owner: Bernardo, this lane."
expect "touch: with the phone owed it goes through" "$code" "$err"
phone "## Owed" "- Touch on a real phone: open the bar with a thumb. Owner: Bernardo, this lane."
expect "touch: the owed line says it only ran against a preview" "$(says "no line says a real phone has tried it"; echo $?)" "exit $code: $err"
phone "## Done when, proven" "- Touch on a real phone: Bernardo opened the bar on an iPhone 17. against: real"
expect "touch: a person who tried it on a phone settles it" "$code" "$err"
phone "## Done when, proven" "- Touch on a real phone: green in the Pixel emulator. against: real"
expect "touch: an emulator is never a phone" "$(says "an emulator is a preview, never a phone"; echo $?)" "exit $code: $err"
SAYS="export const label = 'Keep in touch'"; phone
expect "touch: the word alone is not touch work" "$code" "$err"
SAYS="el.addEventListener('touchstart', open)"; TOUCHED="e2e/bar.spec.ts"; phone
expect "touch: a test that taps is not touch work" "$code" "$err"

# 4b. the floor itself, through floor-check.sh
F=$(newrepo); echo x >"$F/a"; git -C "$F" add a
GIT_COMMITTER_DATE=2026-12-16T09:00:00Z git -C "$F" -c user.name=t -c user.email=t@t commit -qm one
mkdir -p "$F/.atelier"; echo '{"spec":"SPEC.md","lane":"sketch-first"}' >"$F/.atelier/session.json"
printf '## Visual baseline\n\nSketch: none, nothing new to see\n' >"$F/SPEC.md"
# floor <sed expression>: check the good section with one thing changed. Sets code and out.
floor() {
    sed "$1" <<<"$GOOD_FLOOR" >"$F/.atelier/floor.md"
    (cd "$F" && "$G/floor-check.sh") >"$ROOT/out" 2>&1; code=$?; out=$(cat "$ROOT/out")
}
# exactly this reason, then the one line that says what the check accepts
only() { [ $code -eq 1 ] && [ "$(grep -c '^- floor: ' <<<"$out")" -eq 1 ] && [ "$(wc -l <<<"$out")" -eq 2 ] && grep -Fq -- "$1" <<<"$out" && [ "$(tail -n 1 <<<"$out" | cut -c1-9)" = "Accepts: " ]; }
reset() { record "$F" e2e "npm run e2e"; record "$F" build "npm run build"; rm -f "$F/.atelier/floor/carry.json"; }
reset
floor ''; expect "floor: six filled lines and two passing records are ok" "$([ $code -eq 0 ] && [ "$out" = "floor: ok" ]; echo $?)" "exit $code: $out"
floor '/^- Could not test/d'; expect "floor: what could not be tested has to be said" "$(only '- floor: Could not test: no line'; echo $?)" "$out"
floor 's/a real phone/nothing/'; expect "floor: a bare nothing is refused" "$(only 'Could not test: a none needs its reason'; echo $?)" "$out"
floor 's/a real phone/nothing, all of it ran here/'; expect "floor: nothing with a reason is ok" "$code" "$out"
floor 's/a page made.*/<what>/'; expect "floor: a placeholder is refused" "$(only 'Throwaway content: the line still holds'; echo $?)" "$out"
floor 's/`npm run e2e` passed/none, this repo has no browser tests/'; expect "floor: no e2e in the host is ok with its reason" "$code" "$out"
floor 's/`npm run build`/`npm run dev`/'; expect "floor: a command nobody recorded is refused" "$(only "doesn't name the command that was recorded"; echo $?)" "$out"
record "$F" e2e "npm run e2e" 1
floor ''; expect "floor: a failing e2e is refused" "$(only 'Gate e2e: `npm run e2e` was recorded failing'; echo $?)" "$out"
reset; rm "$F/.atelier/floor/build.json"
floor ''; expect "floor: a build nobody ran is refused" "$(only 'Production build: nothing recorded it'; echo $?)" "$out"
reset; floor 's/none, only site files changed/the cms, `npm run gate:cms` passed/'
expect "carry: the other lane's gate has to be recorded" "$(only 'Carry: nothing recorded it'; echo $?)" "$out"
record "$F" carry "npm run gate:cms"; floor 's/none, only site files changed/the cms, `npm run gate:cms` passed/'
expect "carry: with that gate recorded it is ok" "$code" "$out"
printf '## Visual baseline\n\nSketch: docs/sketches/edit-bar/\n' >"$F/SPEC.md"
floor ''; expect "floor: no sketch check is refused when the SPEC names one" "$(only 'Sketch: the SPEC names the sketch in docs/sketches/edit-bar'; echo $?)" "$out"
floor 's/none, no sketch for this/matches docs\/sketches\/edit-bar/'; expect "floor: the sketch check said is ok" "$code" "$out"
echo y >"$F/a"; GIT_COMMITTER_DATE=2026-12-16T11:00:00Z git -C "$F" -c user.name=t -c user.email=t@t commit -qam two
floor 's/none, no sketch for this/matches docs\/sketches\/edit-bar/'
expect "floor: a commit after the runs makes both stale" "$([ $code -eq 1 ] && [ "$(grep -c 'recorded before the last commit' <<<"$out")" -eq 2 ]; echo $?)" "$out"
(cd "$F" && "$G/run-tests.sh" --as e2e true && "$G/run-tests.sh" --as build false) >/dev/null 2>&1; code=$?
expect "floor: run-tests.sh --as records each check on its own, leaves tests.json alone and keeps the exit code" \
    "$([ $code -eq 1 ] && [ "$(jq -c '[.pass, .command]' "$F/.atelier/floor/e2e.json" "$F/.atelier/floor/build.json" | paste -sd' ' -)" = '[true,"true"] [false,"false"]' ] && [ ! -e "$F/.atelier/tests.json" ]; echo $?)" "exit $code"
(cd "$F" && "$G/run-tests.sh" --as lint true) >/dev/null 2>&1; code=$?
expect "floor: run-tests.sh --as takes no other name" "$([ $code -eq 2 ] && [ ! -e "$F/.atelier/floor/lint.json" ]; echo $?)" "exit $code"

# 5. open-pr-check.sh (T2, U86), with a gh that reads canned answers
mkdir -p "$ROOT/bin"
cat >"$ROOT/bin/gh" <<'STUB'
#!/bin/bash
[ "$1" = api ] || exit 1
case "$2" in
    *'/pulls?state=open'*'&page=1') cat "$GH/list.json" 2>/dev/null ;;
    *'/files?'*'&page=1') n=${2#*pulls/}; f="$GH/${n%%/*}.files"; [ -f "$f" ] && jq -R '{filename: .}' "$f" | jq -s . ;;
    */pulls/*) jq -r --argjson n "${2##*/}" '.[] | select(.number == $n) | .base.ref' "$GH/list.json" ;;
    *) echo '[]' ;;
esac
STUB
chmod +x "$ROOT/bin/gh"
export GH="$ROOT/gh"; mkdir -p "$GH"
opc() { (cd "$1" && shift && PATH="$ROOT/bin:$PATH" "$G/open-pr-check.sh" "$@") >"$ROOT/out" 2>&1; code=$?; out=$(cat "$ROOT/out"); }
row() { # <number> <branch> [<days since anyone touched it>] [<base>]
    jq -n --argjson n "$1" --arg b "$2" --argjson d "${3:-0}" --arg base "${4:-main}" '{number: $n, title: "PR \($n)", html_url: "https://x/pull/\($n)",
        head: {ref: $b, sha: "0000000000000000000000000000000000000000", repo: {full_name: "o/r"}}, base: {ref: $base, repo: {full_name: "o/r"}}, updated_at: (now - $d * 86400 - 60 | todateiso8601)}'
}
{ row 9 feat/b; row 7 feat/a; row 5 feat/x; } | jq -s . >"$GH/list.json"
printf 'src/Bar.tsx\nsrc/kit/Menu.tsx\n' >"$GH/9.files"; printf 'src/Bar.tsx\n' >"$GH/7.files"; printf 'src/Own.tsx\n' >"$GH/5.files"
r=$(newrepo); mkdir -p "$r/src"
opc "$r" src/Bar.tsx
expect "owner: a file an open PR touches stops, the first PR on top" "$([ $code -eq 1 ] && head -n 1 <<<"$out" | grep -q 'pull/7 .*src/Bar.tsx' && grep -q 'pull/9' <<<"$out"; echo $?)" "exit $code: $out"
opc "$r" src/kit/
expect "owner: a folder counts as every file in it" "$([ $code -eq 1 ] && grep -q 'src/kit/Menu.tsx' <<<"$out" && ! grep -q 'pull/7' <<<"$out"; echo $?)" "exit $code: $out"
opc "$r/src" Bar.tsx
expect "owner: paths are read from the current folder" "$([ $code -eq 1 ]; echo $?)" "exit $code: $out"
opc "$r" src/Bar src/Own.tsx
expect "owner: half a name is no match, the branch's own PR is left out, and it says what it read" "$([ $code -eq 0 ] && grep -q 'none of the 2 open PRs read' <<<"$out"; echo $?)" "exit $code: $out"
opc "$r" --pr 9
expect "owner: on a PR, one opened before it that shares a file stops it, by name" "$([ $code -eq 1 ] && grep -q 'pull/7 .*src/Bar.tsx' <<<"$out"; echo $?)" "exit $code: $out"
opc "$r" --pr 7
expect "owner: and the earlier one of the two goes ahead" "$([ $code -eq 0 ] && grep -q 'none of the 1 open PRs read' <<<"$out"; echo $?)" "exit $code: $out"
{ row 9 feat/b 0 feat/a; row 7 feat/a 0 feat/x; row 5 feat/x; } | jq -s . >"$GH/list.json"; printf 'src/Bar.tsx\n' >"$GH/5.files"
opc "$r" --pr 9
expect "owner: a stack doesn't block itself" "$([ $code -eq 0 ]; echo $?)" "exit $code: $out"
{ row 9 feat/b; row 7 feat/a 4; } | jq -s . >"$GH/list.json"
opc "$r" --pr 9
expect "owner: a PR nobody touched for three days holds nothing, and is named" "$([ $code -eq 0 ] && grep -q 'note: .*pull/7.*for 4 days' <<<"$out"; echo $?)" "exit $code: $out"
{ row 9 feat/b; row 7 feat/a 2; } | jq -s . >"$GH/list.json"; opc "$r" --pr 9
expect "owner: two days is still held" "$([ $code -eq 1 ]; echo $?)" "exit $code: $out"
printf 'CHANGELOG.md\ndocs/atelier-findings.md\ndocs/atelier-findings/feat-a.md\npackage-lock.json\n' | tee "$GH/7.files" >"$GH/9.files"; opc "$r" --pr 9
expect "owner: the lists every build adds a line to are free" "$([ $code -eq 0 ]; echo $?)" "exit $code: $out"
rm "$GH/9.files"; opc "$r" src/Other.tsx
expect "owner: a PR it couldn't read is named, not passed over" "$([ $code -eq 0 ] && grep -q 'not checked.*pull/9' <<<"$out" && grep -q 'none of the 1 open PRs read' <<<"$out"; echo $?)" "exit $code: $out"
rm "$GH/list.json"; opc "$r" src/Bar.tsx
expect "owner: offline goes on and says it wasn't checked" "$([ $code -eq 0 ] && grep -q '^open-pr-check: not checked' <<<"$out"; echo $?)" "exit $code: $out"

# 6. spec-status.sh (N13): a SPEC retires when its PR merges
ss() { out=$(cd "$S" && "$G/spec-status.sh" "$@" 2>&1); code=$?; }
save() { git -C "$S" add -A; git -C "$S" -c user.name=t -c user.email=t@t commit -qm "$1"; }
S=$(newrepo); mkdir -p "$S/docs/specs"; today=$(date +%F)
printf '# SPEC: old bar\n\n## Goal\n\nStatus: shipped is only a word here.\n' >"$S/docs/specs/old.md"
printf '# SPEC: new bar\n\n<!-- a note\nStatus: shipped in a comment\n-->\nReplaces: docs/specs/old.md\n\n## Goal\n\nA bar.\n' >"$S/docs/specs/new.md"
cp "$S/docs/specs/new.md" "$S/before.md"
save plans; git -C "$S" branch main; git -C "$S" checkout -q -b feat/new
ss docs/specs/new.md
expect "retire: a SPEC with no stamp is a plan, whatever its comments and body say" "$([ $code -eq 0 ] && grep -q 'is a plan' <<<"$out"; echo $?)" "exit $code: $out"
ss docs/specs/gone.md
expect "retire: a SPEC that isn't there is neither a plan nor history" "$([ $code -eq 2 ]; echo $?)" "exit $code: $out"
for bad in "docs/specs/new.md" "docs/specs/new.md twelve" "docs/specs/gone.md 12"; do
    ss --ship $bad
    expect "retire: no stamp without a SPEC and a PR number: $bad" "$([ $code -eq 2 ] && git -C "$S" diff --quiet; echo $?)" "exit $code: $out"
done
sed 's/old\.md/gone.md/' "$S/before.md" >"$S/docs/specs/new.md"; ss --ship docs/specs/new.md 12
expect "retire: a Replaces line that names no file stamps nothing, and is named" "$([ $code -eq 2 ] && grep -q "replaces docs/specs/gone.md, which isn't there" <<<"$out" && ! grep -q '^Status: shipped 2' "$S/docs/specs/new.md"; echo $?)" "exit $code: $out"
sed 's/old\.md/new.md/' "$S/before.md" >"$S/docs/specs/new.md"; ss --ship docs/specs/new.md 12
expect "retire: a SPEC can't replace itself" "$([ $code -eq 2 ] && ! grep -q '^Status: shipped 2' "$S/docs/specs/new.md"; echo $?)" "exit $code: $out"
cp "$S/before.md" "$S/docs/specs/new.md"; ss --ship docs/specs/new.md 12
expect "retire: --ship stamps the SPEC under its title and the one it replaces, and changes nothing else" \
    "$([ $code -eq 0 ] && [ "$(sed -n 3p "$S/docs/specs/new.md")" = "Status: shipped $today, PR #12" ] && [ "$(sed -n 3p "$S/docs/specs/old.md")" = "Status: superseded by docs/specs/new.md, $today, PR #12" ] \
        && [ "$(sed 2,3d "$S/docs/specs/new.md")" = "$(cat "$S/before.md")" ] && [ "$(grep -c '^stamped: ' <<<"$out")" -eq 2 ]; echo $?)" "exit $code: $out"
ss --ship docs/specs/new.md 13
expect "retire: a second --ship rewrites the line in place" "$([ $code -eq 0 ] && [ "$(sed -n 3p "$S/docs/specs/new.md")" = "Status: shipped $today, PR #13" ] && [ "$(sed 2,3d "$S/docs/specs/new.md")" = "$(cat "$S/before.md")" ]; echo $?)" "exit $code: $out"
save stamp; ss docs/specs/new.md
expect "retire: on the PR's own branch, before the merge, it is still the plan" "$([ $code -eq 0 ] && grep -q "isn't merged here yet" <<<"$out"; echo $?)" "exit $code: $out"
open "$S" docs/specs/new.md feat/new --lane logic
expect "retire: so a session can open on it, as /tend does" "$([ $code -eq 0 ] && [ "$(mark "$S" .spec)" = docs/specs/new.md ]; echo $?)" "exit $code: $err"
rm -rf "$S/.atelier"; ss docs/specs/old.md
expect "retire: a superseded SPEC is history at once, and it names its replacement" "$([ $code -eq 1 ] && grep -q 'superseded by docs/specs/new.md' <<<"$out"; echo $?)" "exit $code: $out"
ss --ship docs/specs/old.md 14
expect "retire: a superseded SPEC can't ship" "$([ $code -eq 2 ] && grep -q '^Status: superseded by' "$S/docs/specs/old.md"; echo $?)" "exit $code: $out"
git -C "$S" branch -f main feat/new; git -C "$S" checkout -q -b feat/later main
ss docs/specs/new.md
expect "retire: once merged, a shipped SPEC is history" "$([ $code -eq 1 ] && grep -q "shipped $today, PR #13. It is history" <<<"$out"; echo $?)" "exit $code: $out"
for f in new old; do
    open "$S" "docs/specs/$f.md" feat/later --lane logic
    expect "retire: no build opens on history ($f.md), and the refusal says why" "$([ $code -eq 1 ] && [ ! -e "$S/.atelier/session.json" ] && grep -q 'It is history' <<<"$err"; echo $?)" "exit $code: $err"
done

echo "lanes: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
