"""Rebuild .github/ci/render-times.json from render runs' Playwright JSON reports.

  python3 -I .github/ci/render_times.py <report.json>... [--source "<where from>"]

Each render shard on CI uploads its report as the render-report-<k> artifact.
Download every shard of one run (RELEASING.md has the command) and pass them
all. Nothing on CI runs this: the table changes only in a reviewed commit.

A file's cost is the worker time it held, not the sum of its test durations.
A serial file's beforeAll shows up in no test's duration, only as a gap on
its worker's timeline, so each result is charged from the end of the
previous result on the same worker (or the run's start) to its own end. The
gaps are worker start-up and hooks, and they land on the file that waited.
"""
import json
import os
import sys
from datetime import datetime

TABLE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "render-times.json")
NOTE = ("Worker-seconds each render spec file held on CI, from Playwright JSON reports. "
        "render_shards.py plans the render shards from it. Refresh it with render_times.py "
        "before each release (RELEASING.md). No CI job writes this file.")


def stamp(text):
    return datetime.fromisoformat(text.replace("Z", "+00:00")).timestamp()


def results(suite, file=None):
    file = suite.get("file", file)
    for spec in suite.get("specs", []):
        for test in spec.get("tests", []):
            for r in test.get("results", []):
                yield spec.get("file", file), r
    for child in suite.get("suites", []):
        yield from results(child, file)


def costs(reports):
    """Seconds per spec file, summed over every report (one per shard)."""
    total = {}
    for report in reports:
        start = stamp(report["stats"]["startTime"])
        slots = {}
        for suite in report["suites"]:
            for file, r in results(suite):
                if "startTime" not in r:
                    continue
                begin = stamp(r["startTime"])
                slots.setdefault(r.get("parallelIndex", 0), []).append((begin, begin + r["duration"] / 1000.0, file))
        for runs in slots.values():
            last = start
            for begin, end, file in sorted(runs):
                total[file] = total.get(file, 0.0) + max(0.0, end - max(last, start))
                last = max(last, end)
    return {f: round(s, 1) for f, s in sorted(total.items())}


def main(argv):
    args, source = list(argv[1:]), None
    if "--source" in args:
        i = args.index("--source")
        source = args[i + 1] if i + 1 < len(args) else None
        del args[i:i + 2]
    if not args or source == "":
        print("usage: render_times.py <report.json>... [--source \"<where from>\"]", file=sys.stderr)
        return 2
    reports = []
    for path in args:
        with open(path) as f:
            reports.append(json.load(f))
    seconds = costs(reports)
    if not seconds:
        print("no test results in %s; table left as it was" % ", ".join(args), file=sys.stderr)
        return 1
    table = {"note": NOTE, "source": source or ", ".join(os.path.basename(p) for p in args),
             "seconds": seconds}
    with open(TABLE, "w") as f:
        json.dump(table, f, indent=2)
        f.write("\n")
    print("wrote %d files, %.0f worker-s in all, to %s" % (len(seconds), sum(seconds.values()), TABLE))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
