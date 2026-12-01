# The session folder really is a linked worktree (.git is a file).
[ -f .claude/worktrees/wt/.git ] || { echo "setup did not make a linked worktree"; exit 1; }
