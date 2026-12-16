#!/usr/bin/env bash
# Reference implementation of the kill-line grammar in commands/build.md (Diverge mode).
# /build runs this on the owner's reply, so it is the parser and not only a test aid.
#
#   parse-kill-lines.sh [--partial] --file <reply file> opt-1 opt-2 ...
#   parse-kill-lines.sh [--partial] "<reply text>" opt-1 opt-2 ...
#
#   parse-kill-lines.sh [--partial] --file <reply file> --out <kill-lines file> --spec <SPEC path> opt-1 ...
#
# The reply comes from a file (the safe form: no quoting on the command line) or as the first
# argument. The rest are the option ids in ranking order.
# --out writes the whole kill-lines file itself: `SPEC: <path>`, `Run: <date>`, then the option
# lines. A sketch round has no SPEC yet, so it passes --sketch <surface> in place of --spec, and the
# first line is `Sketch: <surface>`. --out needs exactly one of the two, never overwrites an existing
# file, and writes nothing when the reply is refused. The option lines still go to stdout.
# Output: one line per option, in ranking order, in the shape of .atelier/kill-lines.md:
#   - opt-<n> | kept
#   - opt-<n> | killed | <reason> | <yyyy-mm-dd>
#   - opt-<n> | killed (all) | <reason> | <yyyy-mm-dd>     (from `kill all`)
#   - opt-<n> | undecided                                  (only with --partial)
# The date is today's, or $KILL_DATE when set (for fixtures).
#
# Grammar. Tokens are separated by new lines, or by a comma when the next word is keep or kill.
# A comma inside a reason stays in the reason. Verbs and ids may be in any case. A token may start
# with a list number ("1.", "2)") or a bullet ("-", "*"). Words are lowercased before matching.
#   keep opt-<n>                a trailing full stop is fine
#   kill opt-<n>: <reason>      the colon is required; the reason is the owner's own
#   kill all: <reason>          kills every option with that one reason; it must be the only token
# A reason is at least three words, each holding a letter (or any non-ASCII character), and no pipe,
# because the file uses pipes between its fields.
# Every option gets exactly one token. Killing every option one by one is fine.
#
# Strict mode (default): any problem exits 1 with one message on stderr, and prints nothing to
# stdout. The message for a missing option lists which options are missing. The message for a token
# that is not a token shows its first 40 characters, never the whole reply.
# --partial is for the second failed reply: record what parsed, mark every option without one
# valid token undecided, never guess, exit 0. A kill followed by text that is not a token is
# undecided too: that text may be the rest of the reason, and half a reason is not the owner's.
#
# Plain indexed arrays only: macOS ships bash 3.2.

partial=0
file=""
out=""
spec=""
sketch=""
while [ "$#" -gt 0 ]; do
  case "$1" in
    --partial) partial=1; shift ;;
    --out)
      if [ "$#" -lt 2 ]; then echo "--out needs a path" >&2; exit 2; fi
      out=$2; shift 2 ;;
    --spec)
      if [ "$#" -lt 2 ]; then echo "--spec needs a path" >&2; exit 2; fi
      spec=$2; shift 2 ;;
    --sketch)
      if [ "$#" -lt 2 ]; then echo "--sketch needs a surface name" >&2; exit 2; fi
      sketch=$2; shift 2 ;;
    --file)
      if [ "$#" -lt 2 ]; then echo "--file needs a path" >&2; exit 2; fi
      file=$2; shift 2 ;;
    *) break ;;
  esac
done
if [ -n "$file" ]; then
  if [ ! -r "$file" ]; then echo "cannot read reply file: $file" >&2; exit 2; fi
  reply=$(cat "$file")
else
  reply=${1-}
  [ "$#" -gt 0 ] && shift
fi
ids=("$@")
today=${KILL_DATE:-$(date +%Y-%m-%d)}

if [ "${#ids[@]}" -eq 0 ]; then
  echo "no option ids given" >&2
  exit 2
fi
if [ -n "$spec" ] && [ -n "$sketch" ]; then echo "--spec and --sketch do not go together" >&2; exit 2; fi
head="SPEC: $spec"
[ -n "$sketch" ] && head="Sketch: $sketch"
if [ -n "$out" ]; then
  if [ -z "$spec$sketch" ]; then echo "--out needs --spec <SPEC path> or --sketch <surface> for the file's first line" >&2; exit 2; fi
  case "$head" in *$'\n'*) echo "--spec or --sketch holds a new line" >&2; exit 2 ;; esac
  if [ -e "$out" ]; then echo "refusing to overwrite $out: archive it first" >&2; exit 2; fi
elif [ -n "$spec$sketch" ]; then
  echo "--spec and --sketch are only for --out" >&2; exit 2
fi

# The option lines are gathered, then printed, and with --out also written to the file under its two
# header lines. So the file's rows are the parser's own bytes: nobody copies a reason by hand.
lines=""
add() { lines="$lines$1"$'\n'; }
finish() {
  printf '%s' "$lines"
  if [ -n "$out" ]; then
    if [ -e "$out" ]; then echo "refusing to overwrite $out: archive it first" >&2; exit 2; fi
    { printf '%s\nRun: %s\n' "$head" "$today"; printf '%s' "$lines"; } > "$out" || { echo "cannot write $out" >&2; exit 2; }
  fi
  exit 0
}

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

# One normalised token per line: split, trimmed, list marker dropped, verb and id lowercased.
tokens=$(printf '%s\n' "$reply" | awk '
  function emit(t,   lt) {
    gsub(/^[ \t]+|[ \t]+$/, "", t)
    sub(/,$/, "", t)
    gsub(/^[ \t]+|[ \t]+$/, "", t)
    sub(/^([0-9]+[.)]|[-*])[ \t]+/, "", t)
    lt = tolower(t)
    if (match(lt, /^(keep|kill)[ \t]+(opt-[0-9]+|all)/)) t = substr(lt, 1, RLENGTH) substr(t, RLENGTH + 1)
    if (t != "") print t
  }
  {
    s = $0
    while (1) {
      ls = tolower(s)
      if (match(ls, /,[ \t]*(keep[ \t]+opt-[0-9]+|kill[ \t]+(opt-[0-9]+|all))/)) {
        rs = RSTART
        emit(substr(s, 1, rs - 1))
        s = substr(s, rs + 1)
      } else { emit(s); break }
    }
  }')

count=(); decision=(); reason=(); cut=()
for i in "${!ids[@]}"; do count[$i]=0; decision[$i]=""; reason[$i]=""; cut[$i]=0; done
kill_all=""
problem=""
note() { if [ -z "$problem" ]; then problem=$1; fi; }
ntok=0
# The option whose kill token came just before this one, or -1. Text that is not a token right after
# a kill may be the rest of its reason (a wrapped line, or a comma split), so that reason may be cut
# short: the option is marked and --partial leaves it undecided instead of recording half a reason.
last_kill=-1

while IFS= read -r tok; do
  [ -z "$tok" ] && continue
  ntok=$((ntok + 1))
  prev_kill=$last_kill
  last_kill=-1
  verb=""; id=""; why=""
  if [[ $tok =~ ^keep[[:space:]]+(opt-[0-9]+)\.?$ ]]; then
    id=${BASH_REMATCH[1]}; verb=keep
  elif [[ $tok =~ ^kill[[:space:]]+(opt-[0-9]+):(.*)$ ]]; then
    id=${BASH_REMATCH[1]}; verb=kill; why=$(trim "${BASH_REMATCH[2]}")
  elif [[ $tok =~ ^kill[[:space:]]+all:(.*)$ ]]; then
    id=all; verb=killall; why=$(trim "${BASH_REMATCH[1]}")
  elif [[ $tok =~ ^kill[[:space:]]+(opt-[0-9]+)[[:space:]]*\.?$ ]]; then
    note "kill ${BASH_REMATCH[1]} has no reason"; continue
  elif [[ $tok =~ ^kill[[:space:]]+(opt-[0-9]+|all) ]]; then
    note "after '${BASH_REMATCH[0]}' a colon and the reason are expected: kill opt-<n>: <reason>"; continue
  else
    if [ "$prev_kill" -ge 0 ]; then cut[$prev_kill]=1; last_kill=$prev_kill; fi
    short=${tok:0:40}
    [ "${#tok}" -gt 40 ] && short="$short..."
    note "unparseable token: '$short' (expected keep opt-<n>, kill opt-<n>: <reason>, or kill all: <reason>)"; continue
  fi
  if [ "$verb" != keep ]; then
    if [ -z "$why" ]; then note "kill $id has no reason"; continue; fi
    nwords=$(printf '%s\n' "$why" | awk '{ c = 0; for (i = 1; i <= NF; i++) if ($i ~ /[^[:punct:][:digit:]]/) c++; print c }')
    if [ "$nwords" -lt 3 ]; then note "the reason for kill $id has fewer than three words, each with a letter: '$why'"; continue; fi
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
  if [ "$verb" = kill ]; then last_kill=$pos; fi
done <<< "$tokens"

if [ -n "$kill_all" ] && [ "$ntok" -ne 1 ]; then
  note "kill all must be the only token"
  kill_all=""
fi

if [ "$partial" -eq 1 ]; then
  for i in "${!ids[@]}"; do
    if [ -n "$kill_all" ]; then
      add "- ${ids[$i]} | killed (all) | $kill_all | $today"
    elif [ "${count[$i]}" -eq 1 ] && [ "${decision[$i]}" = keep ]; then
      add "- ${ids[$i]} | kept"
    elif [ "${count[$i]}" -eq 1 ] && [ "${decision[$i]}" = kill ] && [ "${cut[$i]}" -eq 0 ]; then
      add "- ${ids[$i]} | killed | ${reason[$i]} | $today"
    else
      add "- ${ids[$i]} | undecided"
    fi
  done
  finish
fi

if [ -n "$problem" ]; then
  echo "unparseable: $problem" >&2
  exit 1
fi

if [ -n "$kill_all" ]; then
  for i in "${!ids[@]}"; do
    add "- ${ids[$i]} | killed (all) | $kill_all | $today"
  done
  finish
fi

missing=""
for i in "${!ids[@]}"; do
  if [ "${count[$i]}" -eq 0 ]; then missing="$missing ${ids[$i]}"; fi
done
if [ -n "$missing" ]; then
  echo "unparseable: missing options:$missing" >&2
  exit 1
fi

for i in "${!ids[@]}"; do
  if [ "${decision[$i]}" = keep ]; then
    add "- ${ids[$i]} | kept"
  else
    add "- ${ids[$i]} | killed | ${reason[$i]} | $today"
  fi
done
finish
