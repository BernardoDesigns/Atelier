#!/bin/bash
# merge-order.sh warns before a small PR sends a long build round again (U117), and findings-file.sh
# names the file a branch writes its findings in (U116). A stand-in gh serves PRs and checks.
# Run: bash guardrails/tests/merge-order.sh
G="$(cd "$(dirname "$0")/.." && pwd)"
d=$(mktemp -d); trap 'rm -rf "$d"' EXIT
mkdir "$d/bin" "$d/f"
cat >"$d/bin/gh" <<'S'
#!/bin/bash
[ "$1" = api ] || exit 1
case "$2" in
    */pulls\?state=open*'&page=1') cat "$FAKE/list.json" 2>/dev/null ;;
    */pulls/*/files\?*'&page=1') n=${2#*pulls/}; jq -R '{filename: .}' "$FAKE/${n%%/*}.files" 2>/dev/null | jq -s . ;;
    */check-runs\?*) s=${2#*commits/}; cat "$FAKE/${s%%/*}.checks" 2>/dev/null ;;
    */rules/branches/*) cat "$FAKE/rules.json" 2>/dev/null ;;
    */pulls/*) jq --argjson n "${2##*/}" '.[] | select(.number == $n)' "$FAKE/list.json" 2>/dev/null ;;
    *) exit 1 ;;
esac
S
chmod +x "$d/bin/gh"
export PATH="$d/bin:$PATH" FAKE="$d/f" GITHUB_REPOSITORY=o/r
pass=0; fail=0
ok() { if eval "$2"; then pass=$((pass + 1)); echo "PASS merge-order: $1"; else fail=$((fail + 1)); echo "FAIL merge-order: $1: exit $code: $out"; fi; }
go() { out=$(bash "$G/merge-order.sh" "$@" 2>&1); code=$?; }
has() { grep -Fq -- "$1" <<<"$out"; }
pr() { # <number> <changed lines> [<days since touched>] [<base>]
    jq -nc --argjson n "$1" --argjson a "$2" --argjson d "${3:-0}" --arg b "${4:-main}" '{number: $n, title: "PR \($n)", additions: $a, deletions: 0,
        base: {ref: $b}, head: {sha: "sha\($n)"}, updated_at: (now - $d * 86400 - 60 | todateiso8601)}'
}
prs() { printf '%s\n' "$@" | jq -s . >"$FAKE/list.json"; }
check() { # <id> <name> <conclusion, or running> [<minutes it took>]
    jq -nc --argjson i "$1" --arg n "$2" --arg c "$3" --argjson m "${4:-1}" '{id: $i, name: $n, app: {slug: "a"}, started_at: "2026-12-28T17:00:00Z",
        status: (if $c == "running" then "in_progress" else "completed" end), conclusion: (if $c == "running" then null else $c end),
        completed_at: (if $c == "running" then null else ("2026-12-28T17:00:00Z" | fromdateiso8601 + $m * 60 | todateiso8601) end)}'
}
checks() { local n=$1; shift; printf '%s\n' "$@" | jq -s '{check_runs: .}' >"$FAKE/sha$n.checks"; }
files() { local n=$1; shift; printf '%s\n' "$@" >"$FAKE/$n.files"; }

# The day this was built for: 317 is long, 320 is small, and both add a line to one list.
prs "$(pr 317 900)" "$(pr 320 12)"; files 317 app/a.ts docs/atelier-findings.md; files 320 app/b.ts docs/atelier-findings.md
checks 317 "$(check 1 unit success 3)" "$(check 2 e2e running)"
go 320
ok "a shared file and checks still running is a warning, and never an error" '[ $code -eq 0 ] && has "WARNING, #317 (PR 317) is in its final checks. Both change docs/atelier-findings.md"'
checks 317 "$(check 1 unit success 3)" "$(check 2 e2e success 12)"; go 320
ok "passed and waiting is one too, with how long it all took" 'has "WARNING, #317" && has "waits to merge" && has "about 12 minutes"'
go 317
ok "the long one goes ahead of the small one" '[ $code -eq 0 ] && has "ok, no bigger pull request" && ! has WARNING'
files 317 app/a.ts docs/atelier-findings/feat-long.md; files 320 app/b.ts docs/atelier-findings/feat-small.md; go 320
ok "with a file each there is nothing to warn about, and it says so" '! has WARNING && has "shares no file with #320"'
echo '[{"type":"required_status_checks","parameters":{"strict_required_status_checks_policy":true}}]' >"$FAKE/rules.json"; go 320
ok "unless the branch only takes a PR that is up to date" 'has "WARNING, #317" && has "main only takes a pull request that is up to date"'
echo '[{"type":"required_status_checks","parameters":{"strict_required_status_checks_policy":false}}]' >"$FAKE/rules.json"; go 320
ok "a rule that doesn't ask for that changes nothing" '! has WARNING'
files 317 app/b.ts; checks 317 "$(check 1 unit failure)" "$(check 2 e2e running)"; go 320
ok "a red build is still being worked on" '! has WARNING && has "ok, no bigger"'
checks 317 "$(check 1 unit cancelled)" "$(check 3 unit success)"; go 320
ok "a check a newer run replaced doesn't count" 'has "WARNING, #317"'
prs "$(pr 317 900 3)" "$(pr 320 12)"; go 320
ok "nobody touched it for three days: not counted" '! has WARNING'
prs "$(pr 317 900 0 other)" "$(pr 320 12)"; go 320
ok "a PR into another branch isn't counted" '! has WARNING'
prs "$(pr 317 900)" "$(pr 320 12)"; rm "$FAKE/317.files"; go 320
ok "a PR it couldn't read is named" '[ $code -eq 0 ] && has "not checked" && has "#317"'
rm "$FAKE/list.json"; go 320
ok "no answer from GitHub is said, not passed over" '[ $code -eq 0 ] && has "merge-order: not checked"'
go main
ok "a branch name is refused, with what it accepts" '[ $code -eq 2 ] && has "Accepts: "'

# findings-file.sh
r="$d/repo"; git init -q -b main "$r"; git -C "$r" -c user.name=t -c user.email=t@t commit -q --allow-empty -m x
ff() { out=$(cd "$r" && bash "$G/findings-file.sh" 2>"$d/err"); code=$?; }
ff; ok "findings: main has no file of its own" '[ $code -eq 2 ] && grep -q "^Accepts: " "$d/err"'
git -C "$r" checkout -q -b claude/a_thread-x1; ff
ok "findings: the branch names the file" '[ $code -eq 0 ] && [ "$out" = docs/atelier-findings/claude-a_thread-x1.md ] && [ ! -s "$d/err" ]'
mkdir -p "$r/.github/atelier"; echo 'FINDINGS = "docs/atelier-findings.md"' >"$r/.github/atelier/pr-ledgers.py"; ff
ok "findings: an older copy of the check keeps the shared file, and it says why" '[ $code -eq 0 ] && [ "$out" = docs/atelier-findings.md ] && grep -q "only knows" "$d/err"'
cp "$G/pr-ledgers.py" "$r/.github/atelier/"; ff
ok "findings: a refreshed one doesn't" '[ "$out" = docs/atelier-findings/claude-a_thread-x1.md ]'
echo 'Add it to `docs/atelier-findings.md` in the same pull request.' >"$r/AGENTS.md"; ff
ok "findings: the project's own rule for the shared file is kept" '[ "$out" = docs/atelier-findings.md ]'

# Two branches at once, the point of it all: a line each in the shared file clashes, a file each doesn't.
c() { git -C "$r" add -A; git -C "$r" -c user.name=t -c user.email=t@t commit -qm x; }
both() { # <file on one> <file on two>
    local n=0 f
    git -C "$r" checkout -q -f base
    for f in "$@"; do
        n=$((n + 1)); git -C "$r" checkout -q -f -B "b$n" base; mkdir -p "$(dirname "$r/$f")"; echo "- line $n" >>"$r/$f"; c
    done
    git -C "$r" -c user.name=t -c user.email=t@t merge -q b1 >/dev/null 2>&1; code=$?
    git -C "$r" merge --abort 2>/dev/null; return $code
}
mkdir -p "$r/docs"; echo '# Atelier findings' >"$r/docs/atelier-findings.md"; c; git -C "$r" branch -f base
ok "findings: a line each in one file clashes, as it did on 317" '! both docs/atelier-findings.md docs/atelier-findings.md'
ok "findings: a file each merges" 'both docs/atelier-findings/b1.md docs/atelier-findings/b2.md'

echo "merge-order: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
