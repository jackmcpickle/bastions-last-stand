"""Check how run_gut.py splits files and judges logs, without launching Godot."""

import contextlib
import importlib.util
import io
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

SPEC = importlib.util.spec_from_file_location(
    "run_gut", Path(__file__).resolve().with_name("run_gut.py")
)
assert SPEC and SPEC.loader
run_gut = importlib.util.module_from_spec(SPEC)
sys.modules["run_gut"] = run_gut  # Dataclasses look up their module while loading.
SPEC.loader.exec_module(run_gut)

PASSED = """res://tests/unit/test_a.gd
\x1b[0m* test_one
ERROR: Unknown enemy type: swarm_queen
Totals
------
Scripts               2
Tests                 3
Passing Tests         3
"""


class PartCountTest(unittest.TestCase):
    def test_default_follows_the_cpus_up_to_four(self) -> None:
        counts = [run_gut.part_count({}, cpus) for cpus in (None, 1, 2, 4, 16)]
        self.assertEqual(counts, [1, 1, 2, 4, 4])

    def test_environment_overrides_the_cap(self) -> None:
        self.assertEqual(run_gut.part_count({"GUT_PARTS": "6"}, 2), 6)

    def test_invalid_count_stops_the_check(self) -> None:
        for value in ("0", "-1", "two"):
            with self.assertRaises(SystemExit):
                run_gut.part_count({"GUT_PARTS": value}, 8)


class SplitTest(unittest.TestCase):
    def test_every_file_runs_exactly_once(self) -> None:
        files = run_gut.find_tests(run_gut.ROOT)
        for count in (1, 2, 3, 4, 7):
            parts = run_gut.split(files, count)
            self.assertEqual(sorted(name for part in parts for name in part), files)
            self.assertEqual(len(parts), count)
            self.assertTrue(all(parts))

    def test_no_part_is_empty_when_files_are_few(self) -> None:
        self.assertEqual(run_gut.split(["a.gd", "b.gd"], 4), [["a.gd"], ["b.gd"]])

    def test_weights_name_real_files_and_balance_the_parts(self) -> None:
        files = run_gut.find_tests(run_gut.ROOT)
        self.assertLessEqual(set(run_gut.WEIGHTS), {Path(name).stem for name in files})
        loads = [
            sum(
                run_gut.WEIGHTS.get(Path(name).stem, run_gut.DEFAULT_WEIGHT)
                for name in part
            )
            for part in run_gut.split(files, 4)
        ]
        self.assertLess(max(loads) - min(loads), 2)


class LogTest(unittest.TestCase):
    def problems(self, log: str, returncode: int = 0, files: int = 2) -> list[str]:
        return run_gut.part_problems(["test.gd"] * files, returncode, log)

    def test_clean_run_has_no_problems(self) -> None:
        self.assertEqual(self.problems(PASSED), [])

    def test_exit_code_fails_a_clean_log(self) -> None:
        self.assertEqual(self.problems(PASSED, 1), ["Godot exited with 1"])

    def test_engine_messages_fail(self) -> None:
        for line in ("SCRIPT ERROR: x", "WARNING: x", "ERROR: x", "[WARNING]: x"):
            self.assertEqual(
                self.problems(PASSED + line + "\n"), [f"unexpected log line: {line}"]
            )

    def test_missing_file_fails(self) -> None:
        self.assertEqual(self.problems(PASSED, files=3), ["ran 2 of 3 test files"])

    def test_no_passing_tests_fails(self) -> None:
        log = PASSED.replace("Passing Tests         3", "Passing Tests         0")
        self.assertEqual(self.problems(log), ["no passing tests"])

    def test_crash_names_the_test_that_was_running(self) -> None:
        found = self.problems(PASSED.split("ERROR")[0], -11)
        self.assertEqual(
            found[:2],
            [
                "GUT did not finish; last running: res://tests/unit/test_a.gd test_one",
                "Godot was killed by signal 11",
            ],
        )

    def test_stopping_a_hung_part_names_the_test_that_was_running(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            hung = subprocess.Popen(["sleep", "60"], start_new_session=True)
            part = run_gut.Part(3, ["test_a.gd"], hung, 0.0)
            with mock.patch.object(run_gut, "RESULTS", Path(folder)):
                part.log.write_text(PASSED.split("ERROR")[0])
                with contextlib.redirect_stdout(io.StringIO()) as said:
                    run_gut.stop([part])
        self.assertIsNotNone(hung.poll())
        self.assertEqual(
            said.getvalue(),
            "STOPPED part 3; last running: res://tests/unit/test_a.gd test_one\n",
        )

    def test_report_lists_failed_tests(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "report.xml"
            path.write_text(
                '<testsuites><testsuite name="a.gd"><testcase name="test_x" time="2">'
                "<failure>no</failure></testcase></testsuite></testsuites>"
            )
            self.assertEqual(
                run_gut.read_report(path), (["a.gd: test_x"], {"a.gd": 2.0})
            )


if __name__ == "__main__":
    unittest.main()
