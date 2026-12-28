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
The question names a file by its path or its file name, and a folder by its path, last slash included.

<base> can be left out on GitHub, which checks out a PR merged into its base: there it is HEAD^1.
Anywhere else name the base branch, such as origin/main, and commit first. A file that reads as that
branch has it now is no change, even when the branch moved on after yours split from it.
Exit 0: "published content: ok". Exit 1: the files and their words. Exit 2: it can't tell, which is
never an ok. Reads only. The CI kit copies it into a host that has the list (templates/ci/install.py).

What it cannot see: a PR that edits its workflow to skip it, whether the question was really asked
and the owner really said the quoted words, and what changed inside a picture.
Tests: bash guardrails/tests/published-content.sh.
"""
import difflib
import json
import os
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
        # Off GitHub a merge commit may be main merged into the branch, where HEAD^1 is the branch itself.
        if os.environ.get("GITHUB_ACTIONS") != "true" or git("rev-parse", "-q", "--verify", "HEAD^2^{commit}").returncode:
            raise Stop("this isn't GitHub's merge of the PR, so it can't tell where the PR starts.",
                       "a checkout of the merged PR with its base in it (fetch-depth: 2 on GitHub), or the base branch as the second word, such as origin/main.")
        return "HEAD^1"
    if git("rev-parse", "-q", "--verify", base + "^{commit}").returncode:
        raise Stop("can't find the base '%s'." % base, "a branch or commit that is in this checkout, such as origin/main.")
    out = git("merge-base", base, "HEAD")
    if out.returncode:
        raise Stop("can't find where this branch split from the base.", "a checkout with the history back to that point (git fetch --unshallow).")
    return out.stdout.decode().strip()


def read_list(ref):
    """The list as a commit has it: None when it isn't there, False when it can't be read."""
    raw = blob(ref, LIST)
    if raw is None:
        return None
    try:
        data = json.loads(raw)
        published, but = data["published"], data.get("except", [])
        if published and all(isinstance(x, list) and all(isinstance(e, str) and e.strip() for e in x) for x in (published, but)):
            return published, but
    except (ValueError, KeyError, TypeError, AttributeError):
        pass
    return False


def listed(base):
    """The host's list as the base has it. The PR that brings the list, or mends one nobody could read, is read by its own."""
    old, new = read_list(base), read_list("HEAD")
    if blob("HEAD", LIST) not in (None, blob(base, LIST)):  # this PR writes the list, so it has to hold
        if new is False:
            raise Stop("%s can't be read." % LIST, '{"published": ["content/"], "except": ["content/samples/"]} in it, with at least one published entry.')
        paths = git("ls-tree", "-r", "-z", "--name-only", "HEAD").stdout.decode("utf-8", "surrogateescape").split("\0")
        for entry in new[0]:  # "content" and "./content/" match nothing, and an entry like that protects nothing
            if not any(under(path, entry) for path in paths):
                raise Stop("'%s' in %s matches no file, so it protects nothing." % (entry, LIST), "a path from the repo's root that is there. A folder ends in /, and nothing starts with / or ./.")
    if old is False and not new:
        raise Stop("%s can't be read on the base." % LIST, "a change that writes it again, with the owner's yes that names it.")
    return old or new


def under(path, entry):
    if entry.endswith("/"):
        return path.startswith(entry)
    return re.fullmatch(".*".join(re.escape(part) for part in entry.split("*")), path, re.S) is not None


def leaves(value, at=""):
    """A JSON value as [(where, what it says)], in order. A list's items share one place, so a removed one shifts nothing."""
    if isinstance(value, dict) and value:
        pairs = [("%s.%s" % (at, k) if at else k, v) for k, v in sorted(value.items())]  # the order of names says nothing
    elif isinstance(value, list) and value:
        pairs = [(at + "[]", v) for v in value]
    else:
        return [(at or "the file", json.dumps(value, ensure_ascii=False))]
    return [leaf for where, each in pairs for leaf in leaves(each, where)]


def clean(text):
    # GitHub reads "##[" anywhere in a log line as an order, so it is parted.
    return "".join(c if c.isprintable() else " " for c in text).replace("##[", "# #[")


def short(text, start=0):
    text = clean(text)
    return ("..." if start else "") + text[start:start + WIDTH] + ("..." if len(text) > start + WIDTH else "")


def turned(old, new):
    """Two versions of one value, cut so that what differs shows."""
    same = len(os.path.commonprefix([clean(old), clean(new)]))
    start = max(0, same - 40) if max(len(old), len(new)) > WIDTH else 0
    return "%s -> %s" % (short(old, start), short(new, start))


def uneven(gone, come, say):
    """Parts taken out and put in, where a long one that only changed late is shown as changed."""
    lines, come = [], list(come)
    for where, x in gone:
        twin = next((c for c in come if c[0] == where and len(os.path.commonprefix([clean(x), clean(c[1])])) > WIDTH - 40), None)
        if twin:
            come.remove(twin)
        lines.append(say(where) + turned(x, twin[1]) if twin else "taken out: " + say(where) + short(x))
    return lines + ["put in: " + say(where) + short(y) for where, y in come]


def matched(a, b):
    # The patient reading is slow on thousands of lines, and those get the quick one.
    return difflib.SequenceMatcher(None, a, b, autojunk=max(len(a), len(b)) > 4000).get_opcodes()


def differences(old, new):
    """What changed between two versions of a file, one line each, as a reader would say it."""
    try:
        a, b = [[] if x is None else leaves(json.loads(x)) for x in (old, new)]
        lines = []
        for kind, i, j, k, m in matched(a, b):
            gone, come = a[i:j], b[k:m]
            if kind == "equal":
                continue
            if [w for w, _ in gone] == [w for w, _ in come]:
                lines += ["%s: %s" % (short(w), turned(x, y)) for (w, x), (_, y) in zip(gone, come) if x != y]
            else:
                lines += uneven(gone, come, lambda where: short(where) + ": ")
        return lines or ["the same words, written out differently"]
    except (ValueError, RecursionError):
        pass
    try:
        a, b = [(x or b"").decode("utf-8").splitlines() for x in (old, new)]
    except UnicodeDecodeError:
        return ["%s bytes -> %s bytes" % tuple("no" if x is None else len(x) for x in (old, new))]
    lines = []
    for kind, i, j, k, m in matched(a, b):
        if kind == "replace" and j - i == m - k:
            lines += ["line %d: %s" % (i + n + 1, turned(x, y)) for n, (x, y) in enumerate(zip(a[i:j], b[k:m]))]
        elif kind != "equal":
            lines += uneven([("", x) for x in a[i:j]], [("", y) for y in b[k:m]], lambda where: "")
    return lines or ["only its line ends"]


def names(question, target):
    """Does the question name this file or folder? A file by its path or its file name, a folder by its path."""
    if target.endswith("/"):  # with its slash, or "content/" would be named by any sentence about content
        return re.search(r"(?<![\w./-])%s(?!\w)" % re.escape(target), question, re.I) is not None
    return any(re.search(r"(?<![\w./-])%s(?![\w-]|/\w|\.\w)" % re.escape(w), question, re.I) for w in (target, target.rsplit("/", 1)[-1]))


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
    parts = out.stdout.decode("utf-8", "surrogateescape").split("\0")
    refused = []
    for kind, path in zip(parts[::2], parts[1::2]):
        ours = path == LIST and blob(base, LIST) is not None
        if not ours and not (any(under(path, e) for e in published) and not any(under(path, e) for e in but)):
            continue
        head = blob("HEAD", path)
        if (head is not None or kind == "D") and head in [blob(ref, path) for ref in [base] + argv[1:2] if ref]:  # only its mode changed, or it was put back as the named branch has it now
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
        lines = differences(blob(base, path), head)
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
