#!/bin/bash
# Tests for the Atelier extras: the on/off switchboard, the planner inbox hook
# and the setup-audit digest. Everything runs against a temp CLAUDE_HOME.
#
#   bash extras/tests/check.sh
set -u

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
EX="$ROOT/extras/extras.sh"
FAILS=0
PASSES=0

ok() { PASSES=$((PASSES + 1)); }
bad() { FAILS=$((FAILS + 1)); echo "FAIL: $*"; }
check() { if eval "$2"; then ok; else bad "$1"; fi; }

T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
export CLAUDE_HOME="$T/claude"
export ATELIER_BACKUP_TS=20260101-000000
mkdir -p "$CLAUDE_HOME"

# Sync on a machine that never used extras touches nothing.
bash "$EX" sync > /dev/null 2>&1
if [ -z "$(ls -A "$CLAUDE_HOME")" ]; then ok; else bad "sync with no state creates nothing"; fi

# A settings file with keys of the owner's that must survive every switch.
cat > "$CLAUDE_HOME/settings.json" <<'JSON'
{
  "model": "opus",
  "outputStyle": "Explanatory",
  "env": { "CLAUDE_CODE_PLUGIN_DIRS": "/some/other/mod", "FOO": "1" },
  "hooks": { "SessionStart": [ { "matcher": "startup", "hooks": [ { "type": "command", "command": "/theirs.sh" } ] } ] }
}
JSON
# Something that isn't ours, where a link would go.
mkdir -p "$CLAUDE_HOME/skills/article-intake"

S="$CLAUDE_HOME/settings.json"

bash "$EX" on all > "$T/on.out" 2>&1

check "cache-clock added to the mod folders, others kept" \
    "[ \"\$(jq -r .env.CLAUDE_CODE_PLUGIN_DIRS \"$S\")\" = \"/some/other/mod:$ROOT/aurora-usage/cache-clock\" ]"
check "other env keys kept" "[ \"\$(jq -r .env.FOO \"$S\")\" = 1 ]"
check "model kept" "[ \"\$(jq -r .model \"$S\")\" = opus ]"
check "output style switched" "[ \"\$(jq -r .outputStyle \"$S\")\" = 'Atelier Brief' ]"
check "output style linked" "[ -L \"$CLAUDE_HOME/output-styles/atelier-brief.md\" ]"
check "setup-audit linked" "[ -L \"$CLAUDE_HOME/skills/setup-audit\" ]"
check "checkpoint linked" "[ -L \"$CLAUDE_HOME/skills/checkpoint\" ]"
check "inbox hook added beside theirs" \
    "[ \"\$(jq '[.hooks.SessionStart[].hooks[].command] | length' \"$S\")\" = 2 ]"
check "a folder that isn't ours is left alone and reported" \
    "[ -d \"$CLAUDE_HOME/skills/article-intake\" ] && [ ! -L \"$CLAUDE_HOME/skills/article-intake\" ] && grep -q 'article-intake: not changed' \"$T/on.out\""
check "a backup was made" "ls \"$CLAUDE_HOME\"/settings.json.bak.* >/dev/null 2>&1"

# On twice changes nothing.
before="$(cat "$S")"
bash "$EX" on all > /dev/null 2>&1
check "on is idempotent" "[ \"\$(cat \"$S\")\" = \"\$before\" ]"

bash "$EX" status > "$T/status.out" 2>&1
check "status shows cache-clock on" "grep -q '● cache-clock' \"$T/status.out\""
check "status shows article-intake off" "grep -q '○ article-intake' \"$T/status.out\""

bash "$EX" off all > /dev/null 2>&1
check "off removes only our mod folder" "[ \"\$(jq -r .env.CLAUDE_CODE_PLUGIN_DIRS \"$S\")\" = /some/other/mod ]"
check "off restores the earlier output style" "[ \"\$(jq -r .outputStyle \"$S\")\" = Explanatory ]"
check "off removes the style link" "[ ! -e \"$CLAUDE_HOME/output-styles/atelier-brief.md\" ]"
check "off removes the skill links" "[ ! -e \"$CLAUDE_HOME/skills/setup-audit\" ] && [ ! -e \"$CLAUDE_HOME/skills/checkpoint\" ]"
check "off leaves their folder" "[ -d \"$CLAUDE_HOME/skills/article-intake\" ]"
check "off removes only our hook" \
    "[ \"\$(jq -r '[.hooks.SessionStart[].hooks[].command] | join(\",\")' \"$S\")\" = /theirs.sh ]"

# One on its own, then sync re-applies it.
bash "$EX" on cache-clock > /dev/null 2>&1
jq '.env.CLAUDE_CODE_PLUGIN_DIRS = "/some/other/mod"' "$S" > "$T/s" && cat "$T/s" > "$S"
bash "$EX" sync > /dev/null 2>&1
check "sync re-applies what was on" "bash \"$EX\" status | grep -q '● cache-clock'"
check "sync leaves what was off" "bash \"$EX\" status | grep -q '○ brief-style'"

if bash "$EX" on nonsense > /dev/null 2>&1; then bad "an unknown name fails"; else ok; fi

# --- planner inbox hook ---
R="$T/repo"
mkdir -p "$R/.atelier"
git -C "$R" init -q
printf 'Do the empty state next.\n' > "$R/.atelier/planner-note.md"
out="$(printf '{"cwd":"%s"}' "$R" | bash "$ROOT/extras/planner-link/inbox.sh")"
check "inbox hands over the note" "printf '%s' \"\$out\" | jq -e '.hookSpecificOutput.additionalContext | test(\"empty state next\")' >/dev/null"
check "inbox files the note" "[ ! -e \"$R/.atelier/planner-note.md\" ] && ls \"$R\"/.atelier/planner-notes/*.md >/dev/null 2>&1"
out2="$(printf '{"cwd":"%s"}' "$R" | bash "$ROOT/extras/planner-link/inbox.sh")"
check "no note, no output" "[ -z \"\$out2\" ]"
printf 'x\n' > "$R/.atelier/planner-note.md"
out3="$(printf '{"cwd":"%s"}' "$R" | ATELIER_PLANNER=off bash "$ROOT/extras/planner-link/inbox.sh")"
check "ATELIER_PLANNER=off skips it" "[ -z \"\$out3\" ] && [ -e \"$R/.atelier/planner-note.md\" ]"
out4="$(printf 'not json' | bash "$ROOT/extras/planner-link/inbox.sh"; echo "exit=$?")"
check "bad input fails open" "printf '%s' \"\$out4\" | grep -q 'exit=0'"

# --- setup-audit digest ---
P="$CLAUDE_HOME/projects/-Users-b-LocalDev-demo"
mkdir -p "$P"
for i in 1 2 3; do
    {
        printf '%s\n' '{"type":"user","message":{"role":"user","content":"Batch your questions into one numbered list with your recommended answer for each."}}'
        printf '%s\n' '{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Skill","input":{"skill":"spec"}}]}}'
        printf '%s\n' '{"type":"user","message":{"content":[{"type":"tool_result","is_error":true,"content":"Blocked by hook: lane guard"}]}}'
    } > "$P/s$i.jsonl"
done
dig="$(python3 -I -B "$ROOT/skills/setup-audit/digest.py" --claude-home "$CLAUDE_HOME" --sessions 30)"
check "digest finds the line repeated in 3 sessions" "printf '%s' \"\$dig\" | grep -q '(3 sessions) batch your questions'"
check "digest counts skill use" "printf '%s' \"\$dig\" | grep -q -- '- spec: 3'"
check "digest counts hook blocks" "printf '%s' \"\$dig\" | grep -q 'blocked by hook: lane guard'"
check "digest leaves tool results out of typed prompts" "! printf '%s' \"\$dig\" | grep -q '^- \[.*Blocked by hook'"

echo "extras: $PASSES passed, $FAILS failed"
[ "$FAILS" = 0 ]
