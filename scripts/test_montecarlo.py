"""Check how montecarlo.py splits, watches and stops processes, without launching Godot."""

import contextlib
import importlib.util
import io
import subprocess
import sys
import tempfile
import unittest
from collections.abc import Sequence
from pathlib import Path
from unittest import mock

SPEC = importlib.util.spec_from_file_location(
    "montecarlo", Path(__file__).resolve().with_name("montecarlo.py")
)
assert SPEC and SPEC.loader
montecarlo = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(montecarlo)


def python(code: str) -> subprocess.Popen[bytes]:
    return subprocess.Popen([sys.executable, "-c", code])


class OptionsTest(unittest.TestCase):
    def test_default_follows_the_cpus_up_to_four(self) -> None:
        counts = [montecarlo.split_options([], cpus)[0] for cpus in (None, 1, 2, 16)]
        self.assertEqual(counts, [1, 1, 2, 4])

    def test_parts_is_taken_and_the_rest_passed_on(self) -> None:
        found = montecarlo.split_options(["levels=1-3", "parts=6", "runs=5"], 2)
        self.assertEqual(found, (6, ["levels=1-3", "runs=5"]))

    def test_bad_options_stop_before_playing(self) -> None:
        for option in ("parts=0", "parts=x", "part=1/2", "out=a", "results=a", "runs"):
            with self.subTest(option), self.assertRaises(SystemExit):
                montecarlo.split_options([option], 4)


class RunTest(unittest.TestCase):
    def run_with(self, share_code: str) -> tuple[int, list[list[str]]]:
        """Run two parts whose Godot is a line of Python; `out` is the share's file."""
        started: list[list[str]] = []
        self.processes: list[subprocess.Popen[bytes]] = []

        def start(
            _godot: str, options: Sequence[str], _home: Path, log: Path | None = None
        ) -> subprocess.Popen[bytes]:
            started.append(list(options))
            out = next((o[4:] for o in options if o.startswith("out=")), "")
            code = share_code if out else "pass"
            if log:
                log.touch()
            self.processes.append(python(f"out = {out!r}\n{code}"))
            return self.processes[-1]

        with (
            tempfile.TemporaryDirectory() as folder,
            mock.patch.object(montecarlo, "start", start),
            contextlib.redirect_stderr(io.StringIO()),
        ):
            code = montecarlo.run("godot", 2, ["runs=4"], Path(folder))
        return code, started

    def test_every_share_is_played_then_printed_once(self) -> None:
        code, started = self.run_with("open(out, 'w').close()")
        self.assertEqual(code, 0)
        self.assertEqual([o[1] for o in started[:2]], ["part=1/2", "part=2/2"])
        self.assertEqual(len(started), 3)
        self.assertTrue(started[2][1].startswith("results="))
        self.assertEqual(started[2][1].count("part-"), 2)

    def test_a_failed_share_stops_the_others_and_prints_no_table(self) -> None:
        code, started = self.run_with(
            "import sys, time\nif 'part-1' in out: sys.exit(3)\ntime.sleep(60)"
        )
        self.assertEqual((code, len(started)), (1, 2))
        self.assertTrue(all(p.returncode for p in self.processes))

    def test_a_script_error_in_a_share_prints_no_table(self) -> None:
        code, started = self.run_with(
            "open(out, 'w').close()\n"
            "open(out[:-3] + 'log', 'w').write('SCRIPT ERROR: Invalid call')"
        )
        self.assertEqual((code, len(started)), (1, 2))

    def test_a_share_that_saves_nothing_prints_no_table(self) -> None:
        code, started = self.run_with("pass")
        self.assertEqual((code, len(started)), (1, 2))


if __name__ == "__main__":
    unittest.main()
