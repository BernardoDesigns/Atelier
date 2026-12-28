#!/bin/bash
# A gate that refuses says what it would accept (conventions.md C101), for the gates that are
# plain scripts. run.sh asks the same of the hooks, on their own fixtures, with the same lib.
#
# Each case below makes a gate refuse: a bad fixture where the gate has files of them, a small
# input written here where it does not. The refusal has to carry a line that starts "Accepts:".
# A gate not converted yet is on accepts.allow, so this passes today and the list shrinks.
# What this cannot see: a refusal no case here reaches. Add a case when you add a refusal.
#
# Run: bash guardrails/tests/accepts.sh   (prints PASS/FAIL lines; needs python3 and git)

unset CLAUDE_CODE_REMOTE   # a cloud container sets it, and the paperwork asks for one line more there (U109)
T="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$T/../.." && pwd)"
G="$ROOT/guardrails"
A="$ROOT/agents/tests"
S="$ROOT/skills/spec/tests"
# shellcheck source=accepts-lib.sh
. "$T/accepts-lib.sh"
tmp=$(mktemp -d) || exit 1
export ATELIER_BUILDS_DIR="$tmp/builds"   # never the real ~/.claude
trap 'rm -rf "$tmp" "$ACCEPTS_DIR"' EXIT

# The hooks run.sh records, and the script gates recorded here. An allowlist name outside both
# is a typo or a gate that is gone.
HOOK_GATES="outside-repo-guard net-host-guard conventions-injector fast-gate lane-guard dod-gate pr-gate"
SCRIPT_GATES="floor-check status-check fix-proof sketch-pair never-ran spec-status open-pr-check run-tests promise-check
sketch-check direction-check tend-note-check session-open session-close parse-kill-lines
parse-verdict spec_gate check_transcript pr-paperwork pr-steps pr-files host-check contract-check gap-test
test-proof new-tests cloud-browsers pr-ledgers pr-check wait-check check-times release-check published-content read-up-to findings-file merge-order"

# refuse <gate> <case> <command...>: the command has to exit non-zero; its words are recorded.
refuse() {
    local gate=$1 label=$2 out; shift 2
    out="$tmp/out.$RANDOM$RANDOM"
    if "$@" >"$out" 2>&1; then
        echo "FAIL accepts: $gate/$label was meant to be refused and was accepted"
        return
    fi
    accepts_note "$gate" "$label" "$out"
}

repo="$tmp/repo"
mkdir -p "$repo/.atelier" "$repo/empty-sketch" "$tmp/bare"
git -C "$repo" init -q
cd "$repo" || exit 1

printf '## Floor\n' >floor.md
refuse floor-check empty-floor bash "$G/floor-check.sh" floor.md
refuse floor-check no-file bash "$G/floor-check.sh" nosuch.md

for f in "$T"/fixtures/pr-paperwork/bad-*.md; do
    refuse pr-paperwork "$(basename "$f" .md)" bash "$G/pr-paperwork.sh" "$f"
done
refuse pr-paperwork no-file bash "$G/pr-paperwork.sh" nosuch.md
printf 'Lane: cms, logic\n' >steps.md
refuse pr-steps no-steps bash "$G/pr-steps.sh" steps.md
refuse pr-steps no-file bash "$G/pr-steps.sh" nosuch.md
refuse pr-files no-file bash "$G/pr-files.sh" nosuch.md
refuse pr-files no-base bash "$G/pr-files.sh" floor.md nowhere
(cd "$tmp" && git init -q files && cd files && c() { git add -A; git -c user.name=t -c user.email=t@example.com commit -qm x; } \
    && mkdir -p .claude auth && echo '{"protected":[]}' >.claude/lane-rules.json && c && echo x >auth/a && c \
    && refuse pr-files locked bash "$G/pr-files.sh" "$repo/floor.md")
(cd "$tmp" && git init -q pages && cd pages && c() { git add -A; git -c user.name=t -c user.email=t@example.com commit -qm x; } \
    && mkdir -p .github content && echo '{"published":["content/"]}' >.github/published-content.json && echo w >content/a && c && echo x >content/a && c \
    && refuse published-content a-page python3 -I -B "$G/published-content.py" - HEAD^)
refuse read-up-to no-file python3 -I -B "$G/read-up-to.py" nosuch.md
printf 'Steps run: Critic\n' >read.md
refuse read-up-to no-base python3 -I -B "$G/read-up-to.py" read.md nowhere
(cd "$tmp/pages" && refuse read-up-to no-line python3 -I -B "$G/read-up-to.py" ../read.md HEAD^)
refuse published-content no-file python3 -I -B "$G/published-content.py" nosuch.md
refuse published-content no-base python3 -I -B "$G/published-content.py" - nowhere
refuse wait-check no-base python3 -I -B "$G/wait-check.py"
refuse release-check a-branch python3 -I -B "$G/release-check.py" main
refuse open-pr-check no-number bash "$G/open-pr-check.sh" --pr
refuse check-times no-run python3 -I -B "$G/check-times.py" owner/repo
refuse pr-ledgers no-file python3 -I -B "$G/pr-ledgers.py" nosuch.md HEAD
refuse pr-check no-file bash "$G/pr-check.sh" nosuch.md
refuse new-tests no-base python3 -I -B "$G/new-tests.py"
refuse new-tests unknown-base python3 -I -B "$G/new-tests.py" nowhere
refuse cloud-browsers no-playwright bash "$G/cloud-browsers.sh"
refuse sketch-check components python3 -I -B "$G/sketch-check.py" --components empty-sketch

printf '# Atelier status\n\n## Next\n- ship abc1234 next\n' >status.md
refuse status-check hash bash "$G/status-check.sh" status.md
refuse status-check no-file bash "$G/status-check.sh" nosuch.md

refuse fix-proof no-such-fix bash "$G/fix-proof.sh" check no-such-fix
(cd "$tmp/bare" && refuse fix-proof no-atelier bash "$G/fix-proof.sh" check x)
refuse fix-proof no-verb bash "$G/fix-proof.sh"
refuse sketch-pair no-verb bash "$G/sketch-pair.sh"
refuse sketch-pair no-folder bash "$G/sketch-pair.sh" make docs/sketches/none a.png b.png
refuse sketch-pair no-pair bash "$G/sketch-pair.sh" show HEAD
refuse fix-proof bad-name bash "$G/fix-proof.sh" after Not_A_Name
refuse fix-proof after-no-before bash "$G/fix-proof.sh" after never-shown
refuse fix-proof test-passes bash "$G/fix-proof.sh" before passes-now test true
refuse fix-proof shot-elsewhere bash "$G/fix-proof.sh" before wrong-place shot shots/a.png it looks wrong
refuse fix-proof line-not-there bash "$G/fix-proof.sh" before no-such-text line SPEC.md "text that is not in it"

refuse test-proof no-verb bash "$G/test-proof.sh"
(cd "$tmp/bare" && refuse test-proof no-atelier bash "$G/test-proof.sh" show)
refuse test-proof bad-name bash "$G/test-proof.sh" start Not_A_Name floor.md true
refuse test-proof already-fails bash "$G/test-proof.sh" start fails-now floor.md false
refuse test-proof never-started bash "$G/test-proof.sh" broken never-started floor.md the floor is gone
bash "$G/test-proof.sh" start no-break floor.md true >/dev/null
refuse test-proof no-break bash "$G/test-proof.sh" broken no-break floor.md the floor is gone
refuse test-proof not-tried bash "$G/test-proof.sh" show

printf '# SPEC: thing\nStatus: shipped 2026-12-17, PR #12\n\n## Task\n' >SPEC.md
refuse spec-status shipped bash "$G/spec-status.sh" SPEC.md
refuse spec-status no-file bash "$G/spec-status.sh" nosuch.md
refuse spec-status no-arguments bash "$G/spec-status.sh"
refuse spec-status ship-no-number bash "$G/spec-status.sh" --ship SPEC.md
printf '# SPEC: next\nReplaces: gone.md\n\n## Task\n' >SPEC-next.md
refuse spec-status ship-replaces-missing bash "$G/spec-status.sh" --ship SPEC-next.md 12

refuse open-pr-check no-paths bash "$G/open-pr-check.sh"
refuse merge-order no-number bash "$G/merge-order.sh"
refuse findings-file on-main env -C "$(mktemp -d "$tmp/ff.XXXX")" bash -c 'git init -q -b main . && exec bash "$0"' "$G/findings-file.sh"
refuse never-ran no-commit bash "$G/never-ran.sh" owner/repo
refuse never-ran branch-name bash "$G/never-ran.sh" owner/repo main
(cd "$tmp/bare" && refuse open-pr-check not-a-repo bash "$G/open-pr-check.sh" some/path)
(cd "$tmp/bare" && refuse run-tests no-atelier bash "$G/run-tests.sh" true)
refuse run-tests no-command bash "$G/run-tests.sh"
refuse run-tests bad-as bash "$G/run-tests.sh" --as lint true
refuse promise-check no-spec bash "$G/promise-check.sh"
(cd "$tmp/bare" && : >SPEC.md && refuse promise-check no-atelier bash "$G/promise-check.sh" SPEC.md)

refuse gap-test no-verb bash "$G/gap-test.sh"
refuse gap-test no-spec bash "$G/gap-test.sh" before nosuch.md
refuse gap-test no-before bash "$G/gap-test.sh" after
(cd "$tmp/bare" && refuse gap-test not-a-repo bash "$G/gap-test.sh" after)
refuse contract-check bad-flag bash "$G/contract-check.sh" --nope
refuse contract-check no-body bash "$G/contract-check.sh" --body nosuch.md

refuse sketch-check no-record python3 -I -B "$G/sketch-check.py" empty-sketch
refuse sketch-check no-folder python3 -I -B "$G/sketch-check.py"

for f in "$A"/fixtures/direction/bad-*.md; do
    refuse direction-check "$(basename "$f" .md)" bash "$G/direction-check.sh" "$f"
done
refuse direction-check no-file bash "$G/direction-check.sh" nosuch.md

for f in "$G"/tests/fixtures/host-check/bad-*.md; do
    refuse host-check "$(basename "$f" .md)" python3 -I -B "$G/host-check.py" "$f"
done
refuse host-check no-file python3 -I -B "$G/host-check.py" nosuch.md
refuse host-check no-arguments python3 -I -B "$G/host-check.py"
refuse tend-note-check no-ci bash "$G/tend-note-check.sh" "$A/fixtures/tend-note/no-ci.md"
refuse tend-note-check no-file bash "$G/tend-note-check.sh" nosuch.md

refuse session-open no-caller bash "$G/session-open.sh" SPEC.md some-branch
refuse session-open no-branch bash "$G/session-open.sh" SPEC.md
refuse session-open bad-lane bash "$G/session-open.sh" SPEC.md some-branch --lane fast
refuse session-open quick-fix-with-spec bash "$G/session-open.sh" SPEC.md some-branch --lane quick-fix
refuse session-open none-without-lane bash "$G/session-open.sh" none some-branch
refuse session-open no-folder bash "$G/session-open.sh" SPEC.md some-branch nosuch-folder
printf '{"spec":"SPEC.md","branch":"b","sessionId":"x"}\n' >.atelier/session.json
refuse session-close no-caller bash "$G/session-close.sh"
refuse session-close two-folders bash "$G/session-close.sh" one two
refuse session-close no-folder bash "$G/session-close.sh" nosuch-folder

for f in "$A"/fixtures/kill-bad-*.txt; do
    refuse parse-kill-lines "$(basename "$f" .txt)" \
        env KILL_DATE=2026-12-01 bash "$A/parse-kill-lines.sh" --file "$f" opt-1 opt-2 opt-3 opt-4
done
for f in "$A"/fixtures/verdict-bad-*.txt; do
    refuse parse-verdict "$(basename "$f" .txt)" bash "$A/parse-verdict.sh" "$(cat "$f")"
done

refuse spec_gate incomplete python3 -I -B "$S/spec_gate.py" "$S/fixture-incomplete-SPEC.md"
refuse spec_gate no-spec python3 -I -B "$S/spec_gate.py"
refuse spec_gate not-walked python3 -I -B "$S/spec_gate.py" --walk-check "$S/fixture-incomplete-SPEC.md" nosuch-plan.json
refuse parse-kill-lines no-ids bash "$A/parse-kill-lines.sh" "keep opt-1"
refuse parse-kill-lines out-no-spec bash "$A/parse-kill-lines.sh" --out kill-lines.md "keep opt-1" opt-1
refuse parse-kill-lines missing-option env KILL_DATE=2026-12-01 bash "$A/parse-kill-lines.sh" "keep opt-1" opt-1 opt-2
refuse parse-verdict empty bash "$A/parse-verdict.sh" " "

# A bad transcript that only fails beside its SPEC passes alone, and is left out here.
for f in "$S"/homework/samples/bad-*.jsonl; do
    python3 -I -B "$S/homework/check_transcript.py" "$f" >/dev/null 2>&1 && continue
    refuse check_transcript "$(basename "$f" .jsonl)" python3 -I -B "$S/homework/check_transcript.py" "$f"
done
refuse check_transcript no-file python3 -I -B "$S/homework/check_transcript.py"

cd "$T" || exit 1
accepts_report

# Every script gate above refused at least once, or its cases prove nothing.
for g in $SCRIPT_GATES; do
    if [ -d "$ACCEPTS_DIR/$g" ]; then
        echo "PASS accepts: $g has a case that makes it refuse"
    else
        echo "FAIL accepts: no case made $g refuse"
    fi
done

# The allowlist names only gates this check knows.
bad=""
while IFS= read -r name; do
    [ -n "$name" ] || continue
    case " $(echo $HOOK_GATES $SCRIPT_GATES) " in *" $name "*) ;; *) bad="$bad $name" ;; esac
done <<<"$(accepts_names)"
if [ -z "$bad" ]; then
    echo "PASS accepts: every name on accepts.allow is a gate this check runs"
else
    echo "FAIL accepts: accepts.allow names no gate this check runs:$bad"
fi

# Negatives, on a made-up gate and a made-up allowlist: the check has to be able to fail.
self() { # <name> <allowlisted: yes|no> <want: PASS|FAIL> <refusal text>...
    local name=$1 allowed=$2 want=$3 got i=0; shift 3
    got=$(
        ACCEPTS_DIR=$(mktemp -d "$tmp/self.XXXXXX")
        ACCEPTS_ALLOW="$tmp/self.allow"
        : >"$ACCEPTS_ALLOW"
        [ "$allowed" = yes ] && echo "made-up-gate # not converted" >"$ACCEPTS_ALLOW"
        for text in "$@"; do
            i=$((i + 1)); printf '%b\n' "$text" >"$tmp/self.txt"
            accepts_note made-up-gate "case-$i" "$tmp/self.txt"
        done
        accepts_report | cut -c1-4
    )
    if [ "$got" = "$want" ]; then
        echo "PASS accepts self-test: $name"
    else
        echo "FAIL accepts self-test: $name (wanted $want, got '$got')"
    fi
}
self "a refusal with an Accepts: line passes" no PASS 'refused: no reason\nAccepts: kill opt-2: <reason>'
self "an indented Accepts: line counts" no PASS 'refused\n  Accepts: a path inside the repo'
self "a refusal with no Accepts: line fails" no FAIL 'refused: no reason'
self "one bare refusal among good ones fails" no FAIL 'no\nAccepts: a' 'no, and nothing more'
self "an empty Accepts: line does not count" no FAIL 'refused\nAccepts:'
self "the words mid-line do not count" no FAIL 'refused. Accepts: something'
self "a gate on the allowlist passes while it is not converted" yes PASS 'refused: no reason'
self "a gate on the allowlist fails once it is converted" yes FAIL 'no\nAccepts: a'
