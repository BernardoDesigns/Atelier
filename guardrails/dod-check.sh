# Sourced by dod-gate.sh (Stop, a nudge) and pr-gate.sh (PreToolUse on Bash, the
# hard gate). One copy of the definition-of-done check so the two can't drift.
# Not run directly. Reads only the .atelier/ directory it is given. Writes nothing.
#
#   dod_missing <atelier-dir>   sets $DOD_MISSING to one line per missing artefact
#                               (empty when everything is there)
#   dod_pr_body <cwd> <args>    the PR body requirement (Merge danger and How to undo lines).
#                               Called by pr-gate.sh only, because it needs the PR command to
#                               find the body in. dod_missing and the Stop nudge never run it.
#                               See the comment above the function, at the end of this file.
#                               It also holds the SPEC's promises to their checks (_dod_promises)
#                               touch work to a real phone (_dod_touch), and
#                               a shared component's lost prop to the owner's yes (_dod_contract).
#
# LANES. "lane" in session.json decides which of the requirements below a build owes:
#   quick-fix            overflow (in shots it took), tests, lane
#   logic                the same, plus assumptions and critique
#   sketch-first, sketch-first-heavy, no lane, or a lane this file doesn't know: everything
#
#   screenshots renders/<slug>/manifest.json with at least one .png beside it
#   spacing      when the host has docs/atelier-host.md, every render manifest says it was
#                made with --host (a "host" key), so the host's widths and spacing scale were
#                used. Its spacing findings are warnings, answered like any other.
#   overflow     no shot in renders/<slug>/manifest.json has overflowX above 0 (the
#                page was wider than its viewport). Names the shot (state, theme,
#                breakpoint) and overflowBy when the manifest has it. A manifest
#                that can't be read or has no shots list fails; a shot with no
#                overflowX is skipped; a non-numeric overflowX fails. No waiver.
#                An overflowX of null fails as not a number: the render harness omits
#                the key and never writes null, so null means a broken or hand-edited
#                manifest. An empty shots array passes this check (the screenshots
#                requirement covers it). The top-level "overflow" count is not trusted;
#                only the per-shot values are read. Text taken from the manifest
#                (state, theme, bp, overflowBy) has | and line breaks turned into
#                spaces before it is shown.
#   motion       the render harness's motion mode (render/README.md, "Motion mode") filmed the
#                transitions the SPEC names, and the build added no new motion failure.
#                SPEC CROSS-CHECK. The SPEC named in session.json ("spec", resolved against the
#                repo root unless absolute or ~/) is read for its "## Motion to cover" block.
#                With no session.json at all the cross-check is skipped (there is no SPEC to read).
#                A SPEC that was moved, renamed or deleted after the build opened blocks, and the
#                line names the marker file, the path it looked at, and the two ways out: put
#                the SPEC back or correct "spec" in the marker, or drop the build session with
#                the one command it prints (mv session.json session.closed.json, the same
#                rename session-close.sh does). Only THIS session's marker in THIS checkout can
#                do that: dod-gate.sh and pr-gate.sh call this file only after session-lib.sh
#                has matched <cwd>/.atelier/session.json to the calling session's id, so a
#                marker from another session or in another worktree is never read here.
#                No such heading (an older SPEC) or the literal "none, no motion": no
#                cross-check, and with no motion in any manifest nothing is printed. A SPEC
#                that can't be read, or a heading that is empty or has a line that isn't
#                "- <name> | state: <state> | starts: <trigger> [| primary: <action>]", blocks
#                (the gate can't tell whether motion was promised). Each bullet blocks when no
#                shot in any manifest has that state (slugged as slugify() in render/src/plan.mjs
#                does: the two must stay in step) with a motion entry of that name. A bullet that
#                starts with "page load" also blocks when that entry's load-budget is
#                not-checked with the reason "no motion.primary selector in the plan" (the SPEC
#                names a primary action, so the plan must carry motion.primary). A bullet that
#                ends "| not filmable: <reason>" (three words or more, else it blocks) needs
#                neither, and the PR gate wants it listed under "## Not checked" instead (see
#                dod_pr_body). If it was filmed anyway, its checks below still count. When
#                atelier.motion.json exists next to .atelier/, any entry whose tokens check is
#                not-checked with a reason starting "no motion tokens file given" blocks (the
#                flag was left off). Two entries with one name on one shot block (the baseline
#                match can't tell them apart).
#                MANIFEST CHECKS. They read every shot that has a "motion" list.
#                ONLY NEW FAILURES BLOCK. The baseline is motion-baseline/<slug>/manifest.json
#                (the Builder renders the same plan there once, before it edits any source, and
#                never again). It counts only when it is one JSON document, has a shots list and
#                a generatedAt string that is EARLIER than the render manifest's generatedAt for
#                the slug; otherwise it is treated as no baseline and one line says why. A
#                transition is matched to the baseline by state, theme, breakpoint and name.
#                  tokens, reduced-motion: a violation blocks when its "key" is not among the
#                    baseline's violation keys for that transition and check. A fail with no
#                    usable violation list blocks unless the baseline has that check as fail.
#                  layout-shift, load-budget: a fail blocks unless the baseline has the same
#                    check as fail on the same shot and transition.
#                  With no baseline file, or no matching transition in it, every failure counts.
#                An entry that has "error", or an empty "frames" list, blocks: the SPEC named
#                motion and there is no evidence, whatever the baseline says. One exception:
#                a Storybook target. The harness (render/src/motion.mjs) gives those empty
#                frames and all four checks "not-checked" with the reason
#                "motion mode does not support Storybook targets yet". That exact string, on
#                all four checks, is how a Storybook entry is told from a broken one.
#                Strings relied on (render/src/motion.mjs and plan.mjs): the four check names
#                tokens, reduced-motion, layout-shift, load-budget; the statuses pass, fail,
#                not-checked; the reasons "motion mode does not support Storybook targets yet",
#                "no motion.primary selector in the plan" and "no motion tokens file given ..."
#                (prefix); the entry fields name, error, frames, framesNote, checks; the check
#                fields status, reason, details.violations; the violation fields key, element,
#                property, value; the manifest field generatedAt; the slug rule. Anything else
#                the harness says (an unexpected status, a missing check, a motion field that
#                is not a list) fails closed.
#                "not-checked" otherwise never blocks, and neither does deterministic: false or
#                null. A render manifest that can't be read is the overflow requirement's line;
#                motion adds none (a SPEC bullet then blocks as unfilmed). A missing jq gives one
#                line. A baseline that doesn't count is treated as no baseline, and one line says
#                so (only when something else is reported for that slug, decided from that slug's
#                own count so the 20-line cap on an earlier slug can't hide it). With no
#                baseline the messages say "no baseline, so every failure counts".
#                A SPEC EXCEPTION. A failed check is not counted when the SPEC's G11 line under
#                Definition of done carries an exception whose reason names that check
#                (- G11 Motion | exception: the reduced-motion check fails on ...), read by
#                spec-exceptions.sh. It becomes one "motion, excepted" line per transition and
#                check, shown only when something else blocks. An exception that names no check,
#                or another check, excepts nothing. A missing strip is never excepted.
#                Text taken from a manifest is cleaned (control characters and | become
#                spaces, cut to 160 characters) before it is shown. At most 20 findings are
#                listed. No waiver.
#   warnings     every line in a manifest's "warnings" list (the render harness's own: a focus ring
#                on load, a control that can't be reached, two states with one picture, a server it
#                couldn't place) has a line in assumptions.md that names it and says why it stands:
#                  - Warning: "<the warning's opening words>" | reason: <the cause>
#                  - Warning: "<the warning's opening words>" | owner: <who>, <yyyy-mm-dd>
#                The quoted words are the start of the warning as the manifest has it, 24 characters
#                or more, or the whole warning. A reason names a cause in three words or more, and
#                a shrug ("not looked into", "unknown", "todo", "later") is not one: a warning
#                nobody has looked into names who will and by when. The "two states, one picture"
#                warnings start with a file name and share no opening, and a Storybook plan makes
#                hundreds, so one line may answer all of a manifest's:
#                  - Warnings: same picture | reason: <the cause> | covers: <how many>
#                The count has to be the number the manifest has, so new ones can't ride in on an
#                old line. Unanswered, they are one refusal, not one each. Owed in every lane, for the
#                shots that were taken. A "warnings" that is not a list of text lines fails. At
#                most 20 lines. No waiver.
#   assumptions  assumptions.md, non-empty
#   new parts    an entry of assumptions.md (from one "## " heading to the next) with the line
#                "- Kind: invented-component" or "- Kind: invented-token" blocks unless the SPEC
#                named in session.json names the piece or allows new ones. Names it: the entry's
#                "- Name: <name>" (three characters or more) stands in the SPEC as a word of its
#                own. Allows: the SPEC carries "New components: allowed, <what for, three words or
#                more>". HTML comments in the SPEC are not read. With no SPEC to read nothing is
#                named or allowed. Owed in every lane.
#   tests        tests.json reporting {"pass": true}, written by run-tests.sh (it
#                carries a numeric exitCode; a hand-written file without one is
#                treated as not recorded), and recorded no earlier than the last
#                commit (ranAt against git's committer time; skipped with no commit)
#   critique     critique.md, non-empty, with a line starting "Verdict:"
#   lane         no file under a protected path is changed on the branch or in the
#                working tree. Computed from git in the host repo (the parent of
#                the .atelier dir), not from tool calls, so it holds however the
#                file was written (Write, Edit, a shell redirect, a script).
#                Changed files = `git diff --name-only <base>...HEAD` plus
#                unstaged, staged and untracked files. <base> is main if it
#                exists, else master, else the branch origin/HEAD points to; with
#                no base, or no commits yet, only the working tree is checked.
#                Not a git repo: skipped. Protected paths = the four defaults in
#                lane-lib.sh (auth/, api/, payments/, lib/shared/) plus the
#                "protected" patterns of <repo>/.claude/lane-rules.json, matched
#                by the same function lane-guard.sh uses. A rules file that can't
#                be read adds nothing (the defaults still apply).

# shellcheck source=lane-lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lane-lib.sh" 2>/dev/null || LANE_LIB_MISSING=1
# How a PR body's Owed and Floor are read, shared with the host CI's pr-paperwork.sh. Without it
# this file can't check a body, so sourcing fails and each gate says so in its own way.
# shellcheck source=paperwork-lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/paperwork-lib.sh" || return 1
# shellcheck source=tree-lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/tree-lib.sh" || return 1

# Prints the repo-relative paths changed on the branch or in the working tree.
lane_changed_files() { # <toplevel>
    local top=$1 base="" b
    for b in main master; do
        git -C "$top" rev-parse --verify -q "refs/heads/$b^{commit}" >/dev/null 2>&1 && { base=$b; break; }
    done
    if [ -z "$base" ]; then
        b=$(git -C "$top" symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null)
        [ -n "$b" ] && git -C "$top" rev-parse --verify -q "$b^{commit}" >/dev/null 2>&1 && base=$b
    fi
    {
        if [ -n "$base" ] && git -C "$top" rev-parse --verify -q HEAD >/dev/null 2>&1; then
            git -C "$top" -c core.quotepath=off diff --name-only "$base...HEAD" 2>/dev/null
        fi
        git -C "$top" -c core.quotepath=off diff --name-only 2>/dev/null
        git -C "$top" -c core.quotepath=off diff --name-only --cached 2>/dev/null
        git -C "$top" -c core.quotepath=off ls-files --others --exclude-standard 2>/dev/null
    } | sort -u
}

# Sets $LANE_OFFENDERS to "<file>|<rule>" lines (empty when clean).
lane_offenders() { # <repo-dir>
    local top rules f rule extra="" hit
    LANE_OFFENDERS=""
    [ -z "${LANE_LIB_MISSING:-}" ] || return 0   # dod_missing reports this itself
    top=$(git -C "$1" rev-parse --show-toplevel 2>/dev/null) || return 0
    rules="$top/.claude/lane-rules.json"
    if [ -f "$rules" ] && jq -e '(.protected | type) == "array" and all(.protected[]; type == "string")' "$rules" >/dev/null 2>&1; then
        extra=$(jq -r '.protected[]' "$rules")
    fi
    while IFS= read -r f; do
        [ -n "$f" ] || continue
        hit=""
        while IFS= read -r rule; do
            [ -n "$rule" ] || continue
            lane_rule_matches "$f" "$rule" && { hit=$rule; break; }
        done <<<"$LANE_DEFAULT_RULES
$extra"
        [ -n "$hit" ] && LANE_OFFENDERS="$LANE_OFFENDERS
$f|$hit"
    done < <(lane_changed_files "$top")
    LANE_OFFENDERS=$(printf '%s\n' "$LANE_OFFENDERS" | sed '/^$/d')
}

# The motion check's jq program (see "motion" in the header). It reads one manifest, with the
# baseline's documents in $base (an array: [] for no baseline, [<doc>] otherwise), and prints one
# row per finding: KIND|state|theme|bp|name|check|x|y|z. Kinds: MALFORMED, BADSHOT, BADENTRY, NOEV,
# VIOL (x element, y property, z value), FAILGEN and CHECKFAIL (x the harness's reason). Every
# field is cleaned by c: control characters and | become spaces, and the text is cut to 160.
DOD_MOTION_JQ='
def c: tostring | gsub("[\\x00-\\x1f\\x7f|]"; " ") | .[0:160];
def STORYBOOK: "motion mode does not support Storybook targets yet";
def CHECKS: ["tokens","reduced-motion","layout-shift","load-budget"];
def sbook($e): all(CHECKS[]; . as $k | (($e.checks[$k].status? // "") == "not-checked") and (($e.checks[$k].reason? // "") == STORYBOOK));
def row($k; $s; $n; $chk; $x; $y; $z):
  [$k, (($s.state // "?") | c), (($s.theme // "?") | c), (($s.bp // "?") | c), $n, $chk, ($x | c), ($y | c), ($z | c)] | join("|");
def bentry($s; $n):
  ($base[0]? // null) as $b
  | if ($b | type) != "object" then null
    else ([ $b.shots[]? | select(type == "object" and .state == $s.state and .theme == $s.theme and .bp == $s.bp)
            | .motion[]? | select(type == "object" and .name == $n) ] | .[0]) end;
def entry($s; $e):
  if ($e | type) != "object" then row("BADENTRY"; $s; "?"; ""; "a motion entry is not an object"; ""; "")
  else
    (($e.name // "?") | c) as $n
    | if ($e.error != null and $e.error != false and ($e.error | tostring) != "") then
        row("NOEV"; $s; $n; ""; $e.error; ""; "")
      elif ($e.frames | type) != "array" or ($e.checks | type) != "object" then
        row("BADENTRY"; $s; $n; ""; "the entry has no readable frames list or checks"; ""; "")
      elif ($e.frames | length) == 0 then
        if sbook($e) then empty
        else row("NOEV"; $s; $n; ""; ($e.framesNote // $e.checks.tokens.reason // "no frames were written"); ""; "") end
      else
        bentry($s; $e.name) as $b
        | CHECKS[] as $k
        | ($e.checks[$k]) as $ck
        | if ($ck | type) != "object" or (($ck.status == "pass" or $ck.status == "fail" or $ck.status == "not-checked") | not) then
            row("BADENTRY"; $s; $n; $k; "the \($k) check has no readable status"; ""; "")
          elif ($k == "tokens" and $tokfile and $ck.status == "not-checked" and (($ck.reason // "") | tostring | startswith("no motion tokens file given"))) then
            row("NOTOKENS"; $s; $n; $k; ""; ""; "")
          elif $ck.status != "fail" then empty
          elif ($k == "tokens" or $k == "reduced-motion") then
            (try [ $b | .checks[$k].details.violations | arrays | .[] | objects | .key | strings ] catch []) as $bkeys
            | ($ck.details.violations | if type == "array" then [ .[] | select(type == "object") ] else [] end) as $vs
            | if ($vs | length) == 0 then
                (if (($b.checks[$k].status? // "") == "fail") then empty else row("FAILGEN"; $s; $n; $k; ($ck.reason // ""); ""; "") end)
              else
                $vs[] as $v
                | if (($v.key | type) == "string") and ($bkeys | any(. == $v.key)) then empty
                  else row("VIOL"; $s; $n; $k; ($v.element // "?"); ($v.property // "?"); ($v.value // "?")) end
              end
          else
            (if (($b.checks[$k].status? // "") == "fail") then empty else row("CHECKFAIL"; $s; $n; $k; ($ck.reason // ""); ""; "") end)
          end
      end
  end;
def dups($s):
  [ $s.motion[] | select(type == "object") | (.name // "?") | tostring ] | group_by(.) | .[] | select(length > 1)
  | row("BADENTRY"; $s; (.[0] | c); ""; "the shot has more than one motion entry with this name, so the baseline cannot tell them apart"; ""; "");
if (type == "object" and (.shots | type) == "array") | not then empty
else
  .shots[] | select(type == "object" and has("motion")) as $s
  | if ($s.motion | type) != "array" then row("BADSHOT"; $s; ""; ""; ""; ""; "")
    else (dups($s)), ($s.motion[] | entry($s; .)) end
end
'

# Second jq program: one row per motion entry, state|name|load-budget status|load-budget reason, so
# the SPEC cross-check can tell what was filmed and whether the load budget had a primary to check.
DOD_MOTION_PAIRS_JQ='
def c: tostring | gsub("[\\x00-\\x1f\\x7f|]"; " ") | .[0:160];
if (type == "object" and (.shots | type) == "array") then
  .shots[] | select(type == "object" and (.motion | type) == "array") as $s
  | $s.motion[] | select(type == "object")
  | [(($s.state // "") | c), ((.name // "") | c), ((.checks["load-budget"].status? // "") | c), ((.checks["load-budget"].reason? // "") | c)] | join("|")
else empty end
'

# Awk program that reads a SPEC and prints its Motion to cover block, one row per line, fields
# split by the ASCII unit separator: NOHEAD (no such heading: an older SPEC), NONE (the literal
# none, no motion), EMPTY (heading with nothing in it), BAD<US>line (a line that is not a
# transition bullet), SHORT<US>line (a "not filmable" reason under three words), or
# T<US>name<US>state<US>starts<US>primary<US>not-filmable reason. HTML comments are skipped.
# A bullet may end "| not filmable: <reason>". The reason rule is real_reason() in
# skills/spec/tests/spec_gate.py: three or more words with a letter in them. The two must stay
# in step, and guardrails/tests/reason-parity.sh feeds both the same reasons to prove it.
DOD_SPEC_AWK='
function words(s,   n, i, w, c) { n = split(s, w, /[ \t\f\v]+/); c = 0; for (i = 1; i <= n; i++) if (w[i] ~ /[A-Za-z]/) c++; return c }
BEGIN { US = sprintf("%c", 31); inc = 0; inb = 0; found = 0; nt = 0; nn = 0; nb = 0 }
{
  line = $0; out = ""
  while (length(line) > 0) {
    if (inc) { i = index(line, "-->"); if (i == 0) { line = ""; break } line = substr(line, i + 3); inc = 0 }
    else { i = index(line, "<!--"); if (i == 0) { out = out line; line = "" } else { out = out substr(line, 1, i - 1); line = substr(line, i + 4); inc = 1 } }
  }
  line = out
  # A SPEC saved with CRLF endings: drop the CR first, or the heading below never matches and the
  # whole block would read as "no such heading".
  sub(/\r$/, "", line)
  if (line ~ /^## /) {
    inb = (line ~ /^## Motion to cover[ \t]*$/)
    if (inb) found = 1
    # A heading that is nearly right (other capitals, extra words) must not read as "no heading".
    else if (tolower(line) ~ /motion to cover/) { print "BAD" US line; nb++; found = 1 }
    next
  }
  # The same for a heading that is indented or has the wrong number of #.
  if (line ~ /^[ \t]*#+[ \t]*/ && tolower(line) ~ /^[ \t]*#+[ \t]*motion to cover/) { print "BAD" US line; nb++; found = 1; inb = 0; next }
  if (!inb) next
  gsub(/^[ \t]+|[ \t\r]+$/, "", line)
  if (line == "" || line == "-") next
  if (line == "none, no motion") { nn = 1; next }
  if (line !~ /^- /) { print "BAD" US line; nb++; next }
  item = substr(line, 3)
  k = split(item, p, / \| /)
  nf = ""
  if (k > 1 && p[k] ~ /^not filmable:/) {
    nf = substr(p[k], 14); gsub(/^[ \t]+|[ \t]+$/, "", nf); k--
    if (words(nf) < 3) { print "SHORT" US line; nb++; next }
  }
  if (k < 3 || k > 4 || p[2] !~ /^state: ./ || p[3] !~ /^starts: ./ || (k == 4 && p[4] !~ /^primary: ./) || p[1] !~ /^[A-Za-z0-9_-]+$/) { print "BAD" US line; nb++; next }
  print "T" US p[1] US substr(p[2], 8) US substr(p[3], 9) US (k == 4 ? substr(p[4], 10) : "") US nf
  nt++
}
END {
  # An HTML comment that never closes swallows everything after it, the heading included.
  if (inc) print "BAD" US "an HTML comment (<!--) is never closed, so the rest of the SPEC cannot be read"
  else if (!found) print "NOHEAD"
  else if (nt == 0 && nb == 0) print (nn ? "NONE" : "EMPTY")
}
'

# Appends the motion findings to DOD_MISSING, at most 20 lines (see "motion" in the header).
dod_motion_add() { # <line>; one finding, counted toward the 20-line cap (uses dod_motion's $mo)
    mo=$((mo + 1))
    [ "$mo" -le 20 ] || return 0
    DOD_MISSING="$DOD_MISSING
$1"
}

dod_motion() { # <atelier-dir>
    local a=$1 m slug bfile bstate bwhy when rows kind st th bp name chk x y z where lines mo=0 sc any=0 tokfile
    local top spec specp srows US pairs bullet sstate sslug sstarts sprim hit pnl ps pn pls plr
    local exc why ewhere
    US=$(printf '\037')
    top=$(dirname "$a")
    pairs=""
    spec=$(jq -r '.spec // empty' "$a/session.json" 2>/dev/null)
    specp=""
    case "$spec" in
        "") ;;
        /*) specp=$spec ;;
        "~/"*) specp="$HOME/${spec#\~/}" ;;
        *) specp="$top/$spec" ;;
    esac
    # The motion checks the SPEC's G11 line excepts, one "<check><TAB><reason>" per line (motion-lab
    # findings 21 and 22). spec-exceptions.sh is the one reader: the critique check and the render
    # harness call the same file.
    exc=""
    [ -z "$specp" ] || exc=$(bash "$(dirname "${BASH_SOURCE[0]}")/spec-exceptions.sh" "$specp" --motion 2>/dev/null)
    for m in "$a"/renders/*/manifest.json; do
        [ -f "$m" ] && { any=1; break; }
    done
    if [ "$any" -eq 1 ] && ! command -v jq >/dev/null 2>&1; then
        DOD_MISSING="$DOD_MISSING
- motion: jq is not installed, so the motion results can't be read. Install jq."
        return 0
    fi
    command -v jq >/dev/null 2>&1 || return 0
    tokfile=false
    [ -f "$top/atelier.motion.json" ] && tokfile=true
    for m in "$a"/renders/*/manifest.json; do
        [ -f "$m" ] || continue
        slug=$(basename "$(dirname "$m")")
        # An unreadable manifest is reported by the overflow requirement; no second line here.
        jq -e 'type == "object" and (.shots | type) == "array"' "$m" >/dev/null 2>&1 || continue
        pairs="$pairs
$(jq -r "$DOD_MOTION_PAIRS_JQ" "$m" 2>/dev/null)"
        bfile="$a/motion-baseline/$slug/manifest.json"
        bstate=none; bwhy=""
        if [ -f "$bfile" ]; then
            bstate=ok
            if ! jq -s -e 'length == 1 and (.[0] | type == "object" and (.shots | type) == "array")' "$bfile" >/dev/null 2>&1; then
                bstate=bad; bwhy="is unreadable or holds more than one JSON document"
            elif [ "$(jq -n -r --slurpfile b "$bfile" --slurpfile c "$m" '(($b[0].generatedAt | type) == "string") and (($c[0].generatedAt | type) == "string") and ($b[0].generatedAt < $c[0].generatedAt)' 2>/dev/null)" != true ]; then
                bstate=bad; bwhy="has no generatedAt, or is not older than the render"
            fi
        fi
        if [ "$bstate" = ok ]; then
            when="new in this build"
            rows=$(jq -r --argjson tokfile "$tokfile" --slurpfile base "$bfile" "$DOD_MOTION_JQ" "$m" 2>/dev/null) || rows="MALFORMED|||||||||"
        else
            when="no baseline, so every failure counts"
            rows=$(jq -r --argjson tokfile "$tokfile" --argjson base '[]' "$DOD_MOTION_JQ" "$m" 2>/dev/null) || rows="MALFORMED|||||||||"
        fi
        lines=""; sc=0
        while IFS='|' read -r kind st th bp name chk x y z; do
            [ -n "$kind" ] || continue
            # A failed check the SPEC excepts is logged and never counted: one line per transition
            # and check, however many violations it has.
            if [ -n "$exc" ] && { [ "$kind" = VIOL ] || [ "$kind" = FAILGEN ] || [ "$kind" = CHECKFAIL ]; }; then
                why=$(printf '%s\n' "$exc" | awk -F'\t' -v k="$chk" '$1 == k { printf "%s", $2; exit }' | tr -c '[:print:]' ' ' | cut -c1-200)
                if [ -n "$why" ]; then
                    ewhere="- motion, excepted: $slug $st.$th.$bp transition $name fails the $chk check, and the SPEC's G11 line accepts it"
                    case "$DOD_EXCEPTED" in
                        *"$ewhere"*) ;;
                        *) DOD_EXCEPTED="$DOD_EXCEPTED
$ewhere ($why). Not blocking." ;;
                    esac
                    continue
                fi
            fi
            sc=$((sc + 1))
            mo=$((mo + 1))
            [ "$mo" -le 20 ] || continue
            where="$slug $st.$th.$bp transition $name"
            case "$kind" in
                MALFORMED) lines="$lines
- motion: .atelier/renders/$slug/manifest.json could not be read by the motion check. Run the render harness again." ;;
                NOTOKENS) lines="$lines
- motion: $where has its tokens check not-checked (no motion tokens file given), but atelier.motion.json exists at the repo root. Render again with --motion-tokens atelier.motion.json." ;;
                BADSHOT) lines="$lines
- motion: $slug $st.$th.$bp has a motion field that is not a list, so its motion can't be checked. Run the render harness again." ;;
                BADENTRY) lines="$lines
- motion: $slug $st.$th.$bp ${name}${chk:+ $chk}: $x. Run the render harness again." ;;
                NOEV) lines="$lines
- motion: $where has no frame strip ($x). The SPEC names this motion, so there has to be a strip. Check the motion block of the render plan (state, trigger, selectors) and the base URL, then render again." ;;
                VIOL)
                    if [ "$chk" = tokens ]; then
                        lines="$lines
- motion: $where fails the tokens check, $when: element $x, property $y, value $z. Use a duration and an easing from atelier.motion.json, then render again."
                    else
                        lines="$lines
- motion: $where fails the reduced-motion check, $when: element $x, property $y, value $z. Under prefers-reduced-motion: reduce, drop the movement (opacity and colour changes are fine) and keep the content visible, then render again."
                    fi ;;
                FAILGEN) lines="$lines
- motion: $where fails the $chk check and the manifest lists no violation to compare with the baseline ($x). Fix it, then render again." ;;
                CHECKFAIL)
                    if [ "$chk" = layout-shift ]; then
                        lines="$lines
- motion: $where fails the layout-shift check, $when: $x. Reserve space for what appears so nothing pushes other content, then render again."
                    else
                        lines="$lines
- motion: $where fails the load-budget check, $when: $x. Make the primary action usable within the budget (nothing over it, not disabled), then render again."
                    fi ;;
            esac
        done <<<"$rows"
        # The baseline note is decided from this slug's own count, so the 20-line cap on an earlier
        # slug can't swallow it.
        [ "$sc" -gt 0 ] || continue
        [ "$bstate" != bad ] || DOD_MISSING="$DOD_MISSING
- motion: .atelier/motion-baseline/$slug/manifest.json $bwhy, so it is treated as no baseline and every motion failure for $slug counts, old ones too. The baseline is made once, before any edit: render it again from the code as it was, or fix every failure."
        DOD_MISSING="$DOD_MISSING$lines"
    done

    # SPEC cross-check: the SPEC's Motion to cover block says what was promised. The manifest alone
    # can't, because a build that leaves motion off the plan, drops a transition or ends with
    # motion: [] would pass every check above.
    if [ ! -f "$a/session.json" ]; then
        : # no build marker (dod_missing called on an archived or closed build): no SPEC to read
    elif [ -z "$specp" ] || [ ! -f "$specp" ] || [ ! -r "$specp" ]; then
        # The SPEC was moved, renamed or deleted after the build opened, or the marker never named one.
        # Say which marker, where the gate looked, and both ways out. The mv is the same rename
        # session-close.sh does: nothing is deleted, and it works from the user's own shell, where
        # session-close.sh cannot tell which session is calling. Paths are single-quoted for a shell.
        local mq cq sshow pshow
        mq=$(printf '%s' "$a/session.json" | sed "s/'/'\\\\''/g")
        cq=$(printf '%s' "$a/session.closed.json" | sed "s/'/'\\\\''/g")
        sshow=$(printf '%s' "${spec:-}" | tr -c '[:print:]' ' ' | cut -c1-160)
        pshow=$(printf '%s' "${specp:-}" | tr -c '[:print:]' ' ' | cut -c1-240)
        if [ -z "$sshow" ]; then
            dod_motion_add "- motion: the build marker $a/session.json names no SPEC, so the gate can't tell whether motion was promised. To keep this build, set \"spec\" in that marker to the SPEC's path. To drop this build session instead, the user runs this one command: mv '$mq' '$cq'"
        else
            dod_motion_add "- motion: the build marker $a/session.json names the SPEC \"$sshow\", and there is no readable file at $pshow (moved, renamed or deleted?), so the gate can't tell whether motion was promised. To keep this build, put the SPEC back at that path, or correct \"spec\" in that marker. To drop this build session instead, the user runs this one command: mv '$mq' '$cq'"
        fi
    else
        srows=$(awk "$DOD_SPEC_AWK" "$specp" 2>/dev/null) || srows="BAD${US}the SPEC could not be parsed"
        while IFS="$US" read -r bullet name sstate sstarts sprim snf; do
            [ -n "$bullet" ] || continue
            case "$bullet" in
                NOHEAD|NONE) continue ;;
                SHORT) dod_motion_add "- motion: the Motion to cover block of $spec marks a transition not filmable with a reason under three words ($(printf '%s' "$name" | tr -c '[:print:]' ' ' | cut -c1-120)). Say why the harness can't film it in three words or more."; continue ;;
                EMPTY) dod_motion_add "- motion: the Motion to cover block of $spec is empty, so the gate can't tell whether motion was promised. Write the transitions, or none, no motion."; continue ;;
                BAD) dod_motion_add "- motion: the Motion to cover block of $spec has a line the gate can't read ($(printf '%s' "$name" | tr -c '[:print:]' ' ' | cut -c1-120)). Write each one as: - <name> | state: <state> | starts: <trigger> [| primary: <action>]"; continue ;;
            esac
            # Same rule as slugify() in render/src/plan.mjs (trim, runs of anything outside
            # A-Za-z0-9_- become "-", strip leading and trailing "-"). The two must stay in step.
            sslug=$(jq -n -r --arg s "$sstate" '$s | gsub("^\\s+|\\s+$"; "") | gsub("[^A-Za-z0-9_-]+"; "-") | gsub("^-+|-+$"; "")' 2>/dev/null)
            hit=0; pnl=0
            while IFS='|' read -r ps pn pls plr; do
                [ "$ps" = "$sslug" ] && [ "$pn" = "$name" ] || continue
                hit=1
                [ "$pls" = "not-checked" ] && [ "$plr" = "no motion.primary selector in the plan" ] && pnl=1
            done <<<"$pairs"
            # A transition the SPEC marks not filmable needs no strip and no primary. If one was
            # filmed anyway, the manifest checks above still judged it.
            if [ -n "$snf" ]; then
                :
            elif [ "$hit" -eq 0 ]; then
                dod_motion_add "- motion: the SPEC names transition $name (state $sstate), but no shot has a motion entry named $name for state $sslug, so nothing filmed it. Add it to the motion block of that state's target in the render plan, then render again."
            elif [ "$pnl" -eq 1 ] && [ "${sstarts#page load}" != "$sstarts" ]; then
                dod_motion_add "- motion: the SPEC names the primary action ($sprim) for page load transition $name (state $sstate), but the plan has no motion.primary, so the load budget was not checked. Set primary in the motion block, then render again."
            fi
        done <<<"$srows"
    fi

    [ "$mo" -le 20 ] || DOD_MISSING="$DOD_MISSING
- motion: and $((mo - 20)) more motion findings. Fix the motion, then render again."
}

# True when a record run-tests.sh wrote is older than the last commit and ran on other files.
_dod_stale() { # <atelier-dir> <record>
    local ran head tree top
    top=$(dirname "$1")
    ran=$(jq -r '.ranAt | fromdateiso8601' "$2" 2>/dev/null)
    head=$(dod_last_code_commit "$top")
    tree=$(jq -r '.tree // empty' "$2" 2>/dev/null)
    [[ $ran =~ ^[0-9]+$ ]] && [[ $head =~ ^[0-9]+$ ]] && [ "$ran" -lt "$head" ] \
        && { [ -z "$tree" ] || [ "$tree" != "$(dod_head_tree "$top")" ]; }
}

# The SPEC's path from the marker, against the repo root. Empty when the marker names none.
_dod_spec_path() { # <cwd>
    local spec
    spec=$(jq -r '.spec // empty' "$1/.atelier/session.json" 2>/dev/null)
    case "$spec" in
        "") ;;
        /*) echo "$spec" ;;
        "~/"*) echo "$HOME/${spec#\~/}" ;;
        *) echo "$1/$spec" ;;
    esac
}

# The floor every lane stands on (disciplines/lanes.md, "The floor"): six filled lines under
# "## Floor". Three of them name a command, and run-tests.sh --as must have recorded that command
# passing on what ships. Sets FLOOR_MISSING to one line per problem. Read by dod_pr_body (the hard
# gate) and floor-check.sh (which /build runs before it calls a build ready).
dod_floor() { # <cwd> <text>
    local a="$1/.atelier" sec name key rest why rec cmd picked="" specp
    FLOOR_MISSING=""
    sec=$(printf '%s\n' "$2" | tr -d '\r' | awk '/^## /{ on = ($0 ~ /^## Floor[ \t]*$/); next } on')
    specp=$(_dod_spec_path "$1")
    [ -r "$specp" ] && picked=$(sed -n 's/^Sketch: \(docs\/sketches\/[a-z0-9-]*\).*/\1/p' "$specp" | head -n 1)
    while IFS='|' read -r name key; do
        rest=$(dod_floor_rest "$sec" "$name")
        why=$(dod_floor_paper "$name" "$rest")   # the words alone, as the host's CI reads them too
        if [[ $rest =~ ^(none|nothing)([,.[:space:]].*)?$ ]] && [[ $rest != *"<"*">"* ]]; then
            if [ "$name" = Sketch ] && [ -n "$picked" ]; then
                why="the SPEC names the sketch in $picked, so compare the build with it"
            fi
        elif [ -z "$why" ] && [ -n "$key" ]; then
            rec="$a/floor/$key.json"
            cmd=$(jq -r 'select((.exitCode | type) == "number") | .command // empty' "$rec" 2>/dev/null)
            if [ -z "$cmd" ]; then
                why="nothing recorded it. Run it through ~/.claude/atelier/guardrails/run-tests.sh --as $key <command>"
            elif [[ $rest != *"\`$cmd\`"* ]]; then
                why="the line doesn't name the command that was recorded, \`$cmd\`"
            elif ! jq -e '.pass == true and .exitCode == 0' "$rec" >/dev/null 2>&1; then
                why="\`$cmd\` was recorded failing"
            elif _dod_stale "$a" "$rec"; then
                why="\`$cmd\` was recorded before the last commit. Run it again on what ships"
            fi
        fi
        [ -z "$why" ] || FLOOR_MISSING="$FLOOR_MISSING${FLOOR_MISSING:+
}- floor: $name: $why."
    done <<<"$DOD_FLOOR_LINES"
}

# The three-word rule, for the awk programs below (the words() of DOD_SPEC_AWK and spec_gate.py).
DOD_WORDS_AWK='function words(s,   n, i, w, c) { n = split(s, w, /[ \t\f\v]+/); c = 0; for (i = 1; i <= n; i++) if (w[i] ~ /[A-Za-z]/) c++; return c }'

# A render warning that nobody answered blocks (see "warnings" in the header). Appends to DOD_MISSING.
dod_warnings() { # <atelier-dir>
    local a=$1 m slug rows kind text n=0
    for m in "$a"/renders/*/manifest.json; do
        [ -f "$m" ] || continue
        slug=$(basename "$(dirname "$m")")
        # An unreadable manifest is the overflow requirement's line; no second one here.
        rows=$(jq -r '
            if type != "object" or (has("warnings") | not) then empty
            elif (.warnings | type) != "array" then "LIST"
            else .warnings[] | if type == "string" then "W\t" + gsub("[\\x00-\\x1f\\x7f|]"; " ") else "LIST" end
            end' "$m" 2>/dev/null) || continue
        rows=$(awk -F'\t' -v book="$a/assumptions.md" "$DOD_WORDS_AWK"'
            BEGIN {
                while ((getline l < book) > 0) {
                    sub(/\r$/, "", l)
                    # One line may answer every same-picture warning, when it says how many there are.
                    if (l ~ /^- Warnings: same picture \| (reason|owner): .* \| covers: [0-9]+[ \t]*$/) {
                        r = l; sub(/^- Warnings: same picture \| /, "", r); c = r
                        sub(/ \| covers: [0-9]+[ \t]*$/, "", r); sub(/^.* \| covers: /, "", c)
                        GR[++ng] = r; GC[ng] = c + 0
                        continue
                    }
                    if (l !~ /^- Warning: ".*" \| (reason|owner): /) continue
                    q = l; sub(/^- Warning: "/, "", q); r = q
                    sub(/" \| (reason|owner): .*$/, "", q); sub(/^.*" \| /, "", r)
                    gsub(/[|\t]/, " ", q); Q[++nq] = q; R[nq] = r
                }
            }
            # A cause in three words or more, or who looks into it and by when. Not a shrug.
            function answers(r,   t) {
                if (r ~ /^owner: /) return r ~ /^owner: [^,]+, [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9][ \t]*$/
                t = tolower(substr(r, 9))
                return words(t) >= 3 && t !~ /not (yet )?(looked|checked|investigated|sure|known|clear)|unknown|no idea|todo|tbd|later|will (look|check)|don.?t know/
            }
            $1 == "LIST" { if (!bad++) print "LIST"; next }
            $1 == "W" {
                got = 0
                for (i = 1; i <= nq; i++) {
                    if (index($2, Q[i]) != 1 || (length(Q[i]) < 24 && Q[i] != $2)) continue
                    if (answers(R[i])) { got = 2; break }
                    got = 1
                }
                same = ($2 ~ / is pixel-identical to /)
                if (same) sp++
                if (got == 2) next
                if (same) { SK[++ns] = (got ? "WEAK" : "BARE"); ST[ns] = substr($2, 1, 160) }
                else print (got ? "WEAK" : "BARE") "\t" substr($2, 1, 160)
            }
            END {
                if (!ns) exit
                ok = 0; off = ""
                for (i = 1; i <= ng; i++) {
                    if (GC[i] != sp) { off = GC[i]; continue }
                    if (answers(GR[i])) ok = 2; else if (!ok) ok = 1
                }
                if (ok == 2) exit
                if (ok == 1) print "GWEAK\t" sp
                else if (off != "") print "GCOUNT\t" off " " sp
                else if (ns == 1) print SK[1] "\t" ST[1]
                else print "SAME\t" ns " " sp
            }' <<<"$rows")
        while IFS=$'\t' read -r kind text; do
            [ -n "$kind" ] || continue
            n=$((n + 1))
            [ "$n" -le 20 ] || continue
            case "$kind" in
                LIST) DOD_MISSING="$DOD_MISSING
- warnings: .atelier/renders/$slug/manifest.json has a \"warnings\" that is not a list of text lines, so they can't be checked. Run the render harness again." ;;
                SAME) DOD_MISSING="$DOD_MISSING
- warning: $slug has ${text%% *} 'two states, one picture' warnings with no line in .atelier/assumptions.md. Fix the setups and render again, log each one, or answer them together: - Warnings: same picture | reason: <the cause, three words or more> | covers: ${text##* }" ;;
                GCOUNT) DOD_MISSING="$DOD_MISSING
- warning: $slug has ${text##* } 'two states, one picture' warnings, and the line in .atelier/assumptions.md that answers them together says 'covers: ${text%% *}'. Look at the ones that are new, then write 'covers: ${text##* }'." ;;
                GWEAK) DOD_MISSING="$DOD_MISSING
- warning: $slug has $text 'two states, one picture' warnings answered together in .atelier/assumptions.md with no cause. After 'same picture', write '| reason: <the cause, three words or more>', or '| owner: <who>, <yyyy-mm-dd>', then '| covers: $text'. 'Not looked into' is not a reason." ;;
                WEAK) DOD_MISSING="$DOD_MISSING
- warning: $slug \"$text\" is logged in .atelier/assumptions.md with no cause. After the quote, write '| reason: <the cause, three words or more>', or '| owner: <who>, <yyyy-mm-dd>' when nobody has looked into it yet. 'Not looked into' is not a reason." ;;
                *) DOD_MISSING="$DOD_MISSING
- warning: $slug \"$text\" has no line in .atelier/assumptions.md. Fix what it names and render again, or log it: - Warning: \"<its opening words, 24 characters or more>\" | reason: <the cause, three words or more>, or the same line ending '| owner: <who>, <yyyy-mm-dd>'" ;;
            esac
        done <<<"$rows"
    done
    [ "$n" -le 20 ] || DOD_MISSING="$DOD_MISSING
- warning: and $((n - 20)) more render warnings with no reason logged. Fix or log each one."
}

# An invented component or token needs the SPEC's say-so (see "new parts" in the header).
dod_new_parts() { # <atelier-dir>
    local a=$1 n specp
    [ -f "$a/assumptions.md" ] || return 0
    specp=$(_dod_spec_path "$(dirname "$a")")
    [ -n "$specp" ] && [ -r "$specp" ] || specp=/dev/null
    n=$(awk -v specp="$specp" "$DOD_WORDS_AWK"'
        # The SPEC names it: the name stands in the SPEC as a word of its own.
        function named(nm,   s, i, b, e) {
            if (length(nm) < 3) return 0
            s = spec
            while ((i = index(s, nm)) > 0) {
                b = substr(" " s, i, 1); e = substr(s, i + length(nm), 1)
                if (b !~ /[A-Za-z0-9_-]/ && e !~ /[A-Za-z0-9_-]/) return 1
                s = substr(s, i + 1)
            }
            return 0
        }
        function close_entry() { if (inv && !named(name)) n++; inv = 0; name = "" }
        BEGIN {
            # HTML comments are not SPEC text: the template describes the line inside one.
            while ((getline line < specp) > 0) {
                sub(/\r$/, "", line); out = ""
                while (1) {
                    if (inc) { e = index(line, "-->"); if (!e) { line = ""; break } line = substr(line, e + 3); inc = 0 }
                    s = index(line, "<!--"); if (!s) { out = out line; break }
                    out = out substr(line, 1, s - 1); line = substr(line, s + 4); inc = 1
                }
                spec = spec "\n" out
                if (sub(/^New components: allowed, /, "", out) && words(out) >= 3) ok = 1
            }
        }
        { sub(/[ \t\r]+$/, "") }
        /^## / { close_entry(); next }
        /^- Name: / { name = substr($0, 9) }
        /^- Kind: invented-(component|token)$/ { inv = 1 }
        END { close_entry(); print (ok ? 0 : n + 0) }' "$a/assumptions.md" 2>/dev/null)
    [ "${n:-0}" -gt 0 ] || return 0
    DOD_MISSING="$DOD_MISSING
- new parts: .atelier/assumptions.md logs $n invented component or token entries the SPEC neither names nor allows. Take each one out and hand back a gap note (what was needed, where, the nearest existing thing). A piece the SPEC names gets '- Name: <the name as the SPEC writes it>' in its entry, and the owner allows others with the SPEC line 'New components: allowed, <what for, three words or more>'."
}

# The build's lane from the marker (disciplines/lanes.md). Empty for a build with no lane, which owes
# everything, and so does a lane this file doesn't know.
dod_lane() { jq -r '.lane // empty' "$1/session.json" 2>/dev/null; } # <atelier-dir>

dod_missing() {
    local a=$1 m p shots=0 f rule n=0 ov=0 slug rows kind st th bp px by
    local due_shots=1 due_log=1 due_critique=1
    DOD_MISSING=""
    DOD_EXCEPTED=""
    # What every lane owes is below with no condition: no overflow in a shot that was taken, a
    # passing test run on what ships, and no change under a protected path.
    case "$(dod_lane "$a")" in
        quick-fix) due_shots=0 due_log=0 due_critique=0 ;;
        logic) due_shots=0 ;;
    esac

    for m in "$a"/renders/*/manifest.json; do
        [ -f "$m" ] || continue
        for p in "$(dirname "$m")"/*.png; do
            [ -f "$p" ] && { shots=1; break 2; }
        done
    done
    [ "$shots" -eq 1 ] || [ "$due_shots" -eq 0 ] || DOD_MISSING="$DOD_MISSING
- screenshots: no .atelier/renders/<slug>/manifest.json with at least one .png beside it. Run the render harness."

    # overflow: any shot with overflowX above 0 fails (failures.md F28, retired into this check).
    # A manifest that can't be read, or has no shots list, fails too, the way an unreadable
    # tests.json does. A shot with no overflowX (missing or error shots, or a measurement that
    # threw) is skipped; one whose overflowX is not a number fails. No waiver: like the other
    # checks here, there is no override file, variable or flag.
    for m in "$a"/renders/*/manifest.json; do
        [ -f "$m" ] || continue
        slug=$(basename "$(dirname "$m")")
        rows=$(jq -r '
            def c: tostring | gsub("[|\\n\\r]"; " ");
            if type == "object" and (.shots | type) == "array" then
                .shots[] | select(type == "object")
                | if has("overflowX") and ((.overflowX | type) != "number") then
                    "BAD|\(.state // "?" | c)|\(.theme // "?" | c)|\(.bp // "?" | c)"
                  elif (.overflowX // 0) > 0 then
                    "OVER|\(.state // "?" | c)|\(.theme // "?" | c)|\(.bp // "?" | c)|\(.overflowX)|\(.overflowBy // "" | c)"
                  else empty end
            else "MALFORMED" end' "$m" 2>/dev/null) || rows="MALFORMED"
        while IFS='|' read -r kind st th bp px by; do
            [ -n "$kind" ] || continue
            ov=$((ov + 1))
            [ "$ov" -le 20 ] || continue
            case "$kind" in
                MALFORMED) DOD_MISSING="$DOD_MISSING
- overflow: .atelier/renders/$slug/manifest.json is unreadable or has no shots list, so horizontal overflow can't be checked. Run the render harness again." ;;
                BAD) DOD_MISSING="$DOD_MISSING
- overflow: $slug $st.$th.$bp has an overflowX that is not a number, so overflow can't be checked. Run the render harness again." ;;
                *) DOD_MISSING="$DOD_MISSING
- overflow: $slug $st.$th.$bp is ${px}px wider than the viewport${by:+ (widest: $by)}. Give a width-dependent story a fullscreen or padded layout, or fix the overflow, then render again." ;;
            esac
        done <<<"$rows"
    done
    [ "$ov" -le 20 ] || DOD_MISSING="$DOD_MISSING
- overflow: and $((ov - 20)) more overflow findings. Fix the overflow, then render again."

    dod_warnings "$a"
    [ "$due_shots" -eq 0 ] || dod_motion "$a"
    # N6: a host with a setup file is rendered at its widths and checked against its spacing scale.
    # A render without --host there took neither, so its spacing went unchecked.
    if [ "$due_shots" -eq 1 ] && [ -f "$a/../docs/atelier-host.md" ]; then
        for m in "$a"/renders/*/manifest.json; do
            [ -f "$m" ] || continue
            jq -e 'type == "object" and (.shots | type) == "array"' "$m" >/dev/null 2>&1 || continue
            jq -e 'has("host")' "$m" >/dev/null 2>&1 || DOD_MISSING="$DOD_MISSING
- spacing: .atelier/renders/$(basename "$(dirname "$m")") was rendered without --host, but docs/atelier-host.md exists, so its widths and spacing scale were not used. Render again with --host docs/atelier-host.md."
        done
    fi

    [ -s "$a/assumptions.md" ] || [ "$due_log" -eq 0 ] || DOD_MISSING="$DOD_MISSING
- assumptions: .atelier/assumptions.md is missing or empty. Log every unspecified choice and invented component."
    dod_new_parts "$a"

    if [ ! -f "$a/tests.json" ] || ! jq -e 'type == "object"' "$a/tests.json" >/dev/null 2>&1; then
        DOD_MISSING="$DOD_MISSING
- tests: .atelier/tests.json is missing or unreadable. Run the tests through ~/.claude/atelier/guardrails/run-tests.sh <command>."
    elif ! jq -e 'has("exitCode") and (.exitCode | type) == "number"' "$a/tests.json" >/dev/null 2>&1; then
        DOD_MISSING="$DOD_MISSING
- tests: .atelier/tests.json was not written by run-tests.sh; run the tests through ~/.claude/atelier/guardrails/run-tests.sh"
    elif ! jq -e '.pass == true' "$a/tests.json" >/dev/null 2>&1; then
        DOD_MISSING="$DOD_MISSING
- tests: .atelier/tests.json doesn't report {\"pass\": true}. Fix the failures and run the tests again through ~/.claude/atelier/guardrails/run-tests.sh <command>."
    else
        # The record must describe what ships: a commit after the run, comment fixes
        # included, leaves it stale (F44). Skipped when the repo has no commit yet or
        # ranAt can't be read as an ISO 8601 UTC time. A commit that only touches /wrap's
        # docs/atelier-status.md changes nothing that ships, so it is not counted.
        # A commit of exactly the files the tests ran on changes nothing either: the record
        # carries their tree, and one equal to HEAD's is not stale whatever the clock says
        # (motion-lab finding 15: record, then commit, was called stale on every pass).
        if _dod_stale "$a" "$a/tests.json"; then
            DOD_MISSING="$DOD_MISSING
- tests: .atelier/tests.json was recorded before the last commit, so it doesn't describe what ships. Run the tests again through ~/.claude/atelier/guardrails/run-tests.sh <command>."
        fi
    fi

    if [ "$due_critique" -eq 1 ] && { [ ! -s "$a/critique.md" ] || ! grep -qE '^Verdict:' "$a/critique.md"; }; then
        DOD_MISSING="$DOD_MISSING
- critique: .atelier/critique.md is missing, empty, or has no line starting 'Verdict:'. Get the Critic's review and save it."
    fi

    [ -z "${LANE_LIB_MISSING:-}" ] || DOD_MISSING="$DOD_MISSING
- lane: lane-lib.sh is missing, so the protected-path check can't run. Restore it or re-run guardrails/install.sh."
    lane_offenders "$(dirname "$a")"
    while IFS='|' read -r f rule; do
        [ -n "$f" ] || continue
        n=$((n + 1))
        [ "$n" -le 20 ] || continue
        DOD_MISSING="$DOD_MISSING
- lane: $f is changed and sits under a protected path (rule '$rule'). Revert it (git restore --staged --worktree, or delete it if it is new) and tell the user."
    done <<<"$LANE_OFFENDERS"
    [ "$n" -le 20 ] || DOD_MISSING="$DOD_MISSING
- lane: and $((n - 20)) more files under protected paths. Revert them all and tell the user."
    DOD_MISSING=$(printf '%s\n' "$DOD_MISSING" | sed '/^$/d')
    # Excepted failures block nothing. They are listed under the reasons when something else blocks,
    # so the reader sees they were looked at; with nothing else missing the gate stays silent.
    DOD_EXCEPTED=$(printf '%s\n' "$DOD_EXCEPTED" | sed '/^$/d')
    [ -z "$DOD_MISSING" ] || [ -z "$DOD_EXCEPTED" ] || DOD_MISSING="$DOD_MISSING
$DOD_EXCEPTED"
}

# The jq program that finds the PR body in the words after `gh pr create` (see dod_pr_body).
# Its input is {"args": [...], "cd": bool, "unparsed": bool}. It prints
# {"kind": "file" | "text" | "none", "value": <path or text>}. File and text bodies are
# tracked apart, the last of each wins, and a file flag beats any text: gh posts the file when
# both are given, whatever the order. A flag that takes a value but is not a body flag has its
# value skipped, so a title that happens to read "-F" is not taken for a flag. `-F=path` and
# `-b=text` read as path and text, the way pflag reads them.
DOD_PR_BODY_JQ='
def valflags: ["-t","--title","-B","--base","-H","--head","-a","--assignee","-l","--label","-m","--milestone","-p","--project","-r","--reviewer","-T","--template","--recover"];
.args as $a
| reduce range(0; ($a | length)) as $i ({skip: false, file: null, text: null};
    if .skip then .skip = false
    else $a[$i] as $t
      | if ($t == "--body-file" or $t == "-F") then .file = ($a[$i + 1] // "") | .skip = true
        elif ($t | startswith("--body-file=")) then .file = ($t | ltrimstr("--body-file="))
        elif ($t == "--body" or $t == "-b") then .text = ($a[$i + 1] // "") | .skip = true
        elif ($t | startswith("--body=")) then .text = ($t | ltrimstr("--body="))
        elif ($t | test("^-F.")) then .file = ($t[2:] | ltrimstr("="))
        elif ($t | test("^-b.")) then .text = ($t[2:] | ltrimstr("="))
        elif any(valflags[]; . == $t) then .skip = true
        else . end
    end)
| if .file != null then {kind: "file", value: .file}
  elif .text != null then {kind: "text", value: .text}
  else {kind: "none", value: ""} end'

# _dod_trim lives in paperwork-lib.sh.

# The committer time of the last commit that touches anything but docs/atelier-*.md, the status
# files and the findings files, and a sketch's built.png, all committed after the tests and the walk.
# Empty with no such commit.
dod_last_code_commit() { # <dir in the repo>
    git -C "$1" log -1 --format=%ct -- ':(top)' ':(top,exclude,glob)docs/atelier-*.md' ':(top,exclude,glob)docs/atelier-findings/**' ':(top,exclude,glob)docs/sketches/*/built.png' 2>/dev/null
}

# HEAD's tree less Atelier's own files, built in a throwaway index: the same tree run-tests.sh
# records for the files the tests ran on. Empty when it can't be made.
dod_head_tree() { # <dir in the repo>
    local idx tree
    idx=$(mktemp) || return 0
    rm -f "$idx"
    tree=$(GIT_INDEX_FILE="$idx" git -C "$1" read-tree HEAD 2>/dev/null \
        && GIT_INDEX_FILE="$idx" git -C "$1" rm -r -f -q --cached --ignore-unmatch -- ':(top,glob)**/.atelier/**' ':(top,glob)**/docs/atelier-*.md' ':(top,glob)**/docs/atelier-findings/**' ':(top,glob)**/docs/sketches/*/built.png' >/dev/null 2>&1 \
        && GIT_INDEX_FILE="$idx" git -C "$1" write-tree 2>/dev/null)
    rm -f "$idx"
    printf '%s' "$tree"
}

# Reads a PR body and DOD_DW (the done-when strings, one per line). Prints one row per string:
# P proven (a "- \"<string>\": " line under "## Done when, proven" with two backtick spans, the
# command and its output), O owed (the same start under "## Owed" with a reason of three words or
# more, the words() rule of DOD_SPEC_AWK and spec_gate.py), Q owed with a short reason, N neither.
DOD_DONE_WHEN_AWK='
function words(s,   n, i, w, c) { n = split(s, w, /[ \t\f\v]+/); c = 0; for (i = 1; i <= n; i++) if (w[i] ~ /[A-Za-z]/) c++; return c }
BEGIN { US = sprintf("%c", 31); n = split(ENVIRON["DOD_DW"], want, "\n") }
/^## / { sec = $0; sub(/^## /, "", sec); sub(/[ \t]+$/, "", sec); next }
{
  for (i = 1; i <= n; i++) {
    p = "- \"" want[i] "\": "
    if (want[i] == "" || index($0, p) != 1) continue
    rest = substr($0, length(p) + 1)
    if (sec == "Owed") sub(/[ \t(]*Owner: .*$/, "", rest)
    if (sec == "Done when, proven" && rest ~ /`[^`]+`.*`[^`]+`/) got[i] = "P"
    else if (sec == "Owed" && got[i] != "P" && got[i] != "O") got[i] = (words(rest) >= 3 ? "O" : "Q")
  }
}
END { for (i = 1; i <= n; i++) if (want[i] != "") print (i in got ? got[i] : "N") US want[i] }'

# Every line under "## Owed" ends with who owes it and in which of the project's lanes:
# "Owner: <who>, <lane> lane." (disciplines/lanes.md, "What is owed"). Prints one row per line,
# <lane> US <line>, with BAD for the lane when the ending isn't there or names nobody. The reader,
# dod_owed_rows, lives in paperwork-lib.sh.

# An Owed line with no owner is refused. One addressed to a named lane has to be, word for word, in
# that lane's status file as committed, the one whose title is "# Atelier status, <lane> lane".
_dod_owed() { # <cwd> <body>
    local lane line file
    while IFS="$(printf '\037')" read -r lane line; do
        case "$lane" in
            ""|this) ;;
            BAD) PR_BODY_MISSING="$PR_BODY_MISSING
- pr body: this line under '## Owed' doesn't say who owes it: $line. End it with: Owner: <who>, this lane.   (or the other lane's name, for example: Owner: Bernardo, cms lane.)" ;;
            *)
                file=$(git -C "$1" grep -lE "^# Atelier status, $lane lane[[:space:]]*$" HEAD -- ':(glob)docs/atelier-status*.md' 2>/dev/null | head -n 1)
                if [ -z "$file" ]; then
                    PR_BODY_MISSING="$PR_BODY_MISSING
- pr body: an Owed line is addressed to the $lane lane, and no committed status file is titled '# Atelier status, $lane lane'. Write docs/atelier-status-$lane.md from templates/atelier-status.md with the line under its ## Owed, and commit it."
                elif ! dod_owed_rows "$(git -C "$1" show "$file" 2>/dev/null)" | cut -d "$(printf '\037')" -f 2- | grep -Fqx -- "$line"; then
                    PR_BODY_MISSING="$PR_BODY_MISSING
- pr body: this Owed line is addressed to the $lane lane and isn't in ${file#HEAD:}: $line. Copy it there word for word, under ## Owed, and commit it."
                fi
                ;;
        esac
    done < <(dod_owed_rows "$2")
}

# Everything committed in the findings files: the shared one, and the one each branch writes (U116).
_dod_findings() { # <cwd>
    git -C "$1" grep -h '' HEAD -- docs/atelier-findings.md docs/atelier-findings 2>/dev/null | tr -d '\r'
}

# Every lane leaves what it found (disciplines/lanes.md, "What was found"): a "Finding:" line in the
# PR body, whose words are also in a findings file as committed, so the next build reads
# them. "Finding: none, <reason>" needs no line in the file.
_dod_finding() { # <cwd> <body>
    local line rest why any="" file
    file=$(_dod_findings "$1")
    while IFS= read -r line; do
        any=1 why=""
        rest=$(_dod_trim "${line#Finding:}")
        if [[ $rest == *"<"*">"* ]]; then
            why="it still holds a <placeholder>"
        elif [[ $rest =~ ^[Nn]one([,.[:space:]].*)?$ ]]; then
            [ "$(wc -w <<<"${rest:4}")" -ge 3 ] || why="a none needs its reason, in three words or more"
        elif [ "$(wc -w <<<"$rest")" -lt 3 ]; then
            why="say what bit and what to do instead"
        elif ! grep -Fq -- "$rest" <<<"$file"; then
            why="it isn't in this branch's findings file, where the next build would read it. Add it word for word to the file guardrails/findings-file.sh names (the form is in templates/atelier-findings-pr.md) and commit it"
        fi
        [ -z "$why" ] || PR_BODY_MISSING="$PR_BODY_MISSING
- pr body: the line '$line': $why."
    done < <(grep '^Finding:' <<<"$2")
    [ -n "$any" ] || PR_BODY_MISSING="$PR_BODY_MISSING
- pr body: no line starting 'Finding:'. Add what this build ran into and what to do instead, or: Finding: none, <reason>"
}

# A call that flipped is logged (disciplines/lanes.md, "What flipped"): each table row under
# "## Reversals" in the PR body fills its four cells and is in the committed findings file, word for
# word. No section means nothing flipped, which only the session can know.
_dod_reversals() { # <cwd> <body>
    local row why file
    file=$(_dod_findings "$1")
    while IFS= read -r row; do
        why=""
        if ! [[ $row =~ ^\|([^|]*[^|[:space:]][^|]*\|){4}[[:space:]]*$ ]]; then
            why="needs four filled cells: when, what flipped, where it was caught, what it cost"
        elif ! grep -Fqx -- "$row" <<<"$file"; then
            why="isn't in this branch's findings file. Add the row word for word under ## Reversals in the file guardrails/findings-file.sh names, and commit it"
        fi
        [ -z "$why" ] || PR_BODY_MISSING="$PR_BODY_MISSING
- pr body: the Reversals row '$row' $why."
    done < <(awk '/^## /{ on = ($0 ~ /^## Reversals[ \t]*$/); next } on && /^\|/ && !/^\| *When *\|/ && !/^[|: -]+$/' <<<"$2")
}

# The SPEC's Goal line "Core task done when:" (item 10). Each quoted string in it, or the whole
# text when it quotes nothing, is proven in the PR body or owed. A proof is trusted only against
# the walk log at .atelier/walk/<walk plan slug>/log.json, and only when that log ended after the
# last commit (the stale-record rule tests.json uses), met its done check, and checked the string.
# A SPEC without the line needs none of this.
_dod_done_when() { # <cwd> <spec path> <body>
    local cwd=$1 dline dlist row s none="" short="" proven="" slug log endt head why checked
    dline=$(tr -d '\r' < "$2" | awk '/^## /{ g = ($0 ~ /^## Goal[ \t]*$/); next } g && /^Core task done when: /{ sub(/^Core task done when: /, ""); print; exit }')
    [ -n "$dline" ] || return 0
    dlist=$(printf '%s\n' "$dline" | grep -o '"[^"]*"' | sed 's/^"//; s/"$//; /^$/d')
    [ -n "$dlist" ] || dlist=$dline
    if ! printf '%s\n' "$3" | grep -q '^## Done when, proven[[:space:]]*$'; then
        PR_BODY_MISSING="$PR_BODY_MISSING
- pr body: the SPEC has a Core task done when line, and the body has no '## Done when, proven' section. Add it, with one line per string: - \"<string>\": \`<command>\` printed \`<output>\`, or list the string under '## Owed' with why."
        return 0
    fi
    while IFS="$(printf '\037')" read -r row s; do
        case "$row" in
            P) proven="$proven$s"$'\n' ;;
            Q) short="$short${short:+, }\"$s\"" ;;
            N) none="$none${none:+, }\"$s\"" ;;
        esac
    done < <(printf '%s\n' "$3" | DOD_DW="$dlist" awk "$DOD_DONE_WHEN_AWK")
    [ -z "$none" ] || PR_BODY_MISSING="$PR_BODY_MISSING
- pr body: the SPEC's done-when $none is neither proven under '## Done when, proven' nor listed under '## Owed'. Add - \"<string>\": \`<command>\` printed \`<output>\`, or the same start under Owed with why."
    [ -z "$short" ] || PR_BODY_MISSING="$PR_BODY_MISSING
- pr body: $short is listed under '## Owed' with a reason under three words. Say why it can't be proven yet in three words or more."
    [ -n "$proven" ] || return 0
    # These two lanes have no walk, so the command and its output in the body are the proof.
    case "$(dod_lane "$cwd/.atelier")" in logic|sketch-first) return 0 ;; esac
    slug=$(jq -r '.slug // empty' "$cwd/.atelier/walk-plan.json" 2>/dev/null)
    log="$cwd/.atelier/walk/$slug/log.json"
    if [ -z "$slug" ] || [ ! -r "$log" ]; then
        why="there is no walk log at .atelier/walk/<the walk plan's slug>/log.json"
    else
        endt=$(jq -r '.endedAt | sub("\\.[0-9]+Z$"; "Z") | fromdateiso8601' "$log" 2>/dev/null)
        head=$(dod_last_code_commit "$cwd")
        if ! [[ $endt =~ ^[0-9]+$ ]]; then
            why="the walk log has no endedAt time the gate can read"
        elif [[ $head =~ ^[0-9]+$ ]] && [ "$endt" -lt "$head" ]; then
            why="the walk log ended before the last commit, so it doesn't describe what ships"
        elif ! jq -e '.doneWhen.met == true' "$log" >/dev/null 2>&1; then
            why="the walk log's doneWhen.met is not true"
        fi
    fi
    if [ -n "${why:-}" ]; then
        PR_BODY_MISSING="$PR_BODY_MISSING
- pr body: the done-when strings are under 'Done when, proven', but $why. Walk again on what ships, or move them under '## Owed' with why."
        return 0
    fi
    checked=$(jq -r '.doneWhen | if .all then .all[] elif .text then .text else empty end' "$cwd/.atelier/walk-plan.json" 2>/dev/null)
    while IFS= read -r s; do
        [ -n "$s" ] && ! printf '%s\n' "$checked" | grep -Fqx -- "$s" && PR_BODY_MISSING="$PR_BODY_MISSING
- pr body: \"$s\" is under 'Done when, proven', but the walk plan's doneWhen never checked it. Put it in doneWhen.all and walk again, or move it under '## Owed' with why."
    done <<<"$proven"
    return 0
}

_dod_under() { awk -v want="$1" '/^## /{ sub(/^## /, ""); sub(/[ \t]+$/, ""); on = ($0 == want); next } on' <<<"$2"; } # <heading> <text>

# U46: the wrap-up can't be skipped. A build PR in a lane that logs assumptions goes up only once every
# assumption has the owner's verdict and the body says the build's lessons were offered to Atelier.
LESSONS_RE='^Lessons: (offered [0-9]+ on [0-9]{4}-[0-9]{2}-[0-9]{2}|none to offer, [^[:space:]]+ [^[:space:]]+ [^[:space:]]+.*)$'
_dod_wrapup() { # <cwd> <body>
    local a="$1/.atelier" empty
    [ "$(dod_lane "$a")" != quick-fix ] || return 0
    [ -f "$a/session.json" ] || return 0
    if [ -f "$a/assumptions.md" ]; then
        empty=$(awk '
            function close_entry() { if (id != "" && !said) out = out (out == "" ? "" : ", ") id }
            /^## A[0-9]+[[:space:]]*$/ { close_entry(); id = $2; said = 0; next }
            /^## / { close_entry(); id = ""; next }
            id != "" && /^- Verdict:[[:space:]]*[^[:space:]]/ { said = 1 }
            END { close_entry(); print out }' "$a/assumptions.md")
        [ -z "$empty" ] || PR_BODY_MISSING="$PR_BODY_MISSING
- wrap: $empty in .atelier/assumptions.md $( [ "${empty#*,}" = "$empty" ] && echo has || echo have) no verdict. Ask the owner for each one (/wrap step 3) and write the answer on its '- Verdict:' line."
    fi
    # U57: a verdict the owner handed to Claude says so in assumptions.md ("- Verdict: right, Claude's call")
    # and gets its own "Claude's call:" line in the body, quoting the words that handed it over.
    local calls id bad
    if [ -f "$a/assumptions.md" ]; then
        calls=$(awk '/^## A[0-9]+[[:space:]]*$/ { id = $2; next } /^## / { id = ""; next }
            id != "" && /^- Verdict:/ && tolower($0) ~ /claude.s call/ { print id }' "$a/assumptions.md")
        for id in $calls; do
            printf '%s\n' "$2" | tr -d '\r' | grep -E "^Claude[’']s call:" | grep -Eq "(^|[^A-Za-z0-9])$id([^0-9]|$)" || PR_BODY_MISSING="$PR_BODY_MISSING
- wrap: $id's verdict is Claude's call, and the body has no 'Claude's call:' line naming $id. Add: Claude's call: $id <right or wrong>. Handed over: \"<the owner's words>\""
        done
    fi
    while IFS= read -r bad; do
        [ -n "$bad" ] && PR_BODY_MISSING="$PR_BODY_MISSING
- pr body: this line doesn't quote what the owner said when they handed it over: $bad. Write it as: Claude's call: <what Claude decided>. Handed over: \"<the owner's words>\""
    done <<<"$(dod_bad_calls "$2")"
    printf '%s\n' "$2" | grep -Eq "$LESSONS_RE" || PR_BODY_MISSING="$PR_BODY_MISSING
- pr body: no Lessons line, so nothing says this build's lessons were offered to Atelier. Offer them (/wrap step 4), then add one line: Lessons: offered <n> on <yyyy-mm-dd>, or Lessons: none to offer, <why, three words or more>."
}

# U42: Claude runs a hand check before handing it over. A PR whose "## Owed" hands the owner something to try
# (a promise checked only on a fake, a real phone for touch, anything to do by hand) carries a "## Hand check"
# section: who ran it first and when, the state it starts from, and a tab named on every numbered step.
DOD_HAND_RE='only checked against a fake|^- Touch on a real phone:|by hand|hand check'
# The one an Owed line names after its last "Owner:". Claude, a build or a ticket is not a person.
_dod_owner() { sed -E 's/.*Owner:[[:space:]]*//' <<<"$1"; }
_dod_owner_is_person() { ! grep -Eiq '^(Claude|the Builder|Builder|the next |a |an |ticket|#)|build' <<<"$(_dod_owner "$1")"; }
_dod_person_owed() { # <body>: the hand checks under "## Owed" handed to a person
    local line
    while IFS= read -r line; do
        grep -Eiq "$DOD_HAND_RE" <<<"$line" && _dod_owner_is_person "$line" && printf '%s\n' "$line"
    done < <(_dod_under Owed "$1" | grep '^- ')
    return 0
}

# U55: a budget for the owed list (Canon audit 2, T31). Of the 19 checks Canon handed its owner, 9 were "try it
# signed in on the live page", which Claude can run itself in mock mode. Only three kinds go to a person: a real
# phone, by ear, and real time (a clock, a limit that lifts). Claude runs the rest and logs what it saw.
DOD_KIND_RE='real phone|by ear|real time|real-time'
_dod_owed_budget() { # <body>
    local line short
    while IFS= read -r line; do
        grep -Eiq "$DOD_KIND_RE" <<<"$line" && continue
        short=$(cut -c1-90 <<<"$line")
        PR_BODY_MISSING="$PR_BODY_MISSING
- pr body: '## Owed' hands a person a check that isn't on a real phone, by ear or in real time: '$short'. Run it yourself, signed in on mock mode if it needs an account, and give the line to Claude with what you saw: ... mock run <yyyy-mm-dd>: <what you saw>. Owner: Claude, this lane. A person gets only a real phone, by ear or real time."
    done < <(_dod_person_owed "$1")
    while IFS= read -r line; do
        grep -Eiq "$DOD_HAND_RE" <<<"$line" || continue
        _dod_owner_is_person "$line" && continue
        grep -Eiq '^Claude' <<<"$(_dod_owner "$line")" || continue
        grep -Eq 'mock run [0-9]{4}-[0-9]{2}-[0-9]{2}: [^[:space:]]' <<<"$line" && continue
        short=$(cut -c1-90 <<<"$line")
        PR_BODY_MISSING="$PR_BODY_MISSING
- pr body: '## Owed' gives Claude a check with no result: '$short'. Run it and log it in the line: mock run <yyyy-mm-dd>: <what you saw>."
    done < <(_dod_under Owed "$1" | grep '^- ')
    return 0
}

_dod_hand_check() { # <body>
    local owed sec run start steps untabbed
    owed=$(_dod_person_owed "$1")
    [ -n "$owed" ] || return 0
    sec=$(_dod_under "Hand check" "$1")
    if ! printf '%s\n' "$1" | grep -q '^## Hand check[[:space:]]*$'; then
        PR_BODY_MISSING="$PR_BODY_MISSING
- pr body: '## Owed' hands the owner a check to try, and the body has no '## Hand check' section. Run it yourself first, in the owner's browser, then add: ## Hand check, a line 'Run first: <who>, <yyyy-mm-dd hh:mm>', a line 'Start: <the state it starts from, such as signed out>', and numbered steps that each open with the tab, '1. [Tab A] <what to do and what to see>'."
        return 0
    fi
    run=$(grep -E '^Run first: [^,<>]+, [0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2}' <<<"$sec")
    start=$(grep -E '^Start: [^<>[:space:]]+' <<<"$sec")
    steps=$(grep -E '^[0-9]+\. ' <<<"$sec")
    untabbed=$(grep -Ev '^[0-9]+\. \[[^]<>]+\] [^[:space:]]' <<<"$steps" | cut -d. -f1 | paste -sd, - | sed 's/,/, /g')
    [ -n "$run" ] || PR_BODY_MISSING="$PR_BODY_MISSING
- pr body: '## Hand check' doesn't say it was run first. Run it in the owner's browser, then add: Run first: <who>, <yyyy-mm-dd hh:mm>"
    [ -n "$start" ] || PR_BODY_MISSING="$PR_BODY_MISSING
- pr body: '## Hand check' doesn't name the state it starts from. Add: Start: <such as signed out, in a fresh window>"
    if [ -z "$steps" ]; then
        PR_BODY_MISSING="$PR_BODY_MISSING
- pr body: '## Hand check' has no numbered steps. Add them, each opening with its tab: 1. [Tab A] <what to do and what to see>"
    elif [ -n "$untabbed" ]; then
        PR_BODY_MISSING="$PR_BODY_MISSING
- pr body: '## Hand check' step $untabbed doesn't name its tab. Open each step with it: 1. [Tab A] <what to do and what to see>"
    fi
}

# The SPEC's promises (U21, U26). Each `Check:` has to be in the record promise-check.sh wrote, holding,
# on what ships. A promise whose only checks ran against a fake also needs its hand check under "## Owed".
# An older SPEC has no Check lines and owes none of this.
_dod_promises() { # <cwd> <spec path> <body>
    local a="$1/.atelier" want rec fakes row s line why="" again
    again="Run ~/.claude/atelier/guardrails/promise-check.sh <SPEC path> on the committed files."
    want=$(python3 -I -B "$(dirname "${BASH_SOURCE[0]}")/../skills/spec/tests/spec_gate.py" --promises "$2" 2>/dev/null)
    if ! jq -e 'type == "array"' >/dev/null 2>&1 <<<"$want"; then
        PR_BODY_MISSING="$PR_BODY_MISSING
- promises: couldn't read the checks in the SPEC, so nothing says its promises hold. Run skills/spec/tests/spec_gate.py on it to see why."
        return 0
    fi
    [ "$want" != "[]" ] || return 0
    rec="$a/promises.json"
    if [ -f "$a/promise-lock.json" ] && ! jq -e --argjson want "$want" '. == $want' "$a/promise-lock.json" >/dev/null 2>&1; then
        why="the SPEC's checks changed since the build opened, and changing a check is the user's call (U41). Put them back, or the user runs promise-check.sh --relock <SPEC path>."
    elif ! jq -e '.checks | type == "array"' "$rec" >/dev/null 2>&1; then
        why="nothing recorded the SPEC's checks. $again"
    elif ! jq -e --argjson want "$want" '[.checks[] | del(.exitCode, .kept)] == $want' "$rec" >/dev/null 2>&1; then
        why="the SPEC's checks are not the ones that were recorded. $again"
    elif _dod_stale "$a" "$rec"; then
        why="the checks were recorded before the last commit, so they don't describe what ships. $again"
    fi
    [ -z "$why" ] || PR_BODY_MISSING="$PR_BODY_MISSING
- promises: $why"
    [ -n "$why" ] || while IFS= read -r line; do
        [ -z "$line" ] || PR_BODY_MISSING="$PR_BODY_MISSING
- promises: $line. Fix the build, commit, and run promise-check.sh again."
    done < <(jq -r '.checks[] | if .exitCode != 0 then "\"\(.promise)\" is broken, `\(.command)` exited \(.exitCode)" elif .kept == false then "\"\(.promise)\" is checked by a test that doesn'"'"'t hold the SPEC'"'"'s Kept when words, `\(.command)`" else empty end' "$rec")
    fakes=$(jq -r 'group_by(.promise)[] | select(all(.[]; .against == "fake")) | .[0].promise' <<<"$want")
    [ -n "$fakes" ] || return 0
    while IFS="$(printf '\037')" read -r row s; do
        [ "$row" = O ] || PR_BODY_MISSING="$PR_BODY_MISSING
- pr body: the promise \"$s\" was only checked against a fake, and '## Owed' has no hand check for it. Add: - \"$s\": only checked against a fake, so <what you tried, and where>, mock run <yyyy-mm-dd>: <what you saw>. Owner: Claude, this lane. A person gets it only when it needs a real phone, by ear or real time."
    done < <({ echo "## Owed"; _dod_under Owed "$3"; } | DOD_DW="$fakes" awk "$DOD_DONE_WHEN_AWK")
}

# U58: a page built from a picked sketch shows both pictures in the PR, says what changed since the pick, and
# says so when the blind walk struggled. Canon's Graph view matched its sketch in structure, came out far
# louder, and was replaced within two hours of its merge.
_dod_sketch_pair() { # <cwd> <spec path> <body>
    local a="$1/.atelier" folder rec sec still why="" changed rough counts line walked
    walked=$(dod_lane "$a")
    case "$walked" in sketch-first|sketch-first-heavy) ;; *) return 0 ;; esac
    folder=$(sed -n 's/^Sketch: \(docs\/sketches\/[a-z0-9-]*\).*/\1/p' "$2" | head -n 1)
    [ -n "$folder" ] || return 0
    rec="$a/sketch-pair.json"
    still=$(jq -r --arg f "$folder" 'select(.folder == $f) | .still // empty' "$rec" 2>/dev/null)
    sec=$(_dod_under "Sketch beside build" "$3")
    if [ -z "$still" ]; then
        why="nobody put the picked sketch in $folder beside the built page. Run ~/.claude/atelier/guardrails/sketch-pair.sh make $folder <still> <render png>, and commit built.png"
    elif [ "$(jq -r '.tree // empty' "$rec")" != "$(dod_head_tree "$1")" ]; then
        why="the build changed since built.png was made. Render again and run sketch-pair.sh make again"
    elif ! git -C "$1" cat-file -e "HEAD:./$folder/built.png" 2>/dev/null || ! git -C "$1" diff --quiet HEAD -- "$folder/built.png" 2>/dev/null; then
        why="$folder/built.png isn't committed as it is now, so the PR can't show it"
    elif ! grep -Fq "$folder/$still" <<<"$sec" || ! grep -Fq "$folder/built.png" <<<"$sec"; then
        why="no '## Sketch beside build' section with both pictures. Paste what sketch-pair.sh show <commit> prints"
    fi
    if [ -n "$why" ]; then
        PR_BODY_MISSING="$PR_BODY_MISSING
- sketch pair: $why."
        return 0
    fi
    changed=$(sed -n 's/^- Changed since the pick:[[:space:]]*//p' <<<"$sec" | head -n 1)
    if [[ $changed == *"<"*">"* ]] || [ "$(wc -w <<<"$changed")" -lt 3 ]; then
        PR_BODY_MISSING="$PR_BODY_MISSING
- sketch pair: say what changed, in three words or more: - Changed since the pick: <what a person would notice, colour, line weight, size and density included>, or: none, <reason>"
    fi
    [ "$walked" = sketch-first-heavy ] || return 0
    rough=$(atelier_rough_walk "$a/walk/$(jq -r '.slug // empty' "$a/walk-plan.json" 2>/dev/null)/log.json")
    [ -n "$rough" ] || return 0
    counts=${rough%% <*}
    line=$(grep -F -- "$counts" <<<"$sec" | head -n 1)
    if [ -z "$line" ] || [[ $line == *"<"*">"* ]] || [ "$(wc -w <<<"${line#*"$counts"}")" -lt 3 ]; then
        PR_BODY_MISSING="$PR_BODY_MISSING
- sketch pair: the blind walk struggled, and the owner should know before the merge. Add under '## Sketch beside build': $rough"
    fi
}

# Touch work (T4). When the PR changes a line that handles touch, "## Owed" carries the real phone by
# default, because an emulator is a preview and never a phone. Once a person has tried it, the same line
# goes under "Done when, proven" instead. The files come from git, so a quick fix with no SPEC is covered.
DOD_TOUCH_RE='touch(start|move|end|cancel)|Touch(Start|Move|End|Cancel|Event)|touch-(action|none|pan|manipulation)|touchAction|pointer(down|move|cancel)|Pointer(Down|Move|Cancel)|onPan|onSwipe|useDrag|useSwipe|visualViewport|(pointer|any-pointer): ?coarse|hover: ?none'
_dod_touch() { # <cwd> <body>
    local b files="" line
    for b in origin/HEAD origin/main main "$(jq -r '.startCommit // empty' "$1/.atelier/session.json" 2>/dev/null)"; do
        [ -n "$b" ] && git -C "$1" merge-base "$b" HEAD >/dev/null 2>&1 || continue
        files=$(git -C "$1" diff --name-only -G"$DOD_TOUCH_RE" "$b...HEAD" -- '*.ts' '*.tsx' '*.js' '*.jsx' '*.mjs' '*.css' '*.scss' '*.vue' '*.svelte' '*.astro' '*.html' \
            ':(exclude,glob)**/*.test.*' ':(exclude,glob)**/*.spec.*' ':(exclude,glob)**/e2e/**' ':(exclude,glob)**/tests/**' ':(exclude,glob)**/__tests__/**' ':(exclude,glob)**/docs/**' 2>/dev/null)
        break
    done
    [ -n "$files" ] || return 0
    _dod_under Owed "$2" | grep -Eq '^- Touch on a real phone: .*[^ ].* against: preview\. Owner: ' && return 0
    line=$(_dod_under "Done when, proven" "$2" | grep -m1 -E '^- Touch on a real phone: .*[^ ].* against: real\.?[[:space:]]*$')
    if [ -z "$line" ]; then
        PR_BODY_MISSING="$PR_BODY_MISSING
- pr body: this PR changes how touch works ($(paste -sd' ' - <<<"$files" | cut -c1-200)), and no line says a real phone has tried it. Under '## Owed' add: - Touch on a real phone: <what to try, and where>. against: preview. Owner: <who>, this lane."
    elif grep -Eiq 'emulat|simulat|headless|playwright|devtools|viewport' <<<"$line"; then
        PR_BODY_MISSING="$PR_BODY_MISSING
- pr body: an emulator is a preview, never a phone: $line. Move it under '## Owed' with against: preview, until a person has tried it on a real one."
    fi
}

# C107 (U65): a prop, slot or variant that leaves a shared component needs the owner's yes, on a
# "Contract change:" line. contract-check.sh reads both sides with the host's own TypeScript. When it
# can't, it says so and passes, and the Critic reads for it under C107.
_dod_contract() { # <cwd> <body>
    local tmp out code
    tmp=$(mktemp) || return 0
    printf '%s\n' "$2" >"$tmp"
    out=$(cd "$1" && "$(dirname "${BASH_SOURCE[0]}")/contract-check.sh" --body "$tmp" 2>/dev/null); code=$?
    rm -f "$tmp"
    [ "$code" -eq 1 ] || return 0
    PR_BODY_MISSING="$PR_BODY_MISSING
$(grep '^- ' <<<"$out" | sed 's/^- /- contract: /')"
}

# Motion-lab finding 31: a learning PR is not the build. It is opened from the build session, in
# the Atelier repo, and changes only contract files, so the SPEC's done-when and Not checked
# lines are not its to carry. Returns 0 when the PR this command creates is one, and then sets
# DOD_LEARN_DIR and DOD_LEARN_HEAD. The PR's files are read from git: the branch is --head (or
# the current branch of the folder gh runs in, a cd target or <cwd>), looked for in that folder
# and then in the checkout this script is in, and compared with --base (main when not given).
# Anything the gate cannot read (no such branch, no base, an empty diff) is not a learning PR,
# so the build's proof is asked for as before. A PR that touches any other file is the build's.
DOD_CONTRACT_FILES="quality.md taste.md conventions.md failures.md"
_dod_learning_pr() { # <cwd> <info-json>
    local cwd=$1 dir head base d b f files=""
    dir=$(jq -r '.cdto // empty' <<<"$2" 2>/dev/null)
    head=$(jq -r '.args as $a | [range(0; $a | length) | $a[.] as $t | if ($t == "--head" or $t == "-H") then $a[. + 1] elif ($t | startswith("--head=")) then $t[7:] else empty end] | last // empty' <<<"$2" 2>/dev/null)
    base=$(jq -r '.args as $a | [range(0; $a | length) | $a[.] as $t | if ($t == "--base" or $t == "-B") then $a[. + 1] elif ($t | startswith("--base=")) then $t[7:] else empty end] | last // "main"' <<<"$2" 2>/dev/null)
    case "$dir" in
        "") dir=$cwd ;;
        /*) ;;
        "~/"*) dir="$HOME/${dir#\~/}" ;;
        *) dir="$cwd/$dir" ;;
    esac
    head=${head##*:}
    [ -n "$head" ] || head=$(git -C "$dir" symbolic-ref --short -q HEAD 2>/dev/null)
    [ -n "$head" ] || return 1
    for d in "$dir" "$(dirname "${BASH_SOURCE[0]}")"; do
        git -C "$d" rev-parse -q --verify "refs/heads/$head^{commit}" >/dev/null 2>&1 || continue
        for b in "origin/$base" "$base"; do
            files=$(git -C "$d" diff --name-only "$b...refs/heads/$head" 2>/dev/null) && [ -n "$files" ] && break
            files=""
        done
        break
    done
    [ -n "$files" ] || return 1
    while IFS= read -r f; do
        case "$f" in failures/*.md) continue ;; esac  # the trap ledger's pages (U48)
        case " $DOD_CONTRACT_FILES taste-review/state.json " in *" $f "*) ;; *) return 1 ;; esac
    done <<<"$files"
    # A repo with no review state is not Atelier: a host file that happens to be called conventions.md.
    git -C "$d" cat-file -e "refs/heads/$head:taste-review/state.json" 2>/dev/null || return 1
    DOD_LEARN_DIR=$d DOD_LEARN_HEAD="refs/heads/$head"
    return 0
}

# What a learning PR owes in place of the build's proof: a line that names the build it came
# from, and every item of the contract files in the review state (the files' own rule, the one
# skills/taste-review/tests/check.sh holds the checkout to).
_dod_learning_rules() { # <body>
    local tmp f want keys k lost="" gen
    printf '%s\n' "$1" | grep -Eq '^Source build: [^[:space:]<]' || PR_BODY_MISSING="$PR_BODY_MISSING
- pr body: a learning PR names the build it came from. Add: Source build: <the host repo and its branch or PR>. It needs no Done when, proven section."
    gen="$(dirname "${BASH_SOURCE[0]}")/../skills/taste-review/tests/gen-state.py"
    [ -r "$gen" ] && tmp=$(mktemp -d) || return 0
    for f in $DOD_CONTRACT_FILES; do git -C "$DOD_LEARN_DIR" show "$DOD_LEARN_HEAD:$f" > "$tmp/$f" 2>/dev/null; done
    mkdir -p "$tmp/failures"
    while IFS= read -r f; do
        [ -n "$f" ] && git -C "$DOD_LEARN_DIR" show "$DOD_LEARN_HEAD:$f" > "$tmp/$f" 2>/dev/null
    done < <(git -C "$DOD_LEARN_DIR" ls-tree --name-only "$DOD_LEARN_HEAD" failures/ 2>/dev/null | grep -E '^failures/[a-z][a-z-]*\.md$')
    want=$(python3 -I -B "$gen" --ids "$tmp" 2>/dev/null)
    keys=$(git -C "$DOD_LEARN_DIR" show "$DOD_LEARN_HEAD:taste-review/state.json" 2>/dev/null | jq -r '.items | keys[]' 2>/dev/null)
    rm -rf "$tmp"
    while IFS= read -r k; do
        [ -z "$k" ] || printf '%s\n' "$keys" | grep -Fqx -- "$k" || lost="$lost${lost:+, }$k"
    done <<<"$want"
    [ -z "$lost" ] || PR_BODY_MISSING="$PR_BODY_MISSING
- learning pr: $lost is not in taste-review/state.json on the PR's branch. Run skills/taste-review/tests/gen-state.py --sync in the worktree, commit the file and push."
    return 0
}

# A build opened in a lane says which one in the PR body, and it has to be the marker's (N9). Its
# body carries its finding and the floor too. A build with no lane owes none of them.
_dod_lane_line() { # <cwd> <body>
    local say
    case "$(dod_lane "$1/.atelier")" in
        quick-fix) say="quick fix" ;;
        logic) say="logic" ;;
        sketch-first) say="sketch first" ;;
        sketch-first-heavy) say="sketch first, heavy" ;;
        *) return 0 ;;
    esac
    printf '%s\n' "$2" | grep -Eq "^Lane: $say(\. .*)?[[:space:]]*$" || PR_BODY_MISSING="$PR_BODY_MISSING
- pr body: no line that names this build's lane. Add: Lane: $say"
    PR_BODY_MISSING="$PR_BODY_MISSING
$(dod_bad_steps "$say" "$2")"
    _dod_finding "$1" "$2"
    _dod_reversals "$1" "$2"
    dod_floor "$1" "$2"
    PR_BODY_MISSING="$PR_BODY_MISSING
$FLOOR_MISSING"
}

# The PR body requirement, for pr-gate.sh only (dod-gate.sh never calls it, because the
# Stop nudge has no command to read a body from).
#
#   dod_pr_body <cwd> <info-json>   sets $PR_BODY_MISSING to one line per problem (empty when
#                                   the body carries both required lines, filled)
#
# <info-json> is {"args": [...], "cd": bool, "unparsed": bool}: the words after
# `gh pr create` in the segment that creates the PR (pr-gate.sh cuts them out with the same
# shlex parse that finds the PR create), whether a cd or pushd came earlier in the command,
# and whether the command could not be parsed at all. The body comes from `--body-file
# <path>`, `--body-file=<path>`, `-F <path>`, `-F=<path>` or `-F<path>`, or from `--body
# <text>`, `--body=<text>`, `-b <text>` and the same forms. When any file flag is present the
# last file flag's file is read and the text is ignored (gh posts the file in that case, in
# any order). A relative path is read from <cwd>, the hook input's cwd, and a leading ~/ is
# expanded; after a cd or pushd a relative path is blocked, since the gate cannot tell which
# file gh will read. The two required lines start at column 0:
#   Merge danger: one-way door. <reason>      (or: two-way door)
#   How to undo: <steps>
# The first line of each kind is the one read. Any text in angle brackets on either line
# counts as a placeholder and fails (a real reason that mentions <Dialog> too).
# It checks that the lines are filled, not that they are true.
dod_pr_body() { # <cwd> <info-json>
    local cwd=$1 info=$2 kind val path body md hu rest door reason cdflag unparsed re='<[^<>]+>'
    local note=" Any text in <angle brackets> counts as a placeholder, so write component names and links without them."
    PR_BODY_MISSING=""
    unparsed=$(jq -r '.unparsed // false' <<<"$info" 2>/dev/null) || unparsed=false
    if [ "$unparsed" = true ]; then
        PR_BODY_MISSING="- pr body: could not read this command to find the PR body. Run gh pr create --body-file .atelier/pr-body.md as a command on its own."
        return 0
    fi
    cdflag=$(jq -r '.cd // false' <<<"$info" 2>/dev/null) || cdflag=false
    kind=$(jq -r "$DOD_PR_BODY_JQ | .kind" <<<"$info" 2>/dev/null) || kind=none
    [ -n "$kind" ] || kind=none
    val=$(jq -r "$DOD_PR_BODY_JQ | .value" <<<"$info" 2>/dev/null) || val=""
    case "$kind" in
        file)
            if [ "$val" = "-" ]; then
                PR_BODY_MISSING="- pr body: --body-file - reads the body from stdin, and the gate cannot read stdin. Write the body to a file and pass --body-file <file> (for the build PR, .atelier/pr-body.md)."
                return 0
            fi
            path=$val
            case "$path" in
                "~/"*) path="$HOME/${path#\~/}" ;;
                /*) ;;
                *)
                    if [ "$cdflag" = true ] && [ -n "$val" ]; then
                        PR_BODY_MISSING="- pr body: the body file path '$(printf '%s' "$val" | tr -c '[:print:]' ' ' | cut -c1-160)' is relative and the command changes folder first, so the gate cannot tell which file gh will read. Pass an absolute path."
                        return 0
                    fi
                    path="$cwd/$path"
                    ;;
            esac
            if [ -z "$val" ] || [ ! -f "$path" ] || [ ! -r "$path" ]; then
                PR_BODY_MISSING="- pr body: the body file '$(printf '%s' "$val" | tr -c '[:print:]' ' ' | cut -c1-160)' does not exist or cannot be read. Write it first, then pass it with --body-file (for the build PR, .atelier/pr-body.md)."
                return 0
            fi
            body=$(cat "$path" 2>/dev/null) || body=""
            ;;
        text) body=$val ;;
        *)
            PR_BODY_MISSING="- pr body: no body was given. Write the body to a file and pass it with --body-file <file> (for the build PR, write it from templates/pr.md to .atelier/pr-body.md)."
            return 0
            ;;
    esac

    body=$(printf '%s\n' "$body" | tr -d '\r')
    md=$(printf '%s\n' "$body" | grep -m1 -e '^Merge danger:')
    hu=$(printf '%s\n' "$body" | grep -m1 -e '^How to undo:')

    if [ -z "$md" ]; then
        PR_BODY_MISSING="- pr body: no line starting 'Merge danger:'. Add: Merge danger: two-way door. <why it is safe to back out>   (or: one-way door)"
    elif [[ $md =~ $re ]]; then
        PR_BODY_MISSING="- pr body: the 'Merge danger:' line still holds a <placeholder>. Replace it with the real text.$note"
    else
        rest=$(_dod_trim "${md#Merge danger:}")
        door=$(_dod_trim "${rest%%.*}")
        if [ "$door" != "one-way door" ] && [ "$door" != "two-way door" ]; then
            PR_BODY_MISSING="- pr body: the 'Merge danger:' line must say 'one-way door' or 'two-way door', then a full stop, then a reason."
        else
            reason=""
            [[ $rest == *.* ]] && reason=$(_dod_trim "${rest#*.}")
            [ -n "$reason" ] || PR_BODY_MISSING="- pr body: the 'Merge danger:' line has no reason after the door. Add a full stop and why it is one-way or two-way."
        fi
    fi

    if [ -z "$hu" ]; then
        PR_BODY_MISSING="$PR_BODY_MISSING
- pr body: no line starting 'How to undo:'. Add: How to undo: <the commit to revert or the flag to turn off>"
    elif [[ $hu =~ $re ]]; then
        PR_BODY_MISSING="$PR_BODY_MISSING
- pr body: the 'How to undo:' line still holds a <placeholder>. Replace it with the real steps.$note"
    elif [ -z "$(_dod_trim "${hu#How to undo:}")" ]; then
        PR_BODY_MISSING="$PR_BODY_MISSING
- pr body: the 'How to undo:' line is empty. Say how to back this out, for example the commit to revert or the flag to turn off."
    fi
    # A transition the SPEC marks not filmable has no strip, so the PR says so. Only when the SPEC
    # has one: a PR with none needs no Not checked section.
    local specp nrow nname nrest nbad="" nall=""
    specp=$(_dod_spec_path "$cwd")
    if _dod_learning_pr "$cwd" "$info"; then
        _dod_learning_rules "$body"
        specp=""
    else
        _dod_lane_line "$cwd" "$body"
        _dod_wrapup "$cwd" "$body"
        _dod_hand_check "$body"
        _dod_owed_budget "$body"
        _dod_owed "$cwd" "$body"
        _dod_touch "$cwd" "$body"
        _dod_contract "$cwd" "$body"
    fi
    if [ -n "$specp" ] && [ -r "$specp" ]; then
        while IFS="$(printf '\037')" read -r nrow nname _ _ _ nrest; do
            [ "$nrow" = T ] && [ -n "$nrest" ] || continue
            nall="$nall${nall:+, }$nname"
            printf '%s\n' "$body" | grep -Eq "^- ${nname}: not filmable, [^[:space:]]" \
                || nbad="$nbad${nbad:+, }$nname"
        done < <(awk "$DOD_SPEC_AWK" "$specp" 2>/dev/null)
        if [ -n "$nall" ] && ! printf '%s\n' "$body" | grep -q '^## Not checked[[:space:]]*$'; then
            PR_BODY_MISSING="$PR_BODY_MISSING
- pr body: the SPEC marks $nall not filmable, and the body has no '## Not checked' section. Add it, with one line each: - <name>: not filmable, <the SPEC's reason>"
        elif [ -n "$nbad" ]; then
            PR_BODY_MISSING="$PR_BODY_MISSING
- pr body: the SPEC marks $nbad not filmable, and '## Not checked' has no line for it. Add one line each: - <name>: not filmable, <the SPEC's reason>"
        fi
        _dod_done_when "$cwd" "$specp" "$body"
        _dod_promises "$cwd" "$specp" "$body"
        _dod_sketch_pair "$cwd" "$specp" "$body"
    fi
    PR_BODY_MISSING=$(printf '%s\n' "$PR_BODY_MISSING" | sed '/^$/d')
}
