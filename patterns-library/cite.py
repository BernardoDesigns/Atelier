"""The citation check: a `Library:` line names a real entry, a value it recommends, and a source it uses.

Anywhere an agent cites the library (a SPEC, a critique), it writes one line:

    Library: <entry id> | <value> | <source id>, verified <yyyy-mm-dd>

The line passes only when:
  - entries/<entry id>.md exists
  - <value> is one of the bold values in that entry's Recommendation by context table,
    on a row whose Source cell names <source id>
  - <yyyy-mm-dd> is the entry's own `verified` date, so a stale or made-up date is caught

spec_gate.py and the critique validator both load this one file. Standard library only.

Run: python3 -I patterns-library/cite.py "<the Library: line>" [more lines ...]
It prints one line per problem and exits 1, or exits 0 when every line passes.
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.abspath(__file__))
CITE_RE = re.compile(r"Library: (?P<id>[a-z0-9][a-z0-9-]*) \| (?P<value>[^|]+?) \| "
                     r"(?P<source>[a-z0-9][a-z0-9.-]*), verified (?P<date>\d{4}-\d{2}-\d{2})")
FORM = "write it as Library: <entry id> | <value> | <source id>, verified <yyyy-mm-dd>"


def _front(text):
    m = re.match(r"---\n(.*?)\n---\n", text, flags=re.S)
    return m.group(1) if m else ""


def _recommendations(text):
    """(value, sources) pairs from the Recommendation by context table: each bold value with its row's source IDs."""
    m = re.search(r"^## Recommendation by context\s*$", text, flags=re.M)
    if not m:
        return []
    rest = text[m.end():]
    nxt = re.search(r"^## ", rest, flags=re.M)
    block = rest[: nxt.start()] if nxt else rest
    pairs = []
    for line in block.splitlines()[2:]:
        if not line.startswith("|") or re.fullmatch(r"[|: -]+", line):
            continue
        cells = [c.strip() for c in line.split("|")[1:-1]]
        if len(cells) < 3:
            continue
        sources = re.findall(r"`([a-z0-9][a-z0-9.-]*)`", cells[2])
        for value in re.findall(r"\*\*(.+?)\*\*", cells[1]):
            pairs.append((value.strip(), sources))
    return pairs


def check_line(line, root=ROOT):
    """Problems with one Library: line, as a list of strings. Empty means it passes."""
    line = line.strip()
    m = CITE_RE.fullmatch(line)
    if not m:
        return [f"{FORM}: {line}"]
    entry = os.path.join(root, "entries", m.group("id") + ".md")
    if not os.path.isfile(entry):
        return [f"no library entry {m.group('id')} (patterns-library/entries/{m.group('id')}.md): {line}"]
    with open(entry, encoding="utf-8") as f:
        text = f.read()
    problems = []
    verified = re.search(r"^verified: (\S+)", _front(text), flags=re.M)
    if not verified or verified.group(1) != m.group("date"):
        problems.append(f"the entry {m.group('id')} was verified {verified.group(1) if verified else 'never'},"
                        f" not {m.group('date')}: {line}")
    pairs = _recommendations(text)
    rows = [s for v, s in pairs if v == m.group("value")]
    if not rows:
        values = "; ".join(sorted({v for v, _ in pairs}))
        problems.append(f"{m.group('value')} is not a value the entry {m.group('id')} recommends ({values}): {line}")
    elif not any(m.group("source") in s for s in rows):
        named = ", ".join(sorted({x for s in rows for x in s}))
        problems.append(f"the entry gives {m.group('value')} from {named}, not {m.group('source')}: {line}")
    return problems


def main(argv):
    if len(argv) < 2:
        print('usage: cite.py "<Library: line>" [more lines ...]')
        print("Accepts: one or more lines, each " + FORM[len("write it as "):] + ".")
        return 2
    problems = [p for line in argv[1:] for p in check_line(line)]
    for p in problems:
        print("Library: " + p)
    if problems:
        print("Accepts: a line copied from an entry: its id, a bold value from its Recommendation by context"
              " table, a source on that row, and the entry's verified date.")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
