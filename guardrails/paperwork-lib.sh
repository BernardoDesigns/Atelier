#!/bin/bash
# paperwork-lib.sh: how a PR body's Lane, Owed and Floor are read. Sourced, never run.
#
# One reader for two places. dod-check.sh sources it for the PR gate, which also checks the
# lane marker and the recorded runs. pr-paperwork.sh sources it for the host's CI, which has
# only the body's words to go on. The host CI kit copies both files into the host repo
# (templates/ci/install.py), so they use nothing outside themselves: bash, awk, sed, tr, wc.

_dod_trim() { # <text>; prints it without leading or trailing whitespace
    local s=$1
    s="${s#"${s%%[![:space:]]*}"}"
    s="${s%"${s##*[![:space:]]}"}"
    printf '%s' "$s"
}

# The lanes a build can be opened in, as the PR body's Lane: line says them (disciplines/lanes.md).
DOD_LANE_WORDS='quick fix|logic|sketch first, heavy|sketch first'

# Every line under "## Owed" ends with who owes it and in which of the project's lanes:
# "Owner: <who>, <lane> lane." (disciplines/lanes.md, "What is owed"). Prints one row per line,
# <lane> US <line>, with BAD for the lane when the ending isn't there or names nobody. Read by
# _dod_owed, status-check.sh and dod_paperwork.
dod_owed_rows() { # <text>
    printf '%s\n' "$1" | tr -d '\r' | awk '
    /^## / { on = ($0 ~ /^## Owed[ \t]*$/); next }
    !on || /^[ \t]*$/ || /^(Merge danger|How to undo|Lessons):/ { next }
    {
      line = $0; sub(/[ \t]+$/, "", line); lane = "BAD"
      if (tolower(line) ~ /^(- )?(none|nothing)( is owed)?\.?$/) next
      if (match(line, /Owner: [^,<>:]+, [a-z0-9-]+ lane[.)]*$/)) {
        who = substr(line, RSTART + 7); l = who
        sub(/,.*/, "", who); sub(/^[^,]*, /, "", l); sub(/ lane.*/, "", l)
        if (tolower(who) !~ /^(tbd|someone|somebody|nobody|no one|none|unknown|whoever.*)$/) lane = l
      }
      printf "%s%c%s\n", lane, 31, line
    }'
}

# The six lines of the floor (disciplines/lanes.md, "The floor"): the name, then the key
# run-tests.sh --as records its command under, for the three that name a command.
DOD_FLOOR_LINES='Gate e2e|e2e
Production build|build
Throwaway content|
Sketch|
Carry|carry
Could not test|'

_dod_section() { # <heading> <text>; prints the lines under "## <heading>"
    printf '%s\n' "$2" | tr -d '\r' | awk -v want="$1" '/^## /{ sub(/^## /, ""); sub(/[ \t]+$/, ""); on = ($0 == want); next } on'
}

dod_floor_rest() { # <floor section> <name>; prints what the "- <name>:" line says
    _dod_trim "$(printf '%s\n' "$1" | sed -n "s/^- $2://p" | head -n 1)"
}

# Is a floor line filled, going by its words alone? Prints why not, or nothing.
dod_floor_paper() { # <name> <what the line says>
    local rest=$2
    if [ -z "$rest" ]; then
        echo "no line under '## Floor' that starts '- $1:' and says something"
    elif [[ $rest == *"<"*">"* ]]; then
        echo "the line still holds a <placeholder>"
    elif [[ $rest =~ ^(none|nothing)([,.[:space:]].*)?$ ]]; then
        rest=${rest#none}; rest=${rest#nothing}
        [ "$(printf '%s\n' "${rest#,}" | wc -w)" -ge 3 ] || echo "a none needs its reason, in three words or more"
    fi
}

# U66: the steps each lane runs beyond the floor (disciplines/lanes.md, "What each lane runs"). A
# quick fix has none. Each step is named once, on one of two lines, whoever opened the PR and
# however the work was done:
#   Steps run: <step>, <step>
#   Steps not run: <step>, <step>. Why: <three words or more>
# U69: two of them are owed by every build, with or without the build command, so no reason of
# Claude's own skips them. They stay on "Steps not run:" only beside one of these lines:
#   Nothing built: <three words or more>          (a PR with only a sketch, a SPEC or other docs)
#   Skipped on the owner's word: "<the owner's words>"
# A gap test that ran says how it went, so its numbers can be compared:
#   Gap test: <n> gaps, <n> answered              (or: Gap test: 0 gaps)
# U76: the log of guesses lives in .atelier/, which git ignores, so it goes with the machine that
# built it. A PR whose log ran says how long it is and lists it, or names the PR of the stack that does:
#   Assumptions: <n> logged                       (then one line each: - A1: <the choice>)
#   Assumptions: <n> logged, listed in #<PR>
# U104: the Critic's last pass can ask for a fix, and that fix was the one piece of code nobody read
# (F140; six Canon PRs said so in their own words). So a PR whose Critic ran says one of:
#   Last fix: read by a fresh Critic, <what it said>
#   Last fix: none, <three words or more>         (the last pass asked for no change)
# U109: a cloud container can't run the blind walk or the motion check against Storybook, and a
# sketch first PR built in one says so (the owner's pick, Dec 28 2026):
#   Not checked in the cloud: blind walk, motion check       (the light lane: motion check)
#   Not checked in the cloud: none, <three words or more>    (they ran, or there is no motion)
DOD_STEPS_ALWAYS='gap test, Critic'
DOD_STEPS_logic='SPEC, gap test, Builder, assumptions log, Critic'
DOD_STEPS_sketch_first='SPEC, gap test, Builder, assumptions log, renders, sketch check, Critic'
DOD_STEPS_sketch_first_heavy='SPEC, gap test, Builder, assumptions log, renders, walk, Critic'

# Prints one line per problem with the two lines, for a lane as the Lane: line says it.
dod_bad_steps() { # <lane words> <body>
    local steps ran skipped why list step lines gaps unnamed="" twice="" owed=""
    case "$1" in
        logic) steps=$DOD_STEPS_logic ;;
        "sketch first") steps=$DOD_STEPS_sketch_first ;;
        "sketch first, heavy") steps=$DOD_STEPS_sketch_first_heavy ;;
        *) return 0 ;;
    esac
    lines=$(printf '%s\n' "$2" | tr -d '\r')
    ran=$(_dod_trim "$(printf '%s\n' "$lines" | sed -n 's/^Steps run://p' | head -n 1)")
    skipped=$(_dod_trim "$(printf '%s\n' "$lines" | sed -n 's/^Steps not run://p' | head -n 1)")
    if [ -z "$ran" ] && [ -z "$skipped" ]; then
        echo "- steps: nothing says which of this lane's steps ran. Add both lines, with each of these on one of them: $steps. 'Steps run: <the ones that ran>' and 'Steps not run: <the rest>. Why: <the reason>'"
        return 0
    fi
    why=$(_dod_trim "$(printf '%s\n' "$skipped" | sed -n 's/.*[.] Why://p')")
    skipped=${skipped%%. Why:*}
    # ", <list>," in lower case, so a step is found whole.
    ran=", $(printf '%s' "${ran%.}" | tr '[:upper:]' '[:lower:]'),"; list=", $(printf '%s' "${skipped%.}" | tr '[:upper:]' '[:lower:]'),"
    while IFS= read -r step; do
        case "$ran" in *", $(printf '%s' "$step" | tr '[:upper:]' '[:lower:]'),"*) ;; *)
            case "$list" in *", $(printf '%s' "$step" | tr '[:upper:]' '[:lower:]'),"*) ;; *) unnamed="$unnamed${unnamed:+, }$step" ;; esac
            continue ;;
        esac
        case "$list" in *", $(printf '%s' "$step" | tr '[:upper:]' '[:lower:]'),"*) twice="$twice${twice:+, }$step" ;; esac
    done <<<"$(printf '%s\n' "$steps" | sed 's/, /\
/g')"
    [ -z "$unnamed" ] || echo "- steps: neither line names $unnamed. Put each on 'Steps run:' or on 'Steps not run:'"
    [ -z "$twice" ] || echo "- steps: both lines name $twice. A step ran or it didn't"
    case "$list" in ", ,"|", none,"|", nothing,") ;; *)
        [[ $why != *"<"*">"* ]] && [ "$(printf '%s\n' "$why" | wc -w)" -ge 3 ] || echo "- steps: 'Steps not run:' needs its reason. End it with: . Why: <three words or more>" ;;
    esac
    while IFS= read -r step; do
        case "$list" in *", $(printf '%s' "$step" | tr '[:upper:]' '[:lower:]'),"*) owed="$owed${owed:+ and }$step" ;; esac
    done <<<"$(printf '%s\n' "$DOD_STEPS_ALWAYS" | sed 's/, /\
/g')"
    if [ -n "$owed" ] && ! dod_may_skip "$lines" "$ran"; then
        echo "- steps: every build runs the gap test and the Critic, and this one skipped: $owed. Run what is missing. Or add: Nothing built: <three words or more>, when the PR holds only a sketch, a SPEC or other docs. Or add: Skipped on the owner's word: \"<their words>\""
    fi
    case "$ran" in *", gap test,"*)
        gaps=$(printf '%s\n' "$lines" | sed -nE 's/^(- )?Gap test: ([0-9]+) gaps?, ([0-9]+) answered\.?[[:space:]]*$/\2 \3/p; s/^(- )?Gap test: 0 gaps\.?[[:space:]]*$/0 0/p' | head -n 1)
        if [ -z "$gaps" ]; then
            echo "- steps: the gap test ran, and nothing says how it went. Add: Gap test: <n> gaps, <n> answered   (or: Gap test: 0 gaps)"
        elif [ "${gaps#* }" -gt "${gaps% *}" ]; then
            echo "- steps: the 'Gap test:' line says more answers than gaps (${gaps% *} gaps, ${gaps#* } answered). Fix the count"
        elif [ "${gaps% *}" -ne "${gaps#* }" ]; then
            echo "- steps: the gap test has gaps nobody answered (${gaps% *} gaps, ${gaps#* } answered). The owner answers each one before the build"
        fi ;;
    esac
    case "$ran" in *", assumptions log,"*) dod_bad_assumptions "$lines" ;; esac
    case "$ran" in *", critic,"*) dod_bad_last_fix "$lines" ;; esac
    dod_bad_cloud "$1" "$lines" "$ran"
}

# Is this a none with its reason, three words or more? "none, the last pass was clean" is.
_dod_none_why() { # <what the line says>
    [[ $1 =~ ^[Nn]one[,.:[:space:]] ]] && [[ $1 != *"<"*">"* ]] && [ "$(printf '%s\n' "${1#?one?}" | wc -w)" -ge 3 ]
}

# U104: prints one line when the body doesn't say that the last fix was read.
dod_bad_last_fix() { # <body>
    local said
    said=$(_dod_trim "$(printf '%s\n' "$1" | tr -d '\r' | sed -nE 's/^(- )?Last fix://p' | head -n 1)")
    _dod_none_why "$said" && return 0
    [[ $said != *"<"*">"* ]] && printf '%s\n' "$said" | grep -Eq '^[Rr]ead by a fresh Critic[,.:] *[^[:space:]]+' && return 0
    printf '%s\n' "$1" | grep -Eq "^Skipped on the owner[’']s word: [\"“][^<>]*[^<>[:space:]\"”][^<>]*[\"”]\.?[[:space:]]*$" && return 0
    echo "- last fix: nothing says a second reader saw the last fix. Give a fresh Critic that fix alone, with the finding it answers, then add: Last fix: read by a fresh Critic, <what it said>   (or, when the last pass asked for no change: Last fix: none, <three words or more>)"
}

# U109: prints one line when a sketch first build in a cloud container doesn't name what it couldn't check.
dod_bad_cloud() { # <lane words> <body> <", <steps that ran>,">
    local said want="motion check"
    [ "${CLAUDE_CODE_REMOTE:-}" = true ] || return 0
    case "$1" in "sketch first") ;; "sketch first, heavy") [[ $3 == *", walk,"* ]] || want="blind walk, motion check" ;; *) return 0 ;; esac
    said=$(_dod_trim "$(printf '%s\n' "$2" | sed -nE 's/^(- )?Not checked in the cloud://p' | head -n 1)")
    _dod_none_why "$said" && return 0
    [[ $said == *"motion check"* ]] && { [[ $want != blind* ]] || [[ $said == *"blind walk"* ]]; } && return 0
    echo "- cloud: this build ran in a cloud container, where the blind walk and the motion check don't run, and nothing says so. Add: Not checked in the cloud: $want   (or: Not checked in the cloud: none, <three words or more>)"
}

# U97: a new test that says refused, gone or not repeated is tried on a planted break, and the body says how it
# went (test-proof.sh show prints it). The owner's pick, Dec 28 2026: this warns and never blocks. Prints one
# warning, or nothing. On GitHub it shows as a yellow note on the check.
#   Test proof: <n> tests, <n> went red, <n> stayed green.     (then "- Stayed green: <name> ..." for each, with why)
#   Test proof: none, <three words or more>
dod_warn_test_proof() { # <lane words> <body>
    local said at="Warning:"
    case "$1" in logic|"sketch first"|"sketch first, heavy") ;; *) return 0 ;; esac
    [ "${GITHUB_ACTIONS:-}" != true ] || at="::warning title=Test proof::"
    printf '%s\n' "$2" | grep -Eq '^Nothing built:' && return 0
    said=$(_dod_trim "$(printf '%s\n' "$2" | tr -d '\r' | sed -nE 's/^(- )?Test proof://p' | head -n 1)")
    if ! _dod_none_why "$said" && ! printf '%s\n' "$said" | grep -Eq '^[0-9]+ tests?, [0-9]+ went red, [0-9]+ stayed green'; then
        echo "$at nothing says whether a new test for something refused, gone or not repeated can fail. Run the test proof (disciplines/test-proof.md in Atelier) and add the line test-proof.sh show prints. This doesn't stop the PR."
    elif printf '%s\n' "$2" | grep -Eq '^- Stayed green: .*<'; then
        echo "$at a test stayed green on a broken copy of the code, and its line doesn't say why it can't notice. This doesn't stop the PR."
    fi
}

# U98: the lane in a host whose Lane: line has words of its own, such as "Lane: site and cms, logic (the picker)".
# Prints the lane as DOD_LANE_WORDS has it, whichever is named first, or nothing.
dod_loose_lane() { # <body>
    printf '%s\n' "$1" | tr -d '\r' | grep -iE '^Lane:' | head -n 1 | tr '[:upper:]' '[:lower:]' | awk '{
        n = split("quick fix|logic|sketch first", w, "|"); best = 0
        for (i = 1; i <= n; i++) { at = index($0, w[i]); if (at && (!best || at < best)) { best = at; lane = w[i] } }
        if (lane == "sketch first" && substr($0, best) ~ /^sketch first, (on its )?heavy/) lane = "sketch first, heavy"
        if (best) print lane
    }'
}

# U76: prints one line when the log ran and the body doesn't carry it.
dod_bad_assumptions() { # <body>
    local said n listed
    said=$(printf '%s\n' "$1" | grep -E '^(- )?Assumptions: [0-9]+ logged(, listed in #[0-9]+)?\.?[[:space:]]*$' | head -n 1)
    if [ -z "$said" ]; then
        echo "- assumptions: the log ran, and it is gone once this machine is. Add: Assumptions: <n> logged, then one line each: - A1: <the choice>   (or: Assumptions: <n> logged, listed in #<PR>)"
        return 0
    fi
    case "$said" in *"listed in #"*) return 0 ;; esac
    n=$(printf '%s\n' "$said" | sed -E 's/^(- )?Assumptions: ([0-9]+) .*/\2/')
    listed=$(printf '%s\n' "$1" | grep -E '^- A[0-9]+: [^[:space:]<]' | sed -E 's/^- (A[0-9]+):.*/\1/' | sort -u | wc -l | tr -d ' ')
    [ "$n" -eq "$listed" ] || echo "- assumptions: the line says $n logged, and the body lists $listed. One line each: - A1: <the choice>"
}

# Does the body say why the two steps every build owes were skipped? (U69)
# "Nothing built:" can't stand beside a Builder that ran.
dod_may_skip() { # <body> <", <steps that ran>,">
    local why
    why=$(_dod_trim "$(printf '%s\n' "$1" | sed -n 's/^Nothing built://p' | head -n 1)")
    [[ $2 != *", builder,"* && $why != *"<"*">"* ]] && [ "$(printf '%s\n' "$why" | wc -w)" -ge 3 ] && return 0
    printf '%s\n' "$1" | grep -Eq "^Skipped on the owner[’']s word: [\"“][^<>]*[^<>[:space:]\"”][^<>]*[\"”]\.?[[:space:]]*$"
}

# The paperwork every PR carries, going by the body's words alone. Sets PAPERWORK_MISSING to one
# line per problem. What it cannot see: whether the lane is the one the build was opened in, and
# whether a command a floor line names was run. The PR gate checks both on the machine that built it.
# U57: a verdict or a stop line the owner handed to Claude is marked in the PR body, one line each:
#   Claude's call: <what Claude decided>. Handed over: "<the owner's words>"
# so the call shows where it was made. Prints each "Claude's call:" line that doesn't quote the
# owner's words, one per line.
DOD_CALL_RE="^Claude[’']s call: .*[^[:space:]].* Handed over: [\"“].*[^[:space:]].*[\"”]\\.?[[:space:]]*$"
dod_bad_calls() { # <body>
    printf '%s\n' "$1" | tr -d '\r' | grep -E "^Claude[’']s call:" | grep -Ev "$DOD_CALL_RE"
}

# C107 (U65): a prop, slot or variant that leaves a shared component is named in the PR body:
#   Contract change: <Component> drops <prop> | "<the owner's words>" | <yyyy-mm-dd hh:mm>
# Prints each "Contract change:" line in another shape. contract-check.py reads the same shape and
# checks it against the code, which this can't.
DOD_CONTRACT_RE='^(- )?Contract change: [^[:space:]]+ drops [^|]*[^|[:space:]] [|] ["“][^<>]*[^<>[:space:]"”][^<>]*["”] [|] [0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2}[[:space:]]*$'
dod_bad_contracts() { # <body>
    printf '%s\n' "$1" | tr -d '\r' | grep -E '^(- )?Contract change:' | grep -Ev "$DOD_CONTRACT_RE"
}

dod_paperwork() { # <body>
    local body lane line sec name key why
    PAPERWORK_MISSING=""
    body=$(printf '%s\n' "$1" | tr -d '\r')
    printf '%s\n' "$body" | grep -Eq "^Lane: ($DOD_LANE_WORDS)(\. .*)?[[:space:]]*$" || PAPERWORK_MISSING="- lane: no line that names the lane. Add one of: Lane: quick fix / Lane: logic / Lane: sketch first / Lane: sketch first, heavy"
    PAPERWORK_MISSING="$PAPERWORK_MISSING
$(dod_bad_steps "$(printf '%s\n' "$body" | sed -nE "s/^Lane: ($DOD_LANE_WORDS)(\. .*)?[[:space:]]*$/\1/p" | head -n 1)" "$body")"
    if ! printf '%s\n' "$body" | grep -q '^## Owed[[:space:]]*$'; then
        PAPERWORK_MISSING="$PAPERWORK_MISSING
- owed: no '## Owed' section. Add it, with one line per thing still owed, or the one line: none"
    elif [ -z "$(_dod_section Owed "$body" | tr -d '[:space:]')" ]; then
        PAPERWORK_MISSING="$PAPERWORK_MISSING
- owed: '## Owed' is empty. List what is still owed, or write the one line: none"
    fi
    while IFS="$(printf '\037')" read -r lane line; do
        [ "$lane" = BAD ] && PAPERWORK_MISSING="$PAPERWORK_MISSING
- owed: this line doesn't say who owes it: $line. End it with: Owner: <who>, this lane.   (or the other lane's name)"
    done < <(dod_owed_rows "$body")
    if ! printf '%s\n' "$body" | grep -q '^## Floor[[:space:]]*$'; then
        PAPERWORK_MISSING="$PAPERWORK_MISSING
- floor: no '## Floor' section. Add it with its six lines."
    else
        sec=$(_dod_section Floor "$body")
        while IFS='|' read -r name key; do
            why=$(dod_floor_paper "$name" "$(dod_floor_rest "$sec" "$name")")
            [ -z "$why" ] || PAPERWORK_MISSING="$PAPERWORK_MISSING
- floor: $name: $why."
        done <<<"$DOD_FLOOR_LINES"
    fi
    while IFS= read -r line; do
        [ -n "$line" ] && PAPERWORK_MISSING="$PAPERWORK_MISSING
- claude's call: this line doesn't quote what the owner said when they handed it over: $line. Write it as: Claude's call: <what Claude decided>. Handed over: \"<the owner's words>\""
    done <<<"$(dod_bad_calls "$body")"
    while IFS= read -r line; do
        [ -n "$line" ] && PAPERWORK_MISSING="$PAPERWORK_MISSING
- contract change: this line doesn't say who agreed and when: $line. Write it as: Contract change: <Component> drops <prop> | \"<the owner's words>\" | <yyyy-mm-dd hh:mm>"
    done <<<"$(dod_bad_contracts "$body")"
    PAPERWORK_MISSING=$(printf '%s\n' "$PAPERWORK_MISSING" | sed '/^$/d')
}
