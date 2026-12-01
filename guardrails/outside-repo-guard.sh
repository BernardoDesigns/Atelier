#!/bin/bash
# PreToolUse hook for Write / Edit / NotebookEdit.
#
# The question is asked about the FILE, not about where the session started. The
# file's nearest existing parent folder is the one git is asked about, so a new
# file in a new folder works, and so does a linked worktree (where .git is a
# file, which git reads itself).
#
# Stays silent, so the normal permission flow applies (git can recover tracked
# files), when the file is:
#   - under the session's own repo or worktree root, or
#   - in a git work tree and the session started outside any repo, or
#   - in a git work tree of the same repository as the session (the main
#     checkout and its linked worktrees count as one repository).
# Asks first, and shows the full resolved path, when the file is in no git work
# tree at all, or in a different repository from the one the session started in.
# Claude's own scratchpad (/private/tmp/claude-<uid>/) is exempt.
# Any path with a '..' segment asks, so it can't be used to step out of the repo.
#
# settings.json doesn't call this file directly. install.sh wraps it so that a
# missing or non-executable script blocks the write (exit 2) instead of failing
# open.
#
# Reads only the hook's JSON on stdin. No network, no keys, never auto-approves.
# If anything goes wrong it asks rather than letting the write through.

ask() {
    jq -n --arg reason "$1" '{
        hookSpecificOutput: {
            hookEventName: "PreToolUse",
            permissionDecision: "ask",
            permissionDecisionReason: $reason
        }
    }'
    exit 0
}

# Work tree root of the repo that holds <dir>, symlinks resolved. Empty if none.
toplevel() { # <existing dir>
    local r
    r=$(git -C "$1" rev-parse --show-toplevel 2>/dev/null) || return 1
    [ -n "$r" ] || return 1
    (cd "$r" 2>/dev/null && pwd -P)
}

# The repository's shared git dir. A linked worktree reports the main checkout's
# .git here, which is how the two are recognised as the same repository.
common_dir() { # <existing dir>
    local d
    d=$(git -C "$1" rev-parse --git-common-dir 2>/dev/null) || return 1
    [ -n "$d" ] || return 1
    [[ "$d" = /* ]] || d="$1/$d"
    (cd "$d" 2>/dev/null && pwd -P)
}

input=$(cat)
cwd=$(jq -r '.cwd // empty' <<<"$input" 2>/dev/null)
target=$(jq -r '.tool_input.file_path // .tool_input.notebook_path // empty' <<<"$input" 2>/dev/null)

[ -n "$target" ] || ask "Guardrail: couldn't read the target path, confirm this write."
[ -n "$cwd" ] || cwd=$PWD
[[ "$target" = /* ]] || target="$cwd/$target"

# Resolve symlinks via the nearest existing ancestor (the file may not exist
# yet). A link from ~/.claude into this repo counts as inside; a link from the
# repo pointing elsewhere counts as outside.
case "/$target/" in
    */../*) ask "Guardrail: path contains '..', confirm this write. Target: $target" ;;
esac
dir=$(dirname "$target")
rest=$(basename "$target")
while [ ! -d "$dir" ] && [ "$dir" != "/" ]; do
    rest="$(basename "$dir")/$rest"
    dir=$(dirname "$dir")
done
if [ -e "$target" ]; then
    resolved=$(realpath "$target" 2>/dev/null) || resolved=$target
    probe=$(dirname "$resolved")
else
    probe=$(cd "$dir" 2>/dev/null && pwd -P)
    resolved="${probe%/}/$rest"
fi

# Claude's own session scratchpad is exempt. Only that tree, nothing else in /tmp.
case "$resolved" in
    "/private/tmp/claude-$(id -u)"/*) exit 0 ;;
esac

# The session's repo, if it has one. The session folder can be gone (a removed
# worktree), so this walks up to the nearest folder that still exists too.
sdir=$cwd
while [ ! -d "$sdir" ] && [ "$sdir" != "/" ]; do
    sdir=$(dirname "$sdir")
done
session_root=$(toplevel "$sdir")

if [ -n "$session_root" ]; then
    case "$resolved" in
        "$session_root"/*) exit 0 ;;
    esac
fi

# The repo that holds the file itself.
target_root=""
[ -n "$probe" ] && [ -d "$probe" ] && target_root=$(toplevel "$probe")

if [ -z "$target_root" ]; then
    if [ -n "$session_root" ]; then
        ask "Guardrail: write outside the repo ($session_root). Target: $resolved"
    fi
    ask "Guardrail: not in a git repo, so this write isn't recoverable with git. Target: $resolved"
fi
case "$resolved" in
    "$target_root"/*) ;;
    *) ask "Guardrail: couldn't place this file in a git repo, confirm this write. Target: $resolved" ;;
esac

# No session repo to compare with: being in a git work tree is enough.
[ -n "$session_root" ] || exit 0

# Same repository as the session (main checkout and its worktrees): fine.
session_common=$(common_dir "$sdir")
target_common=$(common_dir "$probe")
if [ -n "$session_common" ] && [ "$session_common" = "$target_common" ]; then
    exit 0
fi

ask "Guardrail: write outside the repo ($session_root). It lands in another repo ($target_root). Target: $resolved"
