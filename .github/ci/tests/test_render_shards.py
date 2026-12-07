"""Tests for the render shard planner and the table rebuild.

  python3 -I .github/ci/tests/test_render_shards.py
"""
import contextlib
import io
import json
import os
import random
import re
import sys
import tempfile
import unittest

CI = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, CI)
import render_shards  # noqa: E402
import render_times  # noqa: E402

SAMPLE = {"tests/a.spec.mjs": 139, "tests/b.spec.mjs": 127, "tests/c.spec.mjs": 122,
          "tests/d.spec.mjs": 105, "tests/e.spec.mjs": 94, "tests/f.spec.mjs": 90,
          "tests/g.spec.mjs": 60, "tests/h.spec.mjs": 45, "tests/i.spec.mjs": 22,
          "tests/j.spec.mjs": 12, "tests/k.spec.mjs": 7, "tests/l.spec.mjs": 2}


def loads(plans, cost):
    return [sum(cost[f] for f in p) for p in plans]


class Balance(unittest.TestCase):
    def test_sample_table_is_balanced(self):
        plans, warnings, cost = render_shards.plan(sorted(SAMPLE), SAMPLE, 3)
        self.assertEqual(warnings, [])
        load = loads(plans, cost)
        # 825 s over 3 shards: no shard more than one small file above a third.
        self.assertLessEqual(max(load), sum(load) / 3 + 12, load)
        self.assertLessEqual(max(load) - min(load), max(SAMPLE.values()), load)

    def test_longest_files_go_to_different_shards(self):
        plans, _, _ = render_shards.plan(sorted(SAMPLE), SAMPLE, 3)
        homes = [next(i for i, p in enumerate(plans) if f in p) for f in
                 ("tests/a.spec.mjs", "tests/b.spec.mjs", "tests/c.spec.mjs")]
        self.assertEqual(sorted(homes), [0, 1, 2])

    def test_random_tables_stay_within_one_file_of_even(self):
        rng = random.Random(110)
        for _ in range(200):
            n = rng.randint(1, 8)
            table = {"tests/%02d.spec.mjs" % i: rng.choice([0, 1, 5, 30, 90, 140])
                     for i in range(rng.randint(n, 30))}
            plans, _, cost = render_shards.plan(sorted(table), table, n)
            load = loads(plans, cost)
            self.assertLessEqual(max(load) - min(load), max(cost.values()), (table, n, load))

    def test_same_input_same_plan(self):
        a = render_shards.plan(sorted(SAMPLE), SAMPLE, 4)[0]
        b = render_shards.plan(sorted(SAMPLE, reverse=True), dict(reversed(list(SAMPLE.items()))), 4)[0]
        self.assertEqual(a, b)


class Missing(unittest.TestCase):
    def test_missing_file_gets_the_median_and_a_warning(self):
        files = sorted(SAMPLE) + ["tests/new.spec.mjs"]
        plans, warnings, cost = render_shards.plan(files, SAMPLE, 3)
        self.assertEqual(cost["tests/new.spec.mjs"], 75.0)  # median of SAMPLE
        self.assertEqual(len(warnings), 1)
        self.assertIn("tests/new.spec.mjs", warnings[0])
        self.assertIn("75 s", warnings[0])
        self.assertEqual(sum(p.count("tests/new.spec.mjs") for p in plans), 1)

    def test_stale_table_entries_are_ignored(self):
        plans, warnings, _ = render_shards.plan(["tests/a.spec.mjs", "tests/b.spec.mjs"], SAMPLE, 2)
        self.assertEqual(warnings, [])
        self.assertEqual(sorted(sum(plans, [])), ["tests/a.spec.mjs", "tests/b.spec.mjs"])

    def test_empty_table_plans_everything_and_warns(self):
        plans, warnings, cost = render_shards.plan(sorted(SAMPLE), {}, 5)
        self.assertEqual(len(warnings), len(SAMPLE))
        self.assertTrue(all(p for p in plans))

    def test_main_warns_in_the_job_log_and_still_succeeds(self):
        with tempfile.TemporaryDirectory() as d:
            render = os.path.join(d, "render", "tests")
            os.makedirs(render)
            for f in ["tests/a.spec.mjs", "tests/b.spec.mjs", "tests/new.spec.mjs"]:
                open(os.path.join(d, "render", f), "w").close()
            table = os.path.join(d, "times.json")
            with open(table, "w") as f:
                json.dump({"seconds": {"tests/a.spec.mjs": 10, "tests/b.spec.mjs": 20}}, f)
            out_file = os.path.join(d, "out")
            old = (render_shards.RENDER, render_shards.TABLE, os.environ.get("GITHUB_OUTPUT"))
            render_shards.RENDER, render_shards.TABLE = os.path.join(d, "render"), table
            os.environ["GITHUB_OUTPUT"] = out_file
            try:
                log = io.StringIO()
                with contextlib.redirect_stdout(log):
                    code = render_shards.main(["x", "2", "2"])
            finally:
                render_shards.RENDER, render_shards.TABLE = old[0], old[1]
                if old[2] is None:
                    del os.environ["GITHUB_OUTPUT"]
                else:
                    os.environ["GITHUB_OUTPUT"] = old[2]
            self.assertEqual(code, 0)
            self.assertRegex(log.getvalue(), r"::warning::.*tests/new\.spec\.mjs")
            with open(out_file) as f:
                self.assertRegex(f.read(), r"^files=\S")


class NeverEmpty(unittest.TestCase):
    def test_zero_cost_files_still_spread_out(self):
        table = {"tests/%d.spec.mjs" % i: 0 for i in range(6)}
        plans, _, _ = render_shards.plan(sorted(table), table, 6)
        self.assertEqual([len(p) for p in plans], [1] * 6)

    def test_one_huge_file_does_not_starve_a_shard(self):
        table = {"tests/huge.spec.mjs": 10000, "tests/a.spec.mjs": 1, "tests/b.spec.mjs": 1}
        plans, _, _ = render_shards.plan(sorted(table), table, 3)
        self.assertTrue(all(plans), plans)

    def test_random_plans_never_have_an_empty_shard(self):
        rng = random.Random(5)
        for _ in range(300):
            n = rng.randint(1, 10)
            table = {"tests/%02d.spec.mjs" % i: rng.choice([0, 0, 1, 300])
                     for i in range(rng.randint(n, n + 5))}
            plans, _, _ = render_shards.plan(sorted(table), table, n)
            self.assertTrue(all(plans), (table, n, plans))

    def test_fewer_files_than_shards_fails_instead_of_running_everything(self):
        with self.assertRaises(ValueError):
            render_shards.plan(["tests/a.spec.mjs"], SAMPLE, 2)
        with self.assertRaises(ValueError):
            render_shards.plan(sorted(SAMPLE), SAMPLE, 0)

    def test_main_rejects_a_shard_out_of_range(self):
        with contextlib.redirect_stdout(io.StringIO()):
            self.assertNotEqual(render_shards.main(["x", "5", "6"]), 0)
            self.assertNotEqual(render_shards.main(["x", "5", "0"]), 0)


class RealSuite(unittest.TestCase):
    """The committed table against the render files that exist now."""

    def playwright_files(self):
        # An independent reading of Playwright's default testMatch,
        # **/*.@(spec|test).?(c|m)[jt]s?(x), under render/ minus node_modules.
        pattern = re.compile(r"^[^/].*\.(spec|test)\.(c|m)?(j|t)s(x)?$")
        root = render_shards.RENDER
        found = []
        for folder, dirs, names in os.walk(root):
            dirs[:] = [d for d in dirs if d != "node_modules"]
            for name in names:
                rel = os.path.relpath(os.path.join(folder, name), root).replace(os.sep, "/")
                if pattern.match(name):
                    found.append(rel)
        return sorted(found)

    def test_discovery_matches_playwright_test_match(self):
        files = render_shards.spec_files()
        self.assertGreater(len(files), 20)
        self.assertEqual(files, self.playwright_files())

    def test_every_render_file_is_assigned_exactly_once(self):
        files = render_shards.spec_files()
        for shards in (4, 5, 6):
            plans, _, _ = render_shards.plan(files, render_shards.load_times(), shards)
            assigned = sum(plans, [])
            self.assertEqual(len(assigned), len(set(assigned)), shards)
            self.assertEqual(sorted(assigned), files, shards)
            self.assertTrue(all(plans), shards)

    def test_committed_table_parses_and_names_real_paths(self):
        with open(render_shards.TABLE) as f:
            table = json.load(f)
        self.assertIn("No CI job writes this file", table["note"])
        for name, seconds in table["seconds"].items():
            self.assertRegex(name, r"^tests/[\w.-]+\.spec\.mjs$")
            self.assertGreaterEqual(seconds, 0)


def result(start, seconds, slot):
    return {"startTime": start, "duration": seconds * 1000, "parallelIndex": slot, "workerIndex": slot}


class Rebuild(unittest.TestCase):
    REPORT = {
        "stats": {"startTime": "2026-12-07T10:00:00.000Z"},
        "suites": [
            # A serial file: its beforeAll (30 s) is in no duration, only in the gap before its 2nd test.
            {"file": "tests/serial.spec.mjs", "specs": [
                {"file": "tests/serial.spec.mjs", "tests": [{"results": [result("2026-12-07T10:00:01.000Z", 0, 0)]}]},
                {"file": "tests/serial.spec.mjs", "tests": [{"results": [result("2026-12-07T10:00:31.000Z", 1, 0)]}]}]},
            {"file": "tests/plain.spec.mjs", "specs": [
                {"file": "tests/plain.spec.mjs", "tests": [{"results": [result("2026-12-07T10:00:02.000Z", 8, 1)]}]},
                {"file": "tests/plain.spec.mjs", "tests": [{"results": [result("2026-12-07T10:00:10.000Z", 5, 1)]}]}]},
        ],
    }

    def test_gaps_are_charged_to_the_file_that_waited(self):
        self.assertEqual(render_times.costs([self.REPORT]),
                         {"tests/serial.spec.mjs": 32.0, "tests/plain.spec.mjs": 15.0})

    def test_shard_reports_add_up(self):
        self.assertEqual(render_times.costs([self.REPORT, self.REPORT]),
                         {"tests/serial.spec.mjs": 64.0, "tests/plain.spec.mjs": 30.0})

    def test_rebuilt_table_round_trips_through_the_planner(self):
        with tempfile.TemporaryDirectory() as d:
            report = os.path.join(d, "r.json")
            with open(report, "w") as f:
                json.dump(self.REPORT, f)
            old = render_times.TABLE
            render_times.TABLE = os.path.join(d, "times.json")
            try:
                with contextlib.redirect_stdout(io.StringIO()):
                    self.assertEqual(render_times.main(["x", report, "--source", "test run"]), 0)
                times = render_shards.load_times(render_times.TABLE)
                with open(render_times.TABLE) as f:
                    self.assertEqual(json.load(f)["source"], "test run")
            finally:
                render_times.TABLE = old
        self.assertEqual(times, {"tests/plain.spec.mjs": 15.0, "tests/serial.spec.mjs": 32.0})

    def test_a_report_with_no_results_leaves_the_table_alone(self):
        with tempfile.TemporaryDirectory() as d:
            report = os.path.join(d, "r.json")
            with open(report, "w") as f:
                json.dump({"stats": {"startTime": "2026-12-07T10:00:00.000Z"}, "suites": []}, f)
            old = render_times.TABLE
            render_times.TABLE = os.path.join(d, "times.json")
            try:
                with contextlib.redirect_stderr(io.StringIO()):
                    self.assertEqual(render_times.main(["x", report]), 1)
                self.assertFalse(os.path.exists(render_times.TABLE))
            finally:
                render_times.TABLE = old


if __name__ == "__main__":
    unittest.main(verbosity=1)
