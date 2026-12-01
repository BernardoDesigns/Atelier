# The worktree really is a linked one (.git is a file), and the hook made nothing.
[ -f .claude/worktrees/wt/.git ] || { echo "setup did not make a linked worktree"; exit 1; }
[ ! -e .claude/worktrees/wt/brand ] || { echo "the hook created the target folder"; exit 1; }
