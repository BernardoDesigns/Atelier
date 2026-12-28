#!/usr/bin/env python3
"""published-content.py: does this change touch what the owner publishes from the CMS? (U112)

  published-content.py <file with the PR body, or - for none yet> [<base>]     run from the host repo's root

In a host with a CMS, the owner's words and the code share a repo. Portfolio PR 314 carried an old
copy of a page and would have undone two publishes. Git saw no conflict and every check was green.
So a change to a published file is refused, added and deleted files too, and the refusal shows the
words before and after. The CMS's own publishes go straight to the main branch and never meet this.

The host names its published files in .github/published-content.json:
  {"published": ["content/", "public/media/"], "except": ["content/case-studies/sample-*"]}
An entry that ends in / is a folder. Any other is a file, where * stands for anything. The list is
read as the base has it, so a PR can't shorten it and edit what it covered, and a change to the list
itself is refused like the files on it. A host with no such file is asked nothing.

The one way through is the owner's yes, for content that has to move, with the question it answered:
  Published files: <file or folder/, ...> | asked: "<the question, naming each>" | "<the owner's words>" | <yyyy-mm-dd hh:mm>
The question names a file by its path or its file name, and a folder by its path.

<base> can be left out on a merge commit, where it is HEAD^1: GitHub checks out a PR merged into its
base. Anywhere else name the base branch, such as origin/main, and commit first.
Exit 0: "published content: ok". Exit 1: the files and their words. Exit 2: it can't tell, which is
never an ok. Reads only. The CI kit copies it into a host that has the list (templates/ci/install.py).

What it cannot see: a PR that edits its workflow to skip it, whether the question was really asked
and the owner really said the quoted words, and what changed inside a picture.
Tests: bash guardrails/tests/published-content.sh.
"""
import difflib
import fnmatch
import json
import re
import subprocess
import sys

LIST = ".github/published-content.json"
SHOWN = 8  # changes shown per file
WIDTH = 160  # characters of a value shown
QUOTED = r'["\u201c]([^<>|\n]*[^<>|\s"\u201d][^<>|\n]*)["\u201d]'
YES = re.compile(r"^(?:- )?Published files: ([^|\n]*[^|\s]) \| asked: %s \| %s \| \d{4}-\d{2}-\d{2} \d{2}:\d{2}\s*$" % (QUOTED, QUOTED), re.M)
FORM = 'Published files: <file, file> | asked: "<the question, naming each file>" | "<the owner\'s words>" | <yyyy-mm-dd hh:mm>'


class Stop(Exception):
    def __init__(self, why, accepts):
        super().__init__(why)
        self.accepts = accepts


def git(*args):
    return subprocess.run(("git",) + args, capture_output=True)


def blob(ref, path):
    """A file's bytes at a commit, or None when it isn't there."""
    out = git("cat-file", "blob", "%s:%s" % (ref, path))
    return out.stdout if out.returncode == 0 else None


def start(base):
    if not base:
        if git("rev-parse", "-q", "--verify", "HEAD^2^{commit}").returncode:
            raise Stop("HEAD is not a merge commit here, so it can't tell where this PR starts.",
                       "a checkout of the merged PR with its base in it (fetch-depth: 2 on GitHub), or the base branch as the second word, such as origin/main.")
        return "HEAD^1"
    if git("rev-parse", "-q", "--verify", base + "^{commit}").returncode:
        raise Stop("can't find the base '%s'." % base, "a branch or commit that is in this checkout, such as origin/main.")
    out = git("merge-base", base, "HEAD")
    if out.returncode:
        raise Stop("can't find where this branch split from the base.", "a checkout with the history back to that point (git fetch --unshallow).")
    return out.stdout.decode().strip()


def listed(base):
    """The host's list as the base has it. The PR that brings the list has no base copy, so its own is read."""
    raw = blob(base, LIST)
    if raw is None:
        raw = blob("HEAD", LIST)
    if raw is None:
        return None
    try:
        data = json.loads(raw)
        published, but = data["published"], data.get("except", [])
        if not published or not all(isinstance(x, list) and all(isinstance(e, str) and e.strip() for e in x) for x in (published, but)):
            raise ValueError
    except (ValueError, KeyError, TypeError, AttributeError):
        raise Stop("%s can't be read." % LIST, '{"published": ["content/"], "except": ["content/samples/"]} in it, with at least one published entry.')
    return published, but


def under(path, entry):
    return path.startswith(entry) if entry.endswith("/") else fnmatch.fnmatchcase(path, entry)


def leaves(value, at=""):
    """A JSON value as [(where, what it says)], in order. A list's items share one place, so a removed one shifts nothing."""
    if isinstance(value, dict) and value:
        pairs = [("%s.%s" % (at, k) if at else k, v) for k, v in value.items()]
    elif isinstance(value, list) and value:
        pairs = [(at + "[]", v) for v in value]
    else:
        return [(at or "the file", json.dumps(value, ensure_ascii=False))]
    return [leaf for where, each in pairs for leaf in leaves(each, where)]


def short(text):
    # GitHub reads "##[" anywhere in a log line as an order, so it is parted.
    text = "".join(c if c.isprintable() else " " for c in text).replace("##[", "# #[")
    return text if len(text) <= WIDTH else text[:WIDTH] + "..."


def differences(old, new):
    """What changed between two versions of a file, one line each, as a reader would say it."""
    try:
        if old is not None and new is not None:
            a, b = leaves(json.loads(old)), leaves(json.loads(new))
            lines = []
            for kind, i, j, k, m in difflib.SequenceMatcher(None, a, b, autojunk=False).get_opcodes():
                gone, come = a[i:j], b[k:m]
                if kind == "equal":
                    continue
                if [w for w, _ in gone] == [w for w, _ in come]:
                    lines += ["%s: %s -> %s" % (short(w), short(x), short(y)) for (w, x), (_, y) in zip(gone, come) if x != y]
                else:
                    lines += ["taken out: %s: %s" % (short(w), short(x)) for w, x in gone] + ["put in: %s: %s" % (short(w), short(y)) for w, y in come]
            return lines or ["the same words, written out differently"]
    except (ValueError, RecursionError):
        pass
    try:
        a, b = [(x or b"").decode("utf-8").splitlines() for x in (old, new)]
    except UnicodeDecodeError:
        return ["%s bytes -> %s bytes" % tuple("no" if x is None else len(x) for x in (old, new))]
    if old is None or new is None:
        return ["%s lines" % len(a or b)]
    lines = [("was: " if l[0] == "-" else "now: ") + short(l[1:]) for l in list(difflib.unified_diff(a, b, n=0, lineterm=""))[2:] if l[0] in "-+"]
    return lines or ["only its line ends"]


def names(question, target):
    """Does the question name this file or folder? A file by its path or its file name, a folder by its path."""
    ways = [target.rstrip("/")] if target.endswith("/") else [target, target.rsplit("/", 1)[-1]]
    return any(re.search(r"(?<![\w./-])%s(?![\w-]|/\w|\.\w)" % re.escape(w), question, re.I) for w in ways)


def allowed(path, body):
    """None when the owner's yes covers this file, or why it doesn't."""
    why = "nothing quotes the owner's yes"
    for given, question, _ in YES.findall(body):
        for target in (t.strip().strip("`") for t in given.split(",")):
            if target and (path == target or (target.endswith("/") and path.startswith(target))):
                if names(question, target):
                    return None
                why = "the question on its line doesn't name '%s', so the answer wasn't about it" % target
    return why


def main(argv):
    if not argv or len(argv) > 2:
        raise Stop("it needs a file with the PR body, or - when there is none yet.", "published-content.py <a file that holds the PR body, or -> [<base>].")
    body = ""
    if argv[0] != "-":
        try:
            with open(argv[0], encoding="utf-8", errors="replace") as f:
                body = f.read().replace("\r", "")
        except OSError:
            raise Stop("no file with the PR body at '%s'." % argv[0], "published-content.py <a file that holds the PR body, or -> [<base>].")
    body = re.sub(r"<!--.*?(-->|\Z)", "", body, flags=re.S)  # a line inside a comment says nothing to a reader
    base = start(argv[1] if len(argv) > 1 else "")
    rules = listed(base)
    if rules is None:
        print("published content: ok, this repo names none (%s)" % LIST)
        return 0
    published, but = rules
    out = git("diff", "--no-renames", "--name-status", "-z", base, "HEAD")
    if out.returncode:
        raise Stop("git couldn't compare HEAD with '%s'." % base, "the same command once 'git diff %s HEAD' works here." % base)
    parts = out.stdout.decode("utf-8", "replace").split("\0")
    refused = []
    for kind, path in zip(parts[::2], parts[1::2]):
        ours = path == LIST and blob(base, LIST) is not None
        if not ours and not (any(under(path, e) for e in published) and not any(under(path, e) for e in but)):
            continue
        why = allowed(path, body)
        if why:
            refused.append((kind, path, why))
    if not refused:
        print("published content: ok")
        return 0
    print("This change touches %d published file%s, and a build never changes published content:" % (len(refused), "" if len(refused) == 1 else "s"))
    for kind, path, why in refused:
        print("- %s: %s, and %s" % (short(path), {"A": "added", "D": "deleted"}.get(kind[:1], "changed"), why))
        lines = differences(blob(base, path), blob("HEAD", path))
        for line in lines[:SHOWN]:
            print("    " + line)
        if len(lines) > SHOWN:
            print("    and %d more" % (len(lines) - SHOWN))
    print("If the change isn't wanted, put each file back as the main branch has it: git checkout origin/main -- <file>, or git rm <file> for one that was added. Then commit.")
    print("Accepts: a change that leaves those files as the main branch has them, or, when the owner asked for it, a line '%s' in the PR body. "
          "A folder ends in /. A yes to the build as a whole doesn't count. Edit the PR description, or push, and the check runs again." % FORM)
    return 1


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv[1:]))
    except Stop as e:
        print("published-content: %s\nAccepts: %s" % (e, e.accepts), file=sys.stderr)
        sys.exit(2)
