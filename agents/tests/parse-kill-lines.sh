#!/usr/bin/env bash
# Reference implementation of the kill-line grammar in commands/build.md (Diverge mode).
# This is a test aid that mirrors the prose. It is not the command itself.
#
#   parse-kill-lines.sh [--partial] "<reply text>" opt-1 opt-2 ...
#
# The first argument is the owner's reply, the rest are the option ids in ranking order.
# Output: one line per option, in ranking order, in the shape of .atelier/kill-lines.md:
#   - opt-<n> | kept
#   - opt-<n> | killed | <reason> | <yyyy-mm-dd>
#   - opt-<n> | undecided          (only with --partial)
# The date is today's, or $KILL_DATE when set (for fixtures).
#
# Grammar: tokens are separated by new lines, or by a comma that is followed by another token
# (so a comma inside a reason stays in the reason). Words are lowercase.
#   keep opt-<n>
#   kill opt-<n>: <reason>      the reason is required, at least three words, the owner's own
#   kill all: <reason>          kills every option with that one reason; it must be the only token
# Every option gets exactly one token. At least one option is kept unless `kill all` is used.
# A reason cannot hold a pipe, because the file uses pipes between its fields.
#
# Strict mode (default): any problem exits 1 with one message on stderr naming the problem, and
# prints nothing to stdout. The message for a missing option lists which options are missing.
# --partial is for the second failed reply: record what parsed, mark every option without one
# valid token undecided, never guess, exit 0.
#
# Plain indexed arrays only: macOS ships bash 3.2.

partial=0
if [ "${1-}" = "--partial" ]; then partial=1; shift; fi
reply=${1-}
shift
ids=("$@")
today=${KILL_DATE:-$(date +%Y-%m-%d)}

if [ "${#ids[@]}" -eq 0 ]; then
  echo "no option ids given" >&2
  exit 2
fi

trim() {
  local s=$1
  s="${s#"${s%%[![:space:]]*}"}"
  s="${s%"${s##*[![:space:]]}"}"
  printf '%s' "$s"
}

# Position of an option id in the list, or -1.
idx() {
  local i
  for i in "${!ids[@]}"; do
    if [ "${ids[$i]}" = "$1" ]; then echo "$i"; return; fi
  done
  echo -1
}

# One token per line.
tokens=$(printf '%s\n' "$reply" | awk '
  {
    gsub(/,[ \t]*(keep|kill)[ \t]+(opt-[0-9]+|all)/, "\001&")
    gsub(/\001,[ \t]*/, "\001")
    n = split($0, parts, "\001")
    for (i = 1; i <= n; i++) print parts[i]
  }')

count=(); decision=(); reason=()
for i in "${!ids[@]}"; do count[$i]=0; decision[$i]=""; reason[$i]=""; done
kill_all=""
problem=""
note() { if [ -z "$problem" ]; then problem=$1; fi; }
ntok=0

while IFS= read -r raw; do
  tok=$(trim "$raw")
  tok="${tok%,}"
  tok=$(trim "$tok")
  [ -z "$tok" ] && continue
  ntok=$((ntok + 1))
  verb=""; id=""; why=""
  if [[ $tok =~ ^keep[[:space:]]+(opt-[0-9]+)$ ]]; then
    id=${BASH_REMATCH[1]}; verb=keep
  elif [[ $tok =~ ^kill[[:space:]]+(opt-[0-9]+):(.*)$ ]]; then
    id=${BASH_REMATCH[1]}; verb=kill; why=$(trim "${BASH_REMATCH[2]}")
  elif [[ $tok =~ ^kill[[:space:]]+all:(.*)$ ]]; then
    id=all; verb=killall; why=$(trim "${BASH_REMATCH[1]}")
  elif [[ $tok =~ ^kill[[:space:]]+(opt-[0-9]+)$ ]]; then
    note "kill ${BASH_REMATCH[1]} has no reason"; continue
  else
    note "unparseable token: '$tok'"; continue
  fi
  if [ "$verb" != keep ]; then
    if [ -z "$why" ]; then note "kill $id has no reason"; continue; fi
    if [ "$(printf '%s' "$why" | wc -w | tr -d ' ')" -lt 3 ]; then note "the reason for kill $id has fewer than three words: '$why'"; continue; fi
    case "$why" in *'|'*) note "the reason for kill $id holds a pipe, which the file uses between fields"; continue ;; esac
  fi
  if [ "$verb" = killall ]; then
    if [ -n "$kill_all" ]; then note "kill all written twice"; continue; fi
    kill_all=$why
    continue
  fi
  pos=$(idx "$id")
  if [ "$pos" -lt 0 ]; then note "unknown option $id"; continue; fi
  count[$pos]=$((count[$pos] + 1))
  if [ "${count[$pos]}" -gt 1 ]; then note "option $id appears more than once"; continue; fi
  decision[$pos]=$verb
  reason[$pos]=$why
done <<< "$tokens"

if [ -n "$kill_all" ] && [ "$ntok" -ne 1 ]; then
  note "kill all must be the only token"
  kill_all=""
fi

if [ "$partial" -eq 1 ]; then
  for i in "${!ids[@]}"; do
    if [ -n "$kill_all" ]; then
      printf -- '- %s | killed | %s | %s\n' "${ids[$i]}" "$kill_all" "$today"
    elif [ "${count[$i]}" -eq 1 ] && [ "${decision[$i]}" = keep ]; then
      printf -- '- %s | kept\n' "${ids[$i]}"
    elif [ "${count[$i]}" -eq 1 ] && [ "${decision[$i]}" = kill ]; then
      printf -- '- %s | killed | %s | %s\n' "${ids[$i]}" "${reason[$i]}" "$today"
    else
      printf -- '- %s | undecided\n' "${ids[$i]}"
    fi
  done
  exit 0
fi

if [ -n "$problem" ]; then
  echo "unparseable: $problem" >&2
  exit 1
fi

if [ -n "$kill_all" ]; then
  for i in "${!ids[@]}"; do
    printf -- '- %s | killed | %s | %s\n' "${ids[$i]}" "$kill_all" "$today"
  done
  exit 0
fi

missing=""
kept=0
for i in "${!ids[@]}"; do
  if [ "${count[$i]}" -eq 0 ]; then missing="$missing ${ids[$i]}"; fi
  if [ "${decision[$i]}" = keep ]; then kept=$((kept + 1)); fi
done
if [ -n "$missing" ]; then
  echo "unparseable: missing options:$missing" >&2
  exit 1
fi
if [ "$kept" -eq 0 ]; then
  echo "unparseable: nothing is kept, and kill all was not written" >&2
  exit 1
fi

for i in "${!ids[@]}"; do
  if [ "${decision[$i]}" = keep ]; then
    printf -- '- %s | kept\n' "${ids[$i]}"
  else
    printf -- '- %s | killed | %s | %s\n' "${ids[$i]}" "${reason[$i]}" "$today"
  fi
done
