#!/bin/bash
# planner-link inbox: a SessionStart hook. If the planner (a Claude chat or
# project thread with folder access to this repo) left a note at
# .atelier/planner-note.md, hand it to the new session as context, then file it
# under .atelier/planner-notes/ so it is delivered exactly once.
#
# Fails open: any problem means no note and exit 0, never a blocked session.
# ATELIER_PLANNER=off in the environment skips it for one session.

[ "${ATELIER_PLANNER:-on}" = off ] && exit 0
command -v jq >/dev/null 2>&1 || exit 0

input=$(cat 2>/dev/null)
cwd=$(printf '%s' "$input" | jq -r '.cwd // empty' 2>/dev/null)
[ -n "$cwd" ] || cwd=$PWD
root=$(git -C "$cwd" rev-parse --show-toplevel 2>/dev/null) || root=$cwd

note="$root/.atelier/planner-note.md"
[ -s "$note" ] || exit 0

body=$(cat "$note" 2>/dev/null) || exit 0
stamp=$(date +%Y%m%d-%H%M%S)
mkdir -p "$root/.atelier/planner-notes" 2>/dev/null || exit 0
filed="$root/.atelier/planner-notes/$stamp.md"
mv "$note" "$filed" 2>/dev/null || exit 0

context="The planner left a note for this session (filed at .atelier/planner-notes/$stamp.md). Read it before you start, treat it as the owner's plan for this session unless he says otherwise, and say in one line that you picked it up.

$body"

jq -n --arg c "$context" '{hookSpecificOutput: {hookEventName: "SessionStart", additionalContext: $c}}'
exit 0
