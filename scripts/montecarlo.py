"""Play the campaign Monte Carlo battles over parallel Godot processes.

    mise exec -- balance_ai/.venv/bin/python scripts/montecarlo.py levels=1-10 runs=100

Takes the options of tests/helpers/campaign_montecarlo_cli.gd and prints the same tables as
one process would: every battle has its own fixed seed, so where it runs does not matter.
parts=N sets the number of processes. The default is the CPU count, at most 4. Import the
project first.
"""

import contextlib
import os
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import time
from collections.abc import Sequence
from pathlib import Path
from types import FrameType

ROOT = Path(__file__).resolve().parents[1]
CLI = "tests/helpers/campaign_montecarlo_cli.gd"
MAX_PARTS = 4
INTERNAL = ("part=", "out=", "results=")


def split_options(args: Sequence[str], cpus: int | None) -> tuple[int, list[str]]:
    """The number of processes, and the options to pass on to Godot."""
    parts = max(1, min(cpus or 1, MAX_PARTS))
    options = []
    for arg in args:
        if "=" not in arg or arg.startswith(INTERNAL):
            sys.exit(f"Unknown option: {arg}")
        if arg.startswith("parts="):
            if not re.fullmatch(r"parts=[1-9][0-9]*", arg):
                sys.exit(f"parts must be a positive number, not {arg[6:]!r}")
            parts = int(arg[6:])
        else:
            options.append(arg)
    return parts, options


def find_godot() -> str:
    """mise links Godot under its release name on Linux, and as godot on macOS."""
    found = shutil.which("godot")
    for folder in os.get_exec_path():
        found = found or next(map(str, sorted(Path(folder).glob("Godot_v*"))), None)
    if not found:
        sys.exit("Godot not found; run this through mise exec")
    return found


def start(
    godot: str, options: Sequence[str], home: Path, log: Path | None = None
) -> subprocess.Popen[bytes]:
    """Start the CLI with an empty home, so it cannot reach a player's save."""
    folders = {
        "HOME": home,
        "XDG_DATA_HOME": home / "data",
        "XDG_CONFIG_HOME": home / "config",
        "XDG_CACHE_HOME": home / "cache",
    }
    for folder in folders.values():
        folder.mkdir(parents=True, exist_ok=True)
    env = os.environ | {name: str(folder) for name, folder in folders.items()}
    command = [godot, "--headless", "--no-header", "-s", CLI, "--", *options]
    with log.open("wb") if log else contextlib.nullcontext() as output:
        return subprocess.Popen(
            command,
            cwd=ROOT,
            env=env,
            stdin=subprocess.DEVNULL,
            stdout=output,
            stderr=subprocess.STDOUT if output else None,
        )


def wait(processes: Sequence[subprocess.Popen[bytes]]) -> bool:
    """Wait for every process, but kill the rest as soon as one fails."""
    try:
        while any(process.poll() is None for process in processes):
            if any(process.returncode for process in processes):
                return False
            time.sleep(0.05)
        return not any(process.returncode for process in processes)
    finally:
        for process in processes:
            if process.poll() is None:
                process.kill()
                process.wait()


def run(godot: str, parts: int, options: Sequence[str], folder: Path) -> int:
    paths = [folder / f"part-{number}.bin" for number in range(1, parts + 1)]
    processes: list[subprocess.Popen[bytes]] = []
    try:
        for number, path in enumerate(paths, 1):
            share = [*options, f"part={number}/{parts}", f"out={path}"]
            home, log = folder / f"home-{number}", path.with_suffix(".log")
            processes.append(start(godot, share, home, log))
    finally:
        # Also reached when a start fails or is interrupted: never leave one running.
        played = len(processes) == parts and wait(processes)
        if not played:
            for process in processes:
                process.kill()
                process.wait()
    logs = [
        path.with_suffix(".log").read_text(encoding="utf-8", errors="replace")
        for path in paths[: len(processes)]
    ]
    print("".join(logs), end="", file=sys.stderr)
    # Godot exits normally after a script error, but the battle it hit is not to be trusted.
    broken = any("SCRIPT ERROR" in log for log in logs)
    if not played or broken or not all(path.exists() for path in paths):
        print("A Godot process failed, so there is no table.", file=sys.stderr)
        return 1
    results = "results=" + ",".join(map(str, paths))
    return 0 if wait([start(godot, [*options, results], folder / "home")]) else 1


def _interrupt(number: int, _frame: FrameType | None) -> None:
    sys.exit(128 + number)  # Unwinds through the cleanup in run() and main().


def main(args: Sequence[str]) -> int:
    for number in (signal.SIGINT, signal.SIGTERM, signal.SIGHUP):
        signal.signal(number, _interrupt)
    parts, options = split_options(args, os.cpu_count())
    folder = Path(tempfile.mkdtemp(prefix="bastion-montecarlo-"))
    try:
        return run(find_godot(), parts, options, folder)
    finally:
        shutil.rmtree(folder, ignore_errors=True)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
