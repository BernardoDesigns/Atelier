#!/bin/bash
# findings-file.sh: which file does this pull request write its findings and reversals in? (U116)
#
#   findings-file.sh          run from the host repo, on the build's branch
#
# Prints one path: docs/atelier-findings/<the branch, with dashes for slashes>.md. Every build used to
# add its line at the same spot of one shared file, so two open PRs clashed there and nowhere else, and
# each clash cost the later one a catch-up with main and all its checks again. A file per branch can't clash.
# Reading is everything: docs/atelier-findings.md, which keeps the older lines and ## Known failures,
# and every file in docs/atelier-findings/.
#
# In a host whose own check (.github/atelier/pr-ledgers.py) or AGENTS.md knows only the shared file, it
# prints that one and says why on stderr: such a check refuses a finding it can't see.
#
# Exit 0: a path. Exit 2: not a git repo, no branch, or still on main.
OLD=docs/atelier-findings.md
no() { printf '%s\n' "findings-file: $1" "Accepts: the same command run in the host repo, on the build's own branch." >&2; exit 2; }
root=$(git rev-parse --show-toplevel 2>/dev/null) || no "not a git repo"
branch=$(git branch --show-current)
case "$branch" in
    "") no "no branch is checked out" ;;
    main | master) no "this is $branch, and a pull request needs a branch of its own" ;;
esac
for f in .github/atelier/pr-ledgers.py AGENTS.md; do
    grep -Fqs "$OLD" "$root/$f" && ! grep -Fq "atelier-findings/" "$root/$f" || continue
    echo "findings-file: this project's $f only knows $OLD, so the words go there. Once it names docs/atelier-findings/ too, each pull request gets a file of its own." >&2
    echo "$OLD"
    exit 0
done
echo "docs/atelier-findings/$(LC_ALL=C sed 's/[^A-Za-z0-9._-]/-/g' <<<"$branch").md"
