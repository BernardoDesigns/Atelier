#!/usr/bin/env bash
# Reference implementation of the verdict grammar in commands/wrap.md.
# This is a test aid that mirrors the prose. It is not the command itself.
#
# Input: one verdict line, as the first argument or on stdin.
# Output: one action per line, in the order given:
#   F<n> fix | F<n> disagree | F<n> later | A<n> right | A<n> wrong
# Exit 1 with one message on stderr when the line is unparseable, then one
# "Accepts:" line (conventions.md C101). Nothing is printed to stdout in that case.

if [ "$#" -ge 1 ]; then
  line=$1
else
  IFS= read -r line
fi

# no <what went wrong>
no() {
  printf '%s\n' "$1" "Accepts: verdicts split by commas, each id once: '<n> fix', '<n> disagree' or '<n> later' for a finding, 'A<n> right' or 'A<n> wrong' for an assumption. Such as: 1 fix, 2 later, A1 right" >&2
  exit 1
}

trim() {
  local s=$1
  s="${s#"${s%%[![:space:]]*}"}"
  s="${s%"${s##*[![:space:]]}"}"
  printf '%s' "$s"
}

line=$(trim "$line")
if [ -z "$line" ]; then
  no "unparseable: empty line"
fi
case "$line" in
  *,) no "unparseable: trailing comma" ;;
esac

out=""
seen=","
IFS=',' read -ra toks <<< "$line"
for raw in "${toks[@]}"; do
  tok=$(trim "$raw")
  id=""
  if [[ $tok =~ ^([0-9]+)[[:space:]]+(fix|disagree|later)$ ]]; then
    id="F${BASH_REMATCH[1]}"
    word="${BASH_REMATCH[2]}"
  elif [[ $tok =~ ^A([0-9]+)[[:space:]]+(right|wrong)$ ]]; then
    id="A${BASH_REMATCH[1]}"
    word="${BASH_REMATCH[2]}"
  else
    no "unparseable token: '$tok'"
  fi
  case "$seen" in
    *",$id,"*) no "unparseable: repeated id $id" ;;
  esac
  seen="$seen$id,"
  out="$out$id $word"$'\n'
done

printf '%s' "$out"
