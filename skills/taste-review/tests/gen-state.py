#!/usr/bin/env python3
"""Generate the initial taste-review state from the four contract files.

Usage (python3 standard library only, run isolated):
    python3 -I gen-state.py <repo-root>           print state JSON to stdout
    python3 -I gen-state.py --ids <repo-root>     print one state key per line
    python3 -I gen-state.py --sync <repo-root>    create taste-review/state.json, or add
                                                  missing keys to it as pending (never deletes)

The same parser is imported by check.sh, so the generator and the test cannot
disagree about what an item is.

Item sources, in review order:
    quality.md      table rows G1..G11 (gates) and P1..P6 (principles)
    taste.md        ### T<n> blocks
    conventions.md  ### C<n> blocks
    failures.md     ### F<n> blocks, on the pages under failures/ that the index lists
                    (a flat failures.md that holds the blocks itself still parses, as
                    the test fixture does)
State key: "<file>#<id>", for example "taste.md#T4" or "quality.md#G7".
An item with Status: retired gets state "retired", never "pending".
"""
import json
import re
import sys

FILES = ["quality.md", "taste.md", "conventions.md", "failures.md"]
FIELD = re.compile(
    r"^(Name|Trap|Shows up as|Instead|Source|Status|Applied as|Check|Verify):\s*(.*)$")
HEAD = {"taste.md": re.compile(r"^### (T\d+)\s*$"),
        "conventions.md": re.compile(r"^### (C\d+)\s*$"),
        "failures.md": re.compile(r"^### (F\d+)\s*$")}
ROW = re.compile(r"^\|\s*([GP]\d+)\s*\|")
# failures.md is an index: one line per trap, "- F<n> <Name> | <page> | <status>",
# and a "## Pages" list of `failures/<page>.md` files that hold the ### F<n> blocks.
INDEX_LINE = re.compile(r"^- (F\d+) (.+) \| ([a-z][a-z-]*) \| ([a-z]+)\s*$")
PAGE_LINE = re.compile(r"^- `(failures/[a-z][a-z-]*\.md)`")


def read(root, name):
    with open(root.rstrip("/") + "/" + name, encoding="utf-8") as f:
        return f.read()


def parse_blocks(name, text):
    """Items of a ### file: dicts with id, key, main, fields, start, end (line indexes)."""
    lines = text.split("\n")
    heads = [(i, HEAD[name].match(l).group(1)) for i, l in enumerate(lines) if HEAD[name].match(l)]
    items = []
    for i, ident in heads:
        end = len(lines)
        for j in range(i + 1, len(lines)):
            if lines[j].startswith("## ") or lines[j].startswith("### "):
                end = j
                break
        fields, free = {}, []
        for l in lines[i + 1:end]:
            m = FIELD.match(l)
            if m:
                fields[m.group(1)] = m.group(2)
            elif l.strip():
                free.append(l.strip())
        main = (fields.get("Trap") or "") if name == "failures.md" else (free[0] if free else "")
        items.append({"file": name, "path": name, "id": ident, "key": name + "#" + ident, "main": main,
                      "fields": fields, "start": i, "end": end})
    return items


def failure_index(text):
    """The index lines of failures.md: [(id, name, page, status)] in file order."""
    return [m.groups() for m in (INDEX_LINE.match(l) for l in text.split("\n")) if m]


def failure_pages(text):
    """The page files failures.md lists under ## Pages, in order."""
    return [m.group(1) for m in (PAGE_LINE.match(l) for l in text.split("\n")) if m]


def parse_failures(root):
    """Every ### F<n> item on the pages the index lists, in number order. Each item's
    "path" is the page that holds it; its key stays "failures.md#F<n>", so the review
    state does not care which page an item sits on."""
    text = read(root, "failures.md")
    if any(HEAD["failures.md"].match(l) for l in text.split("\n")):
        return parse_blocks("failures.md", text)
    items = []
    for path in failure_pages(text):
        for it in parse_blocks("failures.md", read(root, path)):
            it["path"] = path
            items.append(it)
    return sorted(items, key=lambda it: int(it["id"][1:]))


def parse_quality(text):
    items = []
    for i, l in enumerate(text.split("\n")):
        m = ROW.match(l)
        if not m:
            continue
        cells = [c.strip() for c in l.strip().strip("|").split("|")]
        ident = m.group(1)
        # gates: ID | Gate | Pass bar | Checked by | Status
        # principles: ID | Principle | In short | Status
        main = cells[2] if len(cells) >= 3 else ""
        items.append({"file": "quality.md", "id": ident, "key": "quality.md#" + ident,
                      "main": main, "fields": {"Name": cells[1], "Status": cells[-1]},
                      "start": i, "end": i + 1})
    return items


def parse_all(root):
    items = parse_quality(read(root, "quality.md"))
    for name in FILES[1:3]:
        items += parse_blocks(name, read(root, name))
    return items + parse_failures(root)


def initial_state(root):
    """Every item is pending, except an item whose file says Status: retired. A retired
    item is a trap a script now catches (see failures.md). It stays in the state under its
    key so the number is never reused, but it is never pending review. An item whose
    file already says approved or checked was answered before it got here (a lesson the
    owner kept at /wrap or on an audit card), so it is not asked about a second time (U61)."""
    return {"version": 1, "files": FILES,
            "items": {it["key"]: {"status": it["fields"].get("Status")
                                  if it["fields"].get("Status") in ("retired", "approved", "checked") else "pending",
                                  "text": None, "updated": None}
                      for it in parse_all(root)}}


def sync(root):
    """Write <root>/taste-review/state.json: create it, or add keys it lacks, with the
    status initial_state gives them.

    Existing entries and their order are kept, including cut items whose items are gone
    from the files. New keys are appended. The one change to an existing entry: an item
    the files now mark Status: retired has only its status changed to retired (text,
    updated and fields are kept). Sync never moves an item out of retired: un-retiring
    is a manual edit of state.json. Returns the list of keys added."""
    path = root.rstrip("/") + "/taste-review/state.json"
    fresh = initial_state(root)
    try:
        with open(path, encoding="utf-8") as f:
            state = json.load(f)
    except FileNotFoundError:
        state = {"version": 1, "files": FILES, "items": {}}
    added = [k for k in fresh["items"] if k not in state["items"]]
    for k in added:
        state["items"][k] = fresh["items"][k]
    # An item retired since the state was written stops being review work: its old
    # entry (pending, or any answer) becomes retired. Nothing else is changed.
    for k, e in fresh["items"].items():
        if e["status"] == "retired" and state["items"][k]["status"] != "retired":
            state["items"][k]["status"] = "retired"  # text, updated and fields are kept
    with open(path, "w", encoding="utf-8") as f:
        f.write(json.dumps(state, indent=2) + "\n")
    return added


if __name__ == "__main__":
    args = sys.argv[1:]
    if len(args) == 2 and args[0] == "--sync":
        added = sync(args[1])
        print("added %d new item(s)" % len(added))
        sys.exit(0)
    ids_only = bool(args) and args[0] == "--ids"
    if ids_only:
        args = args[1:]
    if len(args) != 1:
        sys.exit("usage: gen-state.py [--ids | --sync] <repo-root>")
    state = initial_state(args[0])
    if ids_only:
        print("\n".join(state["items"]))
    else:
        print(json.dumps(state, indent=2))
