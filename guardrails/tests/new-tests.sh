#!/bin/bash
# Tests for new-tests.py (U89): a browser test a PR changes runs five times, and one that fails now and
# then is stopped. Real Playwright, on tests that open no page, so no browser is needed.
# Needs `npm ci` in guardrails/tests once. Prints PASS/FAIL lines for run.sh. No network.

T="$(cd "$(dirname "$0")" && pwd)"; G="$(cd "$T/.." && pwd)"
[ -x "$T/node_modules/.bin/playwright" ] || { echo "FAIL new-tests/setup: run npm ci in guardrails/tests first"; exit 1; }
ROOT=$(cd "$(mktemp -d)" && pwd -P); trap 'rm -rf "$ROOT"' EXIT
R="$ROOT/repo"; pass=0; fail=0
export COUNT="$ROOT/count" GITHUB_STEP_SUMMARY=""
g() { git -C "$R" -c user.name=t -c user.email=t@example.com "$@"; }
put() { mkdir -p "$R/$(dirname "$1")"; printf '%s\n' "$2" >"$R/$1"; }
commit() { g add -A; g commit -qm x; }
start() { g checkout -q -f -B pr main; rm -f "$COUNT"*; }
try() { # <name> <exit code> <text the output must hold> <arguments...>
    local name=$1 want=$2 text=$3; shift 3
    out=$(cd "$R" && python3 -I -B "$G/new-tests.py" "$@" 2>&1); code=$?
    if [ "$code" -eq "$want" ] && grep -Fq -- "$text" <<<"$out"; then echo "PASS new-tests/$name"; pass=$((pass + 1))
    else echo "FAIL new-tests/$name: exit $code: $out"; fail=$((fail + 1)); fi
}
is() { if [ "$2" = "$3" ]; then echo "PASS new-tests/$1"; pass=$((pass + 1)); else echo "FAIL new-tests/$1: got '$2', not '$3'"; fail=$((fail + 1)); fi; }
runs() { [ ! -e "$COUNT$1" ] || wc -c <"$COUNT$1" | tr -d ' '; }
# A test that counts its runs, and breaks on the ones named: spec <count file> <a JS condition on n>
spec() { printf '%s\n' "import { test, expect } from '@playwright/test'; import fs from 'node:fs';
test('counts $1', async () => { const f = process.env.COUNT + '$1'; fs.appendFileSync(f, 'x'); const n = fs.statSync(f).size;
  ${3:-} expect(!($2)).toBe(true); });"; }

mkdir -p "$R"; git -C "$R" init -q -b main; ln -s "$T/node_modules" "$R/node_modules"
put .gitignore 'node_modules
test-results
built'
put package.json '{"scripts":{"test":"vitest run","e2e":"npm run nothing-here && playwright test","gate":"touch built && playwright test --config e2e/gate/playwright.config.ts --project=gate e2e/gate/old.e2e.ts"}}'
put e2e/gate/playwright.config.ts "import fs from 'node:fs'; export default { testDir: '.', testMatch: '*.e2e.ts', retries: 2, projects: [{ name: 'gate' }] };"
put e2e/gate/old.e2e.ts "$(spec old false)"
put unit/sum.test.ts "import { test } from 'vitest'; test('sum', () => {});"
commit

start; put unit/sum.test.ts "import { test } from 'vitest'; test('sum again', () => {});"; put app.ts 'x'; commit
try "a PR with no browser test is ok" 0 "adds or changes no browser test" main
try "list names nothing then" 0 "" list main; is "list is empty" "$out" ""

start; put e2e/gate/new.e2e.ts "$(spec new false)"; commit
try "list names the new browser test only" 0 "e2e/gate/new.e2e.ts" list main; is "and nothing else" "$out" "e2e/gate/new.e2e.ts"
try "a test that holds passes" 0 "e2e/gate/new.e2e.ts: passed 5 times" main
is "it ran five times" "$(runs new)" 5; is "the old test didn't run" "$(runs old)" ""
if [ -e "$R/built" ]; then ok=yes; else ok=no; fi; is "the script's own first step ran" "$ok" yes

start; put e2e/gate/new.e2e.ts "$(spec new 'n === 3')"; commit
try "one that fails on its third run is stopped, retries in the config or not" 1 'e2e/gate/new.e2e.ts "counts new" failed on run 3 of 5' main
grep -q '^Accepts: 5 passes' <<<"$out"; is "and says what it accepts" "$?" 0
is "it stopped there" "$(runs new)" 3

start; put e2e/gate/old.e2e.ts "$(spec old 'n === 2')"; commit; try "a changed old test counts" 1 "failed on run 2 of 5" main
start; g rm -q e2e/gate/old.e2e.ts; commit; try "a deleted test asks nothing" 0 "no browser test" main
start; g mv e2e/gate/old.e2e.ts e2e/gate/moved.e2e.ts; put e2e/gate/moved.e2e.ts "$(spec old false)// moved"; commit; try "a moved and edited test runs" 0 "moved.e2e.ts: passed 5 times" main

# The time cap: the long file is left out and named, the short one still gets its five.
start; put e2e/gate/new.e2e.ts "$(spec new false)"; put e2e/gate/long.e2e.ts "$(spec long false 'await new Promise((r) => setTimeout(r, 5000));')"; commit
export NEW_TESTS_MINUTES=0.35
try "past the cap, the long file is left out by name" 0 "left out: e2e/gate/long.e2e.ts ran 1 of 5 times, because e2e/gate/long.e2e.ts takes" main
grep -q '::warning::new-tests: left out: e2e/gate/long' <<<"$out"; is "as a warning on the PR" "$?" 0
is "the short one ran five times" "$(runs new)" 5
export NEW_TESTS_MINUTES=0.05
try "a first run past the cap is cut and named, never a failure" 0 "left out: e2e/gate/long.e2e.ts ran 0 of 5 times" main
unset NEW_TESTS_MINUTES

start; put e2e/gate/new.e2e.ts "import { test } from '@playwright/test'; test.skip('later', () => {});"; commit
try "a skipped test is no failure" 0 "new-tests: ok" main
start; put other/x.spec.ts "$(spec x false)"; commit; try "a test no config runs is named" 0 "left out: other/x.spec.ts was not run" main
start; put e2e/gate/new.e2e.ts "import { test } from '@playwright/test'; import './gone';"; commit; try "a file that can't load is never an ok" 2 "Accepts:" main
start; put e2e/gate/playwright.config.ts "export default { testDir: '.', testMatch: '*.e2e.ts', webServer: { command: 'exit 7', url: 'http://localhost:9' } };"
put e2e/gate/new.e2e.ts "$(spec new false)"; commit; try "a server that won't start is never an ok" 2 "Accepts:" main
start; put package.json '{"scripts":{"gate":"false && playwright test --config e2e/gate/playwright.config.ts"}}'; put e2e/gate/new.e2e.ts "$(spec new false)"; commit
try "a build that fails is never an ok" 2 "'false' failed" main

# A project that depends on another brings all of its tests along, so after the first run the file goes alone.
DEPS="export default { testDir: '.', projects: [{ name: 'gate', testMatch: /(old|new)\\.e2e/ }, { name: 'late', testMatch: /late/, dependencies: ['gate'] }] };"
start; put e2e/gate/playwright.config.ts "$DEPS"; put e2e/gate/late.e2e.ts "$(spec late false)"; put e2e/gate/new.e2e.ts "$(spec new false)"; put package.json '{}'; commit
try "a file whose project depends on another passes five times" 0 "e2e/gate/late.e2e.ts: passed 5 times" main
is "the other project's unchanged test ran once, with the first run" "$(runs late) $(runs new) $(runs old)" "5 5 1"
start; put e2e/gate/playwright.config.ts "$DEPS"; put e2e/gate/late.e2e.ts "$(spec late 'n === 4')"; put package.json '{}'; commit
try "alone, it is still stopped when it fails now and then" 1 "failed on run 4 of 5" main
start; put e2e/gate/playwright.config.ts "$DEPS"; put e2e/gate/late.e2e.ts "$(spec late 'n === 2')"; put package.json '{}'; commit
try "a failure on its first run alone, gone on the next, is shaky" 1 "failed on run 2 of 5" main
start; put e2e/gate/playwright.config.ts "$DEPS"; put e2e/gate/late.e2e.ts "import { test, expect } from '@playwright/test'; import fs from 'node:fs';
test('needs the other', () => { const f = process.env.COUNT + 'old'; const had = fs.existsSync(f); fs.rmSync(f, { force: true }); expect(had).toBe(true); });"; put package.json '{}'; commit
try "one that needs what runs before it gets it, and passes" 0 "e2e/gate/late.e2e.ts: passed 5 times" main

# The host's own settings win.
start; put e2e/gate/new.e2e.ts "import { test, expect } from '@playwright/test'; test('env', () => { expect(process.env.DEMO).toBe('1'); });"
put .github/new-tests.json '{"suites":[{"config":"e2e/gate/playwright.config.ts","env":{"DEMO":"1"},"args":"--project=gate"}]}'; commit
try "the host's settings give the suite its environment" 0 "new.e2e.ts: passed 5 times" main
try "browsers: chromium when nothing names another" 0 "chromium" browsers; is "with no libraries" "$out" chromium
put .github/new-tests.json '{"suites":[{"config":"e2e/gate/playwright.config.ts","args":"--project=chromium --project=webkit"}]}'
try "browsers: the ones the settings name" 0 "chromium webkit --with-deps" browsers
put .github/new-tests.json '{"suites":[{"config":"gone.config.ts"}]}'; try "settings that name no real config are refused" 2 "Accepts:" main
start
try "outside a merge commit it asks for the base" 2 "new-tests.py <base>"
try "a base that isn't here is refused" 2 "can't compare with 'nowhere'" nowhere

# As GitHub checks a PR out: merged into its base, no arguments.
start; put e2e/gate/new.e2e.ts "$(spec new 'n === 4')"; commit; g checkout -q main; g commit -q --allow-empty -m moved; g merge -q --no-ff pr -m merge
try "on a merge commit it needs no base" 1 "failed on run 4 of 5"
# The night (U92): every suite whole, again and again. A second suite has a build of its own.
start; put e2e/gate/new.e2e.ts "$(spec new 'n === 2')"; put e2e/two/playwright.config.ts "export default { testDir: '.', testMatch: '*.e2e.ts' };"; put e2e/two/b.e2e.ts "$(spec b false)"; commit
export GITHUB_OUTPUT="$ROOT/output" NIGHT_RUNS=5; : >"$GITHUB_OUTPUT"
try "the night names a test that fails on one run of five" 0 'shaky: e2e/gate/new.e2e.ts "counts new" failed on 1 of 5 runs' night
is "every suite ran five times, the first failure stopped nothing" "$(runs old) $(runs new) $(runs b)" "5 5 5"
is "and it hands the list on" "$(sed -n 's/^shaky=//p' "$GITHUB_OUTPUT" | jq -c .)" '[{"file":"e2e/gate/new.e2e.ts","title":"counts new","failed":1,"runs":5}]'
# The time goes by how many tests a suite has (U118): 9 against 1 here, plus a tenth split evenly.
start; put e2e/gate/new.e2e.ts "$(spec new false)
for (let i = 0; i < 7; i++) test('more ' + i, () => {});"; put e2e/two/playwright.config.ts "export default { testDir: '.', testMatch: '*.e2e.ts' };"; put e2e/two/b.e2e.ts "$(spec b false)"; commit
NIGHT_RUNS=1 try "the bigger suite gets most of the night" 0 "e2e/gate/playwright.config.ts: 9 tests, up to 86 of the 100 minutes left" night
grep -Fq "e2e/two/playwright.config.ts: 1 test, up to 100 of the 100 minutes left" <<<"$out"; is "and what it doesn't use goes to the small one" "$?" 0
put e2e/two/playwright.config.ts "throw new Error('no');"; commit
NIGHT_RUNS=1 try "a suite that can't be listed makes the split even" 2 "so each gets the same time" night
start; put e2e/gate/new.e2e.ts "$(spec new true)"; commit; : >"$GITHUB_OUTPUT"
try "a test that fails every time is broken, not shaky" 1 "broken: e2e/gate/new.e2e.ts" night; is "and isn't listed" "$(cat "$GITHUB_OUTPUT")" "shaky="
# Playwright skips the rest of a file whose setup failed. Canon's first nights read that as a run cut off, and said 0 broken.
setup() { printf '%s\n' "import { test, expect } from '@playwright/test'; import fs from 'node:fs'; test.describe.configure({ mode: 'serial' });
test.beforeAll(() => { const f = process.env.COUNT + 'new'; fs.appendFileSync(f, 'x'); const n = fs.statSync(f).size; expect(!($1)).toBe(true); });
test('one', () => {}); test('two', () => {});"; }
start; put e2e/gate/new.e2e.ts "$(spec new 'n === 7')"; commit; : >"$GITHUB_OUTPUT"
NIGHT_RUNS=8 try "a night with more runs finds one that five would miss" 0 'failed on 1 of 8 runs' night
start; put e2e/gate/new.e2e.ts "$(spec new true)"; commit
NIGHT_RUNS=8 try "a broken test ends the night after five" 1 "failed on all 5 of its runs" night
start; put e2e/gate/new.e2e.ts "$(setup true)"; commit; : >"$GITHUB_OUTPUT"
try "a file whose setup fails every time is broken" 1 'broken: e2e/gate/new.e2e.ts "one" failed on all 5 of its runs' night
start; put e2e/gate/new.e2e.ts "$(setup 'n === 2')"; commit
try "and one whose setup fails now and then is shaky" 0 'shaky: e2e/gate/new.e2e.ts "one" failed on 1 of 5 runs' night
start; put e2e/gate/new.e2e.ts "$(spec new false)"; commit; : >"$GITHUB_OUTPUT"; try "a night where all holds is ok" 0 "found 0 shaky and 0 broken" night
start; put e2e/gate/long.e2e.ts "$(spec long false 'await new Promise((r) => setTimeout(r, 6000));')"; commit
NIGHT_MINUTES=0.15 try "a night too short for two runs says so" 0 "::warning::new-tests: e2e/gate/playwright.config.ts: 1 whole run, too few" night
start; put e2e/gate/playwright.config.ts "export default { testDir: '.', webServer: { command: 'exit 7', url: 'http://localhost:9' } };"; commit
try "a night whose server won't start is never an ok" 2 "Accepts:" night
unset GITHUB_OUTPUT NIGHT_RUNS

# Main's failed runs (U120). A stand-in for gh answers from files; the logs are as GitHub and Playwright write them.
mkdir -p "$ROOT/bin" "$ROOT/gh"
cat >"$ROOT/bin/gh" <<'SH'
#!/bin/bash
escapes=; for a; do [ "$a" != --allow-escape-sequences ] || escapes=yes; done
if [ -n "$escapes" ]; then [ "${GH_NEW:-}" ] || { echo "unknown flag: --allow-escape-sequences" >&2; exit 1; }; set -- "$1" "${@: -1}"; fi
f="$FAKE/$(sed -E 's/\?.*//; s#^repos/o/r/actions/##; s#/#_#g' <<<"$2")"
[ ! -e "$f.fails" ] || { echo "gh: HTTP $(cat "$f.fails")" >&2; exit 1; }
if [ "${GH_NEW:-}" ] && [ -z "$escapes" ] && grep -q $'\x1b' "$f" 2>/dev/null; then
    echo "the response contains terminal escape sequences; pass --allow-escape-sequences to output it anyway" >&2; exit 1; fi
echo "$2" >>"$FAKE/calls"
if grep -q 'event=pull_request' <<<"$2"; then # only the day asked for, as GitHub does
    from=$(sed -E 's/.*created=([^.]*)\.\..*/\1/' <<<"$2"); to=$(sed -E 's/.*\.\.([^&]*)&.*/\1/' <<<"$2")
    page=$(sed -E 's/.*&page=//' <<<"$2")
    [ ! -e "$FAKE/prs.fails" ] || { echo "gh: HTTP 502" >&2; exit 1; }
    [ -e "$FAKE/prs" ] || { echo '{"total_count":0,"workflow_runs":[]}'; exit 0; }
    jq -c --arg p "$page" --arg a "$from" --arg b "$to" '.workflow_runs |= map(select(.created_at >= $a and .created_at <= $b)) | .total_count //= (.workflow_runs | length) | .workflow_runs |= .[(($p|tonumber)-1)*100:($p|tonumber)*100]' "$FAKE/prs"; exit; fi
[ -e "$f" ] && cat "$f" || { echo "gh: Not Found (HTTP 404)" >&2; exit 1; }
SH
chmod +x "$ROOT/bin/gh"
export FAKE="$ROOT/gh" GITHUB_REPOSITORY=o/r GITHUB_RUN_ID=900 GITHUB_OUTPUT="$ROOT/output"
OLDPATH=$PATH; PATH="$ROOT/bin:$PATH"
wrun() { # <id> <attempt> <conclusion> <started> [workflow]
    jq -nc --argjson i "$1" --argjson a "$2" --arg c "$3" --arg s "$4" --argjson w "${5:-1}" '{id:$i,run_attempt:$a,conclusion:$c,run_started_at:$s,created_at:$s,updated_at:$s,workflow_id:$w,head_branch:"main",event:"push",head_sha:"m",head_repository:{full_name:"o/r"}}'; }
wjob() { # <run> <attempt> <job id> <conclusion> <completed> [name]
    jq -nc --argjson i "$3" --arg c "$4" --arg e "$5" --arg n "${6:-e2e}" '{jobs:[{id:$i,name:$n,conclusion:$c,completed_at:$e}]}' >"$FAKE/runs_$1_attempts_$2_jobs"; }
wlog() { # <job id> <failed|flaky> <file:line:col › title>
    printf '%s\n' "2026-01-05T10:03:00.1Z   1) [gate] › $3 ─────" "2026-01-05T10:03:00.1Z     Error: no" "2026-01-05T10:03:00.1Z   1 $2" \
      "2026-01-05T10:03:00.1Z     [gate] › $3 ─────" "2026-01-05T10:03:00.1Z   90 passed (5.4m)" "2026-01-05T10:03:00.1Z     [gate] › e2e/gate/no.e2e.ts:1:1 › not this" >"$FAKE/jobs_$1_logs"; }
runs_are() { jq -sc '{workflow_runs: .}' >"$FAKE/runs"; }
main_red() { # one failure at 10:00, green at 11:00, and the hunt at 20:00 with no hunt before it
    rm -f "$FAKE"/*; wrun 900 1 null 2026-01-05T20:00:00Z 9 >"$FAKE/runs_900"; echo '{"workflow_runs":[]}' >"$FAKE/workflows_9_runs"
    { wrun 1 1 failure 2026-01-05T10:00:00Z; wrun 2 1 success 2026-01-05T11:00:00Z; } | runs_are
    wjob 1 1 11 failure 2026-01-05T10:04:00Z; wjob 2 1 21 success 2026-01-05T11:04:00Z; wlog 11 failed 'e2e/gate/old.e2e.ts:3:1 › a group › opens it'
    : >"$GITHUB_OUTPUT"; }
start; main_red
try "a test that failed on main and passed on a later run is found" 0 'e2e/gate/old.e2e.ts "a group > opens it" failed on 2026-01-05, run 1 on main, and passed later' red
is "and handed on with its date" "$(sed -n 's/^red=//p' "$GITHUB_OUTPUT")" '[{"file": "e2e/gate/old.e2e.ts", "title": "a group > opens it", "when": "2026-01-05", "ref": "run 1 on main"}]'
main_red; wlog 11 flaky 'old.e2e.ts:3:1 › opens it'; try "so is one that a retry saved there, named from its config's folder" 0 'e2e/gate/old.e2e.ts "opens it" failed on' red
main_red; wrun 1 1 failure 2026-01-05T10:00:00Z | runs_are
try "with no green run after it, it waits" 0 'waiting: e2e/gate/old.e2e.ts' red; is "and isn't handed on" "$(cat "$GITHUB_OUTPUT")" "red="
main_red; wjob 2 1 21 skipped 2026-01-05T11:04:00Z; try "a green run that skipped the job proves nothing" 0 'waiting: e2e/gate/old.e2e.ts' red
main_red; wrun 2 1 success 2026-01-05T11:00:00Z 7 >"$ROOT/other"; { wrun 1 1 failure 2026-01-05T10:00:00Z; cat "$ROOT/other"; } | runs_are; try "nor does a green run of another workflow" 0 'waiting: e2e/gate/old.e2e.ts' red
main_red; wrun 1 2 success 2026-01-05T10:30:00Z | runs_are; wrun 1 1 failure 2026-01-05T10:00:00Z >"$FAKE/runs_1_attempts_1"; wjob 1 2 12 success 2026-01-05T10:34:00Z
try "a rerun that went green is a later run" 0 'failed on 2026-01-05, run 1 on main, and passed later' red
prs_are() { jq -sc '{workflow_runs: map(.event="pull_request" | .head_branch="b" | .head_sha=(.sha // "c1"))}' >"$FAKE/prs"; }
hunt() { # <its conclusion> <the reading> <the writing> <made> [started again]: the hunt before this one
    wrun 800 1 "$1" "$4" 9 | jq -c --arg s "${5:-$4}" '.run_started_at=$s | {workflow_runs: [.]}' >"$FAKE/workflows_9_runs"
    jq -nc --arg r "$2" --arg w "$3" '{jobs:[{name:"read main'"'"'s failed runs",conclusion:$r},{name:"write them on the list",conclusion:$w}]}' >"$FAKE/runs_800_jobs"; }
main_red; hunt success success success 2026-01-05T12:00:00Z
try "one that an earlier hunt told isn't told again" 0 "0 failures on main" red; is "nor handed on" "$(cat "$GITHUB_OUTPUT")" "red="
hunt failure success skipped 2026-01-05T12:00:00Z; try "nor by a red night with nothing to write" 0 "0 failures on main" red
hunt failure success failure 2026-01-05T12:00:00Z; try "a hunt that couldn't write its list told nothing" 0 "1 failure on main" red
hunt cancelled success skipped 2026-01-05T12:00:00Z; try "nor did one that somebody stopped" 0 "1 failure on main" red
hunt success success success 2026-01-05T10:30:00Z 2026-01-05T15:00:00Z; try "a hunt that was rerun covers up to when it was made" 0 "1 failure on main" red
hunt failure success failure 2026-01-05T12:00:00Z; jq -c '.jobs += [{name:"write them on the list",conclusion:"success"}]' "$FAKE/runs_800_jobs" >"$ROOT/other"; cp "$ROOT/other" "$FAKE/runs_800_jobs"
try "a list written on the first try holds when the second fails" 0 "0 failures on main" red
hunt failure success failure 2026-01-04T08:00:00Z; try "a hunt that couldn't write leaves its own day to this one" 0 "since 2026-01-03 08:00 UTC" red
main_red; hunt success success success 2026-01-05T11:10:00Z; jq -c '.jobs += [{id:22,name:"other",conclusion:"success",completed_at:"2026-01-05T11:20:00Z"}]' "$FAKE/runs_2_attempts_1_jobs" >"$ROOT/other"; cp "$ROOT/other" "$FAKE/runs_2_attempts_1_jobs"
try "a run that was still going at the last hunt is told by this one" 0 "1 failure on main" red
main_red; hunt success success success 2026-01-05T11:40:00Z; { wrun 1 1 failure 2026-01-05T10:00:00Z; wrun 2 1 success 2026-01-05T11:00:00Z; wrun 3 1 success 2026-01-05T11:10:00Z; } | runs_are
wjob 2 1 21 success 2026-01-05T12:00:00Z; wjob 3 1 31 success 2026-01-05T11:30:00Z; try "the green run that ended first counts, so it isn't told twice" 0 "0 failures on main" red
main_red; { wrun 1 1 cancelled 2026-01-05T10:00:00Z; wrun 2 1 success 2026-01-05T11:00:00Z; } | runs_are; try "a job that failed before the next push stopped its run counts" 0 "1 failure on main" red
main_red; hunt success skipped skipped 2026-01-05T12:00:00Z; try "a hunt that didn't read main told nothing" 0 "1 failure on main" red
main_red; wlog 11 failed 'e2e/gate/gone.e2e.ts:3:1 › opens it'; try "a file that is gone is named and left out" 0 "that file isn't here now" red; is "and not handed on" "$(cat "$GITHUB_OUTPUT")" "red="
main_red; put other/old.e2e.ts x; g add other; wlog 11 failed 'old.e2e.ts:3:1 › opens it'; try "a name two files have is said so" 0 "2 files here have that name" red; g rm -qf other/old.e2e.ts
main_red; rm "$FAKE/jobs_11_logs"; try "a log that can't be read is named" 0 "can't be read" red
main_red; echo 502 >"$FAKE/jobs_11_logs.fails"; try "one that GitHub fails to send stops the hunt, so the next one tries again" 2 "HTTP 502" red
main_red; sed -i.bak $'s/  1 failed/  \x1b[31m1 failed\x1b[39m/' "$FAKE/jobs_11_logs"; try "a log with colours in it is read" 0 "1 failure on main" red
GH_NEW=yes try "and by the newer gh, which wants a flag for it" 0 "1 failure on main" red
main_red; hunt failure failure skipped 2026-01-04T12:00:00Z; try "a hunt that failed to read main leaves its own day to this one" 0 "since 2026-01-03 12:00 UTC" red
main_red; echo '2026-01-05T10:03:00.1Z  Tests  2 failed | 57 passed' >"$FAKE/jobs_11_logs"; try "a red job with no browser test says nothing" 0 "0 failures on main" red
# A pull request's failed runs (U127), in a project whose tests don't run on main at all.
pr_red() { # failed at 10:00, green on another try of the same commit at 11:00
    main_red; : | runs_are; { wrun 1 1 failure 2026-01-05T10:00:00Z; wrun 2 1 success 2026-01-05T11:00:00Z; } | prs_are; }
pr_red; try "a test that failed on a pull request and passed on the same commit is found" 0 'e2e/gate/old.e2e.ts "a group > opens it" failed on 2026-01-05, run 1 on a pull request, and passed later' red
is "and handed on, told once" "$(sed -n 's/^red=//p' "$GITHUB_OUTPUT" | jq -c 'map(.ref)')" '["run 1 on a pull request"]'
pr_red; { wrun 1 1 failure 2026-01-05T10:00:00Z; wrun 2 1 success 2026-01-05T11:00:00Z | jq -c '.sha="c2"'; } | prs_are
try "one that a new commit made green is the pull request's own work" 0 "0 failures on main" red; grep -q "waiting:\|old.e2e.ts" <<<"$out"; is "and isn't mentioned" "$?" 1
pr_red; wrun 1 1 failure 2026-01-05T10:00:00Z | prs_are; try "nor is one with no green run" 0 "0 failures on main" red; grep -q "waiting:" <<<"$out"; is "which waits for nothing" "$?" 1
pr_red; { wrun 1 1 failure 2026-01-05T10:00:00Z; } | prs_are; wrun 2 1 success 2026-01-05T11:00:00Z | jq -c '.head_sha="c1"' | runs_are; try "a green run on main doesn't clear a pull request" 0 "0 failures on main" red
main_red; wrun 1 1 failure 2026-01-05T10:00:00Z | runs_are; wrun 2 1 success 2026-01-05T11:00:00Z | jq -c '.sha="m"' | prs_are; try "nor a green pull request main" 0 "waiting: e2e/gate/old.e2e.ts" red
pr_red; wrun 1 2 success 2026-01-05T10:30:00Z | jq -c '.run_started_at="2026-01-05T10:30:00Z"' | prs_are; wrun 1 1 failure 2026-01-05T10:00:00Z | jq -c '.event="pull_request" | .head_sha="c1"' >"$FAKE/runs_1_attempts_1"; wjob 1 2 12 success 2026-01-05T10:34:00Z
try "a rerun of the same run counts" 0 "run 1 on a pull request, and passed later" red
pr_red; jq -c '.workflow_runs[].head_repository.full_name="x/r"' "$FAKE/prs" >"$ROOT/other"; cp "$ROOT/other" "$FAKE/prs"; try "a pull request from a fork is never read" 0 "0 failures on main" red
pr_red; jq -c '.workflow_runs += [.workflow_runs[0] | .id=7 | .head_repository=null]' "$FAKE/prs" >"$ROOT/other"; cp "$ROOT/other" "$FAKE/prs"; try "one whose fork is gone doesn't stop the rest" 0 "1 failure on main" red
many() { printf '%s\n' "2026-01-05T10:03:00.1Z   $1 failed"; for i in $(seq "$1"); do echo "2026-01-05T10:03:00.1Z     [gate] › e2e/gate/old.e2e.ts:$i:1 › t$i ───"; done; }
pr_red; many 20 >"$FAKE/jobs_11_logs"; try "twenty tests in one job are twenty" 0 "20 failures on main" red
pr_red; many 21 >"$FAKE/jobs_11_logs"; try "more are an outage, said in one line" 0 "left out: 21 tests failed at once in run 1 on a pull request" red; is "and none is handed on" "$(cat "$GITHUB_OUTPUT")" "red="
main_red; many 21 >"$FAKE/jobs_11_logs"; try "on main they are told as before" 0 "21 failures on main" red
main_red; { wrun 2 1 success 2026-01-05T13:00:00Z; for i in $(seq 31 36); do wrun $i 1 failure 2026-01-05T10:00:00Z; done; } | prs_are; for i in $(seq 31 36); do wjob $i 1 ${i}1 failure 2026-01-05T10:04:00Z; many 20 >"$FAKE/jobs_${i}1_logs"; done; wjob 2 1 21 success 2026-01-05T13:04:00Z
wrun 3 1 success 2026-01-05T11:00:00Z >"$ROOT/other"; { wrun 1 1 failure 2026-01-05T10:00:00Z; cat "$ROOT/other"; } | runs_are; wjob 3 1 22 success 2026-01-05T11:04:00Z
try "a bad day on pull requests hands on 100 at most, after main's" 0 "left out: 20 more failures on pull requests" red; is "main's first" "$(sed -n 's/^red=//p' "$GITHUB_OUTPUT" | jq -c '[length, .[0].ref]')" '[101,"run 1 on main"]'
main_red; for i in $(seq 100 199); do wrun $i 6 success 2026-01-05T09:00:00Z; for n in 1 2 3 4 5; do wrun $i $n success 2026-01-05T09:00:00Z >"$FAKE/runs_${i}_attempts_$n"; done; done | prs_are
try "the asks have an end too, and main's is kept" 0 "too many to ask GitHub about" red; is "at 500" "$(grep -c "attempts/[0-9]$\|event=pull" "$FAKE/calls")" 500; is "with main's handed on" "$(sed -n 's/^red=//p' "$GITHUB_OUTPUT" | jq length)" 1
opened() { grep -c "runs/[0-9]*/attempts/[0-9]*/jobs" "$FAKE/calls"; }
pr_red; wrun 1 1 failure 2026-01-05T10:00:00Z | prs_are; try "a failure with no green run" 0 "0 failures on main" red; is "is never opened" "$(opened)" 0
pr_red; { wrun 1 1 cancelled 2026-01-05T10:00:00Z; wrun 2 1 success 2026-01-05T11:00:00Z; } | prs_are; try "nor a run that somebody stopped" 0 "0 failures on main" red; is "though main's are" "$(opened)" 0
pr_red; hunt success success success 2026-01-05T12:00:00Z; try "nor one an earlier hunt told" 0 "0 failures on main" red; is "so a week of them costs nothing" "$(opened)" 0
pr_red; wjob 2 1 21 success 2026-01-05T21:00:00Z; wrun 2 1 success 2026-01-05T11:00:00Z | jq -c '.updated_at="2026-01-05T21:00:00Z"' >"$ROOT/other"; { wrun 1 1 failure 2026-01-05T10:00:00Z; cat "$ROOT/other"; } | prs_are; rm "$FAKE/jobs_11_logs"
try "a green run still going at this hunt is the next one's, without a word" 0 "0 failures on main" red; grep -q "left out:\|waiting:" <<<"$out"; is "and no log is read" "$?" 1
main_red; : >"$FAKE/prs.fails"; try "main's list is kept when the pull requests can't be read" 0 "1 failure on main" red; grep -Fq "left out: the pull requests' failed runs. GitHub didn't answer" <<<"$out"; is "and that is said" "$?" 0
is "and handed on" "$(sed -n 's/^red=//p' "$GITHUB_OUTPUT" | jq length)" 1
main_red; RED_MINUTES=0 try "or can't be read in time" 0 "Reading them took too long" red; is "main's is handed on then too" "$(sed -n 's/^red=//p' "$GITHUB_OUTPUT" | jq length)" 1
pr_red; try "a week and a day are asked for" 0 "1 failure on main" red; is "one day at a time" "$(grep -c 'event=pull_request' "$FAKE/calls")" 8
pr_red; { for i in $(seq 100 199); do echo "{\"id\":$i}"; done | jq -c '{id,run_attempt:1,conclusion:"success",run_started_at:"2026-01-05T09:00:00Z",created_at:"2026-01-05T09:00:00Z",updated_at:"2026-01-05T09:00:00Z",workflow_id:5,sha:"z",head_repository:{full_name:"o/r"}}'; wrun 1 1 failure 2026-01-05T10:00:00Z; wrun 2 1 success 2026-01-05T11:00:00Z; } | prs_are
try "a day with more than a page of runs is read to its end" 0 "1 failure on main" red
pr_red; { wrun 1 1 failure 2026-01-03T10:00:00Z; wrun 2 1 success 2026-01-05T11:00:00Z; } | prs_are; try "a failure finds a later day's green run" 0 "run 1 on a pull request, and passed later" red
over() { # a failed run that outlasts the green run of its commit, and a hunt in between at <when>
    pr_red; hunt success success success "$1"; wjob 1 1 11 failure 2026-01-05T12:30:00Z
    { wrun 1 1 failure 2026-01-05T10:00:00Z | jq -c '.updated_at="2026-01-05T12:30:00Z"'; wrun 2 1 success 2026-01-05T10:05:00Z; } | prs_are; }
over 2026-01-05T12:00:00Z; try "a failed run that ended after the hunt before is this one's" 0 "1 failure on main" red
over 2026-01-05T12:40:00Z; jq -c '.workflow_runs[].updated_at="2026-01-05T13:00:00Z"' "$FAKE/prs" >"$ROOT/other"; cp "$ROOT/other" "$FAKE/prs"; try "and one that ended before it isn't told twice" 0 "0 failures on main" red
main_and_two() { # main's failure, one on a pull request, and a second one there whose answer is broken
    main_red; { wrun 3 1 failure 2026-01-05T10:00:00Z; wrun 4 1 success 2026-01-05T11:00:00Z; wrun 5 1 failure 2026-01-05T12:00:00Z; wrun 6 1 success 2026-01-05T13:00:00Z; } | prs_are
    for i in 3 5; do wjob $i 1 ${i}1 failure 2026-01-05T12:04:00Z; wjob $((i + 1)) 1 $((i + 1))1 success 2026-01-05T13:04:00Z; wlog ${i}1 failed 'e2e/gate/old.e2e.ts:3:1 › opens it'; done; }
main_and_two; try "main's and two pull requests' together" 0 "3 failures on main" red
main_and_two; echo 502 >"$FAKE/jobs_51_logs.fails"; try "an error halfway keeps main's alone" 0 "1 failure on main" red; is "and hands on only that" "$(sed -n 's/^red=//p' "$GITHUB_OUTPUT" | jq -c 'map(.ref)')" '["run 1 on main"]'
main_and_two; echo '{"jobs":[' >"$FAKE/runs_5_attempts_1_jobs"; try "so does an answer that was cut off" 0 "1 failure on main" red
main_red; RED_MINUTES=7m try "and a time that is no number" 0 "1 failure on main" red
pr_red; jq -c '.total_count=1200' "$FAKE/prs" >"$ROOT/other"; cp "$ROOT/other" "$FAKE/prs"; try "a day with more runs than GitHub lists says so" 0 "left out: 200 of the pull request runs" red
main_red; rm "$FAKE/runs"; try "GitHub not answering is never an ok" 2 "actions: read" red
PATH=$OLDPATH; unset GITHUB_REPOSITORY GITHUB_RUN_ID GITHUB_OUTPUT FAKE

# The list, as pr-ledgers.py reads it.
start; today=$(date -u +%F); L=docs/atelier-findings.md
export SHAKY='[{"file":"a/x.e2e.ts","title":"opens | shuts"},{"file":"a/y.e2e.ts","title":"left be"}]'
try "with no findings file, one is made" 0 "" note 7
grep -Fxq -- "- a/x.e2e.ts opens / shuts | $today nightly run 7" "$R/$L"; is "with a line the list can split" "$?" 0
try "the same night twice" 0 "" note 7; is "adds nothing" "$(grep -c "nightly run" "$R/$L")" 2
put $L "# Findings

## Known failures

- a/x.e2e.ts opens / shuts | 2026-01-02 #4
- a/y.e2e.ts left be | 2026-01-02 #4 | left: \"leave it\"

## Reversals"
try "a test on the list gets a second date" 0 "" note 8
is "the owner's line is left alone, and nothing else moved" "$(cat "$R/$L")" "# Findings

## Known failures

- a/x.e2e.ts opens / shuts | 2026-01-02 #4 | $today nightly run 8
- a/y.e2e.ts left be | 2026-01-02 #4 | left: \"leave it\"

## Reversals"
is "pr-ledgers.py now wants it fixed first" "$(python3 -I -B "$G/pr-ledgers.py" --twice "$R/$L" | cut -d' ' -f2)" a/x.e2e.ts
export RED='[{"file":"a/x.e2e.ts","title":"opens | shuts","when":"2026-01-05","ref":"run 1 on main"},{"file":"a/x.e2e.ts","title":"opens | shuts","when":"2026-01-05","ref":"run 2 on main"},{"file":"a/z.e2e.ts","title":"new","when":"2026-01-05","ref":"run 3 on main"}]'
SHAKY='' try "what failed on main is written with the day it failed" 0 "" note 9
is "once a day, and beside the night's" "$(grep -c '' <(grep -Fx -e "- a/x.e2e.ts opens / shuts | 2026-01-02 #4 | $today nightly run 8 | 2026-01-05 run 1 on main" -e "- a/z.e2e.ts new | 2026-01-05 run 3 on main" "$R/$L"))" 2
unset RED
SHAKY='' try "nothing to write is refused" 2 "Accepts:" note 9
rm -f "$R/$L"
echo "new-tests: $pass passed, $fail failed"; [ "$fail" -eq 0 ]
