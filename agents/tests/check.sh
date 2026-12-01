#!/usr/bin/env bash
# Checks for the Lane 6 agents, the /wrap command and the critique template.
#
#   bash agents/tests/check.sh                          run every check
#   bash agents/tests/check.sh --validate-critique F    validate one critique file
#
# Paths can be overridden for testing:
#   BUILDER, CRITIC, WRAP, BUILD, CRITIQUE_TEMPLATE, ASSUMPTIONS_TEMPLATE
#
# Exits non-zero on any failure. Writes no files.

export LC_ALL=C
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
FIX="$HERE/fixtures"

BUILDER="${BUILDER:-$ROOT/agents/builder.md}"
CRITIC="${CRITIC:-$ROOT/agents/critic.md}"
WRAP="${WRAP:-$ROOT/commands/wrap.md}"
BUILD="${BUILD:-$ROOT/commands/build.md}"
CRITIQUE_TEMPLATE="${CRITIQUE_TEMPLATE:-$ROOT/templates/critique.md}"
ASSUMPTIONS_TEMPLATE="${ASSUMPTIONS_TEMPLATE:-$ROOT/templates/assumptions.md}"

# ---- helpers ---------------------------------------------------------------

# Frontmatter body between the first two --- lines.
frontmatter() {
  awk 'NR==1 && $0!="---"{exit} NR>1 && $0=="---"{exit} NR>1{print}' "$1"
}

# Value of one frontmatter key.
fm_value() {
  frontmatter "$1" | sed -n "s/^$2:[[:space:]]*//p" | head -1
}

# The tools line as a sorted, space-separated set.
tools_set() {
  fm_value "$1" tools | tr ',' '\n' \
    | sed 's/^[[:space:]]*//;s/[[:space:]]*$//' | sed '/^$/d' | sort | tr '\n' ' '
}

sorted_list() {
  printf '%s\n' "$@" | sort | tr '\n' ' '
}

# Required critique headings, read from the template. Ranking, Trace and Motion are optional:
# Ranking is diverge mode only, a critique in the old shape (G1 to G10, no Motion
# section) from before G11 existed must still validate, and so must one from before the
# Trace existed. Trace is strict when present.
template_headings() {
  awk '/^# Example/{exit} /^## /{print substr($0,4)}' "$CRITIQUE_TEMPLATE" | grep -vx -e 'Ranking' -e 'Motion' -e 'Trace'
}

# Validate a critique file against the template. Prints reasons, returns 1 on failure.
# Evidence kinds: Screenshot, Diff, Frames (a contact sheet). Gate rows: G1 to G10 (old shape)
# or G1 to G11 with a Motion section after Spec drift. A gate score is 1 to 5; G11 alone may be n/a.
validate_critique() {
  local req both=${2-}
  req=$(template_headings | paste -sd'|' -)
  awk -v req="$req" -v need_both="${both:+1}" '
    function fail(m) { print "  " m; bad = 1 }
    function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
    function cell(s,   a) { split(s, a, "|"); return trim(a[3]) }
    BEGIN { n = split(req, R, "|"); h = 0; sec = ""; prev = "" }
    /^## / {
      if (open) fail("finding " lastf " has no evidence line (Screenshot, Diff or Frames)")
      open = 0
      name = substr($0, 4)
      if (name == "Ranking") { sec = "Ranking"; next }
      if (name == "Trace") {
        trace++; sec = "Trace"
        if (prev != "Spec drift" && prev != "Trace") fail("the Trace section must come right after Spec drift")
        if (v > 0) fail("the Trace section must come before the Verdict line")
        prev = "Trace"
        next
      }
      if (name == "Motion") {
        motion++; sec = "Motion"
        if (prev != "Spec drift" && prev != "Trace") fail("the Motion section must come right after Spec drift (or the Trace section)")
        prev = "Motion"
        next
      }
      h++; H[h] = name; sec = name; prev = name; next
    }
    sec == "Spec drift" { drift = drift "\n" $0 }
    sec == "Findings" && /^[0-9]+\. / {
      if (open) fail("finding " lastf " has no evidence line (Screenshot, Diff or Frames)")
      nf++; lastf = nf; open = 1; freason[nf] = $0
      if ($0 ~ /scope creep/) fscope[nf] = 1
      curheavy = ($0 ~ /^[0-9]+\. Severity: (blocker|major)\./) ? 1 : 0
      if (curheavy) heavy = 1
      next
    }
    sec == "Trace" && /^\|/ {
      trowtext = $0; gsub(/\\\|/, "\001", trowtext)
      tcells = split(trowtext, ta, "|")
      t1 = trim(ta[2])
      if (t1 == "Change" || t1 ~ /^-+$/) next
      trows++
      if (tcells != 6) { fail("trace row needs 4 cells: " $0); next }
      twhere = trim(ta[3]); tto = trim(ta[4])
      if (twhere !~ /^[^ :|]+:[0-9]+(-[0-9]+)?$/) fail("trace row has no <file>:<line> location: " $0)
      if (tto !~ /^(AC[0-9]+|scope creep|spec gap)$/) fail("trace row Traces to must be AC<n>, scope creep or spec gap: " $0)
      tfile = twhere; sub(/:[0-9]+(-[0-9]+)?$/, "", tfile)
      if (tto == "scope creep") { nsc++; scfile[nsc] = tfile; scrow[nsc] = $0 }
      if (tto == "spec gap") { nsg++; sgloc[nsg] = twhere; sgrow[nsg] = $0 }
      next
    }
    sec == "Trace" && /^Criteria with no change:/ {
      tcrit++
      if ($0 !~ /^Criteria with no change: (none|AC[0-9]+(, AC[0-9]+)*)$/) fail("bad Criteria with no change line: " $0)
      next
    }
    sec == "Trace" && /^Not traced:/ {
      tnot++
      if ($0 !~ /^Not traced: [0-9]+ files? \(tests, stories, fixtures, render plan, formatting\)$/) fail("bad Not traced line: " $0)
      next
    }
    sec == "Trace" && /^No diff given, nothing traced[ ]*$/ { tnodiff++; next }
    sec == "Findings" && /^[ ]*Screenshot: [^ ]+\.png[ ]*$/ { if (!open) fail("finding " lastf " has more than one evidence line"); open = 0; shots++; next }
    sec == "Findings" && /^[ ]*Diff: [^ :]+:[0-9]+[ ]*$/ { if (!open) fail("finding " lastf " has more than one evidence line"); open = 0; diffs++; dloc = $0; sub(/^[ ]*Diff: /, "", dloc); sub(/[ ]*$/, "", dloc); fdloc[lastf] = dloc; dfile = dloc; sub(/:[0-9]+$/, "", dfile); fdfile[lastf] = dfile; next }
    sec == "Findings" && /^[ ]*Frames: [^ ]+\.motion-[A-Za-z0-9_-]+\.(sheet|f[0-9]+)\.png[ ]*$/ { if (!open) fail("finding " lastf " has more than one evidence line"); open = 0; frames++; if (curheavy) heavyframes++; next }
    sec == "Rubric scores" && /^\| G[0-9]+ / {
      g++; s = cell($0)
      split($0, ra, "|"); split(trim(ra[2]), rw, " "); gid = rw[1]
      if (gid != "G" g) fail("gate row " g " is " gid ", expected G" g)
      if (s == "n/a") {
        if (gid != "G11") fail("n/a is allowed on G11 only: " $0)
        else g11na = 1
      } else if (s !~ /^[1-5]$/) fail("rubric score out of range: " $0)
      next
    }
    sec == "Motion" && /^\|/ {
      mcells = split($0, ma, "|")
      c1 = trim(ma[2])
      if (c1 == "Transition" || c1 ~ /^-+$/) next
      mrows++
      if (mcells != 9) { fail("motion row needs 7 cells: " $0); next }
      rowfail = 0
      for (k = 3; k <= 6; k++) {
        mv = trim(ma[k])
        if (mv !~ /^(pass|fail|not-checked)$/) fail("motion check must be pass, fail or not-checked: " $0)
        if (mv == "fail") rowfail = 1
      }
      # Counted per row, so a pre-existing mark on one transition cannot excuse a new failure on another.
      # A failed row with "no frame file" in its last cell has nothing to cite: the failure is reported in
      # the table and in Spec drift, and no Frames finding is asked for.
      if (rowfail && trim(ma[8]) !~ /no frame file/) {
        citerows++
        if (trim(ma[8]) !~ /pre-existing/) newrows++
      }
      if (trim(ma[7]) !~ /^(true|false|null)$/) fail("motion Deterministic must be true, false or null: " $0)
      if (trim(ma[8]) == "") fail("motion Not inspected cell is empty (say none): " $0)
      next
    }
    sec == "Principle scores" && /^\| P[0-9]+ / {
      p++; s = cell($0)
      if (s !~ /^[1-5]$/) fail("principle score out of range: " $0)
      else if (s + 0 < 3) lowp = 1
      next
    }
    /^Verdict:/ {
      v++
      if ($0 !~ /^Verdict: (pass|revise)$/) fail("bad Verdict line: " $0)
      verdict = $2
    }
    END {
      if (open) fail("finding " lastf " has no evidence line (Screenshot, Diff or Frames)")
      if (h != n) fail("expected " n " headings, found " h)
      else for (i = 1; i <= n; i++) if (H[i] != R[i]) fail("heading " i " is \"" H[i] "\", expected \"" R[i] "\"")
      if (nf < 1) fail("no numbered findings")
      if (need_both && (shots < 1 || diffs < 1)) fail("expected at least one Screenshot and one Diff finding")
      if (g != 10 && g != 11) fail("expected 10 or 11 gate rows, found " g + 0)
      if (trace > 1) fail("more than one Trace section")
      if (trace) {
        if (tnodiff) {
          if (trows > 0) fail("the Trace section says no diff was given but has table rows")
        } else {
          if (!tcrit) fail("the Trace section has no Criteria with no change line")
          if (!tnot) fail("the Trace section has no Not traced line")
        }
        # The match is by file only. It cannot tell whether the finding is really about scope creep,
        # or about the change in the row: any finding on the same file (or naming it) satisfies the row.
        for (i = 1; i <= nsc; i++) {
          found = 0
          for (j = 1; j <= nf; j++) if (scfile[i] != "" && (fdfile[j] == scfile[i] || index(freason[j], scfile[i]) > 0)) found = 1
          if (!found) fail("scope creep row has no finding whose Diff line or reason names " scfile[i] ": " scrow[i])
        }
        for (i = 1; i <= nsg; i++) {
          for (j = 1; j <= nf; j++) if (fdloc[j] == sgloc[i] && fscope[j]) fail("spec gap row at " sgloc[i] " is also a scope creep finding (finding " j ")")
          if (index(drift, sgloc[i]) == 0) fail("spec gap row at " sgloc[i] " is not named under Spec drift")
        }
      }
      if (motion > 1) fail("more than one Motion section")
      if (g == 11 && !motion) fail("the G11 row needs a Motion section")
      if (motion && g != 11) fail("a Motion section needs the G11 row")
      if (motion && g11na && mrows > 0) fail("G11 is n/a but the Motion section has transition rows")
      if (motion && g == 11 && !g11na && mrows < 1) fail("G11 is scored but the Motion section has no transition rows")
      if (citerows > 0 && frames < 1) fail("a failed motion check needs a finding with a Frames line")
      if (newrows > 0 && heavyframes < 1) fail("a failed motion check is at least major unless the row says pre-existing: add a major or blocker finding with a Frames line, or mark the old failure pre-existing")
      if (p != 5) fail("expected 5 principle rows, found " p + 0)
      if (v != 1) fail("expected exactly one Verdict line, found " v + 0)
      if (lowp && verdict != "revise") fail("a principle below 3 requires Verdict: revise")
      if (heavy && verdict != "revise") fail("an open blocker or major finding requires Verdict: revise")
      exit bad
    }
  ' "$1"
}

PASS=0
FAIL=0
ok()  { PASS=$((PASS + 1)); echo "PASS  $1"; }
bad() { FAIL=$((FAIL + 1)); echo "FAIL  $1"; [ -n "${2-}" ] && echo "      $2"; }
# check "name" <command...>: pass when the command exits 0
check() {
  local name=$1; shift
  if "$@" >/dev/null 2>&1; then ok "$name"; else bad "$name"; fi
}
# check_not "name" <command...>: pass when the command exits non-zero
check_not() {
  local name=$1; shift
  if "$@" >/dev/null 2>&1; then bad "$name"; else ok "$name"; fi
}

if [ "${1-}" = "--validate-critique" ]; then
  validate_critique "${2:?file required}" "${3-}"
  exit $?
fi

# ---- frontmatter -----------------------------------------------------------

builder_expected=$(sorted_list Read Write Edit Bash Glob Grep 'mcp__storybook__*')
critic_expected=$(sorted_list Read Grep Glob)

tools_match() { [ "$(tools_set "$1")" = "$2" ]; }
model_is()    { [ "$(fm_value "$1" model)" = "$2" ]; }
name_is()     { [ "$(fm_value "$1" name)" = "$2" ]; }
has_desc()    { [ -n "$(fm_value "$1" description)" ]; }
critic_no_write() { ! tools_set "$1" | grep -Eq '(^| )(Write|Edit|Bash|NotebookEdit)( |$)'; }

check "builder: files exist"            test -f "$BUILDER"
check "builder: name is builder"        name_is "$BUILDER" builder
check "builder: has description"        has_desc "$BUILDER"
check "builder: model is sonnet"        model_is "$BUILDER" sonnet
check "builder: tools are exactly the agreed set" tools_match "$BUILDER" "$builder_expected"
check "builder: under 120 lines"        test "$(wc -l < "$BUILDER")" -lt 120
check "critic: file exists"             test -f "$CRITIC"
check "critic: name is critic"          name_is "$CRITIC" critic
check "critic: has description"         has_desc "$CRITIC"
check "critic: model is opus"           model_is "$CRITIC" opus
check "critic: tools are exactly Read, Grep, Glob" tools_match "$CRITIC" "$critic_expected"
check "critic: no write-capable tool"   critic_no_write "$CRITIC"

# Self-test: the checks above must fail when the critic gains a tool.
# Uses process substitution on a copy, so nothing is written to disk.
check_not "self-test: critic with Bash added fails the tools check" \
  tools_match <(sed 's/^tools: .*/tools: Read, Grep, Glob, Bash/' "$CRITIC") "$critic_expected"
check_not "self-test: critic with Write added fails the no-write check" \
  critic_no_write <(sed 's/^tools: .*/tools: Read, Grep, Glob, Write/' "$CRITIC")
check_not "self-test: builder missing the Storybook entry fails" \
  tools_match <(sed 's/, mcp__storybook__\*//' "$BUILDER") "$builder_expected"

# ---- contract paths and rules in the agent text -----------------------------

has() { grep -Fq -- "$2" "$1"; }
check "builder: names .atelier/session.json"     has "$BUILDER" ".atelier/session.json"
check "builder: names .atelier/assumptions.md"   has "$BUILDER" ".atelier/assumptions.md"
check "builder: names .atelier/render-plan.json" has "$BUILDER" ".atelier/render-plan.json"
check "builder: names .atelier/tests.json"       has "$BUILDER" ".atelier/tests.json"
check "builder: 400-line split rule"             has "$BUILDER" "400"
builder_write_rule() {
  has "$BUILDER" "only with the Write and Edit tools" && has "$BUILDER" "heredoc" && has "$BUILDER" '`tee`' \
    && has "$BUILDER" '`sed -i`' && has "$BUILDER" '`perl -i`' && has "$BUILDER" '`git apply`' && has "$BUILDER" '`patch`' \
    && has "$BUILDER" "only see Write and Edit" && has "$BUILDER" '`prettier --write`' && has "$BUILDER" '`npm run format`'
}
builder_size_rule() {
  has "$BUILDER" 'git diff --shortstat <base>...HEAD' && has "$BUILDER" "Before every hand-back" \
    && has "$BUILDER" "INSTEAD of continuing" && has "$BUILDER" "revise pass" && has "$BUILDER" "PR 1" \
    && has "$BUILDER" "changed-line count"
}
build_reports_lines() {
  grep -Fq 'source lines' "$BUILD" && grep -Fq 'total lines' "$BUILD" && grep -Fq 'over 400' "$BUILD"
}
SRC_PATHSPEC="-- . ':(exclude,glob)**/*.test.*' ':(exclude,glob)**/*.spec.*' ':(exclude,glob)e2e/**' ':(exclude,glob)**/__tests__/**' ':(exclude,glob)**/*.stories.*' ':(exclude,glob)stories/**' ':(exclude,glob)**/fixtures/**' ':(exclude,glob)**/fixtures.*'"
builder_source_only() {
  has "$BUILDER" "git diff --shortstat <base>...HEAD $SRC_PATHSPEC" && has "$BUILDER" "git diff --shortstat HEAD $SRC_PATHSPEC" \
    && has "$BUILDER" "source lines" && has "$BUILDER" "total lines"
}
# Build a throwaway repo and run the pathspec from builder.md: only source lines may count.
source_pathspec_counts_source_only() {
  local d out
  d=$(mktemp -d) || return 1
  (
    cd "$d" || exit 1
    git init -q -b main . && git config user.email t@t && git config user.name t
    mkdir -p app e2e stories lib/data/fixtures app/__tests__
    echo base > app/page.tsx
    git add -A && git commit -q -m base && git checkout -q -b feat
    printf '1\n2\n3\n' > app/page.tsx
    printf 'a\nb\nc\nd\n' > app/page.test.tsx
    printf 'a\nb\n' > app/page.stories.tsx
    printf 'a\nb\n' > stories/s.stories.tsx
    printf 'a\nb\nc\n' > e2e/x.spec.ts
    printf 'a\n' > app/__tests__/z.ts
    printf 'a\nb\n' > lib/data/fixtures/more.ts
    printf 'a\n' > lib/data/fixtures.ts
    git add -A && git commit -q -m feat
    printf 'x\n' >> app/page.tsx
    printf 'x\nx\n' >> app/page.test.tsx
    committed=$(eval "git diff --shortstat main...HEAD $SRC_PATHSPEC")
    pending=$(eval "git diff --shortstat HEAD $SRC_PATHSPEC")
    echo "$committed" | grep -q '1 file changed, 3 insertions(+), 1 deletion(-)' || exit 1
    echo "$pending" | grep -q '1 file changed, 1 insertion(+)' || exit 1
  )
  out=$?
  rm -rf "$d"
  return $out
}
builder_tests_recorded() {
  has "$BUILDER" "~/.claude/atelier/guardrails/run-tests.sh" && has "$BUILDER" "Never write or edit \`.atelier/tests.json\` yourself" \
    && has "$BUILDER" "bash -lc" && ! has "$BUILDER" '"ranAt":"<ISO time>"'
}
check "builder: tests run through run-tests.sh, tests.json never hand-written" builder_tests_recorded
check "builder: names inline scripts in the no-Bash-writes rule" has "$BUILDER" 'python3 - <<EOF'
check_not "self-test: the old hand-written tests.json wording fails" \
  has <(printf '%s\n' 'write .atelier/tests.json as {"pass":true}') "~/.claude/atelier/guardrails/run-tests.sh"
check "builder: files only through Write and Edit, with the why and the formatter carve-out" builder_write_rule
check "builder: line count before each hand-back, split proposal over 400, also on revise" builder_size_rule
check "build: final report includes the changed-line count and split stop agrees" build_reports_lines
check "builder: size check counts source only, reports source and total lines" builder_source_only
check "builder: the source-only pathspec counts only source in a temp repo" source_pathspec_counts_source_only
check_not "self-test: a builder without the pathspec fails the source-only check" \
  has <(sed 's/exclude,glob/x/g' "$BUILDER") "git diff --shortstat HEAD $SRC_PATHSPEC"
check_not "self-test: a builder without the write rule fails" \
  has <(sed '/^## How you write files/,/^## Build rules/d' "$BUILDER") "only with the Write and Edit tools"
builder_motion_baseline() {
  has "$BUILDER" '## Motion' && has "$BUILDER" 'Only when the SPEC lists transitions under `Motion to cover`' \
    && has "$BUILDER" 'Put a `motion` block on the render-plan target' \
    && has "$BUILDER" '--motion-tokens atelier.motion.json' && has "$BUILDER" 'at the host repo root' \
    && has "$BUILDER" 'Make the baseline ONLY when `.atelier/motion-baseline/` holds no manifest for this plan'"'"'s slug' \
    && has "$BUILDER" 'BEFORE you edit any source, render the same plan once into it' \
    && has "$BUILDER" 'never render over it and never edit or delete it' \
    && has "$BUILDER" 'a later pass would bake its own failures into it' \
    && has "$BUILDER" 'node ~/.claude/atelier/render/cli.mjs --plan .atelier/render-plan.json --out .atelier/motion-baseline' \
    && has "$BUILDER" 'say so in `.atelier/assumptions.md` and go on with no baseline' \
    && has "$BUILDER" 'Never start a server to get one' \
    && has "$BUILDER" 'older SPEC' \
    && [ "$(wc -l < "$BUILDER")" -lt 120 ]
}
check "builder: names the motion block, the tokens flag, the baseline render before any edit, and the no-baseline fallback" builder_motion_baseline
check "build: tells the Critic about the motion baseline and reports motion" \
  bash -c 'grep -Fq ".atelier/motion-baseline/" "$1" && grep -Fq "Motion to cover" "$1" && grep -Fq "frame strip" "$1" && grep -Fq "The baseline is made on the first Builder pass only" "$1"' _ "$BUILD"
check "builder: ask only on big decisions"      has "$BUILDER" "Ask only on big decisions"
check "builder: diverge mode, 4 to 6, per-option worktree" \
  bash -c 'grep -Fq "Diverge mode" "$1" && grep -Fq "4 to 6" "$1" && grep -Fq "own git worktree" "$1"' _ "$BUILDER"
check "builder: converge is the default"         has "$BUILDER" "Converge is the default"
check "builder: stops if session.json exists for a different SPEC" \
  has "$BUILDER" "for a different SPEC, stop and ask"
check "builder: names session.closed.json"       has "$BUILDER" ".atelier/session.closed.json"
check "builder: does not write the marker (build opens it, bound to the session)" \
  has "$BUILDER" 'You never write or edit it in converge mode'
check "builder: diverge options are opened with session-open.sh" \
  has "$BUILDER" 'guardrails/session-open.sh <SPEC path> <option branch> <worktree path>'
check "builder: diverge has no marker in the main checkout" \
  has "$BUILDER" 'the main checkout gets no `.atelier/session.json`'

# Every mention of a rule file, template or the render CLI in the agents and
# templates must be a path under ~/.claude/atelier/. No <atelier> placeholder.
no_unprefixed_refs() {
  local f all pre
  for f in "$@"; do
    all=$(grep -o -E '(quality|taste|conventions|failures)\.md|templates/(assumptions|critique)\.md|render/cli\.mjs' "$f" | wc -l)
    pre=$(grep -o -E '~/\.claude/atelier/((quality|taste|conventions|failures)\.md|templates/(assumptions|critique)\.md|render/cli\.mjs)' "$f" | wc -l)
    [ "$all" -eq "$pre" ] || return 1
  done
}
no_placeholder() { ! grep -q '<atelier>' "$@"; }
check "atelier home: no unprefixed rule-file, template or render paths" \
  no_unprefixed_refs "$BUILDER" "$CRITIC" "$CRITIQUE_TEMPLATE" "$ASSUMPTIONS_TEMPLATE"
check "atelier home: no <atelier> placeholder" \
  no_placeholder "$BUILDER" "$CRITIC" "$WRAP" "$BUILD" "$CRITIQUE_TEMPLATE" "$ASSUMPTIONS_TEMPLATE"
check "builder: render harness path under ~/.claude/atelier" \
  has "$BUILDER" "node ~/.claude/atelier/render/cli.mjs --plan .atelier/render-plan.json"

core_before_scoring() {
  local a b
  a=$(grep -n -i 'core tension' "$1" | head -1 | cut -d: -f1)
  b=$(grep -n -i '^## Scoring' "$1" | head -1 | cut -d: -f1)
  [ -n "$a" ] && [ -n "$b" ] && [ "$a" -lt "$b" ]
}
check "critic: core tension comes before scoring" core_before_scoring "$CRITIC"
check "critic: finding with none of Screenshot, Diff or Frames is invalid" \
  bash -c 'grep -Fq "Screenshot: .atelier/renders/" "$1" && grep -Fq "Diff: <file>:<line>" "$1" && grep -Fq "A finding with none of these is invalid" "$1"' _ "$CRITIC"
check "critic: an open blocker or major forces revise" has "$CRITIC" 'Any blocker or major finding forces the verdict to `revise`'
check "critic: major is defined by what it breaks"     has "$CRITIC" 'it breaks a SPEC acceptance criterion, an accessibility requirement, or something the person sees or relies on'
check "critic: code hygiene is minor at most"         has "$CRITIC" "Code hygiene is minor at most"
check "template: states the severity definitions"     has "$CRITIQUE_TEMPLATE" "Code hygiene (dead code, unused exports, naming) is minor at most"
check "critic: one finding per root cause"           has "$CRITIC" "One finding per root cause"
check "template: states the blocker and major rule"  has "$CRITIQUE_TEMPLATE" 'any finding is a `blocker` or a `major`'
check "critic: never claims to have run a tool"  has "$CRITIC" "Never claim to have run a tool"
check "critic: reads .atelier/tests.json"        has "$CRITIC" ".atelier/tests.json"
critic_ugly_data() {
  has "$CRITIC" 'Read the SPEC heading "Data to cover"' && has "$CRITIC" 'longest-string' \
    && has "$CRITIC" 'missing-optional-fields' && has "$CRITIC" 'one-item' && has "$CRITIC" 'many-items' \
    && has "$CRITIC" 'Cite the shot path as the evidence line' \
    && has "$CRITIC" 'none, not data-driven' && has "$CRITIC" 'predates it'
}
critic_ai_output() {
  has "$CRITIC" 'Does it say what it is?' && has "$CRITIC" 'Does it say how sure it is?' \
    && has "$CRITIC" 'Does it say how to override it?' && has "$CRITIC" '`pending`, `failed`, `low confidence` and `overridden`'
}
critic_three_evidence_kinds() {
  # Exactly three evidence kinds: Screenshot, Diff and Frames (the contact sheet). The line that
  # lists them names each once, and no other evidence prefix appears at the start of a line.
  local text line
  text=$(cat "${1:-$CRITIC}")
  line=$(printf '%s\n' "$text" | grep -E '^- Every finding cites evidence, exactly one of: `Screenshot:')
  [ "$(printf '%s\n' "$line" | grep -c .)" -eq 1 ] || return 1
  case "$line" in *'`Diff: <file>:<line>`'*'`Frames: .atelier/renders/<slug>/<state>.<theme>.<bp>.motion-<name>.sheet.png`'*) ;; *) return 1 ;; esac
  ! printf '%s\n' "$text" | grep -Eq '^(Motion|Video|Trace|Recording|Clip|Gif):'
}
critic_motion_duties() {
  has "$CRITIC" '## Motion' && has "$CRITIC" 'Read the SPEC heading "Motion to cover"' \
    && has "$CRITIC" 'Open its `contactSheet` with Read' \
    && has "$CRITIC" 'does the transition the SPEC names happen, in the stated order, and does anything block the primary action' \
    && has "$CRITIC" 'names the element, the property and the value from the violation' \
    && has "$CRITIC" 'with one `Frames:` line' \
    && has "$CRITIC" 'a new `fail` on tokens, reduced-motion or layout-shift is at least `major`' \
    && has "$CRITIC" 'A new `fail` on load-budget is `major`, or `blocker` when the primary action is never usable' \
    && has "$CRITIC" 'still write its Motion table row, all four checks `not-checked`, Deterministic `null`, and "no entry in the manifest"' \
    && has "$CRITIC" 'Copy the manifest'"'"'s `contactSheet` value verbatim' && has "$CRITIC" 'never build the path from a pattern' \
    && has "$CRITIC" 'cite the first frame file from the manifest instead' \
    && has "$CRITIC" 'Frames is the evidence kind for a failed motion check, never `Diff:`' \
    && has "$CRITIC" 'If the Read fails, say so in the last column and do not describe frames you did not see' \
    && has "$CRITIC" '`.atelier/motion-baseline/<slug>/manifest.json`, when it exists' \
    && has "$CRITIC" 'is PRE-EXISTING' && has "$CRITIC" 'do not let it force `revise`' \
    && has "$CRITIC" 'With no baseline, every failure is treated as new' \
    && has "$CRITIC" 'Say plainly what was not verified' && has "$CRITIC" '`not-checked`' && has "$CRITIC" 'details.unchecked' \
    && has "$CRITIC" 'None of these is ever called fine or passing' \
    && has "$CRITIC" 'is drift from the SPEC: name the transition in Spec drift' \
    && has "$CRITIC" 'You do not score whether the motion feels right' \
    && has "$CRITIC" 'the literal `n/a`' && has "$CRITIC" '`n/a` is never a score for any other gate' \
    && has "$CRITIC" 'an older SPEC with no "Motion to cover" heading' \
    && has "$CRITIC" 'Score every rubric gate (`G1` to `G11`'
}
check "critic: reads Data to cover, checks the matching shots, cites the shot path" critic_ugly_data
check "critic: asks the three AI output questions across the four AI states" critic_ai_output
check "critic: exactly three evidence kinds, Screenshot, Diff and Frames" critic_three_evidence_kinds
check "critic: motion duties (read the manifest, open the sheet, findings from fails, unverified stays unverified, no taste score, drift, n/a on G11)" critic_motion_duties
check "critic: the output shape lists the Motion section after Spec drift" \
  has "$CRITIC" 'Principle scores, Spec drift, Trace, Motion, then a last line'
check_not "self-test: a critic with a fourth evidence kind fails" \
  critic_three_evidence_kinds <(printf '%s\n' '- Every finding cites evidence, exactly one of: `Screenshot: x`, `Diff: <file>:<line>`, `Frames: .atelier/renders/<slug>/<state>.<theme>.<bp>.motion-<name>.sheet.png`' 'Video: x.mp4')
check "critic: diverge mode ranking"           bash -c 'grep -Fq "Diverge mode" "$1" && grep -Fq "Ranking" "$1"' _ "$CRITIC"

# ---- wrap command -----------------------------------------------------------

wrap_prs() {
  # Exactly two: one under step 4 (Atelier repo), one under step 5 (host repo).
  [ "$(grep -c 'gh pr create' "$WRAP")" -eq 2 ] || return 1
  local s4 s5 a b
  s4=$(grep -n '^## Step 4' "$WRAP" | cut -d: -f1)
  s5=$(grep -n '^## Step 5' "$WRAP" | cut -d: -f1)
  a=$(grep -n 'gh pr create' "$WRAP" | sed -n 1p | cut -d: -f1)
  b=$(grep -n 'gh pr create' "$WRAP" | sed -n 2p | cut -d: -f1)
  [ -n "$s4" ] && [ -n "$s5" ] && [ "$a" -gt "$s4" ] && [ "$a" -lt "$s5" ] && [ "$b" -gt "$s5" ]
}
wrap_marker_close() {
  local s5 m
  s5=$(grep -n '^## Step 5' "$WRAP" | cut -d: -f1)
  m=$(grep -n '^~/.claude/atelier/guardrails/session-close.sh$' "$WRAP" | cut -d: -f1)
  [ -n "$m" ] && [ "$m" -gt "$s5" ] && ! grep -Eq '^[[:space:]]*rm ' "$WRAP"
}
wrap_learn_branch() {
  grep -Fq 'learn/<yyyy-mm-dd>-<short-slug>' "$WRAP" && grep -Fq 'git worktree add' "$WRAP" \
    && grep -Fq 'Never write accepted lines into the working tree of `~/.claude/atelier`' "$WRAP"
}
wrap_reuse_critique() { grep -Fq 'no commits were made on the branch after it was written, reuse it' "$WRAP"; }
wrap_not_addressed() { grep -Fq '"Not addressed"' "$WRAP"; }
wrap_steps_in_order() {
  local got
  got=$(grep -o '^## Step [0-9]' "$WRAP" | tr -d '\n')
  [ "$got" = "## Step 1## Step 2## Step 3## Step 4## Step 5" ]
}
wrap_no_build_skips() { grep -Fq "skip steps 1 to 3" "$WRAP"; }
wrap_targets() {
  grep -Fq '~/.claude/atelier/failures.md' "$WRAP" && grep -Fq '~/.claude/atelier/conventions.md' "$WRAP" && grep -Fq '~/.claude/atelier/taste.md' "$WRAP"
}
wrap_example() { grep -Fq '`1 fix, 2 disagree, 3 later, A2 wrong`' "$WRAP"; }
check "wrap: five steps in order"                wrap_steps_in_order
check "wrap: two gh pr create, one under step 4 (Atelier) and one under step 5 (host)" wrap_prs
check "wrap: step 5 closes the session by renaming the marker, no rm" wrap_marker_close
check "wrap: learning edits go to a learn/ branch in a new worktree" wrap_learn_branch
check "wrap: step 1 reuses a fresh critique" wrap_reuse_critique
check "wrap: untokened findings go under Not addressed" wrap_not_addressed
check "wrap: no-build path skips steps 1 to 3"   wrap_no_build_skips
check "wrap: learning proposals name their target files" wrap_targets
check "wrap: grammar example present"            wrap_example

wrap_item_format() {
  grep -Fq 'in the item format each file documents in its own header' "$WRAP" \
    && grep -Fq '### F<n>' "$WRAP" && grep -Fq '### C<n>' "$WRAP" && grep -Fq '### T<n>' "$WRAP" \
    && ! grep -Eq '^### (F29|C71|T38)$' "$WRAP" \
    && grep -Fq 'next free number' "$WRAP" && grep -Fq 'Status: draft' "$WRAP"
}
wrap_source_tag() {
  grep -Fq 'Source: wrap:<yyyy-mm-dd> finding <n>' "$WRAP" && [ "$(grep -c '^Source: wrap:' "$WRAP")" -eq 3 ]
}
wrap_regen_state() {
  grep -Fq 'python3 -I -B WT/skills/taste-review/tests/gen-state.py WT > WT/taste-review/state.json' "$WRAP" \
    && grep -Fq 'gen-state.py --sync WT' "$WRAP"
}
wrap_runs_check_before_commit() {
  local run say
  run=$(grep -n '^bash WT/skills/taste-review/tests/check.sh$' "$WRAP" | cut -d: -f1)
  say=$(grep -n 'Do not commit until both checks pass' "$WRAP" | cut -d: -f1)
  [ -n "$run" ] && [ -n "$say" ] && [ "$say" -gt "$run" ]
}
# The packaging check runs right after the taste-review check and before the commit rule,
# so a contract line that breaks the claude.ai build (C73 once named a slash command) is
# caught in the learning PR, not on main.
wrap_runs_packaging_check_before_commit() {
  local review pack say
  review=$(grep -n '^bash WT/skills/taste-review/tests/check.sh$' "$WRAP" | cut -d: -f1)
  pack=$(grep -n '^bash WT/packaging/tests/check.sh$' "$WRAP" | cut -d: -f1)
  say=$(grep -n 'Do not commit until both checks pass' "$WRAP" | cut -d: -f1)
  [ -n "$review" ] && [ -n "$pack" ] && [ -n "$say" ] \
    && [ "$pack" -eq $((review + 1)) ] && [ "$say" -gt "$pack" ] \
    && grep -Fq 'If it fails on a line this PR added, reword that line' "$WRAP" \
    && [ -f "$ROOT/packaging/tests/check.sh" ]
}
wrap_stages_by_name() {
  grep -Fq 'each staged by name, never `git add -A`' "$WRAP" && grep -Fq '`taste-review/state.json`' "$WRAP"
}
wrap_worktree_location() {
  grep -Fq '~/.claude/atelier/.claude/worktrees/learn-<yyyy-mm-dd>-<slug>' "$WRAP" \
    && grep -Fq 'never under a temp or scratch directory' "$WRAP"
}
check "wrap: step 4 points at the item format and gives one example each for F, C and T" wrap_item_format
wrap_pick_grammar() {
  grep -Fq '### Pick grammar' "$WRAP" && grep -Fq '`keep <n>, <n>, ...`' "$WRAP" && grep -Fq '| `none` |' "$WRAP" \
    && grep -Fq 'Ask once more' "$WRAP" && grep -Fq 'do not ask a third time and do not treat it as `none`' "$WRAP" \
    && grep -Fq 'nothing has been kept or dropped yet' "$WRAP"
}
wrap_undecided() {
  sed -n '/^## Step 5/,$p' "$WRAP" | grep -Fq 'Learning proposals, undecided' \
    && grep -Fq 'only when the user said `none`' "$WRAP" \
    && grep -Fq 'put them in the final message to the user instead' "$WRAP" \
    && ! grep -Fq 'closing report' "$WRAP" \
    && ! grep -Fq 'If none are accepted, do nothing' "$WRAP"
}
wrap_proposals_file() {
  grep -Fq '.atelier/learning-proposals.md' "$WRAP" && grep -Fq 'never stage or commit it' "$WRAP" \
    && grep -Fq 'For `mine` or `unowned`, write the file. For `none` or `other`, skip it' "$WRAP"
}
wrap_zero_proposals() {
  grep -Fq 'If the session produced no proposals, say so in one line, write no file, ask nothing, and continue to step 5.' "$WRAP"
}
wrap_item_placement() {
  grep -Fq 'It goes at the end of the file' "$WRAP" && grep -Fq '`## From builds`' "$WRAP"
}
check "wrap: step 4 has a pick grammar with keep and none, and asks once more on a non-answer" wrap_pick_grammar
check "wrap: step 4 carries undecided proposals into the build PR, and says none only on none" wrap_undecided
check "wrap: step 4 saves proposals to .atelier/learning-proposals.md and never commits it" wrap_proposals_file
check "wrap: step 4 with zero proposals asks nothing and moves on" wrap_zero_proposals
check "wrap: step 4 says where a new item goes, including the From builds heading" wrap_item_placement
check "wrap: step 4 uses the wrap source tag"    wrap_source_tag
check "wrap: step 4 regenerates taste-review/state.json with the generator" wrap_regen_state
check "wrap: step 4 runs the taste-review check and holds the commit until it passes" wrap_runs_check_before_commit
check "wrap: step 4 runs the packaging check too, before the commit" wrap_runs_packaging_check_before_commit
check "wrap: step 4 stages both changed files by name" wrap_stages_by_name
check "wrap: step 4 puts the learning worktree under the checkout, not a temp dir" wrap_worktree_location
wrap_make_it_a_check() {
  grep -Fq -- '- Make it a check:' "$WRAP" \
    && grep -Fq 'a lint rule, a fast-gate or definition-of-done check' "$WRAP" \
    && grep -Fq 'or a Critic fixture' "$WRAP" \
    && grep -Fq '`Proposed check: <kind> | tests: <what it would test> | retires: <F id, or none>`' "$WRAP" \
    && grep -Fq 'Only `failures.md` items can be retired this way' "$WRAP" \
    && grep -Fq 'If a script cannot answer it, it is not a check' "$WRAP"
}
wrap_check_retire_rule() {
  grep -Fq 'The proposal in step 4 only describes the check' "$WRAP" \
    && grep -Fq 'A check may only add a requirement' "$WRAP" \
    && grep -Fq 'Run only the new check'"'"'s own test' "$WRAP" \
    && grep -Fq 'commit neither the script nor the retirement' "$WRAP" \
    && grep -Fq 'list the check as "not shipped" in the PR body' "$WRAP" \
    && grep -Fq 'repo-relative paths, each in backticks' "$WRAP" \
    && grep -Fq 'retired only in the same PR that ships a passing check with a test' "$WRAP" \
    && grep -Fq 'keep the prose item as it is' "$WRAP" \
    && grep -Fq '`Status: retired`' "$WRAP" \
    && grep -Fq 'Never renumber, and the number is never reused' "$WRAP" \
    && grep -Fq 'A retired item is not pending review' "$WRAP"
}
wrap_check_stages_scripts() { grep -Fq 'for a check proposal its script and test files, each staged by name' "$WRAP"; }
check "wrap: step 4 has a make-it-a-check proposal that names its three kinds" wrap_make_it_a_check
check "wrap: a check retires prose only in the PR that ships it with a passing test, and never renumbers" wrap_check_retire_rule
check "wrap: a check proposal stages its script and test by name" wrap_check_stages_scripts

# ---- build command ----------------------------------------------------------

build_frontmatter_desc_only() {
  [ "$(frontmatter "$BUILD" | sed -n 's/^\([a-z-]*\):.*/\1/p' | tr '\n' ' ')" = "description " ]
}
build_loop_steps() {
  grep -Fq 'Run the `builder` subagent' "$BUILD" && grep -Fq 'Run the `critic` subagent' "$BUILD" \
    && grep -Fq 'git diff main...HEAD' "$BUILD" && grep -Fq '.atelier/critique.md' "$BUILD" \
    && grep -Fq 'If it is `revise`, send the ranked findings back to the Builder' "$BUILD"
}
build_cap() { grep -Fq 'At most 3 Builder passes in total' "$BUILD"; }
build_report() {
  grep -Fq 'Run /wrap to close.' "$BUILD" && grep -Fq 'evidence line' "$BUILD" && grep -Fq 'assumptions count' "$BUILD"
}
build_no_pr_no_server() {
  ! grep -Fq 'gh pr create' "$BUILD" && grep -Fq 'never creates a PR' "$BUILD" && grep -Fq 'Do not start one' "$BUILD"
}
build_diverge() {
  grep -Fq '## Diverge mode' "$BUILD" && grep -Fq 'one Critic call' "$BUILD" && grep -Fq 'top 2 or 3' "$BUILD"
}
check "build: file exists"                       test -f "$BUILD"
check "build: frontmatter is description only"   build_frontmatter_desc_only
check "build: builder, critic, revise loop steps" build_loop_steps
check "build: 3 Builder pass cap"                build_cap
check "build: final report contents"             build_report
check "build: no PR, no server"                  build_no_pr_no_server
build_opens_session() {
  grep -Fq '~/.claude/atelier/guardrails/session-open.sh <SPEC path> <branch>' "$BUILD" \
    && grep -Fq 'Read the marker back' "$BUILD" && grep -Fq 'sessionId' "$BUILD"
}
check "build: opens a session-bound marker and reads it back" build_opens_session
wrap_checks_owner() {
  grep -Fq 'session-close.sh --check' "$WRAP" && grep -Fq 'belongs to another session' "$WRAP" \
    && grep -Fq 'Never close or edit another session' "$WRAP"
}
check "wrap: says plainly when the build belongs to another session" wrap_checks_owner
build_archives_old() {
  grep -Fq 'moves them to `.atelier/archive/` when it opens the new build' "$BUILD" \
    && grep -Fq 'nothing from an earlier build can satisfy the gates' "$BUILD"
}
check "build: says an earlier build's artefacts are archived on open" build_archives_old
check "builder: archive/ is earlier output, not to be read or used" \
  has "$BUILDER" '`.atelier/archive/` holds earlier builds'"'"' output'
check "builder: says not to read the archive" has "$BUILDER" 'do not read it or use anything in it'
check "build: diverge mode ranks with one Critic call" build_diverge
check "build: under 60 lines"                    test "$(wc -l < "$BUILD")" -lt 60

# ---- verdict parser fixtures ------------------------------------------------

PV="$HERE/parse-verdict.sh"
verdict_matches() { # input-file expected-file
  local got
  got=$(bash "$PV" "$(cat "$1")") || return 1
  [ "$got" = "$(cat "$2")" ]
}
verdict_fails() { ! bash "$PV" "$(cat "$1")"; }
for f in "$FIX"/verdict-good*.txt; do
  check "verdict: $(basename "$f") gives expected actions" verdict_matches "$f" "${f%.txt}.expected"
done
for f in "$FIX"/verdict-bad-*.txt; do
  check "verdict: $(basename "$f") is rejected" verdict_fails "$f"
done

# ---- critique template and fixtures -----------------------------------------

template_order_ok() {
  [ "$(template_headings | paste -sd'|' -)" = "Core tension|Findings|Rubric scores|Principle scores|Spec drift" ]
}
ranking_last_optional() {
  local last
  last=$(awk '/^# Example/{exit} /^## /{print substr($0,4)}' "$CRITIQUE_TEMPLATE" | tail -1)
  [ "$last" = "Ranking" ] && grep -Fq "Optional. Diverge mode only" "$CRITIQUE_TEMPLATE"
}
example_validates() { validate_critique <(awk 'f; /^# Example/{f=1}' "$CRITIQUE_TEMPLATE") both; }
template_gate_names() {
  local i
  for i in 1 2 3 4 5 6 7 8 9 10 11; do grep -q "^| G$i " "$CRITIQUE_TEMPLATE" || return 1; done
  for i in 1 2 3 4 5; do grep -q "^| P$i " "$CRITIQUE_TEMPLATE" || return 1; done
}
template_verdict_line() { grep -Eq '^Verdict: <pass \| revise>$' "$CRITIQUE_TEMPLATE"; }
assumptions_ids() { grep -q '^## A1$' "$ASSUMPTIONS_TEMPLATE" && grep -q '^## A2$' "$ASSUMPTIONS_TEMPLATE"; }

check "template: headings in the agreed order"   template_order_ok
check "template: Ranking is optional and last"   ranking_last_optional
template_motion_section() {
  local order
  order=$(awk '/^# Example/{exit} /^## /{print substr($0,4)} /^Verdict:/{print "Verdict"}' "$CRITIQUE_TEMPLATE" | paste -sd'|' -)
  [ "$order" = "Core tension|Findings|Rubric scores|Principle scores|Spec drift|Trace|Motion|Verdict|Ranking" ] \
    && grep -Fq '"No motion in the SPEC" is a valid one-line body' "$CRITIQUE_TEMPLATE" \
    && grep -Fq '| Transition | tokens | reduced-motion | layout-shift | load-budget | Deterministic | Not inspected |' "$CRITIQUE_TEMPLATE"
}
template_frames_kind() {
  grep -Fq '`Frames: .atelier/renders/<slug>/<state>.<theme>.<bp>.motion-<name>.sheet.png`' "$CRITIQUE_TEMPLATE" \
    && grep -Fq 'A finding with none of the three evidence lines is invalid' "$CRITIQUE_TEMPLATE"
}
template_g11_row() {
  grep -Eq '^\| G11 Motion \| <1-5, or n/a> \|' "$CRITIQUE_TEMPLATE" \
    && grep -Fq '`n/a` is allowed on G11 only' "$CRITIQUE_TEMPLATE"
}
check "template: G1 to G11 and P1 to P5 rows"    template_gate_names
check "template: Motion section sits after Spec drift and before the Verdict line, with the table" template_motion_section
check "template: Frames is the third evidence kind" template_frames_kind
check "template: G11 row takes 1 to 5 or n/a, and n/a is for G11 only" template_g11_row
check "template: ends with a Verdict line"       template_verdict_line
check "template: worked example validates"       example_validates
check "assumptions template: ids A1 and A2"      assumptions_ids
check "fixture: critique-good.md validates, with both evidence kinds" validate_critique "$FIX/critique-good.md" both
old_shape_critique() {
  # The old shape: ten gate rows, no Motion section, no G11. Older builds have these.
  [ "$(grep -c '^| G[0-9]* ' "$FIX/critique-good.md")" -eq 10 ] && ! grep -q '^## Motion' "$FIX/critique-good.md" \
    && ! grep -q '^| G11 ' "$FIX/critique-good.md" && validate_critique "$FIX/critique-good.md"
}
check "fixture: an old ten-row critique with no Motion section still validates" old_shape_critique
check "fixture: critique-good-motion.md validates, cites a Frames line and a Screenshot and a Diff" \
  bash -c 'bash "$0" --validate-critique "$1" both && grep -Fq "Frames: .atelier/renders/welcome/default.light.sm.motion-entrance.sheet.png" "$1" && grep -Fq "| G11 Motion | 2 |" "$1"' "$HERE/check.sh" "$FIX/critique-good-motion.md"
check "fixture: a pre-existing failure validates as one minor Frames finding (a frame file, no sheet) with the row marked pre-existing, and Verdict: pass" \
  bash -c 'bash "$0" --validate-critique "$1" && grep -Fq ".motion-entrance.f0.png" "$1" && grep -Fq "pre-existing" "$1" && grep -Fq "Verdict: pass" "$1"' "$HERE/check.sh" "$FIX/critique-good-motion-preexisting.md"
check "fixture: a SPEC transition with no manifest entry validates as an all not-checked row with no Frames finding" \
  bash -c 'bash "$0" --validate-critique "$1" && grep -Fq "no entry in the manifest" "$1" && ! grep -Fq "Frames:" "$1"' "$HERE/check.sh" "$FIX/critique-good-motion-missing-transition.md"
check "fixture: critique-good-motion-na.md validates with G11 n/a and the one-line Motion body" \
  bash -c 'bash "$0" --validate-critique "$1" && grep -Fq "| G11 Motion | n/a |" "$1" && grep -Fq "No motion in the SPEC" "$1"' "$HERE/check.sh" "$FIX/critique-good-motion-na.md"
check "fixture: critique-good-data.md validates and cites the longest-string shot" \
  bash -c 'bash "$0" --validate-critique "$1" && grep -Fq "Screenshot: .atelier/renders/thread-summaries/longest-string.light.sm.png" "$1"' "$HERE/check.sh" "$FIX/critique-good-data.md"
for f in "$FIX"/critique-bad-*.md; do
  check_not "fixture: $(basename "$f") is rejected" validate_critique "$f"
done
# Each motion rule rejects for its own reason, not by accident.
rejects_with() { # <fixture> <text the reason must contain>
  local out
  out=$(validate_critique "$FIX/$1") && return 1
  printf '%s\n' "$out" | grep -Fq -- "$2"
}
check "fixture: a Frames line plus a Screenshot line on one finding is rejected as two evidence lines" \
  rejects_with critique-bad-frames-and-screenshot.md "more than one evidence line"
check "fixture: a Frames line that is neither a contact sheet nor a frame file is not evidence" \
  rejects_with critique-bad-frames-not-a-sheet.md "no evidence line"
check "fixture: n/a on G5 is rejected" rejects_with critique-bad-na-on-g5.md "n/a is allowed on G11 only"
check "fixture: n/a on a principle is rejected" rejects_with critique-bad-na-on-principle.md "principle score out of range"
check "fixture: n/a with transition rows in the Motion section is rejected" \
  rejects_with critique-bad-na-with-rows.md "G11 is n/a but the Motion section has transition rows"
check "fixture: a G11 row with no Motion section is rejected" \
  rejects_with critique-bad-g11-no-motion-section.md "the G11 row needs a Motion section"
check "fixture: a Motion section with no G11 row is rejected" \
  rejects_with critique-bad-motion-section-no-g11.md "a Motion section needs the G11 row"
check "fixture: a failed motion check with no Frames finding is rejected" \
  rejects_with critique-bad-motion-fail-no-frames.md "needs a finding with a Frames line"
check "fixture: a failed motion check with only a minor finding is rejected" \
  rejects_with critique-bad-motion-fail-minor.md "unless the row says pre-existing"
check "fixture: a pre-existing mark on one transition, and a major finding about something else, do not excuse a new failure on another" \
  rejects_with critique-bad-motion-preexisting-covers-new.md "unless the row says pre-existing"
check "fixture: a failed check on a transition with no frame file validates with no Frames finding, the row saying so" \
  bash -c 'bash "$0" --validate-critique "$1" && grep -Fq "no frame file" "$1" && ! grep -Fq "Frames:" "$1"' "$HERE/check.sh" "$FIX/critique-good-motion-no-frame-file.md"
check "fixture: a motion check cell that is not pass, fail or not-checked is rejected" \
  rejects_with critique-bad-motion-cell.md "motion check must be pass, fail or not-checked"
check "fixture: the old two-evidence fixture is still rejected" \
  rejects_with critique-bad-two-evidence.md "more than one evidence line"

# The Trace section: optional for an older critique, strict when present. Each bad fixture fails for one reason.
check "fixture: critique-good-trace.md validates, with a scope creep row, a spec gap row and AC rows" \
  bash -c 'bash "$0" --validate-critique "$1" both && grep -Fq "| scope creep |" "$1" && grep -Fq "| spec gap |" "$1" && grep -Fq "| AC1 |" "$1" && ! grep -Fq "## Motion" "$1"' "$HERE/check.sh" "$FIX/critique-good-trace.md"
check "fixture: critique-good-trace-no-diff.md validates with the literal body and no rows" \
  bash -c 'bash "$0" --validate-critique "$1" && grep -Fxq "No diff given, nothing traced" "$1" && ! grep -Fq "| Change |" "$1"' "$HERE/check.sh" "$FIX/critique-good-trace-no-diff.md"
check "fixture: a scope creep row matches a finding whose reason names its file, and Trace sits before Motion" \
  bash -c 'bash "$0" --validate-critique "$1" && grep -Fq "app/orders/table.css" "$1" && grep -Fq "Diff: app/orders/table.tsx:31" "$1"' "$HERE/check.sh" "$FIX/critique-good-trace-motion-reason-match.md"
check "fixture: a Traces to cell with free text is rejected" \
  rejects_with critique-bad-trace-free-text.md "Traces to must be AC<n>, scope creep or spec gap"
check "fixture: a scope creep row with no finding about its file is rejected" \
  rejects_with critique-bad-trace-scope-no-finding.md "scope creep row has no finding"
check "fixture: a Trace section before Spec drift is rejected" \
  rejects_with critique-bad-trace-before-drift.md "the Trace section must come right after Spec drift"
check "fixture: a Trace section with no Criteria with no change line is rejected" \
  rejects_with critique-bad-trace-no-criteria-line.md "no Criteria with no change line"
check "fixture: a Trace row with no file:line location is rejected" \
  rejects_with critique-bad-trace-no-location.md "no <file>:<line> location"
check "fixture: a spec gap row that is also a scope creep finding is rejected" \
  rejects_with critique-bad-trace-gap-is-scope-creep.md "is also a scope creep finding"
check "fixture: a spec gap row not named under Spec drift is rejected" \
  rejects_with critique-bad-trace-gap-not-in-drift.md "is not named under Spec drift"
check "fixture: a Trace row without 4 cells is rejected" \
  rejects_with critique-bad-trace-row-cells.md "trace row needs 4 cells"
check "fixture: a Trace section with no Not traced line is rejected" \
  rejects_with critique-bad-trace-no-not-traced-line.md "has no Not traced line"
check "fixture: a malformed Criteria with no change line is rejected" \
  rejects_with critique-bad-trace-criteria-malformed.md "bad Criteria with no change line"
check "fixture: a malformed Not traced line is rejected" \
  rejects_with critique-bad-trace-not-traced-malformed.md "bad Not traced line"
check "fixture: two Trace sections are rejected" \
  rejects_with critique-bad-trace-two-sections.md "more than one Trace section"
check "fixture: the no-diff literal followed by table rows is rejected" \
  rejects_with critique-bad-trace-no-diff-with-rows.md "says no diff was given but has table rows"
check "fixture: a Trace section after the Verdict line is rejected" \
  rejects_with critique-bad-trace-after-verdict.md "must come before the Verdict line"
check "fixture: a line range in Where, an escaped pipe in a note and parentheses in a path validate" \
  bash -c 'bash "$0" --validate-critique "$1" && grep -Fq ":18-30" "$1" && grep -Fq "\\|" "$1" && grep -Fq "app/(desk)/inventory/page.tsx:25" "$1"' "$HERE/check.sh" "$FIX/critique-good-trace-range-pipe-parens.md"
check "fixture: each bad Trace fixture fails for exactly one reason" \
  bash -c 'for f in free-text scope-no-finding before-drift no-criteria-line no-location gap-is-scope-creep gap-not-in-drift row-cells no-not-traced-line criteria-malformed not-traced-malformed two-sections no-diff-with-rows after-verdict; do [ "$(bash "$0" --validate-critique "$1/critique-bad-trace-$f.md" | grep -c .)" -eq 1 ] || exit 1; done' "$HERE/check.sh" "$FIX"
critic_trace_duties() {
  has "$CRITIC" '## Trace' && has "$CRITIC" 'Number the SPEC'"'"'s acceptance criteria in the order they appear' \
    && has "$CRITIC" 'Go through the diff by change, not by line' \
    && has "$CRITIC" '`scope creep`' && has "$CRITIC" '`spec gap`' \
    && has "$CRITIC" 'A spec gap is not a finding' && has "$CRITIC" 'never forces `revise` on its own' \
    && has "$CRITIC" 'Do not trace what you cannot see' && has "$CRITIC" '`No diff given, nothing traced`' \
    && has "$CRITIC" 'There is no gate of its own for the Trace' \
    && [ "$(grep -n '^## AI output' "$CRITIC" | cut -d: -f1)" -lt "$(grep -n '^## Trace' "$CRITIC" | cut -d: -f1)" ] \
    && [ "$(grep -n '^## Trace' "$CRITIC" | cut -d: -f1)" -lt "$(grep -n '^## Motion' "$CRITIC" | cut -d: -f1)" ]
}
template_trace_section() {
  local order
  order=$(awk '/^# Example/{exit} /^## /{print substr($0,4)}' "$CRITIQUE_TEMPLATE" | paste -sd'|' -)
  [ "$order" = "Core tension|Findings|Rubric scores|Principle scores|Spec drift|Trace|Motion|Ranking" ] \
    && grep -Fq '| Change | Where | Traces to | Note |' "$CRITIQUE_TEMPLATE" \
    && grep -Fq 'Criteria with no change: <AC<n>, ... or none>' "$CRITIQUE_TEMPLATE" \
    && grep -Fq 'Not traced: <n> files (tests, stories, fixtures, render plan, formatting)' "$CRITIQUE_TEMPLATE" \
    && grep -Fq '`No diff given, nothing traced`' "$CRITIQUE_TEMPLATE" \
    && awk 'f; /^# Example/{f=1}' "$CRITIQUE_TEMPLATE" | grep -Fq '| scope creep |' \
    && awk 'f; /^# Example/{f=1}' "$CRITIQUE_TEMPLATE" | grep -Fq '| spec gap |'
}
check "critic: Trace duties (number the criteria, trace by change, scope creep, spec gap, no diff no trace, no new gate), between AI output and Motion" critic_trace_duties
check "template: Trace section after Spec drift and before Motion, with the table, the two closing lines and the worked example" template_trace_section
build_wrap_trace() {
  has "$BUILD" 'the SPEC is edited first' && has "$BUILD" 'A verbal change that is not in the SPEC is never passed to the Builder' \
    && has "$BUILD" '`## Trace` section' && has "$BUILD" 'spec gaps' && has "$WRAP" 'Trace section' \
    && has "$BUILDER" 'noticed and not done' && has "$BUILDER" 'the SPEC has to be edited first'
}
check "build, wrap, builder: SPEC edited first, Trace asked for once, not-asked work logged and not done" build_wrap_trace

# ---- no em dashes, and rule-file mentions ------------------------------------

no_em_dash() { ! grep -q '—' "$@"; }
check "no em dashes in agents, templates, commands" \
  no_em_dash "$BUILDER" "$CRITIC" "$WRAP" "$BUILD" "$CRITIQUE_TEMPLATE" "$ASSUMPTIONS_TEMPLATE"

# Informational: every mention of the four rule files in agents and templates.
# Review these by hand. Each must be a read, or a "never edit", or a /wrap proposal.
echo
echo "Rule-file mentions (review by hand):"
grep -n -E 'quality\.md|taste\.md|conventions\.md|failures\.md' \
  "$BUILDER" "$CRITIC" "$CRITIQUE_TEMPLATE" "$ASSUMPTIONS_TEMPLATE" \
  | sed "s|$ROOT/||" | sed 's/^/  /'

echo
echo "$PASS PASS, $FAIL FAIL"
[ "$FAIL" -eq 0 ]
