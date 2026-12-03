#!/bin/bash
# Atelier extras: five opt-in add-ons, each with its own on/off switch.
#
#   bash extras/extras.sh status             what's on, what's off
#   bash extras/extras.sh on  <name|all>     install one, or all five
#   bash extras/extras.sh off <name|all>     uninstall one, or all five
#   bash extras/extras.sh sync               re-apply what this machine had on
#                                            (setup.sh runs this)
#
# Names: cache-clock, brief-style, setup-audit, article-intake, planner-link
#
# "off" is a full uninstall from ~/.claude: it removes the links and settings
# entries "on" added and nothing else. The files stay in this repo, so "on"
# brings an extra back. settings.json is backed up before every change.
# What's on is remembered per machine in ~/.claude/atelier-extras.json.
#
# CLAUDE_HOME overrides ~/.claude (the tests point it at a temp folder).

set -u

REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
CLAUDE_DIR="${CLAUDE_HOME:-$HOME/.claude}"
SETTINGS="$CLAUDE_DIR/settings.json"
STATE="$CLAUDE_DIR/atelier-extras.json"

ALL="cache-clock brief-style setup-audit article-intake planner-link"

CACHE_CLOCK_DIR="$REPO_DIR/aurora-usage/cache-clock"
STYLE_SRC="$REPO_DIR/extras/output-styles/atelier-brief.md"
STYLE_NAME="Atelier Brief"
INBOX_HOOK="$REPO_DIR/extras/planner-link/inbox.sh"

if [ -r "$REPO_DIR/guardrails/backup-lib.sh" ]; then . "$REPO_DIR/guardrails/backup-lib.sh"; fi

die() { echo "extras: $*" >&2; exit 1; }

command -v jq >/dev/null 2>&1 || die "needs jq: brew install jq"

# A machine that never turned an extra on has nothing to sync: touch nothing.
if [ "${1:-}" = sync ] && [ ! -s "$STATE" ]; then exit 0; fi

mkdir -p "$CLAUDE_DIR"
[ -s "$SETTINGS" ] || echo '{}' > "$SETTINGS"
[ -s "$STATE" ] || echo '{}' > "$STATE"
jq . "$SETTINGS" >/dev/null 2>&1 || die "$SETTINGS is not valid JSON, left it alone. Fix it and re-run."

# Apply a jq filter to settings.json. Backs it up first, writes in place so a
# symlinked settings.json stays a symlink, and skips the write when nothing changed.
edit_settings() {
    local label=$1; shift
    local merged
    merged=$(jq "$@" "$SETTINGS") || die "couldn't update $SETTINGS"
    [ "$merged" = "$(jq . "$SETTINGS")" ] && return 0
    if type atelier_backup_copy >/dev/null 2>&1; then
        atelier_backup_copy "$SETTINGS" "extras-$label" >/dev/null || die "couldn't back up $SETTINGS, left it untouched"
    fi
    printf '%s\n' "$merged" > "$SETTINGS"
}

remember() { # remember <name> true|false
    local merged
    merged=$(jq --arg n "$1" --argjson v "$2" '.[$n] = $v' "$STATE") && printf '%s\n' "$merged" > "$STATE"
}

# Link a file or folder of this repo into a dir Atelier shares with other tools.
# Only ever replaces a link that already points into this repo.
link_in() {
    local src=$1 dir=$2 dest
    dest="$dir/$(basename "$src")"
    mkdir -p "$dir"
    if [ -L "$dest" ] && [[ "$(readlink "$dest")" == "$REPO_DIR/"* ]]; then
        ln -sfn "$src" "$dest"
    elif [ -e "$dest" ] || [ -L "$dest" ]; then
        echo "WARNING: $dest exists and isn't Atelier's, left it alone"
        return 1
    else
        ln -s "$src" "$dest"
    fi
}

unlink_ours() {
    local dest=$1
    if [ -L "$dest" ] && [[ "$(readlink "$dest")" == "$REPO_DIR/"* ]]; then rm "$dest"; fi
}

is_linked() { [ -L "$1" ] && [[ "$(readlink "$1")" == "$REPO_DIR/"* ]]; }

# --- one function per extra: <name>_on, <name>_off, <name>_is_on ---

cache_clock_on() {
    edit_settings cache-clock --arg d "$CACHE_CLOCK_DIR" '
        ((.env.CLAUDE_CODE_PLUGIN_DIRS // "") | split(":") | map(select(. != ""))) as $dirs
        | .env = ((.env // {}) + {CLAUDE_CODE_PLUGIN_DIRS: (if ($dirs | index($d)) then $dirs else $dirs + [$d] end | join(":"))})'
}
cache_clock_off() {
    edit_settings cache-clock --arg d "$CACHE_CLOCK_DIR" '
        if .env.CLAUDE_CODE_PLUGIN_DIRS then
            .env.CLAUDE_CODE_PLUGIN_DIRS = (.env.CLAUDE_CODE_PLUGIN_DIRS | split(":") | map(select(. != $d and . != "")) | join(":"))
        else . end'
}
cache_clock_is_on() {
    jq -e --arg d "$CACHE_CLOCK_DIR" '(.env.CLAUDE_CODE_PLUGIN_DIRS // "") | split(":") | index($d)' "$SETTINGS" >/dev/null
}

brief_style_on() {
    link_in "$STYLE_SRC" "$CLAUDE_DIR/output-styles" || return 1
    # Keep whatever style was set before, so "off" can put it back.
    local prior
    prior=$(jq -r '.outputStyle // ""' "$SETTINGS")
    if [ "$prior" != "$STYLE_NAME" ]; then
        local merged
        merged=$(jq --arg p "$prior" '.["brief-style-prior"] = $p' "$STATE") && printf '%s\n' "$merged" > "$STATE"
    fi
    edit_settings brief-style --arg s "$STYLE_NAME" '.outputStyle = $s'
}
brief_style_off() {
    local prior
    prior=$(jq -r '.["brief-style-prior"] // ""' "$STATE")
    edit_settings brief-style --arg s "$STYLE_NAME" --arg p "$prior" '
        if .outputStyle == $s then (if $p == "" then del(.outputStyle) else .outputStyle = $p end) else . end'
    unlink_ours "$CLAUDE_DIR/output-styles/$(basename "$STYLE_SRC")"
}
brief_style_is_on() {
    is_linked "$CLAUDE_DIR/output-styles/$(basename "$STYLE_SRC")" \
        && [ "$(jq -r '.outputStyle // ""' "$SETTINGS")" = "$STYLE_NAME" ]
}

setup_audit_on() { link_in "$REPO_DIR/skills/setup-audit" "$CLAUDE_DIR/skills"; }
setup_audit_off() { unlink_ours "$CLAUDE_DIR/skills/setup-audit"; }
setup_audit_is_on() { is_linked "$CLAUDE_DIR/skills/setup-audit"; }

article_intake_on() { link_in "$REPO_DIR/skills/article-intake" "$CLAUDE_DIR/skills"; }
article_intake_off() { unlink_ours "$CLAUDE_DIR/skills/article-intake"; }
article_intake_is_on() { is_linked "$CLAUDE_DIR/skills/article-intake"; }

planner_link_on() {
    link_in "$REPO_DIR/skills/checkpoint" "$CLAUDE_DIR/skills" || return 1
    edit_settings planner-link --arg c "$INBOX_HOOK" '
        .hooks.SessionStart = (
            ((.hooks.SessionStart // []) | map(select(([.hooks[]?.command] | index($c)) | not)))
            + [{matcher: "startup|resume|clear", hooks: [{type: "command", command: $c}]}])'
}
planner_link_off() {
    edit_settings planner-link --arg c "$INBOX_HOOK" '
        if .hooks.SessionStart then
            .hooks.SessionStart |= map(select(([.hooks[]?.command] | index($c)) | not))
            | if (.hooks.SessionStart | length) == 0 then del(.hooks.SessionStart) else . end
            | if (.hooks | length) == 0 then del(.hooks) else . end
        else . end'
    unlink_ours "$CLAUDE_DIR/skills/checkpoint"
}
planner_link_is_on() {
    is_linked "$CLAUDE_DIR/skills/checkpoint" \
        && jq -e --arg c "$INBOX_HOOK" '[.hooks.SessionStart[]?.hooks[]?.command] | index($c)' "$SETTINGS" >/dev/null
}

fn() { echo "${1//-/_}"; }

valid() { case " $ALL " in *" $1 "*) return 0 ;; esac; return 1; }

targets() {
    if [ "${1:-}" = all ]; then echo "$ALL"
    elif [ -n "${1:-}" ] && valid "$1"; then echo "$1"
    else die "unknown extra '${1:-}'. Pick one of: $ALL, or all"
    fi
}

status() {
    for n in $ALL; do
        if "$(fn "$n")_is_on"; then printf '  ● %-15s on\n' "$n"; else printf '  ○ %-15s off\n' "$n"; fi
    done
}

case "${1:-status}" in
    status)
        echo "Atelier extras on this machine:"
        status
        echo ""
        echo "Turn one off (full uninstall): bash $REPO_DIR/extras/extras.sh off <name>"
        ;;
    on|off)
        # Checked here, not in targets(): a die inside $(...) only ends the subshell.
        [ "${2:-}" = all ] || valid "${2:-}" || die "unknown extra '${2:-}'. Pick one of: $ALL, or all"
        for n in $(targets "${2:-}"); do
            if "$(fn "$n")_$1"; then
                remember "$n" "$([ "$1" = on ] && echo true || echo false)"
                echo "$n: $1"
            else
                echo "$n: not changed, see the warning above"
            fi
        done
        echo "Restart Claude Code (and the desktop app) to pick up the change."
        ;;
    sync)
        for n in $ALL; do
            want=$(jq -r --arg n "$n" '.[$n] // empty' "$STATE")
            [ "$want" = true ] && "$(fn "$n")_on" >/dev/null && echo "extras: $n on"
            [ "$want" = false ] && "$(fn "$n")_off" >/dev/null
        done
        true
        ;;
    *)
        die "usage: extras.sh status | on <name|all> | off <name|all> | sync"
        ;;
esac
