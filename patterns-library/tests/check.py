"""The entry check: every Patterns Library entry has the shape the answer contract needs.

It checks the shape, not the truth: whether a quote is really on the page is checked
by reading the page, and the verified date says when.

Run: python3 -I patterns-library/tests/check.py
"""
import os
import re
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SECTIONS = ["Recommendation by context", "Default rule", "Claims", "Disagreements", "Terms that trip people up"]
FRONT = ["id", "answers", "contexts", "sources", "verified"]


def read(p):
    with open(p, encoding="utf-8") as f:
        return f.read()


def table_rows(text, heading):
    """Rows of the first table under a ## or ### heading, as lists of cells (header row dropped)."""
    m = re.search(r"^#{2,3} " + re.escape(heading) + r"\s*$", text, flags=re.M)
    if not m:
        return []
    rest = text[m.end():]
    nxt = re.search(r"^#{2,3} ", rest, flags=re.M)
    block = rest[: nxt.start()] if nxt else rest
    lines = [l for l in block.splitlines() if l.startswith("|")]
    rows = []
    for l in lines[1:]:
        if re.fullmatch(r"[|: -]+", l):
            continue
        cells = [c.strip() for c in re.split(r"(?<!\\)\|", l)[1:-1]]
        rows.append(cells)
    return rows


def sources(text):
    """ID -> verified cell, from sources.md."""
    out = {}
    rows = [l for l in text.splitlines() if l.startswith("| `")]
    head = next(l for l in text.splitlines() if l.startswith("| ID"))
    cols = [c.strip() for c in head.split("|")[1:-1]]
    vi = cols.index("Verified")
    for l in rows:
        cells = [c.strip() for c in l.split("|")[1:-1]]
        out[cells[0].strip("`")] = cells[vi]
    return out


def problems(entry_text, srcs):
    bad = []
    fm = re.match(r"^---\n(.*?)\n---\n", entry_text, flags=re.S)
    if not fm:
        return ["no front matter"]
    for k in FRONT:
        if not re.search(r"^" + k + r":", fm.group(1), flags=re.M):
            bad.append("front matter has no " + k)
    for s in SECTIONS:
        if not re.search(r"^#{2,3} " + re.escape(s) + r"\s*$", entry_text, flags=re.M):
            bad.append("no section: " + s)
    named = set(re.findall(r"`([a-z0-9.-]+)`", entry_text))
    listed = re.search(r"^sources:\s*\[(.*?)\]", fm.group(1), flags=re.M)
    if listed:
        named |= {x.strip() for x in listed.group(1).split(",") if x.strip()}
    for sid in sorted(named):
        if re.fullmatch(r"[a-z0-9]+(?:[.-][a-z0-9]+)+", sid) and sid not in srcs:
            bad.append("cites a source sources.md doesn't list: " + sid)
    claims = table_rows(entry_text, "Claims")
    if not claims:
        bad.append("Claims has no rows")
    for c in claims:
        if len(c) < 6:
            bad.append("claim " + (c[0] if c else "?") + " has no date column")
            continue
        if not c[4]:
            bad.append("claim " + c[0] + " has an empty date")
        if '"' not in c[5]:
            bad.append("claim " + c[0] + " has no verbatim quote")
    for r in table_rows(entry_text, "Recommendation by context"):
        if len(r) < 3:
            continue
        for sid in re.findall(r"`([a-z0-9.-]+)`", r[2]):
            if srcs.get(sid, "").startswith("not verified"):
                bad.append("recommends from a source that is not verified: " + sid)
    return bad


def main():
    srcs = sources(read(os.path.join(ROOT, "sources.md")))
    passed = failed = 0

    def check(name, ok):
        nonlocal passed, failed
        print(("PASS " if ok else "FAIL ") + name)
        if ok:
            passed += 1
        else:
            failed += 1

    edir = os.path.join(ROOT, "entries")
    entries = sorted(f for f in os.listdir(edir) if f.endswith(".md"))
    check("there is at least one entry", len(entries) > 0)
    for f in entries:
        text = read(os.path.join(edir, f))
        bad = problems(text, srcs)
        check(f + " passes" + ("" if not bad else ": " + "; ".join(bad)), not bad)
        fid = re.search(r"^id:\s*(\S+)", text, flags=re.M)
        check(f + " id matches its file name", bool(fid) and fid.group(1) + ".md" == f)

    # Planted entries, so the check can't pass by never looking.
    good = read(os.path.join(edir, entries[0])) if entries else ""
    planted = {
        "a missing terms section": good.replace("## Terms that trip people up", "## Words"),
        "a source sources.md doesn't list": good.replace("`wcag-2.2` |", "`wcag-9.9` |", 1),
        "a claim with no quote": re.sub(r"(\| 4 \|.*\| )\"[^|]*\|\s*$", r"\1no quote here |", good, count=1, flags=re.M),
        "a recommendation from a source not verified": good.replace(
            "| Android app | **48 × 48 dp** | `android-a11y`", "| Android app | **48 × 48 dp** | `material-3`", 1),
        "no front matter verified line": good.replace("\nverified: ", "\nchecked: ", 1),
    }
    for name, text in planted.items():
        check("refuses " + name, text != good and bool(problems(text, srcs)))
    # The citation check (cite.py): what a SPEC or a critique writes when it cites an entry.
    import importlib.util
    sys.dont_write_bytecode = True  # no __pycache__ beside cite.py
    spec = importlib.util.spec_from_file_location("cite", os.path.join(ROOT, "cite.py"))
    cite = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(cite)
    ok_line = "Library: touch-target-size | 44 × 44 pt | apple-hig-a11y, verified 2026-12-07"
    check("cite: accepts a line copied from the entry", cite.check_line(ok_line) == [])
    check("cite: accepts the mobile web AA value from wcag-2.2",
          cite.check_line("Library: touch-target-size | 24 × 24 CSS px | wcag-2.2, verified 2026-12-07") == [])
    bad_lines = {
        "a value the entry doesn't recommend": ok_line.replace("44 × 44 pt", "40 × 40 pt"),
        "a source not on the value's row": ok_line.replace("apple-hig-a11y", "wcag-2.2"),
        "a date that isn't the entry's verified date": ok_line.replace("2026-12-07", "2026-12-08"),
        "an entry that doesn't exist": ok_line.replace("touch-target-size", "tap-size"),
        "a line not in the form": "Library: touch-target-size, 44pt",
    }
    for name, line in bad_lines.items():
        check("cite: refuses " + name, line != ok_line and bool(cite.check_line(line)))
    # The wiring: who reads the library before giving a value.
    repo = os.path.dirname(ROOT)
    for rel, words in [("commands/eames.md", "look it up in the Patterns Library"),
                       ("commands/rand.md", "look it up in the Patterns Library"),
                       ("commands/design-director.md", "look it up in the Patterns Library"),
                       ("agents/critic.md", "look it up in the Patterns Library"),
                       ("disciplines/spec-writing.md", "The Patterns Library, `~/.claude/atelier/patterns-library/`")]:
        path = os.path.join(repo, rel)
        check(rel + " sends a standard to the library", os.path.isfile(path) and words in read(path))
    check("no em dashes in the library",
          all(chr(0x2014) not in read(os.path.join(dp, fn))
              for dp, _, fns in os.walk(ROOT) for fn in fns if fn.endswith(".md")))

    print("patterns-library: %d pass, %d fail" % (passed, failed))
    return 0 if failed == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
