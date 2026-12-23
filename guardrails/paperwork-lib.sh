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
