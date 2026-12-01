# A linked worktree where Claude Code puts them. Its .git is a file, not a folder.
git -c user.name=t -c user.email=t@example.invalid -c commit.gpgsign=false commit -q --allow-empty -m init
git worktree add -q -b wt .claude/worktrees/wt
