"""Keep the real configuration and network out of balance regression tests."""

import json
import subprocess
import sys
from unittest.mock import Mock

import pytest

import optimizer
from config_manager import ConfigManager
from logger import Logger
from simulation_runner import SimulationRunner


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
        assert runner.run_simulations(count=3) == {"runs": 3}
    assert command.call_args.kwargs["cwd"] == tmp_path


def test_missing_api_key_stops_before_simulation(monkeypatch, tmp_path):
    monkeypatch.delenv("ANTHROPIC_API_KEY", raising=False)
    monkeypatch.setattr(sys, "argv", ["optimizer", "--goal", "survival"])
    monkeypatch.setattr(optimizer, "Logger", Mock(return_value=Logger(str(tmp_path))))
    with pytest.raises(SystemExit) as exc:
        optimizer.main()
    assert exc.value.code == 1
    assert not list(tmp_path.iterdir())
