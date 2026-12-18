"""Compares two Critics' rankings of the same options and marks the picks they disagree on.

  python3 -I -B agents/tests/second-ranking.py <critique.md> <second ranking.md>

The first file holds the critiques and the Ranking. The second holds only a Ranking, from a fresh Critic given
the same options in the same order and told nothing about the first. A pick holds when it is a top pick in both,
and in first place in both or neither. One that doesn't is marked `Critics disagree` on its row in the first
file, and a `Second ranking:` line closes that Ranking. Only those marks and that line are ever written, so
running it again gives the same file. Exit 0 when every pick holds, 1 when the Critics disagree on one, 2 when
the two can't be compared.

Both Critics read in the same order on purpose. Eight rankings of one set, four per reading order, differed as
much within an order as across the two (CHANGELOG 2.6.0, Rivals), so what this catches is one Critic differing
from the next.
"""
import re
import sys

ROW = re.compile(r"^(\d+)\. (opt-\d+) \| ")
MARK = "Critics disagree"
CHECK = "Second ranking: "


def stop(why):
    print("second ranking: " + why, file=sys.stderr)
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
        stop("usage: second-ranking.py <critique.md> <second ranking.md>")
    texts = []
    for path in argv:
        try:
            with open(path, encoding="utf-8") as f:
                texts.append([line.rstrip() for line in f.read().splitlines()])
        except OSError as e:
            stop("can't read %s (%s)" % (path, e.strerror))
    first = [re.sub(r" \| %s$" % MARK, "", l) for l in texts[0] if not l.startswith(CHECK)]
    one, rows = ranking(first, argv[0])
    two, _ = ranking(texts[1], argv[1])
    if not one or set(one) != set(two):
        stop("the two rankings don't cover the same options: %s and %s" % (sorted(one), sorted(two)))
    split = [o for o in one if one[o][1] != two[o][1] or (one[o][0] == 1) != (two[o][0] == 1)]
    for o in split:
        first[rows[o]] += " | " + MARK
    why = "; ".join("%s is %s in the first ranking, %s in the second" % (o, said(*one[o]), said(*two[o])) for o in split)
    line = CHECK + ("%s. %s" % (MARK, why) if split else "the two Critics agree on every top pick")
    end = max(i for i, l in enumerate(first) if l.startswith("Repaints:") or i in rows.values())
    first.insert(end + 1, line)
    with open(argv[0], "w", encoding="utf-8") as f:
        f.write("\n".join(first) + "\n")
    print(line)
    return 1 if split else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
