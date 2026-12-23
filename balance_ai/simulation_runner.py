"""Runs Godot simulations and parses output."""

import json
import os
import subprocess
from collections.abc import Sequence
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from typing import Any

GODOT_PATH = "godot"
PROJECT_PATH = Path(__file__).parent.parent
MAX_PARTS = 4
# The order main.gd plays "all" in, where the first of equals is the best strategy. Its
# JSON sorts the names, so the order is kept here; a test compares it with main.gd.
STRATEGY_ORDER = [
    "a",
    "b",
    "c",
    "d",
    "archer_sniper",
    "archer_machine",
    "cannon_siege",
    "cannon_railgun",
    "frost_permafrost",
    "frost_cryo",
    "lightning_storm",
    "lightning_disruptor",
    "flame_hellfire",
    "flame_plasma",
    "wall_fortress",
    "wall_tar",
    "rush_aoe",
    "smash_maze",
    "sealed_ring",
    "sealed_spawns",
    "sealed_line",
    "open_detour",
]
AVERAGES = ("avg_shrine_hp", "avg_gold", "avg_killed", "avg_leaked", "avg_duration_ms")


def split_runs(count: int, seed: int, parts: int) -> list[tuple[int, int]]:
    """Share `count` runs out as (runs, first seed). Run i always uses seed + i."""
    parts = max(1, min(parts, count))
    shares = []
    for part in range(parts):
        runs = count // parts + (part < count % parts)
        shares.append((runs, seed))
        seed += runs
    return shares


def merge_strategy(parts: Sequence[dict[str, Any]]) -> dict[str, Any]:
    """Combine one strategy's results. The totals behind the averages are whole numbers,
    so rounding recovers them and the result equals a single run's."""
    runs = sum(part["runs"] for part in parts)
    merged = dict(parts[0])
    merged["runs"] = runs
    merged["wins"] = sum(part["wins"] for part in parts)
    merged["win_rate"] = merged["wins"] / runs
    for name in AVERAGES:
        merged[name] = sum(round(part[name] * part["runs"]) for part in parts) / runs
    paths: dict[str, Any] = {}
    for part in parts:
        for path, uses in part["upgrade_path_counts"].items():
            paths[path] = paths.get(path, 0) + uses
    merged["upgrade_path_counts"] = paths
    return merged


def merge_results(parts: Sequence[dict[str, Any]]) -> dict[str, Any]:
    """Combine the output of several processes into the output of one."""
    if len(parts) == 1:
        return parts[0]
    merged = dict(parts[0])
    strategies = {
        name: merge_strategy([part["strategies"][name] for part in parts])
        for name in parts[0]["strategies"]
    }
    merged["strategies"] = strategies
    merged["total_duration_ms"] = max(part["total_duration_ms"] for part in parts)
    order = [name for name in STRATEGY_ORDER if name in strategies]
    order += [name for name in strategies if name not in order]
    merged["best_strategy"] = max(
        order, key=lambda name: strategies[name]["win_rate"], default=""
    )
    return merged


class SimulationRunner:
    def __init__(self, godot_path: str = GODOT_PATH, project_path: Path = PROJECT_PATH):
        self.godot_path = godot_path
        self.project_path = project_path

    def run_simulations(
        self,
        count: int = 1000,
        strategy: str = "all",
        seed: int = 12345,
        config_path: str = "balance_config.json",
    ) -> dict[str, Any]:
        """Run simulations over parallel Godot processes and return the merged results."""
        shares = split_runs(count, seed, min(os.cpu_count() or 1, MAX_PARTS))
        with ThreadPoolExecutor(len(shares)) as pool:
            jobs = [
                pool.submit(self._run_part, runs, strategy, first, config_path)
                for runs, first in shares
            ]
            return merge_results([job.result() for job in jobs])

    def _run_part(
        self, count: int, strategy: str, seed: int, config_path: str
    ) -> dict[str, Any]:
        """Run one Godot process and parse its JSON."""
        cmd = [
            self.godot_path,
            "--headless",
            "--path",
            str(self.project_path),
            "--",
            "--config",
            config_path,
            "--strategy",
            strategy,
            "--count",
            str(count),
            "--seed",
            str(seed),
            "--json",
        ]

        result = subprocess.run(
            cmd,
            check=False,  # Include the engine stderr in our error below.
            capture_output=True,
            text=True,
            cwd=self.project_path,
            timeout=300 + 5 * count,  # Slow machines take about 3 seconds a run
        )

        if result.returncode != 0:
            raise RuntimeError(f"Godot failed: {result.stderr}")

        # Parse JSON from stdout (skip Godot engine header line)
        output = result.stdout
        lines = output.strip().split("\n")

        # Find the JSON line (starts with {)
        json_line = None
        for line in lines:
            if line.strip().startswith("{"):
                json_line = line
                break

        if not json_line:
            raise RuntimeError(f"No JSON output found in: {output}")

        return json.loads(json_line)

    def save_config(self, config: dict[str, Any]) -> None:
        """Save config to balance_config.json."""
        config_path = self.project_path / "balance_config.json"
        with open(config_path, "w") as f:
            json.dump(config, f, indent=2, sort_keys=True)
