# Sourced by dod-gate.sh (Stop, a nudge) and pr-gate.sh (PreToolUse on Bash, the
# hard gate). One copy of the definition-of-done check so the two can't drift.
# Not run directly. Reads only the .atelier/ directory it is given. Writes nothing.
#
#   dod_missing <atelier-dir>   sets $DOD_MISSING to one line per missing artefact
#                               (empty when everything is there)
#
#   screenshots  renders/<slug>/manifest.json with at least one .png beside it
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
#                Acts only when a manifest under renders/<slug>/ has a shot with a "motion"
#                list; with no motion in any manifest it reads nothing else and prints nothing.
#                ONLY NEW FAILURES BLOCK. The baseline is motion-baseline/<slug>/manifest.json
#                (the Builder renders the same plan there before it edits any source). A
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
#                Strings relied on: the four check names tokens, reduced-motion, layout-shift,
#                load-budget; the statuses pass, fail, not-checked; that Storybook reason; the
#                entry fields error, frames, checks, name; the violation fields key, element,
#                property, value. Anything else the harness says (an unexpected status, a
#                missing check, a motion field that is not a list) fails closed.
#                "not-checked" never blocks, and neither does deterministic: false or null.
#                A manifest that can't be read fails. A baseline that can't be read is treated
#                as no baseline, and one line says so (only when something else is reported
#                for that slug, so a clean build is not blocked by a bad baseline alone).
#                Text taken from a manifest is cleaned (control characters and | become
#                spaces, cut to 160 characters) before it is shown. At most 20 findings are
#                listed. No waiver.
#   assumptions  assumptions.md, non-empty
#   tests        tests.json reporting {"pass": true}, written by run-tests.sh (it
#                carries a numeric exitCode; a hand-written file without one is
#                treated as not recorded)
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
        | if ($ck | type) != "object" or ((($ck.status // "") | IN("pass","fail","not-checked")) | not) then
            row("BADENTRY"; $s; $n; $k; "the \($k) check has no readable status"; ""; "")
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
if (type == "object" and (.shots | type) == "array") | not then row("MALFORMED"; {}; ""; ""; ""; ""; "")
else
  .shots[] | select(type == "object" and has("motion")) as $s
  | if ($s.motion | type) != "array" then row("BADSHOT"; $s; ""; ""; ""; ""; "")
    else $s.motion[] | entry($s; .) end
end
'

# Appends the motion findings to DOD_MISSING, at most 20 lines (see "motion" in the header).
dod_motion() { # <atelier-dir>
    local a=$1 m slug bfile bstate rows kind st th bp name chk x y z where lines mo=0
    for m in "$a"/renders/*/manifest.json; do
        [ -f "$m" ] || continue
        slug=$(basename "$(dirname "$m")")
        bfile="$a/motion-baseline/$slug/manifest.json"
        bstate=none
        if [ -f "$bfile" ]; then
            if jq -e 'type == "object" and (.shots | type) == "array"' "$bfile" >/dev/null 2>&1; then bstate=ok; else bstate=bad; fi
        fi
        if ! jq -e 'type == "object" and (.shots | type) == "array"' "$m" >/dev/null 2>&1; then
            rows="MALFORMED|||||||||"
        elif [ "$bstate" = ok ]; then
            rows=$(jq -r --slurpfile base "$bfile" "$DOD_MOTION_JQ" "$m" 2>/dev/null) || rows="MALFORMED|||||||||"
        else
            rows=$(jq -r --argjson base '[]' "$DOD_MOTION_JQ" "$m" 2>/dev/null) || rows="MALFORMED|||||||||"
        fi
        lines=""
        while IFS='|' read -r kind st th bp name chk x y z; do
            [ -n "$kind" ] || continue
            mo=$((mo + 1))
            [ "$mo" -le 20 ] || continue
            where="$slug $st.$th.$bp transition $name"
            case "$kind" in
                MALFORMED) lines="$lines
- motion: .atelier/renders/$slug/manifest.json is unreadable or has no shots list, so motion can't be checked. Run the render harness again." ;;
                BADSHOT) lines="$lines
- motion: $slug $st.$th.$bp has a motion field that is not a list, so its motion can't be checked. Run the render harness again." ;;
                BADENTRY) lines="$lines
- motion: $slug $st.$th.$bp ${name}${chk:+ $chk}: $x. Run the render harness again." ;;
                NOEV) lines="$lines
- motion: $where has no frame strip ($x). The SPEC names this motion, so there has to be a strip. Check the motion block of the render plan (state, trigger, selectors) and the base URL, then render again." ;;
                VIOL)
                    if [ "$chk" = tokens ]; then
                        lines="$lines
- motion: $where fails the tokens check, new in this build: element $x, property $y, value $z. Use a duration and an easing from atelier.motion.json, then render again."
                    else
                        lines="$lines
- motion: $where fails the reduced-motion check, new in this build: element $x, property $y, value $z. Under prefers-reduced-motion: reduce, drop the movement (opacity and colour changes are fine) and keep the content visible, then render again."
                    fi ;;
                FAILGEN) lines="$lines
- motion: $where fails the $chk check and the manifest lists no violation to compare with the baseline ($x). Fix it, then render again." ;;
                CHECKFAIL)
                    if [ "$chk" = layout-shift ]; then
                        lines="$lines
- motion: $where fails the layout-shift check, new in this build: $x. Reserve space for what appears so nothing pushes other content, then render again."
                    else
                        lines="$lines
- motion: $where fails the load-budget check, new in this build: $x. Make the primary action usable within the budget (nothing over it, not disabled), then render again."
                    fi ;;
            esac
        done <<<"$rows"
        [ -n "$lines" ] || continue
        [ "$bstate" != bad ] || DOD_MISSING="$DOD_MISSING
- motion: .atelier/motion-baseline/$slug/manifest.json is unreadable, so it is treated as no baseline and every motion failure for $slug counts, old ones too. Render the baseline again, or fix them all."
        DOD_MISSING="$DOD_MISSING$lines"
    done
    [ "$mo" -le 20 ] || DOD_MISSING="$DOD_MISSING
- motion: and $((mo - 20)) more motion findings. Fix the motion, then render again."
}

dod_missing() {
    local a=$1 m p shots=0 f rule n=0 ov=0 slug rows kind st th bp px by
    DOD_MISSING=""

    for m in "$a"/renders/*/manifest.json; do
        [ -f "$m" ] || continue
        for p in "$(dirname "$m")"/*.png; do
            [ -f "$p" ] && { shots=1; break 2; }
        done
    done
    [ "$shots" -eq 1 ] || DOD_MISSING="$DOD_MISSING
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

    dod_motion "$a"

    [ -s "$a/assumptions.md" ] || DOD_MISSING="$DOD_MISSING
- assumptions: .atelier/assumptions.md is missing or empty. Log every unspecified choice and invented component."

    if [ ! -f "$a/tests.json" ] || ! jq -e 'type == "object"' "$a/tests.json" >/dev/null 2>&1; then
        DOD_MISSING="$DOD_MISSING
- tests: .atelier/tests.json is missing or unreadable. Run the tests through ~/.claude/atelier/guardrails/run-tests.sh <command>."
    elif ! jq -e 'has("exitCode") and (.exitCode | type) == "number"' "$a/tests.json" >/dev/null 2>&1; then
        DOD_MISSING="$DOD_MISSING
- tests: .atelier/tests.json was not written by run-tests.sh; run the tests through ~/.claude/atelier/guardrails/run-tests.sh"
    elif ! jq -e '.pass == true' "$a/tests.json" >/dev/null 2>&1; then
        DOD_MISSING="$DOD_MISSING
- tests: .atelier/tests.json doesn't report {\"pass\": true}. Fix the failures and run the tests again through ~/.claude/atelier/guardrails/run-tests.sh <command>."
    fi

    if [ ! -s "$a/critique.md" ] || ! grep -qE '^Verdict:' "$a/critique.md"; then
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
}
