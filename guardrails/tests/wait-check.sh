#!/bin/bash
# Tests for wait-check.py (U87, U90): it warns about two kinds of wait and stays quiet on the rest.
# Prints PASS/FAIL lines for run.sh. Runs in a mktemp repo, no network.

G="$(cd "$(dirname "$0")/.." && pwd)"
R=$(mktemp -d); trap 'rm -rf "$R"' EXIT; cd "$R" || exit 1
pass=0; fail=0; PW="import { test, expect } from '@playwright/test';"
says() { # <name> <how many warnings> <file> <code>
    printf '%s\n' "$4" >"$3"; out=$(python3 -I -B "$G/wait-check.py" --files "$3" 2>&1); code=$?
    if [ "$code" -eq 0 ] && grep -q "^wait-check: $2 warning" <<<"$out"; then echo "PASS wait-check/$1"; pass=$((pass + 1))
    else echo "FAIL wait-check/$1: exit $code: $out"; fail=$((fail + 1)); fi
}
says "networkidle in a nested loop, as in Canon's network.spec.ts" 1 a.spec.ts "$PW
test('every story', async ({ page }) => {
  for (const id of ids) {
    for (const mode of MODES) { // both
      await page.goto(id); await page.waitForLoadState(\"networkidle\");
    }
  }
});"
grep -q '^::warning file=a.spec.ts,line=5::' <<<"$out"; [ $? -eq 0 ] && { echo "PASS wait-check/it names the line"; pass=$((pass + 1)); } || { echo "FAIL wait-check/line: $out"; fail=$((fail + 1)); }
says "a classic for loop" 1 a.spec.ts "$PW
test('x', async ({ page }) => { for (let i = 0; i < 9; i++) { await page.goto(u[i], { waitUntil: 'networkidle' }); } });"
says "forEach" 1 a.spec.ts "$PW
pages.forEach((p) => { test(p, async ({ page }) => { await page.waitForLoadState('networkidle'); }); });"
says "one networkidle outside a loop is left alone" 0 a.spec.ts "$PW
test('x', async ({ page }) => { for (const a of b) { c(a); } await page.waitForLoadState('networkidle'); });"
says "one in a comment is left alone" 0 a.spec.ts "$PW
test('x', async () => { for (const a of b) { /* page.waitForLoadState('networkidle') */ } });"
says "a loop that is only a word in a string" 0 a.spec.ts "$PW
test('for (each) {', async ({ page }) => { await page.waitForLoadState('networkidle'); });"
says "a unit test that really waits" 1 a.test.ts "import { it } from 'vitest'; it('x', async () => { await new Promise((r) => setTimeout(r, 40)); });"
says "a race against a real clock" 1 a.test.ts "it('x', () => Promise.race([p, new Promise((r) => setTimeout(() => r('late'), 20))]));"
says "a named delay" 1 a.test.ts "it('x', () => new Promise((r) => setTimeout(r, DELAY)));"
says "a sleep" 1 a.test.ts "it('x', async () => { await sleep(100); });"
says "a fake clock is left alone" 0 a.test.ts "beforeEach(() => vi.useFakeTimers()); it('x', () => new Promise((r) => setTimeout(r, 40)));"
says "a tick of no time is left alone" 0 a.test.ts "it('x', async () => { await new Promise((r) => setTimeout(r)); await new Promise((r) => setTimeout(r, 0)); });"
says "a timer nobody waits on is left alone" 0 a.test.ts "it('x', () => { setTimeout(() => c.error(new Error('x')), 1); });"

git init -q -b main; g() { git -c user.name=t -c user.email=t@example.com "$@"; }
rm -f ./*.ts; echo "it('x', async () => { await sleep(100); });" >old.test.ts; g add -A; g commit -qm base; git checkout -qb pr
echo "it('y', async () => { await sleep(100); });" >new.test.ts; echo "await sleep(5);" >app.ts; g add -A; g commit -qm pr
out=$(python3 -I -B "$G/wait-check.py" main); if grep -q 'new.test.ts:1 ' <<<"$out" && grep -q '1 warning in 1 test file' <<<"$out"; then echo "PASS wait-check/only the test files the PR changes"; pass=$((pass + 1)); else echo "FAIL wait-check/changed: $out"; fail=$((fail + 1)); fi
echo "wait-check: $pass passed, $fail failed"; [ "$fail" -eq 0 ]
