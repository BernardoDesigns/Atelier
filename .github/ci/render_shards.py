"""Split the render suite into shards by measured time, not by test count.

  python3 -I .github/ci/render_shards.py <shards> <shard>

Finds every spec file Playwright would run under render/, reads each one's
cost in worker-seconds from .github/ci/render-times.json, and hands the files
out longest first, each to the shard with the least time so far. Ties go to
the shard with fewer files, then the lower number, so a run of zero-cost
files still spreads out and no shard is left empty. Every render job runs
this and gets the same plan, so each runs exactly its own files.

Writes `files` (this shard's spec paths, relative to render/, space
separated) to $GITHUB_OUTPUT, and the whole plan to the log and the job
summary. A spec file the table doesn't know is planned at the table's median
and named in a ::warning::; it never fails the job. The table is refreshed
by hand with render_times.py before each release (RELEASING.md).
"""
import json
import os
import re
import statistics
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
RENDER = os.path.join(ROOT, "render")
TABLE = os.path.join(HERE, "render-times.json")
WORKERS = 2
FALLBACK = 30.0  # seconds, only when the table is empty

# Playwright's default testMatch, **/*.@(spec|test).?(c|m)[jt]s?(x), under
# render/ (its testDir), skipping node_modules as Playwright does.
SPEC = re.compile(r"\.(spec|test)\.[cm]?[jt]sx?$")


def spec_files(render=None):
    render = render or RENDER
    found = []
    for folder, dirs, names in os.walk(render):
        dirs[:] = sorted(d for d in dirs if d != "node_modules")
        rel = os.path.relpath(folder, render)
        for name in names:
            if SPEC.search(name):
                found.append(name if rel == "." else "%s/%s" % (rel.replace(os.sep, "/"), name))
    return sorted(found)


def load_times(path=None):
    with open(path or TABLE) as f:
        return {k: float(v) for k, v in json.load(f)["seconds"].items()}


def plan(files, times, shards):
    """Return (one sorted file list per shard, warnings, cost per file)."""
    if shards < 1:
        raise ValueError("need at least one shard, got %d" % shards)
    if len(files) < shards:
        raise ValueError("%d spec files can't fill %d shards; a shard with no files "
                         "would run the whole suite" % (len(files), shards))
    median = statistics.median(times.values()) if times else FALLBACK
    warnings, cost = [], {}
    for f in files:
        if f in times:
            cost[f] = times[f]
        else:
            cost[f] = median
            warnings.append("render-times.json has no time for %s, so it is planned at the "
                            "median, %.0f s. Refresh the table (RELEASING.md)." % (f, median))
    load, picked = [0.0] * shards, [[] for _ in range(shards)]
    for f in sorted(files, key=lambda f: (-cost[f], f)):
        k = min(range(shards), key=lambda i: (load[i], len(picked[i]), i))
        load[k] += cost[f]
        picked[k].append(f)
    return [sorted(p) for p in picked], warnings, cost


def main(argv):
    if len(argv) != 3 or not (argv[1].isdigit() and argv[2].isdigit()):
        print("usage: render_shards.py <shards> <shard>", file=sys.stderr)
        return 2
    shards, shard = int(argv[1]), int(argv[2])
    if not 1 <= shard <= shards:
        print("::error::shard %d is outside 1..%d" % (shard, shards))
        return 2
    try:
        plans, warnings, cost = plan(spec_files(), load_times(), shards)
    except (OSError, ValueError, KeyError) as e:
        print("::error::render shard plan failed: %s" % e)
        return 1
    for w in warnings:
        print("::warning::" + w)
    lines = ["### Render shard %d of %d" % (shard, shards), "",
             "| shard | planned worker-s | about, on %d workers | files |" % WORKERS, "|---|---|---|---|"]
    for i, p in enumerate(plans, 1):
        total = sum(cost[f] for f in p)
        mark = " (this job)" if i == shard else ""
        lines.append("| %d%s | %.0f | %.0f s | %s |" % (i, mark, total, total / WORKERS,
                                                       ", ".join(f.split("/")[-1] for f in p)))
    text = "\n".join(lines) + "\n"
    print(text)
    with open(os.environ.get("GITHUB_STEP_SUMMARY", os.devnull), "a") as out:
        out.write(text)
    with open(os.environ.get("GITHUB_OUTPUT", os.devnull), "a") as out:
        out.write("files=%s\n" % " ".join(plans[shard - 1]))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
