#!/bin/bash
# Tests for live-check.sh. Prints PASS/FAIL lines for run.sh.
# Each case builds a bare "origin" and a checkout in mktemp dirs, and points ATELIER_HOME at a
# symlink to the checkout, the way ~/.claude/atelier is installed. No network, nothing real touched.

G="$(cd "$(dirname "$0")/.." && pwd)"
LC="$G/live-check.sh"
ROOT=$(mktemp -d); ROOT=$(cd "$ROOT" && pwd -P)
trap 'rm -rf "$ROOT"' EXIT
pass=0; fail=0
ok() { echo "PASS live-check/$1"; pass=$((pass + 1)); }
no() { echo "FAIL live-check/$1: $2"; fail=$((fail + 1)); }
expect() { if [ "$2" -eq 0 ]; then ok "$1"; else no "$1" "${3:-condition false}"; fi; }

g() { git -c user.name=t -c user.email=t@t -c init.defaultBranch=main "$@"; }

# setup <name>: origin.git with one commit on main, a checkout of it, and a link to the checkout.
# Sets ORIGIN, CO (checkout) and LINK.
setup() {
    local d="$ROOT/$1" seed
    mkdir -p "$d"
    seed="$d/seed"; g init -q "$seed"; echo one >"$seed/f"; g -C "$seed" add f; g -C "$seed" commit -qm one
    g clone -q --bare "$seed" "$d/origin.git"
    ORIGIN="$d/origin.git"; CO="$d/checkout"; LINK="$d/atelier-link"
    g clone -q "$ORIGIN" "$CO"
    ln -s "$CO" "$LINK"
}
# push_upstream <n>: n new commits on origin's main, made from another clone.
push_upstream() {
    local other="$ROOT/other.$RANDOM" i
    g clone -q "$ORIGIN" "$other"
    for i in $(seq "$1"); do echo "$i" >>"$other/f"; g -C "$other" commit -qam "up $i"; done
    g -C "$other" push -q origin main
}
# lc [args]: run live-check from an unrelated folder, with ATELIER_HOME on the link.
lc() { (cd "$ROOT" && ATELIER_HOME="$LINK" bash "$LC" "$@") >"$ROOT/out" 2>&1; code=$?; out=$(cat "$ROOT/out"); }

# 1. --where resolves the link to the checkout, not the caller's folder or the script's own repo
setup where
lc --where
expect "where: follows the link to the installed checkout" "$([ "$code" -eq 0 ] && [ "$out" = "$CO" ]; echo $?)" "exit $code: $out"
expect "where: not the folder it was called from" "$([ "$out" != "$ROOT" ]; echo $?)" "$out"
expect "where: not the repo the script sits in" "$([ "$out" != "$(cd "$G/.." && pwd -P)" ]; echo $?)" "$out"
expect "where: default is ~/.claude/atelier" "$(grep -Fq 'home=${ATELIER_HOME:-$HOME/.claude/atelier}' "$LC"; echo $?)"

# 2. level: silent, exit 0
setup level
lc
expect "level: exit 0 and no output" "$([ "$code" -eq 0 ] && [ -z "$out" ]; echo $?)" "exit $code: $out"

# 3. behind: stop, exit 1, says how far and how to pull
setup behind
push_upstream 2
lc
expect "behind: exit 1" "$([ "$code" -eq 1 ]; echo $?)" "exit $code: $out"
expect "behind: says 2 commits behind and names the checkout" "$(grep -Fq "Atelier is 2 commits behind origin/main ($CO is at" <<<"$out"; echo $?)" "$out"
expect "behind: says to pull before building" "$(grep -Fq "Pull it before building: git -C $CO pull --ff-only origin main" <<<"$out"; echo $?)" "$out"
setup behind1
push_upstream 1
lc
expect "behind: one commit is singular" "$(grep -Fq "Atelier is 1 commit behind origin/main" <<<"$out"; echo $?)" "$out"

# 4. ahead: warn, exit 0
setup ahead
echo local >>"$CO/f"; g -C "$CO" commit -qam local
lc
expect "ahead: exit 0 with one warning" "$([ "$code" -eq 0 ] && grep -Fq "is 1 commit ahead of origin/main" <<<"$out" && grep -Fq "Carrying on." <<<"$out"; echo $?)" "exit $code: $out"

# 5. behind and ahead at once: behind wins, stop
setup diverged
push_upstream 1
echo local >>"$CO/f"; g -C "$CO" commit -qam local
lc
expect "diverged: behind wins, exit 1" "$([ "$code" -eq 1 ] && grep -Fq "1 commit behind" <<<"$out"; echo $?)" "exit $code: $out"

# 6. origin unreachable: warn and carry on, even when an old fetch says behind
setup offline
push_upstream 1
g -C "$CO" fetch -q origin
g -C "$CO" remote set-url origin "$ROOT/offline/nowhere.git"
lc
expect "offline: exit 0" "$([ "$code" -eq 0 ]; echo $?)" "exit $code: $out"
expect "offline: says it couldn't reach GitHub and carries on" "$(grep -Fq "couldn't reach GitHub, so the Atelier checkout at $CO wasn't compared with origin/main. Carrying on." <<<"$out"; echo $?)" "$out"
expect "offline: a stale origin/main is never used to stop" "$(! grep -Fq "behind" <<<"$out"; echo $?)" "$out"

# 7. not on main: warn and carry on
setup branch
g -C "$CO" switch -q -c feature
lc
expect "branch: exit 0, says it is on feature, not main" "$([ "$code" -eq 0 ] && grep -Fq "is on feature, not main" <<<"$out"; echo $?)" "exit $code: $out"

# 8. no checkout at all: stop
setup gone
rm "$LINK"
lc
expect "missing: exit 1 and says to run setup.sh" "$([ "$code" -eq 1 ] && grep -Fq "no Atelier checkout at $LINK" <<<"$out" && grep -Fq "setup.sh" <<<"$out"; echo $?)" "exit $code: $out"

# 9. a folder that isn't a git checkout: warn and carry on
setup plain
rm "$LINK"; mkdir -p "$ROOT/plain/notgit"; ln -s "$ROOT/plain/notgit" "$LINK"
lc
expect "not git: exit 0 and says so" "$([ "$code" -eq 0 ] && grep -Fq "is not a git checkout" <<<"$out"; echo $?)" "exit $code: $out"

# 10. --ref: the ref every command prints once at its start (motion-lab finding 2).
setup refmain
head=$(g -C "$CO" rev-parse --short HEAD)
lc --ref
expect "ref: main level with origin prints one line, branch and short hash, no warning" "$([ "$code" -eq 0 ] && [ "$out" = "Atelier: main @ $head" ]; echo $?)" "exit $code: $out"
g -C "$CO" remote set-url origin "$ROOT/refmain/nowhere.git"
g -C "$CO" tag v9.9.9; g -C "$CO" switch -q --detach v9.9.9
lc --ref
expect "ref: a detached tag names the tag, no warning" "$([ "$code" -eq 0 ] && [ "$out" = "Atelier: v9.9.9 @ $head" ]; echo $?)" "exit $code: $out"
g -C "$CO" switch -q -c feat/x
lc --ref
expect "ref: a branch at a tag still counts as a tag" "$([ "$code" -eq 0 ] && [ "$out" = "Atelier: feat/x @ $head" ]; echo $?)" "exit $code: $out"
echo more >>"$CO/f"; g -C "$CO" commit -qam more
head=$(g -C "$CO" rev-parse --short HEAD)
lc --ref
expect "ref: a feature branch prints the ref, then warns" "$([ "$code" -eq 0 ] && [ "$(sed -n 1p <<<"$out")" = "Atelier: feat/x @ $head" ] \
    && grep -Fq "Atelier warning: $CO is on feat/x, not main or a tag" <<<"$out" && grep -Fq "develop in a worktree" <<<"$out"; echo $?)" "exit $code: $out"
g -C "$CO" switch -q --detach HEAD
lc --ref
expect "ref: a detached HEAD with no tag warns" "$([ "$code" -eq 0 ] && [ "$(sed -n 1p <<<"$out")" = "Atelier: detached HEAD @ $head" ] \
    && grep -Fq "is on a detached HEAD, not main or a tag" <<<"$out"; echo $?)" "exit $code: $out"
setup refplain
rm "$LINK"; mkdir -p "$ROOT/refplain/notgit"; ln -s "$ROOT/refplain/notgit" "$LINK"
lc --ref
expect "ref: not a git checkout says so and warns, exit 0" "$([ "$code" -eq 0 ] && grep -Fq "(not a git checkout)" <<<"$out" && grep -Fq "Atelier warning:" <<<"$out"; echo $?)" "exit $code: $out"

# 11. --ref on main says how it stands against origin/main (motion-lab finding 4): on main is not
# the same as having the merged fix.
setup refbehind
head=$(g -C "$CO" rev-parse --short HEAD)
push_upstream 2
lc --ref
expect "ref: behind names the count and the pull, exit 0" "$([ "$code" -eq 0 ] && [ "$out" = "Atelier: main @ $head, 2 commits behind origin/main: run git -C $CO pull" ]; echo $?)" "exit $code: $out"
setup refahead
echo local >>"$CO/f"; g -C "$CO" commit -qam local
head=$(g -C "$CO" rev-parse --short HEAD)
lc --ref
expect "ref: ahead says its rules aren't merged" "$([ "$code" -eq 0 ] && [ "$out" = "Atelier: main @ $head, 1 commit ahead of origin/main, so it runs rules that aren't merged" ]; echo $?)" "exit $code: $out"
setup refdiverged
push_upstream 1
echo local >>"$CO/f"; g -C "$CO" commit -qam local
lc --ref
expect "ref: diverged gives both counts" "$([ "$code" -eq 0 ] && grep -Fq ", 1 commit behind and 1 commit ahead of origin/main" <<<"$out"; echo $?)" "exit $code: $out"
setup refoffline
push_upstream 1
g -C "$CO" fetch -q origin
g -C "$CO" remote set-url origin "$ROOT/refoffline/nowhere.git"
lc --ref
expect "ref: offline says it couldn't check, never uses a stale origin/main" "$([ "$code" -eq 0 ] && grep -Fq "not checked against origin/main (couldn't reach it)" <<<"$out" && ! grep -Fq behind <<<"$out"; echo $?)" "exit $code: $out"
setup refhang
g -C "$CO" remote set-url origin "ssh://example.invalid/atelier.git"
start=$SECONDS
(cd "$ROOT" && ATELIER_HOME="$LINK" ATELIER_FETCH_TIMEOUT=1 GIT_SSH_COMMAND="sleep 5" bash "$LC" --ref) >"$ROOT/out" 2>&1; code=$?; out=$(cat "$ROOT/out")
took=$((SECONDS - start))
expect "ref: a hanging remote is given up on at the cap and reported as not checked" "$([ "$code" -eq 0 ] && [ "$took" -le 3 ] && grep -Fq "couldn't reach it" <<<"$out"; echo $?)" "exit $code, ${took}s: $out"

echo "live-check: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
