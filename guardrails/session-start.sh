#!/bin/bash
# session-start.sh: SessionStart hook. Brings the installed Atelier up to date, unless a build is
# running, and says when the project's copied checks are old (U115).
#
# The owner kept forgetting to pull after a merge and built with old rules. /build stops on an old
# checkout, but work started any other way read whatever was there.
#
# In order:
#   1. live-check.sh compares ~/.claude/atelier with origin/main. Level: nothing to pull.
#   2. Behind, and a build is open anywhere on this machine: nothing is pulled, and it names the
#      build. Every command and gate reads the checkout live, so a pull would change the rules
#      under that build. The next session start tries again.
#   3. Behind, no build open: git merge --ff-only origin/main. Only a clean step forward on main:
#      never a stash, a reset or a merge commit. Refused by git: says so and changes nothing.
#   4. A change setup.sh has to install (a hook, a permission, an extra): says to run it, at every
#      start until it has run. setup.sh leaves its commit in ~/.claude/atelier-setup.
#   5. Checks in this project older than Atelier's last release: live-check.sh says so, through kit-check.sh.
#      Started in a folder that holds projects, as a cloud session is: in each of them.
#
# A build is open when a folder has .atelier/session.json: /build and /tend write it, /wrap and
# /tend take it away. The folders are the ones session-open.sh lists in ~/.claude/atelier-builds/,
# and the one this session starts in. A build that was never closed holds updates back, so the line
# says since when and how to close it.
#
# What it cannot see: a /build still in its questions, before the marker is written, and work that
# never opened a build.
#
# Input: the hook JSON on stdin (cwd). Output: the lines for the user (systemMessage), and the same with
# how to do the refresh for Claude (additionalContext). Silent when all is level. Always exits 0: a session always starts.
# Tests: bash guardrails/tests/session-start.sh.

here=$(cd "$(dirname "$0")" && pwd)
LC="$here/live-check.sh"
SETUP_FILES='^(setup\.sh|guardrails/(install\.sh|permissions-[a-z]+\.json)|mcp/(install\.sh|servers\.json)|extras/extras\.sh|render/package(-lock)?\.json|aurora-usage/aurora-hud/.*\.(swift|sh))$'

# open_build <folder>: the open build, in words, or nothing.
open_build() {
    local d since branch
    while IFS= read -r d; do
        [ -n "$d" ] && [ -f "$d/.atelier/session.json" ] || continue
        branch=$(jq -r '.branch // empty' "$d/.atelier/session.json" 2>/dev/null)
        since=$(python3 -c 'import os,sys,time; print(time.strftime("%b %d", time.localtime(os.path.getmtime(sys.argv[1]))))' "$d/.atelier/session.json" 2>/dev/null)
        echo "$d${branch:+ (branch $branch)}${since:+, last opened $since}"
        return 0
    done < <(echo "$1"; cat "${ATELIER_BUILDS_DIR:-$HOME/.claude/atelier-builds}"/* 2>/dev/null)
}

main() {
    command -v jq >/dev/null 2>&1 || return 0
    local cwd top dir said code build was now err done_at lines="" note=""
    cwd=$(jq -r '.cwd // empty' 2>/dev/null)
    cd "${cwd:-.}" 2>/dev/null || return 0
    top=$(git rev-parse --show-toplevel 2>/dev/null) || top=$PWD
    dir=$("$LC" --where 2>/dev/null) && [ -d "$dir" ] || return 0

    said=$("$LC" 2>/dev/null); code=$?
    if [ "$code" -ne 0 ]; then
        build=$(open_build "$top")
        was=$(git -C "$dir" rev-parse --short HEAD 2>/dev/null)
        if [ -n "$build" ]; then
            said="A newer Atelier is waiting. It wasn't pulled, because a build is open in $build. It updates at the first session start after that build is closed with /wrap."
        elif err=$(git -C "$dir" merge --ff-only --quiet origin/main 2>&1); then
            now=$(git -C "$dir" rev-parse --short HEAD)
            note="
For Claude: Atelier's files changed as this session started: if a command, agent or rule you already loaded differs from the file in ~/.claude/atelier, the file is right."
            said=$("$LC" 2>/dev/null)
            said="Atelier updated from $was to $now.${said:+
$said}"
        else
            said="Atelier is behind and couldn't update itself: $(grep -v '^[[:space:]]*$' <<<"$err" | head -n 1). Nothing was changed in $dir."
        fi
    fi
    [ -n "$said" ] && lines=$said

    done_at=$(cat "$HOME/.claude/atelier-setup" 2>/dev/null)
    if [ -n "$done_at" ] && git -C "$dir" diff --name-only "$done_at" HEAD 2>/dev/null | grep -qE "$SETUP_FILES"; then
        lines="$lines${lines:+
}This Atelier has a part that setup has to install. Run: bash $dir/setup.sh"
    fi

    [ -n "$lines" ] || return 0
    jq -n --arg user "$(grep -v '^For Claude: ' <<<"$lines")" --arg claude "$lines$note" \
        '{systemMessage: $user, hookSpecificOutput: {hookEventName: "SessionStart", additionalContext: $claude}}'
}

# On one line, so it is read whole before the pull above can replace this very file.
main; exit 0
