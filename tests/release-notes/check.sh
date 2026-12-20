#!/usr/bin/env bash
# Every released version in CHANGELOG.md must have a plain-English entry in
# the README's "Release notes" section, linked to its GitHub release.
# Run before tagging: bash tests/release-notes/check.sh
set -euo pipefail

root="$(cd "$(dirname "$0")/../.." && pwd)"
changelog="${CHANGELOG_FILE:-$root/CHANGELOG.md}" # CHANGELOG_FILE: try the checks on a draft before it is the real file
readme="$root/README.md"

fail=0
pass=0

if ! grep -q '^## Release notes$' "$readme"; then
  echo "FAIL: README.md has no '## Release notes' section"
  exit 1
fi

# Only the Release notes section of the README counts.
notes="$(awk '/^## Release notes$/{on=1; next} on && /^## /{exit} on' "$readme")"

versions="$(grep -oE '^## \[[0-9]+\.[0-9]+\.[0-9]+\]' "$changelog" | grep -oE '[0-9]+\.[0-9]+\.[0-9]+')"

for v in $versions; do
  if grep -qF "**[$v](https://github.com/BernardoDesigns/atelier/releases/tag/v$v)" <<<"$notes"; then
    pass=$((pass + 1))
  else
    echo "FAIL: v$v is in CHANGELOG.md but has no README release note (expected a line starting **[$v](https://github.com/BernardoDesigns/atelier/releases/tag/v$v))"
    fail=$((fail + 1))
  fi
done

# Newest first: the first entry must be the newest CHANGELOG version.
newest="$(head -1 <<<"$versions")"
first="$(grep -oE '^\*\*\[[0-9]+\.[0-9]+\.[0-9]+\]' <<<"$notes" | head -1 | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' || true)"
if [[ -n "$newest" && "$first" != "$newest" ]]; then
  echo "FAIL: the first release note is v${first:-none}, but the newest CHANGELOG version is v$newest"
  fail=$((fail + 1))
else
  pass=$((pass + 1))
fi

# The simplest rival (RELEASING.md): from 2.6.0 on, a version's CHANGELOG section has a "### Rivals" part
# with a table whose rows fill four cells, or the line that says the release added no mechanism.
rivals_ok() { # <changelog> <version>; prints why not
  local sec
  sec="$(awk -v v="## [$2]" 'index($0, v) == 1 {on=1; next} on && /^## /{exit} on' "$1" | awk '/^### /{on = ($0 == "### Rivals"); next} on')"
  if ! grep -q '[^[:space:]]' <<<"$sec"; then echo "has no '### Rivals' section"; return 1; fi
  grep -qx 'None, no new mechanism\.' <<<"$sec" && return 0
  local rows
  rows="$(grep '^|' <<<"$sec" | grep -v '^| *Mechanism *|' | grep -vE '^[|: -]+$' || true)"
  if [[ -z "$rows" ]]; then echo "has a '### Rivals' section with no row, and no 'None, no new mechanism.' line"; return 1; fi
  if grep -qvE '^\|([^|]*[^|[:space:]][^|]*\|){4}[[:space:]]*$' <<<"$rows"; then echo "has a Rivals row that doesn't fill its four cells: mechanism, plain version, result, cost"; return 1; fi
  if grep -q '<[^<>]*>' <<<"$rows"; then echo "has a Rivals row that still holds a <placeholder>"; return 1; fi
}
needs_rivals() { [[ "$(printf '%s\n2.6.0\n' "$1" | sort -V | head -1)" == "2.6.0" ]]; }
for v in $versions; do
  needs_rivals "$v" || continue
  if why="$(rivals_ok "$changelog" "$v")"; then
    pass=$((pass + 1))
  else
    echo "FAIL: v$v $why (RELEASING.md, The simplest rival)"
    fail=$((fail + 1))
  fi
done

# The rule above, tried on planted sections, so it can't pass by never looking.
tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT
try() { # <name> <ok|bad> <section body>
  printf '## [9.9.9] - 2026-01-01\n\n%s\n\n## [9.9.8] - 2026-01-01\n' "$3" >"$tmp"
  local got=ok
  rivals_ok "$tmp" 9.9.9 >/dev/null || got=bad
  if [[ "$got" == "$2" ]]; then pass=$((pass + 1)); else echo "FAIL: self-test, $1"; fail=$((fail + 1)); fi
}
head_row=$'### Rivals\n\n| Mechanism | Plain version | Result | Cost |\n|---|---|---|---|'
try "a filled row passes" ok "$head_row"$'\n| Rank twice | Rank once | 8 of 8 agree, ties | one Critic call |'
try "the none line passes" ok $'### Rivals\n\nNone, no new mechanism.'
try "no section fails" bad $'### Added\n\n- A thing.'
try "a heading with nothing under it fails" bad "$head_row"
try "an empty cell fails" bad "$head_row"$'\n| Rank twice | Rank once |  | one Critic call |'
try "a placeholder fails" bad "$head_row"$'\n| Rank twice | Rank once | <result> | one Critic call |'
if needs_rivals 2.5.0 || ! needs_rivals 2.6.0 || ! needs_rivals 2.10.1; then echo "FAIL: self-test, the rule starts at 2.6.0"; fail=$((fail + 1)); else pass=$((pass + 1)); fi

# Still owed (RELEASING.md): while the render's unreachable-control check is off by default, every
# version after 2.6.1 says so in its CHANGELOG section, so an off switch can't be forgotten.
OWED_LINE='The unreachable-control check is off by default. It caught 0 of 4 real bugs on Dec 19. Rework it or cut it.'
# On since U47 (2.10.0): the CLI then has a --no-reach switch, and the line is owed no more.
reach_off() { [[ -f "$root/render/src/reach.mjs" ]] && ! grep -q "'no-reach'" "$root/render/cli.mjs"; }
owed_ok() { awk -v v="## [$2]" 'index($0, v) == 1 {on=1; next} on && /^## /{exit} on' "$1" | grep -qF "$OWED_LINE"; } # <changelog> <version>
if reach_off; then
  for v in $versions; do
    [[ "$v" != 2.6.1 && "$(printf '%s\n2.6.1\n' "$v" | sort -V | head -1)" == 2.6.1 ]] || continue
    if owed_ok "$changelog" "$v"; then pass=$((pass + 1)); else
      echo "FAIL: v$v doesn't say what is still owed on the unreachable-control check (RELEASING.md). Accepts: this line in the v$v section of CHANGELOG.md, word for word: $OWED_LINE Or the PR that reworks the check and turns it on, or removes render/src/reach.mjs."
      fail=$((fail + 1))
    fi
  done
fi
printf '## [9.9.9] - 2026-01-01\n\nA summary. %s\n\n## [9.9.8] - 2026-01-01\n\nA summary.\n' "$OWED_LINE" >"$tmp"
if owed_ok "$tmp" 9.9.9 && ! owed_ok "$tmp" 9.9.8; then pass=$((pass + 1)); else echo "FAIL: self-test, the owed line is found in its own section only"; fail=$((fail + 1)); fi

# House style: no em dashes in the release notes.
if grep -q '—' <<<"$notes"; then
  echo "FAIL: the release notes contain an em dash"
  fail=$((fail + 1))
else
  pass=$((pass + 1))
fi

echo "release-notes: $pass pass, $fail fail"
[[ $fail -eq 0 ]]
