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
#   my choice is opt-<n> because <reason>     a pick, said in a sentence. Also "my pick is", "choice is",
#                               "pick is", "I pick", "I like", "I prefer", "I choose", "going with",
#                               "go with" (and "I'd" or "let's go with"). The option may be written
#                               "opt-2", "opt 2", "opt2" or "option 2". The reason follows any of these
#                               after the option: because, since, as, with, but, a dash, a colon or a
#                               comma. The pick may sit anywhere in a longer line ("yes to the interview -
#                               my choice is opt-2 because ..."); the reason is what follows it.
#                               It keeps opt-<n> and kills every option with no line of its own, each
#                               with that reason, copied as written. One pick a reply. The option's
#                               own name may stand before the reason: "I like opt 4 print, but ..." (U126).
#                               A clear pick with no reason is recorded with the reason left empty:
#                               "- opt-1 | killed | | <date>". A pick somebody turns down ("not going
#                               with opt-2"), asks about or puts an "if" on is refused.
#   keep opt-<n>                in a sketch round (--sketch), where one option is kept, a keep on its own is
#                               the pick, and a reason may follow it.
#   <an option's name>          only with --name "opt-<n>=<its name>", once for each option that has one: a reply
#                               that is that name and nothing else is the pick of that option, as when a card is
#                               tapped (U129). Case, spaces, quotes around it and a full stop don't count, and its
#                               number may stand before it ("opt-2: The publish follows you"). A name two options
#                               share, a number that isn't its own, or one more word is no pick by name. With
#                               --out the file says it under its two header lines: `By name: opt-<n>, <the name>`.
#   --loose                     also reads a line that names one option and says something after it as
#                               the pick of that option, with what follows as the reason. Only on the
#                               owner's yes: a strict refusal prints "Would record:" with the exact lines
#                               --loose would write, the runner shows them and asks "record this?", and
#                               runs again with --loose on a yes (Canon S2 sketch round, Dec 21). It also
#                               takes a pick with words after it that may be the option's name, and the
#                               line straight under a pick as the rest of its reason.
# "opt 2", "opt2" and "option 2" name opt-2 after keep and kill too.
# A kill's reason is at least three words, each holding a letter (or any non-ASCII character), and no pipe,
# because the file uses pipes between its fields.
# Every option gets exactly one token, or is covered by the pick. Killing every option one by one is fine.
#
# Other talk in the same reply. A line that names no opt-<n> and is not a token is left out as talk,
# when at least one line of the reply parsed. Each one is named on stderr, 40 characters of it, so
# whoever runs the round can show what was left out. Two limits:
#   - a line that names an opt-<n> and does not parse is never talk. It is refused, never guessed at.
#   - a line straight under a kill or a pick, with no blank line between, may be the rest of its
#     reason, so it is refused as before. Half a reason is not the owner's.
#
# Strict mode (default): any problem exits 1 with one message on stderr, then one "Accepts:" line
# that says what would be taken, and prints nothing to stdout. The message for a missing option lists which options are missing. The message for a token
# that is not a token shows its first 40 characters, never the whole reply.
# --partial is for the second failed reply: record what parsed, mark every option without one
# valid token undecided, never guess, exit 0. A kill followed by text that is not a token is
# undecided too: that text may be the rest of the reason, and half a reason is not the owner's.
#
# Plain indexed arrays only: macOS ships bash 3.2.

# Every refusal ends with one line that says what would be accepted (conventions.md C101).
# usage <what went wrong> <what it would accept>: a bad command line, exit 2.
usage() { printf '%s\n' "$1" "Accepts: $2" >&2; exit 2; }
GRAMMAR="one line for each option: 'keep opt-<n>', or 'kill opt-<n>: <reason>' with a reason of three words or more and no pipe. Or 'kill all: <reason>' on its own. Or one pick, such as 'my choice is opt-<n> because <reason>' (also my pick is, I pick, I like, I prefer, going with; a reason may follow because, since, as, with, but or a dash), which kills the options with no line of their own."

partial=0
loose=0
args=("$@")
file=""
out=""
spec=""
sketch=""
names=()
while [ "$#" -gt 0 ]; do
  case "$1" in
    --partial) partial=1; shift ;;
    --loose) loose=1; shift ;;
    --out)
      if [ "$#" -lt 2 ]; then usage "--out needs a path" "--out followed by the kill-lines file to write, such as .atelier/kill-lines.md."; fi
      out=$2; shift 2 ;;
    --spec)
      if [ "$#" -lt 2 ]; then usage "--spec needs a path" "--spec followed by the SPEC's path."; fi
      spec=$2; shift 2 ;;
    --sketch)
      if [ "$#" -lt 2 ]; then usage "--sketch needs a surface name" "--sketch followed by the surface, such as edit-bar."; fi
      sketch=$2; shift 2 ;;
    --name)
      if [ "$#" -lt 2 ]; then usage "--name needs an option and its name" "--name \"opt-<n>=<its name>\", once for each option."; fi
      names+=("$2"); shift 2 ;;
    --file)
      if [ "$#" -lt 2 ]; then usage "--file needs a path" "--file followed by the file that holds the owner's reply."; fi
      file=$2; shift 2 ;;
    *) break ;;
  esac
done
if [ -n "$file" ]; then
  if [ ! -r "$file" ]; then usage "cannot read reply file: $file" "a reply file that is there and can be read."; fi
  reply=$(cat "$file")
else
  reply=${1-}
  [ "$#" -gt 0 ] && shift
fi
ids=("$@")
today=${KILL_DATE:-$(date +%Y-%m-%d)}

if [ "${#ids[@]}" -eq 0 ]; then
  usage "no option ids given" "the option ids after the reply, in ranking order, such as opt-1 opt-2 opt-3."
fi
for x in "${ids[@]}"; do
  [[ $x =~ ^opt-[0-9]+$ ]] || usage "'$x' is no option id" "every setting, --name too, before the reply's option ids, such as --name \"opt-1=Dots\" opt-1 opt-2."
done
if [ -n "$spec" ] && [ -n "$sketch" ]; then usage "--spec and --sketch do not go together" "one of the two: --spec for a build, --sketch for a sketch round."; fi
head="SPEC: $spec"
[ -n "$sketch" ] && head="Sketch: $sketch"
# A sketch round keeps one option. The run that shows what --loose would record has no --sketch, so it is told.
one_kept=${KILL_ONE_KEPT:-}
[ -n "$sketch" ] && one_kept=1
if [ -n "$out" ]; then
  if [ -z "$spec$sketch" ]; then usage "--out needs --spec <SPEC path> or --sketch <surface> for the file's first line" "--out with --spec <SPEC path>, or --out with --sketch <surface>."; fi
  case "$head" in *$'\n'*) usage "--spec or --sketch holds a new line" "a SPEC path or surface name on one line." ;; esac
  if [ -e "$out" ]; then usage "refusing to overwrite $out: archive it first" "an --out path where no file is yet."; fi
elif [ -n "$spec$sketch" ]; then
  usage "--spec and --sketch are only for --out" "--spec or --sketch together with --out, or neither."
fi

# A reply that is one option's name and nothing else, such as the label of a tapped card, is that option's pick.
# plain <text>: lowercased, straight quotes, single spaces, no quotes around it and no full stop after it.
plain() {
  printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | sed -e "s/$(printf '\342\200\231')/'/g" -e "s/$(printf '\342\200\234')/\"/g" -e "s/$(printf '\342\200\235')/\"/g" \
    | tr -s '[:space:]' ' ' | sed -E -e 's/^ //; s/ $//' -e 's/^"(.*)"([.!]?)$/\1\2/' -e 's/[.!]$//' -e 's/ $//'
}
SEP=$'([[:space:]]*([-:,.]|\xe2\x80\x93|\xe2\x80\x94)[[:space:]]*|[[:space:]]+)'
NUMBERED="^opt(ion)?[[:space:]-]?([0-9]+)$SEP(.+)\$"
# unnumbered <plain text>: the number in front of it in $num ("opt-2"), or nothing, and the rest in $bare.
unnumbered() {
  num=""; bare=$1
  if [[ $1 =~ $NUMBERED ]]; then
    num="opt-${BASH_REMATCH[2]}"; bare=${BASH_REMATCH[5]}
  fi
}
by_name=""; named=""; same_name=0; not_its=""
said=$(plain "$reply")
for x in ${names[@]+"${names[@]}"}; do
  id=${x%%=*}; name=${x#*=}
  known=0
  for i in "${ids[@]}"; do [ "$i" = "$id" ] && known=1; done
  case "$x" in *=*) ;; *) known=0 ;; esac
  if [ "$known" -eq 0 ]; then usage "--name '$x' is for no option in this round" "--name \"opt-<n>=<its name>\", with an option id that is also given after the reply."; fi
  case "$name" in *'|'*|*$'\n'*) usage "--name for $id holds a pipe or a new line" "a name on one line, with no pipe." ;; esac
  want=$(plain "$name")
  # "3" on its own could be option 3, so a number is never a name.
  unnumbered "$want"
  if [[ $want =~ ^opt(ion)?[[:space:]-]?[0-9]+[^a-z0-9]*$ || $bare =~ ^[^a-z]*[0-9][^a-z]*$ ]]; then usage "--name for $id is only a number: '$name'" "the option's own name, such as --name \"$id=3 columns\"."; fi
  unnumbered "$want"
  if [ -n "$num" ] && [ "$num" != "$id" ]; then usage "--name for $id starts with $num" "a name with its own option's number in front of it, or with none."; fi
  want=$bare
  if [ -z "$want" ]; then usage "--name for $id is empty" "--name \"opt-<n>=<its name>\"."; fi
  unnumbered "$said"
  if [ "$said" = "$want" ] || { [ "$bare" = "$want" ] && { [ -z "$num" ] || [ "$num" = "$id" ]; }; }; then
    [ -n "$named" ] && [ "$named" != "$id" ] && same_name=1
    named=$id; by_name=$name
  elif [ "$bare" = "$want" ]; then not_its="$num stands before the name of $id"
  fi
done
if [ "$same_name" -eq 1 ]; then by_name=""
elif [ -n "$named" ]; then reply="my pick is $named"; fi

# The option lines are gathered, then printed, and with --out also written to the file under its two
# header lines. So the file's rows are the parser's own bytes: nobody copies a reason by hand.
lines=""
add() { lines="$lines$1"$'\n'; }
finish() {
  say_talk
  printf '%s' "$lines"
  if [ -n "$out" ]; then
    if [ -e "$out" ]; then usage "refusing to overwrite $out: archive it first" "an --out path where no file is yet."; fi
    { printf '%s\nRun: %s\n' "$head" "$today"; [ -z "$by_name" ] || printf 'By name: %s, %s\n' "$named" "$by_name"; printf '%s' "$lines"; } > "$out" || usage "cannot write $out" "an --out path in a folder that is there and can be written."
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
    if (match(lt, /^(keep|kill)[ \t]+(opt(ion)?[ -]?[0-9]+|all)/)) {
      head = substr(lt, 1, RLENGTH); t = substr(t, RLENGTH + 1)
      sub(/opt(ion)?[ -]?/, "opt-", head)
      t = head t
    }
    if (t != "") print t
  }
  # A blank line is kept as an empty token: it ends what a kill or a pick above it could still claim.
  /^[ \t\r]*$/ { print ""; next }
  {
    s = $0
    while (1) {
      ls = tolower(s)
      if (match(ls, /,[ \t]*(keep[ \t]+opt(ion)?[ -]?[0-9]+|kill[ \t]+(opt(ion)?[ -]?[0-9]+|all))/)) {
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
[ "$same_name" -eq 1 ] && problem="two options have that name, so it picks neither: say its number too"
[ -z "$named" ] && [ -n "$not_its" ] && problem="$not_its, so it picks neither"
note() { if [ -z "$problem" ]; then problem=$1; fi; }
ntok=0
# The option whose kill token came just before this one, or -1. Text that is not a token right after
# a kill may be the rest of its reason (a wrapped line, or a comma split), so that reason may be cut
# short: the option is marked and --partial leaves it undecided instead of recording half a reason.
last_kill=-1
# A pick said in a sentence: the option, its reason as written, and how many were written.
pick_id=""; pick_why=""; npick=0
# last_pick: the token just before was the pick. pick_cut: text that is not a token came straight
# under it, so its reason may be cut short and --partial records nothing from it.
last_pick=0; pick_cut=0
# last_keep: the token just before was a plain keep. keep_tail: talk straight under it, which may be an "if".
last_keep=0; keep_tail=""
# above: talk straight above the token, or before it on the line ("if it works on mobile, keep opt 2").
above=""; keep_head=""
# 1 while the token before this one was a kill or a pick with no blank line since: what follows may
# be the rest of its reason.
open_reason=0
# Lines that parsed, and the lines left out as talk (their first 40 characters, one a line).
nvalid=0; talk=""; first_talk=""
# A pick: a lead phrase, then the option, anywhere in the line. The last group is everything after the option.
LEAD='(my[[:space:]]+)?(choice|pick)[[:space:]]+is|i[[:space:]]+(pick|like|prefer|choose)|going[[:space:]]+with|((i.?d|i[[:space:]]+would|let.?s)[[:space:]]+)?go[[:space:]]+with'
OPT='opt(ion)?[[:space:]-]?([0-9]+)'
PICK="(^|[^a-z])($LEAD)[[:space:]]+$OPT([^0-9].*)?$"
THE_REST='(and[[:space:]]+)?(kill|drop)[[:space:]]+(all[[:space:]]+)?(of[[:space:]]+)?(the[[:space:]]+)?(rest|others?|other[[:space:]]+(ones|options))[[:space:].!]*$'
ENDASH=$'\xe2\x80\x93'; EMDASH=$'\xe2\x80\x94'
# reason_after <text after the option>: the reason, with its lead word or mark taken off, or nothing.
reason_after() {
  local r
  r=$(trim "$1")
  shopt -s nocasematch
  if [[ $r =~ ^(because|since|as|with|but)[[:space:]]+(.*)$ ]]; then r=${BASH_REMATCH[2]}
  elif [[ $r =~ ^([-:,]|[.][[:space:]])[[:space:]]*(.*)$ ]]; then r=${BASH_REMATCH[2]}
  elif [[ $r =~ ^($ENDASH|$EMDASH)[[:space:]]*(.*)$ ]]; then r=${BASH_REMATCH[2]}
  else r=""; fi
  shopt -u nocasematch
  trim "$r"
}
# pick_why_of <text after the option> <text before the pick>: 0 with the reason in $why, which is empty when none
# was given, or 1 with what is wrong in $wrong.
MAYBE='(^|[^a-z])(maybe|might|perhaps|probably)([^a-z]|$)'
# "we should go with opt 2" is a pick, "should we go with opt 2" is a question.
UNSURE='(^|[^a-z])(if|unless|when|whether|maybe|might|perhaps|(should|could|can|shall|do|would|are|am|did)[[:space:]]+(i|we|you))([^a-z]|$)'
TURNED_DOWN='(^|[^a-z])(not|never|no|cannot|(do|does|did|wo|ca|is|are|was|would|should|could)n.{0,3}t)([^a-z]|$)'
# own_clause <text before the pick>: only the pick's own clause, so "not today, my pick is opt-2" is a pick.
own_clause() { printf '%s' "$1" | sed -E 's/.*([.,;:!?]|[[:space:]]-([[:space:]]|$)|'"$ENDASH|$EMDASH"')//'; }
# turned_down <text before the option>: 0 when somebody turns the option down or only asks about it.
turned_down() {
  local c rc=1
  c=$(own_clause "$1")
  shopt -s nocasematch
  if [[ $c =~ $TURNED_DOWN || $c =~ $UNSURE ]]; then rc=0; fi
  shopt -u nocasematch
  return "$rc"
}
# doubtful <text after the option>: 0, with what is wrong in $wrong, when it takes the pick back or puts a condition
# on it, also after a comma, a dash or "but". "because", "since" and "as" open a reason, so what follows them may hold any of it.
CONDITION='(^|[^a-z])(if|unless|when|unsure|undecided|not[[:space:]]+(sure|certain|convinced))([^a-z]|$)'; CURLY=$'\xe2\x80\x99'
LET_OFF='^[[:space:]]*([-:,.]|'"$ENDASH|$EMDASH"'|but|and)*[[:space:]]*(but[[:space:]]+|and[[:space:]]+)?'
IF_FIRST="$LET_OFF"'(only[[:space:]]+)?(if|unless|when|provided|providing|assuming|as[[:space:]]+long[[:space:]]+as|depending)([^a-z]|$)'
IF_LATER='(^|[^a-z])(only[[:space:]]+if|unless|as[[:space:]]+long[[:space:]]+as|provided[[:space:]]+that|unsure|undecided|not[[:space:]]+(sure|certain|convinced|enough|quite|yet)|sleep[[:space:]]+on|think[[:space:]]+(about|it[[:space:]]+over))([^a-z]|$)'
NOPE='(^|[^a-z])(no|not|never|nope|neither|nothing)([^a-z]|$)'
# "as opt-1 is too busy" opens a reason, "as much as opt-1" compares.
SPARE='(^|[^a-z])(don|do[[:space:]]+no).{0,3}t[[:space:]]+(kill|drop)([^a-z]|$)'
REASON_FIRST='^[[:space:]]*(because|since|as)[[:space:]]'; AS_MUCH='^[[:space:]]*as[[:space:]]+(much|well|good|long|far|a)[[:space:]]'
# names_number <text>: 0 when a number standing on its own is another option ("but 3 is better").
names_number() {
  local n
  for n in $(printf '%s\n' "$1" | tr -c '0-9A-Za-z\n' ' ' | tr -s ' ' '\n' | grep -E '^[0-9]+$'); do
    if [ "opt-$n" != "$id" ] && [ "$(idx "opt-$n")" -ge 0 ]; then return 0; fi
  done
  return 1
}
doubtful() {
  local r=$1 rc=1
  shopt -s nocasematch
  if [[ $r =~ $PICK ]]; then wrong="is followed by another pick"; rc=0
  elif [[ $r =~ $SPARE ]]; then wrong="keeps more than one option: give each its own line"; rc=0
  elif [[ $r =~ $IF_FIRST ]]; then wrong="has an if on it, so it isn't a pick yet"; rc=0
  elif [[ ! $r =~ $REASON_FIRST || $r =~ $AS_MUCH ]]; then
    if [ -n "$(opt_ids "$r")" ] || names_number "$r"; then wrong="names another option after it"; rc=0
    elif [[ $r =~ $IF_LATER ]]; then wrong="has an if or a doubt on it, so it isn't a pick yet"; rc=0
    # A question on its own takes the pick back ("right?"). One that asks for a change doesn't ("but can you widen it?").
    elif [ "$(printf '%s\n' "$r" | wc -w)" -lt 4 ] && { [[ $r == *'?'* ]] || [[ $r =~ $MAYBE || $r =~ $NOPE ]]; }; then
      wrong="is a question, a maybe or a no"; rc=0
    fi
  fi
  shopt -u nocasematch
  return "$rc"
}
# short_remark <text after the option> <the reason in it>: 0 when a word or two that no "because" opens follows the
# pick ("but slower"). It may take the pick back, so it is shown and asked about first (--loose).
short_remark() {
  local first=1
  [ "$loose" -eq 0 ] || return 1
  shopt -s nocasematch
  if [[ $1 =~ $REASON_FIRST && ! $1 =~ $AS_MUCH ]]; then first=0; fi
  shopt -u nocasematch
  [ "$first" -eq 1 ] && [ "$(printf '%s\n' "$2" | wc -w)" -lt 3 ] || return 1
  wrong="has a short remark after it that may take it back"
}
pick_why_of() {
  local rest before word left n
  rest=$(trim "$1"); why=""; wrong=""
  before=$(own_clause "$2")
  # An "if" counts from anywhere before the pick: "if the bar fits, I pick opt 2".
  shopt -s nocasematch
  if [[ $2 =~ $CONDITION ]]; then wrong="has an if or a doubt before it, so it isn't a pick yet"; fi
  shopt -u nocasematch
  [ -z "$wrong" ] || return 1
  case "$rest" in "'"[sS]*|"$CURLY"[sS]*) wrong="names one part of the option"; return 1 ;; esac
  shopt -s nocasematch
  if [[ $before =~ $TURNED_DOWN ]]; then wrong="is turned down"
  elif [[ $before =~ $UNSURE ]]; then wrong="is a question or a maybe"; fi
  shopt -u nocasematch
  [ -z "$wrong" ] || return 1
  if doubtful "$rest"; then return 1; fi
  why=$(reason_after "$rest")
  if [ -n "$why" ]; then short_remark "$rest" "$why" && { why=""; return 1; }; return 0; fi
  if [[ $rest =~ ^[^.!]*[?] ]]; then wrong="is a question or a maybe"; return 1; fi
  [[ $rest =~ ^[[:space:].!]*$ ]] && return 0
  # The option's own name, up to four words, then the reason: "print, but ...".
  left=$rest; n=0
  while [ -n "$left" ] && [ "$n" -lt 4 ]; do
    word=${left%%[[:space:]]*}
    left=$(trim "${left#"$word"}")
    n=$((n + 1))
    shopt -s nocasematch
    if [[ $word =~ ^(less|least|than|not|never|no|if|unless|when|and|or|too|also|only|more|over|second|third|almost|nearly|mostly|partly|parts|.*[^a-z]s|opt.*)[,.:!]*$ ]]; then
      wrong="has words after it that may turn it around"; shopt -u nocasematch; return 1
    fi
    shopt -u nocasematch
    why=$(reason_after "$left")
    case "$word" in *[,:]) [ -n "$why" ] || why=$left ;; esac
    if [ -n "$why" ]; then
      if doubtful "$left" || short_remark "$left" "$why"; then why=""; return 1; fi
      return 0
    fi
  done
  [ "$loose" -eq 1 ] && [ -z "$left" ] && return 0
  wrong="has words after it that aren't a reason"
  return 1
}
# opt_ids <text>: every option id the text names, in any of the written forms, as opt-<n>, one a line.
opt_ids() {
  printf '%s\n' "$1" | tr '[:upper:]' '[:lower:]' | grep -oE '(^|[^a-z])opt(ion)?[ -]?[0-9]+' | grep -oE '[0-9]+$' | sed 's/^/opt-/' | sort -u
}
# Mark every option a line names, so a pick never fills in for a line that tried to say something else.
touched=()
for i in "${!ids[@]}"; do touched[$i]=0; done
touch_named() {
  local lt i
  local named
  named=$(opt_ids "$1")
  for i in "${!ids[@]}"; do
    if printf '%s\n' "$named" | grep -qx "${ids[$i]}"; then touched[$i]=1; fi
  done
}

while IFS= read -r tok; do
  if [ -z "$tok" ]; then last_kill=-1; open_reason=0; last_pick=0; last_keep=0; above=""; continue; fi
  ntok=$((ntok + 1))
  prev_kill=$last_kill
  prev_open=$open_reason
  prev_pick=$last_pick
  prev_keep=$last_keep
  last_keep=0
  last_kill=-1
  open_reason=0
  last_pick=0
  verb=""; id=""; why=""
  # "keep opt 4, kill the rest" is the pick and what a pick does, not a reason.
  shopt -s nocasematch
  # Only straight after the option or on a line of its own, so no reason is ever cut short.
  if [[ $tok =~ ^(.*opt(ion)?[[:space:]-]?[0-9]+)([[:space:]]*[-,;.]+|[[:space:]])[[:space:]]*$THE_REST ]]; then tok=${BASH_REMATCH[1]}
  elif [[ $tok =~ ^$THE_REST ]]; then
    if [ "$prev_pick" -eq 1 ] || [ "$prev_keep" -eq 1 ]; then
      shopt -u nocasematch
      ntok=$((ntok - 1)); last_pick=$prev_pick; last_keep=$prev_keep; open_reason=$prev_open
      continue
    fi
  fi
  shopt -u nocasematch
  shopt -s nocasematch
  if [[ ! $tok =~ ^(keep|kill)[[:space:]] ]] && [[ $tok =~ $PICK ]]; then
    n=${#BASH_REMATCH[@]}
    rest=${BASH_REMATCH[$((n - 1))]}
    num=${BASH_REMATCH[$((n - 2))]}
    before=${tok%"${BASH_REMATCH[0]}"}
    shopt -u nocasematch
    id="opt-$num"
    # The lead took the I of "should I pick": give it back to what stands before.
    case "${BASH_REMATCH[2]}" in [iI][[:space:]]*) before="$before i" ;; esac
    if ! pick_why_of "$rest" "$before"; then
      touch_named "$tok"
      note "the pick of $id $wrong: my choice is opt-<n> because <reason>"; continue
    fi
    verb=pick
  elif [ -n "$one_kept" ] && [[ $tok =~ ^keep[[:space:]]+(opt-[0-9]+)([^0-9.].*|[.][[:space:]].*)$ ]]; then
    id=${BASH_REMATCH[1]}; rest=${BASH_REMATCH[2]}
    shopt -u nocasematch
    if ! pick_why_of "$rest" ""; then
      touch_named "$tok"
      note "the pick of $id $wrong: my choice is opt-<n> because <reason>"; continue
    fi
    verb=pick
  elif [ "$loose" -eq 1 ] && [[ ! $tok =~ ^(keep|kill)[[:space:]] ]] && [ "$(opt_ids "$tok" | wc -l)" -eq 1 ] \
      && [[ $tok =~ (^|[^a-z])$OPT([^0-9].*)$ ]] && [ -n "$(reason_after "${BASH_REMATCH[${#BASH_REMATCH[@]}-1]}")" ] \
      && ! turned_down "${tok%"${BASH_REMATCH[0]}"}"; then
    # --loose, on the owner's yes: one option named, something said after it, and not turned down.
    shopt -s nocasematch
    [[ $tok =~ (^|[^a-z])$OPT([^0-9].*)$ ]]
    id="opt-${BASH_REMATCH[3]}"; why=$(reason_after "${BASH_REMATCH[${#BASH_REMATCH[@]}-1]}")
    shopt -u nocasematch
    verb=pick
  fi
  shopt -u nocasematch
  if [ "$verb" = pick ]; then
    :
  elif [[ $tok =~ ^keep[[:space:]]+(opt-[0-9]+)\.?$ ]]; then
    id=${BASH_REMATCH[1]}; verb=keep
  elif [[ $tok =~ ^kill[[:space:]]+(opt-[0-9]+):(.*)$ ]]; then
    id=${BASH_REMATCH[1]}; verb=kill; why=$(trim "${BASH_REMATCH[2]}")
  elif [[ $tok =~ ^kill[[:space:]]+all:(.*)$ ]]; then
    id=all; verb=killall; why=$(trim "${BASH_REMATCH[1]}")
  elif [[ $tok =~ ^kill[[:space:]]+(opt-[0-9]+)[[:space:]]*\.?$ ]]; then
    m=${BASH_REMATCH[1]}; touch_named "$tok"
    note "kill $m has no reason"; continue
  elif [[ $tok =~ ^kill[[:space:]]+(opt-[0-9]+|all) ]]; then
    m=${BASH_REMATCH[0]}; touch_named "$tok"
    note "after '$m' a colon and the reason are expected: kill opt-<n>: <reason>"; continue
  else
    short=${tok:0:40}
    [ "${#tok}" -gt 40 ] && short="$short..."
    shopt -s nocasematch
    if [[ $tok =~ (^|[^a-z0-9-])opt(ion)?[[:space:]-]?[0-9]+ ]]; then names_opt=1; else names_opt=0; fi
    shopt -u nocasematch
    if [ "$names_opt" -eq 0 ] && [ "$prev_open" -eq 0 ]; then
      # Talk: no option named, and nothing above it that it could be the rest of.
      ntok=$((ntok - 1))
      if [ "$prev_keep" -eq 1 ]; then keep_tail=$(trim "$keep_tail $tok"); last_keep=1; fi
      above="$above $tok"
      talk="$talk$short"$'\n'
      [ -z "$first_talk" ] && first_talk=$short
      continue
    fi
    if [ "$prev_kill" -ge 0 ]; then cut[$prev_kill]=1; last_kill=$prev_kill; fi
    if [ "$prev_pick" -eq 1 ] && [ "$loose" -eq 1 ] && [ "$names_opt" -eq 0 ] && [ "${tok#*|}" = "$tok" ]; then
      # On the owner's yes, the line straight under a pick is the rest of its reason.
      if ! doubtful ", $tok"; then
        ntok=$((ntok - 1)); pick_why=$(trim "$pick_why $tok"); last_pick=1; open_reason=1
        continue
      fi
    fi
    if [ "$prev_pick" -eq 1 ]; then pick_cut=1; last_pick=1; fi
    # Still straight under the same kill or pick: the next line may be more of the same reason.
    open_reason=$prev_open
    touch_named "$tok"
    if [ "$names_opt" -eq 0 ]; then
      note "unparseable token: '$short' (straight under a kill or a pick, so it may be the rest of the reason: put the reason on one line, or leave a blank line before other talk)"; continue
    fi
    note "unparseable token: '$short' (expected keep opt-<n>, kill opt-<n>: <reason>, kill all: <reason>, or a pick such as my choice is opt-<n> because <reason>)"; continue
  fi
  touch_named "$id"
  shopt -s nocasematch
  if [[ $above =~ $CONDITION ]]; then
    if [ "$verb" = pick ]; then
      shopt -u nocasematch; above=""
      note "the pick of $id has an if or a doubt before it, so it isn't a pick yet"; continue
    elif [ "$verb" = keep ]; then keep_head=$above; fi
  fi
  shopt -u nocasematch
  above=""
  if [ "$verb" != keep ]; then
    what="kill $id"
    [ "$verb" = pick ] && what="the pick of $id"
    if [ -z "$why" ] && [ "$verb" != pick ]; then note "$what has no reason"; continue; fi
    nwords=$(printf '%s\n' "$why" | awk '{ c = 0; for (i = 1; i <= NF; i++) if ($i ~ /[^[:punct:][:digit:]]/) c++; print c }')
    if [ "$nwords" -lt 3 ] && [ "$verb" != pick ]; then note "the reason for $what has fewer than three words, each with a letter: '$why'"; continue; fi
    case "$why" in *'|'*) note "the reason for $what holds a pipe, which the file uses between fields"; continue ;; esac
  fi
  if [ "$verb" = killall ]; then
    if [ -n "$kill_all" ]; then note "kill all written twice"; continue; fi
    kill_all=$why
    nvalid=$((nvalid + 1))
    open_reason=1
    continue
  fi
  pos=$(idx "$id")
  if [ "$pos" -lt 0 ]; then note "unknown option $id"; continue; fi
  if [ "$verb" = pick ]; then
    npick=$((npick + 1))
    if [ "$npick" -gt 1 ]; then
      if [ "$id" = "$pick_id" ]; then note "the pick of $id is written twice"; else note "two picks, $pick_id and $id: one option is picked"; fi
      continue
    fi
    pick_id=$id; pick_why=$why
    nvalid=$((nvalid + 1))
    open_reason=1
    last_pick=1
    continue
  fi
  count[$pos]=$((count[$pos] + 1))
  if [ "${count[$pos]}" -gt 1 ]; then note "option $id appears more than once"; continue; fi
  decision[$pos]=$verb
  reason[$pos]=$why
  nvalid=$((nvalid + 1))
  if [ "$verb" = kill ]; then last_kill=$pos; open_reason=1; else last_keep=1; fi
done <<< "$tokens"

if [ -n "$kill_all" ] && [ "$ntok" -ne 1 ]; then
  note "kill all must be the only token"
  kill_all=""
fi

# Talk is left out only beside a line that parsed. A reply that is all talk is refused as before.
if [ "$nvalid" -eq 0 ] && [ -n "$first_talk" ]; then
  note "unparseable token: '$first_talk' (expected keep opt-<n>, kill opt-<n>: <reason>, kill all: <reason>, or a pick such as my choice is opt-<n> because <reason>)"
fi

# In a sketch round one option is kept: a pick beside a keep of another option is two.
if [ -n "$one_kept" ] && [ -n "$pick_id" ]; then
  for i in "${!ids[@]}"; do
    if [ "${decision[$i]}" = keep ] && [ "${ids[$i]}" != "$pick_id" ]; then note "$pick_id is picked and ${ids[$i]} is kept: one option is kept"; fi
  done
fi
# So one keep on its own is the pick.
if [ -n "$one_kept" ] && [ -z "$pick_id$kill_all$problem" ]; then
  nkeep=0
  for i in "${!ids[@]}"; do
    if [ "${decision[$i]}" = keep ]; then nkeep=$((nkeep + 1)); keep_id=${ids[$i]}; fi
  done
  nlines=0
  for i in "${!ids[@]}"; do [ "${count[$i]}" -gt 0 ] && nlines=$((nlines + 1)); done
  # With a line for every option there is nothing to fill in, and the talk is only talk.
  if [ "$nkeep" -eq 1 ] && [ "$nlines" -lt "${#ids[@]}" ]; then
    if [ -n "$keep_head" ]; then note "keep $keep_id has an if or a doubt before it, so it isn't a pick yet"
    elif [ -n "$keep_tail" ]; then
      if [ "$loose" -eq 1 ] && ! doubtful ", $keep_tail" && [ "${keep_tail#*|}" = "$keep_tail" ]; then
        pick_id=$keep_id; npick=1; pick_why=$keep_tail
      else
        note "the line under keep $keep_id may change the pick: put it on the same line, or leave a blank line before other talk"
      fi
    else pick_id=$keep_id; npick=1; fi
  fi
fi

# The pick keeps its option and kills every option that has no line of its own, with the pick's own
# reason. A line that named an option and did not parse leaves that option alone.
if [ -n "$pick_id" ] && [ "$npick" -eq 1 ] && [ "$pick_cut" -eq 0 ]; then
  pos=$(idx "$pick_id")
  if [ "${count[$pos]}" -gt 0 ] && [ "${decision[$pos]}" = kill ]; then
    note "option $pick_id is picked and killed"
    count[$pos]=2
  else
    count[$pos]=1; decision[$pos]=keep
    for i in "${!ids[@]}"; do
      [ "$i" -eq "$pos" ] && continue
      if [ "${count[$i]}" -eq 0 ] && [ "${touched[$i]}" -eq 0 ]; then
        count[$i]=1; decision[$i]=kill; reason[$i]=$pick_why; cut[$i]=0
      fi
    done
  fi
fi

# What was left out, for whoever runs the round to show. Only when the reply is recorded.
say_talk() {
  [ -z "$talk" ] && return 0
  printf '%s' "$talk" | while IFS= read -r t; do echo "left out as talk: '$t'" >&2; done
}

if [ "$partial" -eq 1 ]; then
  for i in "${!ids[@]}"; do
    if [ -n "$kill_all" ]; then
      add "- ${ids[$i]} | killed (all) | $kill_all | $today"
    elif [ "${count[$i]}" -eq 1 ] && [ "${decision[$i]}" = keep ]; then
      add "- ${ids[$i]} | kept"
    elif [ "${count[$i]}" -eq 1 ] && [ "${decision[$i]}" = kill ] && [ "${cut[$i]}" -eq 0 ]; then
      add "- ${ids[$i]} | killed | ${reason[$i]:+${reason[$i]} }| $today"
    else
      add "- ${ids[$i]} | undecided"
    fi
  done
  finish
fi

# Before a refusal, the lines --loose would record, so the runner can show them and ask "record this?".
would_record() {
  [ "$loose" -eq 1 ] && return 0
  local a got
  a=()
  for x in "${args[@]}"; do
    case "$x" in --out|--spec|--sketch) skip=1; continue ;; esac
    if [ "${skip-0}" = 1 ]; then skip=0; continue; fi
    [ "$x" = --partial ] && continue
    a+=("$x")
  done
  got=$(KILL_ONE_KEPT=$one_kept bash "$0" --loose "${a[@]}" 2>/dev/null) || return 0
  printf '%s\n' "Would record, with --loose:" "$got" "Ask the owner: record this? On a yes, run the same command again with --loose." >&2
}
if [ -n "$problem" ]; then
  printf '%s\n' "unparseable: $problem" "Accepts: $GRAMMAR" >&2
  would_record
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
  printf '%s\n' "unparseable: missing options:$missing" "Accepts: the same reply with a keep or a kill line for each of:$missing. Or one pick, which covers them." >&2
  would_record
  exit 1
fi

for i in "${!ids[@]}"; do
  if [ "${decision[$i]}" = keep ]; then
    add "- ${ids[$i]} | kept"
  else
    add "- ${ids[$i]} | killed | ${reason[$i]:+${reason[$i]} }| $today"
  fi
done
finish
