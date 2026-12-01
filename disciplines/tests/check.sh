#!/usr/bin/env bash
# disciplines/tests/check.sh
#
# What this proves:
#   1. every ~/.claude/atelier/<path> the commands, skills, agents and disciplines
#      name exists in the repo
#   2. a command only names another command when the allowlist says so (the
#      router, and "type /wrap next"), and no allowlist line is stale
#   3. disciplines name no slash command except the allowlisted one, and the two
#      that ship to claude.ai hold no Claude Code only string
#   4. the Disciplines section is byte-identical in eames.md and rand.md
#   5. the three severity lines in critique-framing.md equal agents/critic.md
#   6. skills/spec/SKILL.md is thin and spec-writing.md holds the interview literals
#   7. an install that only ran `git pull` after v2.2.0 still resolves everything
#      the commands point at, using only the links v2.2.0's setup.sh made. The one
#      exception is a short named list of optional agents (the walker), allowed to be
#      missing only where the file that names it degrades to "not walked" and says to
#      re-run setup.sh
# What it does not prove: that a model follows any of it.
#
# Run: bash disciplines/tests/check.sh
# Point it at another copy of the repo with ATELIER_REPO=<path> (used to show the
# checks can fail). Needs python3 (standard library only). Exits non-zero on any
# failure.

set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="${ATELIER_REPO:-$(cd "$HERE/../.." && pwd)}"

T="$(mktemp -d "${TMPDIR:-/tmp}/atelier-disciplines.XXXXXX")"
trap 'rm -rf "$T"' EXIT

# The temp HOME holds exactly what setup.sh at the v2.2.0 tag links, and no more.
# Verified against `git show v2.2.0:setup.sh`: commands is linked as a whole folder,
# ~/.claude/atelier points at the checkout, skills spec and taste-review are linked
# one folder each, and the builder and critic agents one file each.
H="$T/home"
mkdir -p "$H/.claude/skills" "$H/.claude/agents"
ln -s "$REPO/commands" "$H/.claude/commands"
ln -s "$REPO" "$H/.claude/atelier"
ln -s "$REPO/skills/spec" "$H/.claude/skills/spec"
ln -s "$REPO/skills/taste-review" "$H/.claude/skills/taste-review"
ln -s "$REPO/agents/builder.md" "$H/.claude/agents/builder.md"
ln -s "$REPO/agents/critic.md" "$H/.claude/agents/critic.md"

python3 -I "$HERE/check.py" "$REPO" "$H"
exit $?
