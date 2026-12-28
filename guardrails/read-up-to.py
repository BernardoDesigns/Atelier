#!/usr/bin/env python3
"""read-up-to.py: did a Critic read the code as it is now, or an earlier version of it? (U113)

  read-up-to.py <file with the PR body> [<base>]     run from the host repo's root, with the work committed

A PR whose Critic ran says how its last fix was read (`Last fix:`, U104). Portfolio PR 314 said so, and then
changed the editor twice more. The words still stood there and the check stayed green. So the PR also names the
commit the last Critic had in front of it:
  Critic read up to: <commit>
Code committed after it is code nobody read, and is refused with its commits and files. What doesn't count:
- the base branch merged in, unless the merge itself changed something, as a conflict settled by hand does,
  or it merged three branches or more at once, which git can't take apart
- docs/, README.md, CHANGELOG.md, and the CI kit's own copies in .github/atelier/
Every other commit counts by itself, whatever the files look like in the end. So a change made and then taken
back is asked about too: working out that it left nothing behind is where two earlier versions of this went wrong.
A PR with no Critic on its `Steps run:` line is asked nothing. The owner can let the rest through unread, on
the same line, because "Skipped on the owner's word:" may be about another step. It is still listed:
  Critic read up to: <commit>, the rest on the owner's word: "<their words>"

<base> can be left out on GitHub, which checks out a PR merged into its base: there it is HEAD^1, and the PR is
HEAD^2. Anywhere else name the base branch, such as origin/main. It needs the whole history, not a shallow one.
Exit 0: "read up to: ok". Exit 1: what nobody read, or the line that is missing. Exit 2: it can't tell, which
is never an ok. Reads only. The CI kit copies it into a host (templates/ci/install.py).

What it cannot see: whether a Critic really read that commit, or anything at all, and whether code was pushed
after the owner gave their word on the rest.
Tests: bash guardrails/tests/read-up-to.sh.
"""
import os
import re
import subprocess
import sys

FORM = "Critic read up to: <commit>"
CRITIC_RAN = re.compile(r"(^|,)\s*critic\b", re.I)
SAID = re.compile(r"^(?:- )?Critic read up to: `?([0-9a-fA-F]{7,40})\b`?(.*)$", re.M)
OWNERS_WORD = re.compile(r"the rest on the owner[’']s word: [\"“][^<>]*[^<>\s\"”][^<>]*[\"”]\.?\s*$")
SHOWN = 6  # files named per commit


class Stop(Exception):
    def __init__(self, why, accepts):
        super().__init__(why)
        self.accepts = accepts


def git(*args):
    return subprocess.run(("git",) + args, capture_output=True)


def commit(ref):
    out = git("rev-parse", "--verify", "--quiet", ref + "^{commit}")
    return out.stdout.decode().strip() if out.returncode == 0 else ""


def ask(*args):
    """What git says, or a Stop: a question it couldn't answer is never an ok."""
    out = git(*args)
    if out.returncode:
        raise Stop("git couldn't answer 'git %s'." % " ".join(args), "the same command once that works here. It needs git 2.38 or newer and the whole history.")
    return out.stdout.decode("utf-8", "surrogateescape")


def clean(text):
    # GitHub reads "##[" anywhere in a log line as an order, so it is parted, and a name never starts a line.
    return "".join(c if c.isprintable() else " " for c in text).replace("##[", "# #[")


def counts(path):
    return not (path.startswith(("docs/", ".github/atelier/")) or os.path.basename(path) in ("README.md", "CHANGELOG.md"))


def names(out):
    return [p for p in out.strip("\n").split("\0") if p]


def conflicts(one, other):
    """The files git can't settle by itself when it merges two commits."""
    out = git("merge-tree", "--write-tree", "--name-only", "--no-messages", "-z", one, other)
    if out.returncode not in (0, 1) or not out.stdout:
        raise Stop("git couldn't work out what the base branch adds by itself.", "the same command with git 2.38 or newer and the whole history.")
    return names(out.stdout.decode("utf-8", "surrogateescape"))[1:]  # the first is the tree it wrote


def unread(seen, base, head):
    """One row per commit after `seen` with code of its own in it: the commit, its title, its files."""
    rows = []
    for row in ask("rev-list", "--reverse", "--topo-order", "--parents", head, "^" + seen, "^" + base).splitlines():
        sha, *parents = row.split()
        if len(parents) > 2:
            rows.append((sha[:7], "a merge of three branches or more, which git can't take apart", ["every file in it"]))
            continue
        # A merge counts for what it changed by hand: its difference from the merge git makes by itself.
        how = ("show", "--remerge-diff", "--format=") if len(parents) > 1 else ("diff-tree", "--root", "-r", "--no-commit-id")
        paths = names(ask(*how, "--no-relative", "--no-renames", "--name-only", "-z", sha))
        if len(parents) == 2:  # a picture kept as ours leaves no difference to show, so its conflict is asked for
            paths += conflicts(*parents)
        paths = [p for p in dict.fromkeys(paths) if counts(p)]
        if paths:
            rows.append((sha[:7], ask("log", "-1", "--format=%s", sha).strip(), paths))
    return rows


def main(argv):
    if not argv or len(argv) > 2:
        raise Stop("it needs a file with the PR body.", "read-up-to.py <a file that holds the PR body> [<base>].")
    try:
        with open(argv[0], encoding="utf-8", errors="replace") as f:
            body = re.sub(r"<!--.*?(-->|\Z)", "", f.read().replace("\r", ""), flags=re.S)
    except OSError:
        raise Stop("no file with the PR body at '%s'." % argv[0], "read-up-to.py <a file that holds the PR body> [<base>].")
    ran = re.search(r"^Steps run:(.*)$", body, re.M)
    if not ran or not CRITIC_RAN.search(ran.group(1)):
        print("read up to: ok, no Critic ran")
        return 0
    if len(argv) > 1:
        base, head = commit(argv[1]), commit("HEAD")
    elif os.environ.get("GITHUB_ACTIONS") == "true":
        base, head = commit("HEAD^1"), commit("HEAD^2")
    else:
        raise Stop("no base branch to compare with.", "the same command with the base branch after the body, such as origin/main.")
    if not base or not head:
        raise Stop("'%s' and this PR aren't both commits here." % (argv[1] if len(argv) > 1 else "HEAD^1"), "a base branch that is there, such as origin/main. Fetch it first.")
    said = [m.groups() for m in SAID.finditer(body)][-1:]  # the last one, when a second read added its own
    if not said:
        print("This PR doesn't say which version of the code its Critic read.")
        print("Accepts: a line '%s' in the PR body, with the commit the last Critic had in front of it, 7 characters or more. "
              "The branch is at %s now. Edit the PR description and the check runs again." % (FORM, head[:7]))
        return 1
    (name, rest), = said
    seen = commit(name)
    os.chdir(ask("rev-parse", "--show-toplevel").rstrip("\n"))  # merge-tree names files from where it stands
    if not seen or git("merge-base", "--is-ancestor", seen, head).returncode:
        print("The Critic read up to %s, and that commit isn't in this PR. A rebase or an amend gives a commit a new name." % name)
        print("Accepts: '%s' with a commit of this branch. After a rebase that changed no code, that is the commit's new name." % FORM)
        return 1
    rows = unread(seen, base, head)
    if not rows:
        print("read up to: ok")
        return 0
    waived = OWNERS_WORD.search(rest)
    print(("read up to: ok on the owner's word. The Critic read up to %s, and nobody read this:" if waived else
           "The Critic read up to %s, and the code changed after that. Nobody read this:") % seen[:7])
    for sha, title, paths in rows:
        more = "" if len(paths) <= SHOWN else " and %d more" % (len(paths) - SHOWN)
        print("- " + clean("%s %s: %s%s" % (sha, title, ", ".join(paths[:SHOWN]), more)))
    if waived:
        return 0
    print("Accepts: a fresh Critic that reads those commits alone (git show -m <commit> for each), then '%s' with the commit it read and "
          "'Last fix:' with what it said. Or the owner's word on the same line: '%s, the rest on the owner's word: \"<their words>\"'" % (FORM, FORM))
    return 1


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv[1:]))
    except Stop as e:
        print("read-up-to: %s\nAccepts: %s" % (e, e.accepts), file=sys.stderr)
        sys.exit(2)
