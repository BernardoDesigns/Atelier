#!/bin/bash
# PreToolUse hook for Write / Edit.
#
# When the target is a .tsx, .css, .svg or .html file, and the session is THE build
# session (<cwd>/.atelier/session.json exists and its sessionId equals the hook
# input's session_id; see session-lib.sh), adds the rule from each item of
# conventions.md to the model's context, plus a reminder to check the component
# manifest first. It only adds context. It never asks, denies or approves.
#
# Silent (exit 0, no output) for every other extension and for any session that
# isn't the build session: no marker, a marker bound to another session, a marker
# with no sessionId, unreadable hook input, input with no session_id. So it can't
# leak into unrelated work, even in the same checkout while a build is open.
#
# It injects one compact "C<n>: <rule>" line per item. conventions.md is read from the Atelier repo root (one level above this
# script). ATELIER_CONVENTIONS overrides the path; tests use it.
#
# Fails closed, in the build session only: a missing conventions.md when the hook
# would have fired exits 2 with a message on stderr. A missing session-lib.sh exits 2
# too, and install.sh wraps this script so a missing script exits 2 as well.
#
# Claude Code shows a hook's text whole up to 10,000 characters. Past that the model gets
# only the first 2,000 and a file path nobody asks it to open. So the list goes in parts
# that fit, one per edit, and then a one-line reminder, so a long build session doesn't
# fill with repeats. The stamp is .atelier/conventions-injected: the hook input's
# session_id (always present here: no session_id means this isn't the build session and
# the hook is already silent), with the number of rules sent so far after it while there
# are more to come.
#
# Reads only the hook JSON on stdin, <cwd>/.atelier/session.json, the stamp and
# conventions.md. Its one write is the stamp, inside .atelier/.

LIMIT=9500 # for the rules; the lines around them stay under the 500 left
REMINDER="Check the component manifest before creating any component. Check the manifest first: if a component exists, use it."

input=$(cat)

# shellcheck source=session-lib.sh
if ! . "$(dirname "$0")/session-lib.sh"; then
    echo "Atelier conventions injector: session-lib.sh is missing, so this is blocked. Restore it, or re-run guardrails/install.sh (--relax turns enforcement off)." >&2
    echo "Accepts: the same edit once guardrails/session-lib.sh is back." >&2
    exit 2
fi

jq -e . >/dev/null 2>&1 <<<"$input" || exit 0

target=$(jq -r '.tool_input.file_path // empty' <<<"$input")
cwd=$(jq -r '.cwd // empty' <<<"$input")
[ -n "$cwd" ] || cwd=$PWD

ext=$(printf '%s' "${target##*.}" | tr '[:upper:]' '[:lower:]')
case "$target" in
    *.*) ;;
    *) exit 0 ;;
esac
case "$ext" in
    tsx|css|svg|html) ;;
    *) exit 0 ;;
esac

atelier_is_build_session "$cwd/.atelier/session.json" "$input" || exit 0

# Once every part has gone in, later edits get a one-line reminder.
stamp="$cwd/.atelier/conventions-injected"
sid=$(jq -r '.session_id' <<<"$input")
seen=0
sent=0
if [ -f "$stamp" ]; then
    was=$(cat "$stamp" 2>/dev/null)
    if [ "$was" = "$sid" ]; then
        seen=1
    elif [[ "${was% *}" = "$sid" && "${was##* }" =~ ^[0-9]+$ ]]; then
        sent=${was##* }
    fi
fi
if [ "$seen" -eq 1 ]; then
    jq -n --arg ctx "Atelier conventions (conventions.md) are already in context for this session. Check the manifest before creating any component." '{
        hookSpecificOutput: {
            hookEventName: "PreToolUse",
            additionalContext: $ctx
        }
    }'
    exit 0
fi

conv=${ATELIER_CONVENTIONS:-"$(dirname "$0")/../conventions.md"}
if [ ! -r "$conv" ]; then
    echo "Atelier conventions injector: conventions.md not found at $conv. Restore it, or turn enforcement off with guardrails/install.sh --relax." >&2
    echo "Accepts: the same edit once conventions.md is back at that path." >&2
    exit 2
fi

# conventions.md items are blocks: a "### C<n>" heading, then the rule on the next
# non-blank line, then Source / Check / Status / Verify lines. Emit one compact
# "C<n>: <rule>" line per item and nothing else (not the intro, not the metadata).
# A list over the cap is cut at a whole item, and the next edit gets the part after it.
# With no "### C<n>" headings at all, fall back to the first $LIMIT characters.
items=$(awk '/^### C[0-9]+[[:space:]]*$/ { id = $2; want = 1; next }
             want && NF { sub(/^[[:space:]]+/, ""); print id ": " $0; want = 0 }' "$conv")
head="Atelier conventions (conventions.md):"
[ "$sent" -eq 0 ] || head="Atelier conventions (conventions.md), continued:"
mark=$sid
if [ -n "$items" ]; then
    text="$head"
    n=0
    while IFS= read -r line; do
        n=$((n + 1))
        [ "$n" -gt "$sent" ] || continue
        if [ $(( ${#text} + ${#line} + 1 )) -gt "$LIMIT" ] && [ "$n" -gt $((sent + 1)) ]; then
            mark="$sid $((n - 1))"
            text="$text
[more rules follow with your next edit; conventions.md has them all]"
            break
        fi
        text="$text
$line"
    done <<<"$items"
else
    text="$head
$(cat "$conv")"
    if [ "${#text}" -gt "$LIMIT" ]; then
        text="${text:0:$LIMIT}
[truncated, see conventions.md for the rest]"
    fi
fi
text="$text

$REMINDER"

printf '%s\n' "$mark" >"$stamp" 2>/dev/null

jq -n --arg ctx "$text" '{
    hookSpecificOutput: {
        hookEventName: "PreToolUse",
        additionalContext: $ctx
    }
}'
exit 0
