#!/bin/bash
# Every rule of the real conventions.md reaches the Builder, in parts Claude Code shows whole
# (U62). A hook's text over 10,000 characters is swapped for its first 2,000, so a list that
# outgrows one message must arrive over several edits, each rule once and in order.
# Run: bash guardrails/tests/conventions-parts.sh
here=$(cd "$(dirname "$0")" && pwd)
hook="$here/../conventions-injector.sh"
conv="$here/../../conventions.md"
d=$(mktemp -d); trap 'rm -rf "$d"' EXIT
mkdir -p "$d/.atelier"
printf '{"sessionId":"s1"}\n' >"$d/.atelier/session.json"
pass=0; fail=0
ok() { if [ "$2" = 1 ]; then pass=$((pass + 1)); echo "PASS conventions-parts: $1"; else fail=$((fail + 1)); echo "FAIL conventions-parts: $1${3:+: $3}"; fi; }
edit() { jq -n --arg cwd "$d" '{cwd:$cwd,session_id:"s1",tool_name:"Write",tool_input:{file_path:($cwd+"/a.tsx"),content:"x"}}' | bash "$hook" | jq -r '.hookSpecificOutput.additionalContext'; }

got=""; long=0; parts=0
while [ "$parts" -lt 20 ]; do
    text=$(edit)
    [ "${#text}" -le 10000 ] || long=1
    case "$text" in *"already in context"*) break ;; esac
    parts=$((parts + 1))
    got="$got$(grep -oE '^C[0-9]+: ' <<<"$text" | tr -d ': ')
"
done
want=$(grep -oE '^### C[0-9]+' "$conv" | cut -c5-)
ok "every rule arrives once, in order, over $parts edits" "$([ "$(grep . <<<"$got")" = "$want" ] && echo 1)"
ok "no part is over the 10,000 characters Claude Code shows whole" "$([ "$long" = 0 ] && echo 1)"
ok "then only the one-line reminder" "$(grep -q 'already in context' <<<"$text" && [ "${#text}" -lt 200 ] && echo 1)"
ok "the finished stamp is the session id alone" "$([ "$(cat "$d/.atelier/conventions-injected")" = s1 ] && echo 1)"

echo "conventions-parts: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
