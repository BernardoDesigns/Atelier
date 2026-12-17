"""Compares two rankings of the same options, read in opposite orders, and marks what the order swayed.

  python3 -I -B agents/tests/order-check.py <critique.md> <reversed ranking.md>

The first file holds the critiques and the Ranking from options read in id order. The second holds only a
Ranking, from a fresh Critic that read them in reverse. A pick holds when it is a top pick in both, and in first
place in both or neither. One that doesn't is marked `unstable` on its row in the first file, and an
`Order check:` line closes that Ranking. Only those marks and that line are ever written, so running it again
gives the same file. Exit 0 when every pick holds, 1 when one is unstable, 2 when the two can't be compared.
"""
import re
import sys

ROW = re.compile(r"^(\d+)\. (opt-\d+) \| ")
CHECK = "Order check: "


def stop(why):
    print("order check: " + why, file=sys.stderr)
    sys.exit(2)


def ranking(lines, name):
    """{option: (place, top pick)} and the line numbers of its rows, from the Ranking section."""
    if lines.count("## Ranking") != 1:
        stop("%s needs exactly one Ranking section" % name)
    picks, rows = {}, {}
    for i in range(lines.index("## Ranking") + 1, len(lines)):
        if lines[i].startswith("#"):
            break
        m = ROW.match(lines[i])
        if m:
            picks[m[2]] = (len(picks) + 1, "top pick" in lines[i].split(" | ")[4:])
            rows[m[2]] = i
    return picks, rows


def said(place, top):
    return "%s%s" % (place, " and a top pick" if top else ", not a top pick")


def main(argv):
    if len(argv) != 2:
        stop("usage: order-check.py <critique.md> <reversed ranking.md>")
    texts = []
    for path in argv:
        try:
            with open(path, encoding="utf-8") as f:
                texts.append([line.rstrip() for line in f.read().splitlines()])
        except OSError as e:
            stop("can't read %s (%s)" % (path, e.strerror))
    first = [re.sub(r" \| unstable$", "", l) for l in texts[0] if not l.startswith(CHECK)]
    there, rows = ranking(first, argv[0])
    back, _ = ranking(texts[1], argv[1])
    if not there or set(there) != set(back):
        stop("the two rankings don't cover the same options: %s and %s" % (sorted(there), sorted(back)))
    swayed = [o for o in there if there[o][1] != back[o][1] or (there[o][0] == 1) != (back[o][0] == 1)]
    for o in swayed:
        first[rows[o]] += " | unstable"
    why = "; ".join("%s is %s in id order, %s reversed" % (o, said(*there[o]), said(*back[o])) for o in swayed)
    line = CHECK + ("unstable. %s" % why if swayed else "every top pick holds in both orders")
    end = max(i for i, l in enumerate(first) if l.startswith("Repaints:") or i in rows.values())
    first.insert(end + 1, line)
    with open(argv[0], "w", encoding="utf-8") as f:
        f.write("\n".join(first) + "\n")
    print(line)
    return 1 if swayed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
