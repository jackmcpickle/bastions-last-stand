"""Run every GUT test file, split over parallel Godot processes, and check the logs.

    uv run --project balance_ai --locked python scripts/run_gut.py /path/to/godot

GUT_PARTS sets the number of processes. The default is the CPU count, at most 4. Each
process gets its own empty home, because tests write fixed names under user:// and must
never see a player's save. The files of a part depend only on the file names, WEIGHTS and
the number of parts, so a run can be repeated. Import the project first.
"""

import os
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import time
import xml.etree.ElementTree as ET
from collections.abc import Mapping, Sequence
from dataclasses import dataclass
from pathlib import Path
from types import FrameType

ROOT = Path(__file__).resolve().parents[1]
RESULTS = ROOT / "results"
MAX_PARTS = 4
# Rough seconds for the slow files. They only balance the parts: a missing or outdated
# entry makes a run slower, never wrong. Each run prints its slowest files for updates,
# without the time spent in before_all.
WEIGHTS = {
    "test_campaign_skill_level_7": 17.0,
    "test_campaign_wall_builder": 18.0,
    "test_campaign_wall_builder_middle": 15.0,
    "test_campaign_ui": 12.0,
    "test_campaign_skill_level_10": 11.0,
    "test_battle_rules": 13.0,
    "test_quick_play_skill": 10.5,
    "test_campaign_economy": 9.0,
    "test_campaign_strategies": 9.0,
    "test_omens": 8.5,
    "test_campaign_skill_level_4": 7.5,
    "test_campaign_guide_walled": 5.5,
    "test_campaign_guide_open": 5.0,
    "test_tower_bench": 4.5,
    "test_portrait_menus": 4.0,
    "test_comic_player": 3.0,
    "test_siege_scenarios": 2.7,
    "test_campaign_talents": 2.5,
    "test_comic_story": 2.0,
    "test_credits": 2.0,
    "test_full_game": 1.5,
    "test_talents_in_battle": 1.5,
    "test_demo": 1.2,
    "test_defense_wheel": 1.0,
}
DEFAULT_WEIGHT = 0.2

ANSI = re.compile(r"\x1b\[[0-9;]*m")
PROBLEM = re.compile(r"SCRIPT ERROR:|WARNING|ERROR:")
# GUT verifies the deliberately missing boss error in the roster test.
EXPECTED_ERROR = "ERROR: Unknown enemy type: swarm_queen"


@dataclass
class Part:
    number: int
    files: list[str]
    process: subprocess.Popen[bytes]
    start: float
    seconds: float = 0.0

    @property
    def log(self) -> Path:
        return RESULTS / f"gut-{self.number}.log"

    @property
    def report(self) -> Path:
        return RESULTS / f"gut-{self.number}.xml"


def part_count(environ: Mapping[str, str], cpus: int | None) -> int:
    chosen = environ.get("GUT_PARTS", "")
    if not chosen:
        return max(1, min(cpus or 1, MAX_PARTS))
    if not re.fullmatch(r"[1-9][0-9]*", chosen):
        sys.exit(f"GUT_PARTS must be a positive number, not {chosen!r}")
    return int(chosen)


def find_tests(root: Path) -> list[str]:
    """The files GUT finds with the directory, prefix and suffix in .gutconfig.json."""
    return sorted(
        path.relative_to(root).as_posix()
        for path in (root / "tests").rglob("test_*.gd")
    )


def split(files: Sequence[str], count: int) -> list[list[str]]:
    """Give each file, slowest first, to the part with the least work so far."""
    parts: list[list[str]] = [[] for _ in range(min(count, len(files)))]
    loads = [0.0] * len(parts)
    weights = {name: WEIGHTS.get(Path(name).stem, DEFAULT_WEIGHT) for name in files}
    for name in sorted(files, key=lambda name: (-weights[name], name)):
        lightest = loads.index(min(loads))
        parts[lightest].append(name)
        loads[lightest] += weights[name]
    return parts


def lines_of(log: str) -> list[str]:
    return [ANSI.sub("", line).rstrip() for line in log.splitlines()]


def total(lines: Sequence[str], name: str) -> int:
    """A count from GUT's run summary, or 0 when GUT did not get that far."""
    found = [re.fullmatch(rf"{name}\s+(\d+)", line) for line in lines]
    return next((int(match[1]) for match in reversed(found) if match), 0)


def last_running(lines: Sequence[str]) -> str:
    """The last file and test GUT named, for a part that stopped early."""
    file = test = ""
    for line in lines:
        if re.fullmatch(r"res://tests/\S+\.gd", line):
            file, test = line, ""
        elif line.startswith("* test_"):
            test = line[2:]
    return " ".join(filter(None, [file, test])) or "startup"


def part_problems(files: Sequence[str], returncode: int, log: str) -> list[str]:
    """Why one part fails the check, apart from the count of the expected error."""
    lines = lines_of(log)
    problems = []
    scripts = total(lines, "Scripts")
    if not scripts:
        problems.append(f"GUT did not finish; last running: {last_running(lines)}")
    elif scripts != len(files):
        problems.append(f"ran {scripts} of {len(files)} test files")
    if returncode < 0:
        problems.append(f"Godot was killed by signal {-returncode}")
    elif returncode:
        problems.append(f"Godot exited with {returncode}")
    if not total(lines, "Passing Tests"):
        problems.append("no passing tests")
    problems += [
        f"unexpected log line: {line}"
        for line in lines
        if PROBLEM.search(line) and line != EXPECTED_ERROR
    ]
    return problems


def read_report(path: Path) -> tuple[list[str], dict[str, float]]:
    """Failed tests, and seconds per file, from GUT's JUnit file."""
    try:
        suites = list(ET.parse(path).getroot().iter("testsuite"))
    except (OSError, ET.ParseError):
        return [], {}  # GUT stopped early, which part_problems reports.
    failed = []
    seconds = {}
    for suite in suites:
        name = suite.get("name", "")
        cases = list(suite.iter("testcase"))
        seconds[name] = sum(float(case.get("time", 0)) for case in cases)
        failed += [
            f"{name}: {case.get('name')}"
            for case in cases
            if case.find("failure") is not None
        ]
    return failed, seconds


def private_env(home: Path) -> dict[str, str]:
    """An empty home. Godot keeps user:// under HOME on macOS and XDG folders on Linux."""
    env = dict(os.environ)
    for name, folder in {
        "HOME": home,
        "XDG_DATA_HOME": home / "data",
        "XDG_CONFIG_HOME": home / "config",
        "XDG_CACHE_HOME": home / "cache",
    }.items():
        folder.mkdir(parents=True, exist_ok=True)
        env[name] = str(folder)
    return env


def start(godot: str, number: int, files: list[str], home: Path) -> Part:
    command = [godot, "--headless", "-s", "addons/gut/gut_cmdln.gd", "-gdir="]
    command.append("-gtest=" + ",".join(f"res://{name}" for name in files))
    command.append(f"-gjunit_xml_file=res://results/gut-{number}.xml")
    command.append("-gexit")
    with (RESULTS / f"gut-{number}.log").open("wb") as log:
        # Its own session, so stop() also reaches anything Godot starts.
        process = subprocess.Popen(
            command,
            cwd=ROOT,
            env=private_env(home),
            stdin=subprocess.DEVNULL,
            stdout=log,
            stderr=subprocess.STDOUT,
            start_new_session=True,
        )
    return Part(number, files, process, time.monotonic())


def stop(parts: Sequence[Part]) -> None:
    """Kill the parts still running, and say where each one was in case it hung."""
    for part in parts:
        if part.process.poll() is None:
            os.killpg(part.process.pid, signal.SIGKILL)
            part.process.wait()
            log = part.log.read_text(encoding="utf-8", errors="replace")
            running = last_running(lines_of(log))
            print(f"STOPPED part {part.number}; last running: {running}", flush=True)


def finish(part: Part) -> tuple[list[str], str]:
    """Print the log of a finished part and return its problems and log."""
    part.seconds = time.monotonic() - part.start
    log = part.log.read_text(encoding="utf-8", errors="replace")
    print(f"\n===== GUT part {part.number} =====\n{log}", flush=True)
    return part_problems(part.files, part.process.returncode, log), log


def run(godot: str, splits: Sequence[list[str]], homes: Path) -> int:
    parts: list[Part] = []
    problems: list[str] = []
    logs: dict[int, str] = {}
    try:
        for number, files in enumerate(splits, 1):
            parts.append(start(godot, number, files, homes / str(number)))
        while len(logs) < len(parts):
            time.sleep(0.05)
            for part in parts:
                if part.number not in logs and part.process.poll() is not None:
                    found, logs[part.number] = finish(part)
                    problems += [f"part {part.number}: {text}" for text in found]
    finally:
        stop(parts)

    (RESULTS / "gut.log").write_text("".join(logs[part.number] for part in parts))
    expected = sum(lines_of(log).count(EXPECTED_ERROR) for log in logs.values())
    if expected != 1:
        problems.append(f"expected '{EXPECTED_ERROR}' once, found it {expected} times")
    return summarize(parts, logs, problems)


def summarize(parts: list[Part], logs: dict[int, str], problems: list[str]) -> int:
    failed: list[str] = []
    seconds: dict[str, float] = {}
    passing = 0
    print("\n===== GUT summary =====")
    for part in parts:
        names, times = read_report(part.report)
        failed += [f"part {part.number}: {name}" for name in names]
        seconds |= times
        count = total(lines_of(logs[part.number]), "Passing Tests")
        passing += count
        print(
            f"part {part.number}: {len(part.files)} files, {count} passing tests, "
            f"{part.seconds:.1f} s"
        )
    slowest = sorted(seconds.items(), key=lambda item: -item[1])[:5]
    listed = ", ".join(f"{Path(name).stem} {time:.1f}" for name, time in slowest)
    print(f"Slowest files in seconds: {listed}")
    if failed or problems:
        for name in failed:
            print(f"FAILED {name}")
        for problem in problems:
            print(f"PROBLEM {problem}")
        return 1
    print(f"All {passing} tests in {sum(len(p.files) for p in parts)} files passed.")
    return 0


def _interrupt(number: int, _frame: FrameType | None) -> None:
    sys.exit(128 + number)  # Unwinds through the cleanup in run() and main().


def main(godot: str) -> int:
    for number in (signal.SIGINT, signal.SIGTERM, signal.SIGHUP):
        signal.signal(number, _interrupt)
    files = find_tests(ROOT)
    if not files:
        sys.exit("No test files found")
    RESULTS.mkdir(exist_ok=True)
    for old in RESULTS.glob("gut-*"):
        old.unlink()  # A stale report must not hide a crash.
    splits = split(files, part_count(os.environ, os.cpu_count()))
    print(f"Running {len(files)} test files in {len(splits)} parts", flush=True)
    homes = Path(tempfile.mkdtemp(prefix="bastion-gut-"))
    try:
        return run(godot, splits, homes)
    finally:
        shutil.rmtree(homes, ignore_errors=True)


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit("Usage: run_gut.py GODOT")
    sys.exit(main(sys.argv[1]))
