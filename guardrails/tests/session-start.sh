#!/bin/bash
# Tests for session-start.sh and kit-check.sh (U115). Prints PASS/FAIL lines for run.sh.
# Each case builds a bare "origin" that holds the real installer and guardrails, a checkout of it, and
# a project, all in a mktemp dir with HOME inside it. No network, nothing real touched.

G="$(cd "$(dirname "$0")/.." && pwd)"
R="$(cd "$G/.." && pwd)"
ROOT=$(mktemp -d); ROOT=$(cd "$ROOT" && pwd -P)
trap 'rm -rf "$ROOT"' EXIT
export HOME="$ROOT/home" ATELIER_HOME="$ROOT/home/.claude/atelier"
unset ATELIER_BUILDS_DIR
pass=0; fail=0
expect() { if [ "$2" -eq 0 ]; then echo "PASS session-start/$1"; pass=$((pass + 1)); else echo "FAIL session-start/$1: $out"; fail=$((fail + 1)); fi; }
g() { git -c user.name=t -c user.email=t@t -c init.defaultBranch=main "$@"; }
# has <text>...: every text is in what the user is shown, and nothing meant for Claude is.
has() { local t; for t in "$@"; do grep -qF -- "$t" <<<"$user" || return 1; done; ! grep -q 'For Claude' <<<"$user"; }
head_of() { git -C "$1" rev-parse HEAD; }

mkdir -p "$HOME/.claude" "$ROOT/seed/templates" "$ROOT/seed/guardrails"
cp "$G"/*.sh "$G"/*.py "$ROOT/seed/guardrails/"; cp -R "$R/templates/ci" "$ROOT/seed/templates/ci"
g init -q "$ROOT/seed"; g -C "$ROOT/seed" add -A; g -C "$ROOT/seed" commit -qm one
g clone -q --bare "$ROOT/seed" "$ROOT/origin.git"
CO="$ROOT/Atelier"; g clone -q "$ROOT/origin.git" "$CO"; ln -s "$CO" "$HOME/.claude/atelier"
UP="$ROOT/up"; g clone -q "$ROOT/origin.git" "$UP"
# merge_upstream <file>: a merge on GitHub that adds a line to that file.
merge_upstream() { mkdir -p "$(dirname "$UP/$1")"; echo "# more" >>"$UP/$1"; g -C "$UP" add -A; g -C "$UP" commit -qm "up $1"; g -C "$UP" push -q origin main; }

# A project with the tests-only kit, and its own origin.
P="$ROOT/shop"; mkdir -p "$P"
echo '{"name":"shop","devDependencies":{"@playwright/test":"1.0.0"}}' >"$P/package.json"; echo '{}' >"$P/package-lock.json"
python3 -I -B "$R/templates/ci/install.py" "$P" --tests-only >/dev/null
g init -q "$P"; g -C "$P" add -A; g -C "$P" commit -qm one
g clone -q --bare "$P" "$ROOT/shop.git"; g -C "$P" remote add origin "$ROOT/shop.git"; g -C "$P" fetch -q origin

# start <cwd>: a session starts there, with the hook as installed.
start() {
    out=$(jq -n --arg c "$1" '{hook_event_name: "SessionStart", source: "startup", session_id: "s1", cwd: $c}' | bash "$CO/guardrails/session-start.sh" 2>&1); code=$?
    user=$(jq -r '.systemMessage // empty' <<<"$out" 2>/dev/null); told=$(jq -r '.hookSpecificOutput.additionalContext // empty' <<<"$out" 2>/dev/null)
}

start "$P"
expect "all level: silent" "$([ $code -eq 0 ] && [ -z "$out" ]; echo $?)"

merge_upstream notes.md; before=$(head_of "$CO")
start "$P"
expect "behind, no build open: pulled, and says from and to" "$(has "Atelier updated from $(git -C "$CO" rev-parse --short "$before") to $(git -C "$CO" rev-parse --short HEAD)" && [ "$(head_of "$CO")" = "$(head_of "$UP")" ]; echo $?)"
expect "after a pull, Claude is told the file on disk is right" "$(grep -q 'the file is right' <<<"$told"; echo $?)"

# A build open in another project, listed the way session-open.sh lists it.
B="$ROOT/other"; mkdir -p "$B/.atelier" "$HOME/.claude/atelier-builds"
echo '{"spec":"S.md","branch":"build/roll","sessionId":"s9"}' >"$B/.atelier/session.json"; echo "$B" >"$HOME/.claude/atelier-builds/s9"
merge_upstream notes.md; before=$(head_of "$CO")
start "$P"
expect "a build open in another project: not pulled, and the build is named" "$([ "$(head_of "$CO")" = "$before" ] && has "wasn't pulled" "$B (branch build/roll)" "/wrap"; echo $?)"
mv "$B/.atelier/session.json" "$B/.atelier/session.closed.json"
start "$P"
expect "that build closed: the next session start pulls" "$([ "$(head_of "$CO")" = "$(head_of "$UP")" ] && has "Atelier updated"; echo $?)"

# A build open in this project that no list names, seen from a folder inside it.
mkdir -p "$P/.atelier" "$P/src"; echo '{"branch":"build/x","sessionId":"s1"}' >"$P/.atelier/session.json"
merge_upstream notes.md; before=$(head_of "$CO")
start "$P/src"
expect "a build open in this project: not pulled" "$([ "$(head_of "$CO")" = "$before" ] && has "wasn't pulled" "$P (branch build/x)"; echo $?)"
rm -r "$P/.atelier"; start "$P"

# Git refuses the pull: a change made by hand in the same file stays.
echo mine >>"$CO/notes.md"; merge_upstream notes.md; before=$(head_of "$CO")
start "$P"
expect "a hand change in the way: says so, and the change stays" "$([ $code -eq 0 ] && has "couldn't update itself" && [ "$(tail -n 1 "$CO/notes.md")" = mine ] && [ "$(head_of "$CO")" = "$before" ]; echo $?)"
g -C "$CO" checkout -q -- notes.md; start "$P"

g -C "$CO" checkout -q -b try; merge_upstream notes.md; before=$(head_of "$CO")
start "$P"
expect "Atelier on another branch: left alone, and says so" "$([ "$(head_of "$CO")" = "$before" ] && has "is on try, not main"; echo $?)"
g -C "$CO" checkout -q main; start "$P"

mv "$ROOT/origin.git" "$ROOT/gone.git"; before=$(head_of "$CO")
start "$P"
expect "GitHub out of reach: the session starts, and it says it couldn't look" "$([ $code -eq 0 ] && has "couldn't reach GitHub"; echo $?)"
mv "$ROOT/gone.git" "$ROOT/origin.git"

# Setup: named at every start until it has run.
head_of "$CO" >"$HOME/.claude/atelier-setup"; merge_upstream guardrails/permissions-ask.json
start "$P"; first=$user; start "$P"
expect "a change setup.sh installs: named now and at the next start" "$(grep -qF "bash $CO/setup.sh" <<<"$first" && has "bash $CO/setup.sh"; echo $?)"
head_of "$CO" >"$HOME/.claude/atelier-setup"; start "$P"
expect "setup.sh has run: silent again" "$([ -z "$out" ]; echo $?)"

# The project's copied checks.
# release <tag>: tagged on GitHub only, the way a release reaches this machine.
release() { g -C "$UP" tag "$1"; g -C "$UP" push -q origin "$1"; }
merge_upstream guardrails/pr-steps.sh; start "$P"
expect "no release to compare with: silent about the project" "$(has "Atelier updated" && ! grep -q kit-check <<<"$out"; echo $?)"
g -C "$UP" tag v1.0.0 HEAD~1; g -C "$UP" push -q origin v1.0.0; start "$P"
expect "a merge after the release: the project isn't old yet" "$([ -z "$out" ]; echo $?)"

g clone -q "$ROOT/shop.git" "$ROOT/between"; python3 -I -B "$CO/templates/ci/install.py" "$ROOT/between" --tests-only >/dev/null
merge_upstream guardrails/pr-steps.sh; start "$ROOT/between"
expect "refreshed between two releases, and Atelier moved on: not old" "$(has "Atelier updated" && ! grep -q kit-check <<<"$out"; echo $?)"

release v1.1.0; start "$P"
expect "a new release: the project's old checks named, how to refresh only for Claude" "$(has "checks in shop are older than the last release, v1.1.0" "1 file (pr-steps.sh)" && grep -q 'install.py --tests-only' <<<"$told" && grep -q "only on the user's yes" <<<"$told"; echo $?)"
expect "the project itself is untouched" "$([ -z "$(git -C "$P" status --porcelain)" ]; echo $?)"
# A cloud session starts in the folder that holds its repos.
W="$ROOT/work"; mkdir -p "$W/notes/.github/atelier"; g clone -q "$ROOT/shop.git" "$W/shop"; g clone -q "$ROOT/shop.git" "$W/till"; start "$W"
expect "started in the folder that holds the projects: each old one named" "$([ $code -eq 0 ] && has "checks in shop are older" "checks in till are older" && [ "$(grep -c kit-check <<<"$user")" -eq 2 ]; echo $?)"
mkdir "$W/till/.atelier"; echo '{"sessionId":"s1"}' >"$W/till/.atelier/session.json"; start "$W"
expect "one of them has a build open: only the other is named" "$(has "checks in shop are older" && ! grep -q "checks in till" <<<"$out"; echo $?)"
mkdir "$P/.atelier"; echo '{"sessionId":"s1"}' >"$P/.atelier/session.json"; start "$P"
expect "with a build open in the project: the refresh isn't offered" "$([ -z "$out" ]; echo $?)"
rm -r "$P/.atelier"

# The same project, refreshed on its main by someone else: this copy is only behind.
g clone -q "$ROOT/shop.git" "$ROOT/shop2"; python3 -I -B "$CO/templates/ci/install.py" "$ROOT/shop2" --tests-only >/dev/null
g -C "$ROOT/shop2" commit -qam refresh; g -C "$ROOT/shop2" push -q origin main
start "$P"
expect "its main has the refresh already: silent" "$([ -z "$out" ]; echo $?)"

# A workflow of its own changes which ones are watched, and that is not age.
g -C "$P" pull -q origin main; printf 'name: Mine\non: push\n' >"$P/.github/workflows/mine.yml"; start "$P"
expect "a workflow the project added is not an old check" "$([ -z "$out" ]; echo $?)"

mkdir "$ROOT/plain"; start "$ROOT/plain"
expect "a folder with no kit: silent" "$([ $code -eq 0 ] && [ -z "$out" ]; echo $?)"

echo "session-start: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
