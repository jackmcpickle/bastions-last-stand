"""Keep the real configuration and network out of balance regression tests."""

import json
import re
import subprocess
import sys
from unittest.mock import Mock

import pytest

import optimizer
from config_manager import ConfigManager
from logger import Logger
from simulation_runner import (
    PROJECT_PATH,
    STRATEGY_ORDER,
    SimulationRunner,
    merge_results,
    split_runs,
)


@pytest.mark.parametrize("dry_run", [True, False])
def test_iteration(monkeypatch, tmp_path, dry_run):
    manager = ConfigManager(tmp_path)
    manager.write_config({"starting_gold": 120})
    log = Logger(str(tmp_path))
    llm = Mock()
    llm.analyze.return_value = {
        "changes": {"starting_gold": 140, "ignored": None},
        "converged": True,
    }
    runner = Mock()
    runner.run_simulations.return_value = {
        "strategies": {
            "a": {
                "win_rate": 0.6,
                "avg_shrine_hp": 90,
                "avg_gold": 5,
                "avg_killed": 25,
                "avg_leaked": 1,
            }
        }
    }
    for name, value in [
        ("Logger", log),
        ("ConfigManager", manager),
        ("HaikuClient", llm),
        ("SimulationRunner", runner),
    ]:
        monkeypatch.setattr(optimizer, name, Mock(return_value=value))
    argv = ["optimizer", "--goal", "survival"]
    if dry_run:
        argv.append("--dry-run")
    monkeypatch.setattr(sys, "argv", argv)
    optimizer.main()
    assert manager.read_config() == {"starting_gold": 120 if dry_run else 140}
    assert "convergence" in log.log_file.read_text()
    assert (
        len(json.loads(log.log_file.with_suffix(".json").read_text())["iterations"])
        == 1
    )


def test_targets_require_a_strategy():
    assert not optimizer.check_targets_met({}, optimizer.TARGETS)
    stats = {"win_rate": 1, "avg_shrine_hp": 90, "avg_gold": 12, "avg_leaked": 1}
    assert optimizer.check_targets_met({"strategies": {"b": stats}}, optimizer.TARGETS)


@pytest.mark.parametrize(
    ("code", "stdout", "error"),
    [(1, "", "Godot failed"), (0, "banner", "No JSON"), (0, 'banner\n{"runs": 3}', "")],
)
def test_runner_output(monkeypatch, tmp_path, code, stdout, error):
    command = Mock(return_value=subprocess.CompletedProcess([], code, stdout, "error"))
    monkeypatch.setattr(subprocess, "run", command)
    runner = SimulationRunner(project_path=tmp_path)
    if error:
        with pytest.raises(RuntimeError, match=error):
            runner.run_simulations(count=3)
    else:
        assert runner.run_simulations(count=1) == {"runs": 3}
    assert command.call_args.kwargs["cwd"] == tmp_path


def play(seeds, order=("a", "b")):
    """What Godot prints for these seeds: keys sorted, ties broken by its own order."""
    results = {
        "a": [{"won": seed % 3 > 0, "hp": seed * 7 % 11} for seed in seeds],
        "b": [{"won": seed % 3 > 0, "hp": seed * 5 % 13} for seed in seeds],
    }
    strategies = {}
    for name, runs in results.items():
        wins = sum(run["won"] for run in runs)
        average = sum(run["hp"] for run in runs) / len(runs)
        strategies[name] = {
            "name": name.upper(),
            "runs": len(runs),
            "wins": wins,
            "win_rate": wins / len(runs),
            "avg_shrine_hp": average,
            "avg_gold": average,
            "avg_killed": average,
            "avg_leaked": average,
            "avg_duration_ms": average,
            "upgrade_path_counts": {"archer:T1": len(runs)},
        }
    best = max(order, key=lambda name: float(str(strategies[name]["win_rate"])))
    return {"strategies": strategies, "best_strategy": best, "total_duration_ms": 5}


@pytest.mark.parametrize("count", [1, 2, 3, 4, 7, 1000])
def test_split_runs_merge_into_one_run(count):
    shares = split_runs(count, 50, 4)
    seeds = [list(range(first, first + runs)) for runs, first in shares]

    assert [seed for part in seeds for seed in part] == list(range(50, 50 + count))
    assert len(shares) == min(count, 4)
    assert merge_results([play(part) for part in seeds]) == play(range(50, 50 + count))


def test_overall_ties_follow_godots_order_not_a_shares_pick():
    def share(best, wins):
        stats = play([0])["strategies"]["a"] | {"runs": 2}
        strategies = {
            name: stats | {"wins": won, "win_rate": won / 2}
            for name, won in wins.items()
        }
        return {"strategies": strategies, "best_strategy": best, "total_duration_ms": 1}

    first = share("archer_machine", {"archer_machine": 2, "archer_sniper": 1})
    second = share("archer_sniper", {"archer_machine": 1, "archer_sniper": 2})
    assert merge_results([first, second])["best_strategy"] == "archer_sniper"


def test_strategy_order_matches_main_gd():
    source = (PROJECT_PATH / "main.gd").read_text()
    baseline = re.search(r'strategies_to_run = (\["a".*?\])', source)
    upgrades = re.search(
        r"_get_upgrade_strategy_ids\(\) -> .*?return (\[.*?\])", source, re.S
    )
    siege = re.search(
        r"_get_siege_strategy_ids\(\) -> .*?return (\[.*?\])", source, re.S
    )
    assert baseline and upgrades and siege
    names = [re.findall(r'"(\w+)"', found[1]) for found in (baseline, upgrades, siege)]
    assert [name for group in names for name in group] == STRATEGY_ORDER


def test_runner_splits_the_runs_over_processes(monkeypatch, tmp_path):
    def godot(command, **_kwargs):
        options = dict(zip(command[5::2], command[6::2], strict=False))
        first = int(options["--seed"])
        output = json.dumps(play(range(first, first + int(options["--count"]))))
        return subprocess.CompletedProcess(command, 0, output, "")

    command = Mock(side_effect=godot)
    monkeypatch.setattr(subprocess, "run", command)
    monkeypatch.setattr("os.cpu_count", lambda: 8)
    result = SimulationRunner(project_path=tmp_path).run_simulations(count=10, seed=3)

    assert command.call_count == 4
    assert result == play(range(3, 13))


def test_missing_api_key_stops_before_simulation(monkeypatch, tmp_path):
    monkeypatch.delenv("ANTHROPIC_API_KEY", raising=False)
    monkeypatch.setattr(sys, "argv", ["optimizer", "--goal", "survival"])
    monkeypatch.setattr(optimizer, "Logger", Mock(return_value=Logger(str(tmp_path))))
    with pytest.raises(SystemExit) as exc:
        optimizer.main()
    assert exc.value.code == 1
    assert not list(tmp_path.iterdir())
