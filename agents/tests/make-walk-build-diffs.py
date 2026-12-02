"""Writes the two branch diffs of the walk-build fixtures.

  python3 -I -B agents/tests/make-walk-build-diffs.py

For each of clean and flawed it reads every file in render/tests/fixtures/walk/<name>/ and writes
agents/tests/fixtures/walk-build/<name>.branch.diff: a unified diff that adds those files under
app/gear-desk/, as a branch that only added the prototype would show against main. The format is the
one `git diff main...HEAD` prints for new files (no index line). Standard library only. It writes
the two diff files and nothing else. Run it again whenever a prototype file changes.
"""
import os
import sys

here = os.path.dirname(os.path.abspath(__file__))
root = os.path.abspath(os.path.join(here, "..", ".."))
protos = os.path.join(root, "render", "tests", "fixtures", "walk")
out_dir = os.path.join(here, "fixtures", "walk-build")
PREFIX = "app/gear-desk/"


def add_file_diff(path_in_repo, text):
    lines = text.split("\n")
    ends_with_newline = text.endswith("\n")
    if ends_with_newline:
        lines = lines[:-1]
    head = [
        "diff --git a/%s b/%s" % (path_in_repo, path_in_repo),
        "new file mode 100644",
        "--- /dev/null",
        "+++ b/%s" % path_in_repo,
    ]
    if not lines:
        return head
    body = ["@@ -0,0 +1,%d @@" % len(lines)] + ["+" + l for l in lines]
    if not ends_with_newline:
        body.append("\\ No newline at end of file")
    return head + body


for name in ("clean", "flawed"):
    folder = os.path.join(protos, name)
    names = sorted(f for f in os.listdir(folder) if os.path.isfile(os.path.join(folder, f)))
    chunks = []
    for f in names:
        with open(os.path.join(folder, f), encoding="utf-8", newline="") as fh:
            text = fh.read()
        if "\r" in text:
            sys.exit("%s/%s has a carriage return" % (name, f))
        chunks.extend(add_file_diff(PREFIX + f, text))
    with open(os.path.join(out_dir, name + ".branch.diff"), "w", encoding="utf-8", newline="") as fh:
        fh.write("\n".join(chunks) + "\n")
    print("%s.branch.diff: %d files" % (name, len(names)))
