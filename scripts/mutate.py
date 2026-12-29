"""Mutation testing for the GDScript game code.

Line coverage shows which code ran. Mutation testing shows whether the tests notice
when that code is wrong: the tool makes one small change (a mutant) at a time and
runs the GUT tests that cover the file. Failing tests kill the mutant. A survivor
points at behaviour no test pins down.

The working tree is never modified. The project is copied to temporary workspaces,
imported once, and each workspace runs one mutant at a time in parallel.

    python scripts/mutate.py simulation/systems/economy.gd --sample 40 --seed 1
"""

from __future__ import annotations

import argparse
import contextlib
import hashlib
import json
import os
import random
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import threading
import time
from collections.abc import Callable, Iterable
from concurrent.futures import ThreadPoolExecutor
from dataclasses import asdict, dataclass, field
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
RESULTS = ROOT / "results" / "mutation"
CONFIG_NAME = ".mutation_gutconfig.json"

# Deterministic rules and formulas that most need tests to catch mistakes.
DEFAULT_TARGETS = (
    "simulation/systems/economy.gd",
    "simulation/systems/combat.gd",
    "simulation/systems/siege_combat.gd",
    "simulation/systems/enemy_abilities.gd",
    "simulation/systems/talent_effects.gd",
    "simulation/systems/targeting.gd",
    "simulation/systems/affinity.gd",
    "simulation/systems/purchases.gd",
    "simulation/systems/pathfinding.gd",
    "simulation/systems/siege.gd",
    "simulation/core/talents.gd",
    "simulation/core/talent_tree.gd",
    "simulation/core/campaign_balance.gd",
    "simulation/core/game_state.gd",
    "simulation/core/tick_processor.gd",
    "simulation/core/battle_talents.gd",
    "simulation/core/defense_kit.gd",
    "simulation/entities/sim_enemy.gd",
    "simulation/entities/sim_tower.gd",
    "simulation/entities/sim_wall.gd",
    "simulation/entities/sim_shrine.gd",
    "simulation/entities/sim_ground_effect.gd",
    "game/save_migration.gd",
    "game/talent_progress.gd",
    "game/save_transfer.gd",
    "game/progression_manager.gd",
    "game/codex_progress.gd",
    "game/save_import_result.gd",
)

# ---------------------------------------------------------------------------
# Operators
# ---------------------------------------------------------------------------

RELATIONAL = {"<": "<=", "<=": "<", ">": ">=", ">=": ">", "==": "!=", "!=": "=="}
ARITHMETIC = {"+": "-", "-": "+", "*": "/", "/": "*"}
LOGICAL = {"and": "or", "or": "and", "&&": "||", "||": "&&"}
BOOLEAN = {"true": "false", "false": "true"}
MIN_MAX = {
    "mini": "maxi",
    "maxi": "mini",
    "minf": "maxf",
    "maxf": "minf",
    "min": "max",
    "max": "min",
}


def _swap(table: dict[str, str]) -> Callable[[re.Match[str]], str]:
    return lambda match: table[match[0]]


def _arithmetic(match: re.Match[str]) -> str:
    return ARITHMETIC[match[1]] + match[2]


def _increment(match: re.Match[str]) -> str:
    return str(int(match[0].replace("_", "")) + 1)


def _remove(_match: re.Match[str]) -> str:
    return ""


def _binary_operand(code: str, start: int, end: int) -> bool:
    """Return whether the operator at start has operands on both sides."""
    before = code[:start].rstrip()
    after = code[end:].lstrip()
    if not before or not after or before[-1] in "\"'" or after[0] in "\"'":
        return False
    if re.search(r"(?<![\w.])\d+(\.\d*)?[eE]$", before):
        return False  # Exponent of a float literal such as 1e-5.
    return before[-1].isalnum() or before[-1] in "_)]"


@dataclass(frozen=True)
class TokenOperator:
    """Replace one token found in the code part of a line."""

    name: str
    pattern: re.Pattern[str]
    replace: Callable[[re.Match[str]], str]
    accept: Callable[[str, int, int], bool] | None = None


TOKEN_OPERATORS = (
    TokenOperator(
        "relational",
        re.compile(r"(?<![<>=!-])(?:<=|>=|==|!=|<(?![<=])|>(?![>=]))"),
        _swap(RELATIONAL),
    ),
    TokenOperator(
        "arithmetic",
        re.compile(r"(?<![-+*/=<>!%&|^])([-+*/])(=?)(?![-+*/=>])"),
        _arithmetic,
        _binary_operand,
    ),
    TokenOperator("integer", re.compile(r"(?<![\w.])\d[\d_]*(?![\w.])"), _increment),
    TokenOperator("boolean", re.compile(r"\b(?:true|false)\b"), _swap(BOOLEAN)),
    TokenOperator("logical", re.compile(r"\b(?:and|or)\b|&&|\|\|"), _swap(LOGICAL)),
    TokenOperator("not", re.compile(r"\bnot\s+|!(?!=)"), _remove),
    TokenOperator(
        "min-max",
        re.compile(r"\b(?:mini|maxi|minf|maxf|min|max)\b(?=\s*\()"),
        _swap(MIN_MAX),
    ),
)

LINE_OPERATORS = ("return", "delete")
OPERATORS = tuple(op.name for op in TOKEN_OPERATORS) + LINE_OPERATORS

# Lines left alone entirely: declarations of the class shape, and debug output.
SKIP_LINE = re.compile(
    r"^(?:@export|signal\b|class_name\b|extends\b|class\b|assert\s*\(|print\w*\s*\("
    r"|push_error\s*\(|push_warning\s*\()"
)
# First words of lines that are not statements worth deleting.
NOT_DELETABLE = re.compile(
    r"^(?:@|var\b|const\b|func\b|static\b|enum\b|return\b|if\b|elif\b|else\b|for\b"
    r"|while\b|match\b|pass\b|break\b|continue\b)"
)
ASSIGN_OR_CALL = re.compile(r"(?<![=!<>])=(?!=)|\w\s*\(")
FUNC = re.compile(r"^(\s*)(?:static\s+)?func\s+\w+.*?(?:->\s*(\w+))?\s*:\s*$")
RETURN = re.compile(r"^(\s*)return\s+(\S.*?)\s*$")
RETURN_VALUES = {
    "bool": ("true", "false"),
    "int": ("0", "1"),
    "float": ("0.0", "1.0"),
}


@dataclass(frozen=True)
class Mutant:
    path: str
    line: int
    column: int
    operator: str
    original: str
    mutated: str

    @property
    def key(self) -> str:
        return f"{self.path}:{self.line}:{self.column}:{self.operator}:{self.mutated}"


def mask_code(lines: list[str]) -> list[str]:
    """Blank comments and string contents, keeping columns aligned."""
    masked = []
    quote = ""  # Open triple quote carried across lines.
    for line in lines:
        out = list(line)
        i = 0
        while i < len(line):
            if quote:
                end = line.find(quote, i)
                stop = len(line) if end < 0 else end
                out[i:stop] = " " * (stop - i)
                if end < 0:
                    break
                i = end + 3
                quote = ""
                continue
            char = line[i]
            if char == "#":
                out[i:] = " " * (len(line) - i)
                break
            if line.startswith(('"""', "'''"), i):
                quote = line[i : i + 3]
                i += 3
                continue
            if char in "\"'":
                j = i + 1
                while j < len(line) and line[j] != char:
                    j += 2 if line[j] == "\\" else 1
                stop = min(j, len(line))
                out[i + 1 : stop] = " " * (stop - i - 1)
                i = j + 1
                continue
            i += 1
        masked.append("".join(out))
    return masked


def _depths(masked: list[str]) -> list[tuple[int, int]]:
    """Bracket depth at the start and end of each line."""
    depth = 0
    result = []
    for code in masked:
        start = depth
        depth += sum(code.count(c) for c in "([{") - sum(code.count(c) for c in ")]}")
        depth = max(depth, 0)
        result.append((start, depth))
    return result


def _return_types(lines: list[str]) -> list[str]:
    """Declared return type of the function enclosing each line, or empty."""
    types = []
    current = ""
    indent = -1
    for line in lines:
        found = FUNC.match(line)
        stripped = line.strip()
        if found:
            current = found[2] or ""
            indent = len(found[1])
        elif stripped and indent >= 0 and len(line) - len(line.lstrip()) <= indent:
            current = ""
            indent = -1
        types.append(current)
    return types


def _line_mutants(
    path: str, number: int, line: str, code: str, return_type: str
) -> Iterable[Mutant]:
    indent = line[: len(line) - len(line.lstrip())]
    statement = code.strip()
    found = RETURN.match(code)
    if found and return_type in RETURN_VALUES:
        value = found[2]
        for literal in RETURN_VALUES[return_type]:
            if value != literal:
                mutated = f"{indent}return {literal}"
                yield Mutant(path, number, len(indent), "return", line, mutated)
        return
    if (
        ASSIGN_OR_CALL.search(statement)
        and not NOT_DELETABLE.match(statement)
        and not statement.endswith((":", "\\", ",", "+", "-", "*", "/", "and", "or"))
    ):
        yield Mutant(path, number, len(indent), "delete", line, indent + "pass")


def generate_mutants(
    path: str, text: str, operators: Iterable[str] = OPERATORS
) -> list[Mutant]:
    """Every mutant of a GDScript source, in line order."""
    wanted = set(operators)
    lines = text.split("\n")
    masked = mask_code(lines)
    depths = _depths(masked)
    types = _return_types(lines)
    mutants: list[Mutant] = []
    for index, (line, code) in enumerate(zip(lines, masked, strict=True)):
        statement = code.strip()
        if not statement or SKIP_LINE.match(statement):
            continue
        number = index + 1
        for op in TOKEN_OPERATORS:
            if op.name not in wanted:
                continue
            for match in op.pattern.finditer(code):
                if op.accept and not op.accept(code, match.start(), match.end()):
                    continue
                mutated = (
                    line[: match.start()] + op.replace(match) + line[match.end() :]
                )
                if mutated != line:
                    mutants.append(
                        Mutant(path, number, match.start(), op.name, line, mutated)
                    )
        start, end = depths[index]
        if start == 0 and end == 0:
            mutants.extend(
                m
                for m in _line_mutants(path, number, line, code, types[index])
                if m.operator in wanted
            )
    # Different operators can produce the same line; test each change once.
    unique: dict[tuple[int, str], Mutant] = {}
    for mutant in mutants:
        unique.setdefault((mutant.line, mutant.mutated), mutant)
    return list(unique.values())


def apply_mutant(text: str, mutant: Mutant) -> str:
    lines = text.split("\n")
    if lines[mutant.line - 1] != mutant.original:
        raise ValueError(f"{mutant.path}:{mutant.line} changed since generation")
    lines[mutant.line - 1] = mutant.mutated
    return "\n".join(lines)


def changed_lines(diff: str) -> set[int]:
    """New-side line numbers added or changed in a unified diff with -U0."""
    lines: set[int] = set()
    for found in re.finditer(r"^@@ -\S+ \+(\d+)(?:,(\d+))? @@", diff, re.MULTILINE):
        start = int(found[1])
        count = 1 if found[2] is None else int(found[2])
        lines.update(range(start, start + count))
    return lines


# ---------------------------------------------------------------------------
# GUT output
# ---------------------------------------------------------------------------

ANSI = re.compile(r"\x1b\[[0-9;]*m")
TOTAL = re.compile(
    r"^(Scripts|Tests|Passing Tests|Failing Tests|Risky/Pending)\s+(\d+)"
)
PARSE_ERROR = re.compile(r"Parse Error|Compile Error|Failed to compile")


@dataclass
class GutSummary:
    tests: int = 0
    passing: int = 0
    failing: int = 0
    risky: int = 0
    errors: int = 0
    warnings: int = 0
    parse_error: bool = False
    complete: bool = False


def parse_gut(output: str) -> GutSummary:
    """Read the totals and error counts from a GUT command line run."""
    summary = GutSummary()
    totals = False
    for raw in output.splitlines():
        line = ANSI.sub("", raw).strip()
        if line.startswith(("SCRIPT ERROR:", "ERROR:")):
            summary.errors += 1
        elif line.startswith("WARNING:"):
            summary.warnings += 1
        if PARSE_ERROR.search(line):
            summary.parse_error = True
        if line == "Totals":
            totals = True
            summary.complete = True
            continue
        found = TOTAL.match(line) if totals else None
        if found:
            value = int(found[2])
            name = found[1]
            if name == "Tests":
                summary.tests = value
            elif name == "Passing Tests":
                summary.passing = value
            elif name == "Failing Tests":
                summary.failing = value
            elif name == "Risky/Pending":
                summary.risky = value
    return summary


def classify(
    run: GutSummary, baseline: GutSummary, returncode: int, timed_out: bool
) -> tuple[str, str]:
    """Status and reason of a mutant run compared with the unmutated baseline."""
    if timed_out:
        return "timeout", "run exceeded the timeout"
    if run.parse_error:
        return "invalid", "mutant does not compile"
    if not run.complete:
        return "killed", f"GUT did not finish (exit {returncode})"
    if run.failing or run.passing < baseline.passing or run.tests < baseline.tests:
        return "killed", f"{run.failing} failing of {run.tests} tests"
    if run.errors > baseline.errors:
        return "killed", "new engine or script errors"
    if run.warnings > baseline.warnings:
        return "killed", "new warnings fail the godot-tests check"
    if returncode != 0:
        return "killed", f"exit {returncode}"
    return "survived", ""


# ---------------------------------------------------------------------------
# Choosing tests
# ---------------------------------------------------------------------------

CLASS_NAME = re.compile(r"^class_name\s+(\w+)", re.MULTILINE)
RES_PATH = re.compile(r"res://[\w/.-]+\.(?:gd|tscn)")


def reference_graph(
    files: dict[str, str], autoloads: dict[str, str]
) -> dict[str, set[str]]:
    """Map each file to the project files it names by class, autoload or path."""
    names: dict[str, str] = {name: path for name, path in autoloads.items()}
    for path, text in files.items():
        found = CLASS_NAME.search(text) if path.endswith(".gd") else None
        if found:
            names[found[1]] = path
    word = (
        re.compile(r"\b(" + "|".join(map(re.escape, names)) + r")\b") if names else None
    )
    graph: dict[str, set[str]] = {}
    for path, text in files.items():
        refs = {names[n] for n in word.findall(text)} if word else set()
        refs.update(p[6:] for p in RES_PATH.findall(text) if p[6:] in files)
        refs.discard(path)
        graph[path] = refs
    return graph


def is_test(path: str) -> bool:
    return path.startswith("tests/") and Path(path).name.startswith("test_")


def select_tests(
    source: str, graph: dict[str, set[str]]
) -> tuple[list[str], list[str]]:
    """Tests that name the source directly, then those that reach it indirectly."""
    tests = sorted(p for p in graph if is_test(p) and p.endswith(".gd"))
    stem = Path(source).stem
    direct = [
        t
        for t in tests
        if source in graph[t] or stem in Path(t).stem.removeprefix("test_")
    ]
    users: dict[str, set[str]] = {}
    for path, refs in graph.items():
        for ref in refs:
            users.setdefault(ref, set()).add(path)
    reached = {source}
    pending = [source]
    while pending:
        for user in users.get(pending.pop(), ()):
            if user not in reached and not is_test(user):
                reached.add(user)
                pending.append(user)
    indirect = [t for t in tests if t not in direct and graph[t] & reached]
    return direct, indirect


# ---------------------------------------------------------------------------
# Running Godot
# ---------------------------------------------------------------------------


def git(*args: str) -> str:
    return subprocess.run(
        ["git", *args], cwd=ROOT, check=True, capture_output=True, text=True
    ).stdout


def project_files() -> list[str]:
    listed = git("ls-files", "-z", "--cached", "--others", "--exclude-standard")
    return [p for p in listed.split("\0") if p and (ROOT / p).is_file()]


def find_godot(explicit: str | None) -> str:
    candidates = [explicit, os.environ.get("GODOT"), shutil.which("godot")]
    for directory in os.environ.get("PATH", "").split(os.pathsep):
        if Path(directory).is_dir():
            candidates.extend(str(p) for p in sorted(Path(directory).glob("Godot_v*")))
    for candidate in candidates:
        if candidate and os.access(candidate, os.X_OK):
            return candidate
    sys.exit("Godot not found; run mise install or pass --godot")


@dataclass
class Workspace:
    path: Path

    @property
    def env(self) -> dict[str, str]:
        # A private home keeps user:// saves apart between parallel runs.
        home = self.path / ".home"
        env = dict(os.environ)
        env.update(
            HOME=str(home),
            XDG_DATA_HOME=str(home / "data"),
            XDG_CONFIG_HOME=str(home / "config"),
            XDG_CACHE_HOME=str(home / "cache"),
        )
        return env


# Godot runs in its own session so a timeout can kill its whole group; that also keeps
# Ctrl-C from reaching it, so main stops these itself.
_LIVE: set[int] = set()
_LIVE_LOCK = threading.Lock()


def stop_live_runs() -> None:
    with _LIVE_LOCK:
        groups = list(_LIVE)
    for group in groups:
        with contextlib.suppress(ProcessLookupError):
            os.killpg(group, signal.SIGKILL)


def run_godot(
    godot: str, workspace: Workspace, args: list[str], timeout: float
) -> tuple[int, str, bool, float]:
    start = time.monotonic()
    process = subprocess.Popen(
        [godot, "--headless", "--path", str(workspace.path), *args],
        cwd=workspace.path,
        env=workspace.env,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
        errors="replace",
        start_new_session=True,
    )
    with _LIVE_LOCK:
        _LIVE.add(process.pid)
    try:
        output, _ = process.communicate(timeout=timeout)
        timed_out = False
    except subprocess.TimeoutExpired:
        os.killpg(process.pid, signal.SIGKILL)
        output, _ = process.communicate()
        timed_out = True
    finally:
        with _LIVE_LOCK:
            _LIVE.discard(process.pid)
    return process.returncode, output, timed_out, time.monotonic() - start


def run_gut(
    godot: str, workspace: Workspace, tests: list[str], timeout: float
) -> tuple[GutSummary, int, bool, float]:
    config = json.loads((ROOT / ".gutconfig.json").read_text())
    config.update(dirs=[], tests=[f"res://{t}" for t in tests])
    (workspace.path / CONFIG_NAME).write_text(json.dumps(config))
    code, output, timed_out, seconds = run_godot(
        godot,
        workspace,
        [
            "-s",
            "res://addons/gut/gut_cmdln.gd",
            f"-gconfig=res://{CONFIG_NAME}",
            "-gexit",
        ],
        timeout,
    )
    return parse_gut(output), code, timed_out, seconds


def prepare_workspaces(godot: str, count: int, parent: Path) -> list[Workspace]:
    first = Workspace(parent / "w0")
    for relative in project_files():
        target = first.path / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(ROOT / relative, target)
    gut = ROOT / "addons" / "gut"
    if gut.is_dir():
        shutil.copytree(gut, first.path / "addons" / "gut")
    else:
        subprocess.run([str(first.path / "scripts" / "install-gut")], check=True)
    code, output, timed_out, _ = run_godot(godot, first, ["--import"], 600)
    if code != 0 or timed_out:
        sys.exit(f"Godot import failed in the temporary copy:\n{output[-2000:]}")
    workspaces = [first]
    for index in range(1, count):
        copy = Workspace(parent / f"w{index}")
        shutil.copytree(first.path, copy.path, symlinks=True)
        workspaces.append(copy)
    return workspaces


# ---------------------------------------------------------------------------
# Orchestration
# ---------------------------------------------------------------------------


@dataclass
class Result:
    mutant: Mutant
    status: str
    reason: str
    seconds: float
    tests: list[str] = field(default_factory=list)


@dataclass
class Plan:
    source: str
    stages: list[list[str]]
    mutants: list[Mutant]


def tree_digest(files: list[str]) -> str:
    digest = hashlib.sha256()
    for relative in sorted(files):
        digest.update(relative.encode())
        digest.update(hashlib.sha256((ROOT / relative).read_bytes()).digest())
    return digest.hexdigest()


class Baselines:
    """Unmutated runs per test selection, cached by the content of the project."""

    def __init__(self, digest: str) -> None:
        self.path = RESULTS / "baseline-cache.json"
        self.digest = digest
        self.lock = threading.Lock()
        try:
            stored = json.loads(self.path.read_text())
        except (OSError, ValueError):
            stored = {}
        self.data: dict[str, dict] = stored if isinstance(stored, dict) else {}

    def key(self, tests: list[str]) -> str:
        return hashlib.sha256((self.digest + "\n".join(tests)).encode()).hexdigest()

    def get(self, tests: list[str]) -> tuple[GutSummary, float] | None:
        entry = self.data.get(self.key(tests))
        if entry is None:
            return None
        return GutSummary(**entry["summary"]), entry["seconds"]

    def put(self, tests: list[str], summary: GutSummary, seconds: float) -> None:
        with self.lock:
            self.data[self.key(tests)] = {
                "summary": asdict(summary),
                "seconds": seconds,
            }
            RESULTS.mkdir(parents=True, exist_ok=True)
            self.path.write_text(json.dumps(self.data, indent=1))


def build_plans(args: argparse.Namespace, files: list[str]) -> list[Plan]:
    texts = {
        p: (ROOT / p).read_text(encoding="utf-8")
        for p in files
        if p.endswith((".gd", ".tscn")) and not p.startswith("addons/")
    }
    autoloads = dict(
        re.findall(
            r'^(\w+)="\*?res://([^"]+)"', (ROOT / "project.godot").read_text(), re.M
        )
    )
    graph = reference_graph(texts, autoloads)
    plans = []
    for source in expand_targets(args.paths or list(DEFAULT_TARGETS)):
        mutants = generate_mutants(source, texts[source], args.operator or OPERATORS)
        if args.since:
            lines = changed_lines(git("diff", "-U0", args.since, "--", source))
            mutants = [m for m in mutants if m.line in lines]
        direct, indirect = select_tests(source, graph)
        stages = [s for s in (direct, indirect) if s]
        if not stages:
            stages = [sorted(p for p in texts if is_test(p) and p.endswith(".gd"))]
        plans.append(Plan(source, stages, mutants))
    if args.sample:
        sample_mutants(plans, args.sample, args.seed)
    return plans


def sample_mutants(plans: list[Plan], count: int, seed: int) -> None:
    """Keep a seeded random `count` of the plans' mutants, in their original order."""
    pool = [m for plan in plans for m in plan.mutants]
    chosen = set(random.Random(seed).sample(pool, min(count, len(pool))))
    for plan in plans:
        plan.mutants = [m for m in plan.mutants if m in chosen]


def expand_targets(paths: list[str]) -> list[str]:
    targets = []
    for raw in paths:
        path = (ROOT / raw).resolve()
        found = sorted(path.rglob("*.gd")) if path.is_dir() else [path]
        for item in found:
            relative = item.relative_to(ROOT).as_posix()
            if not item.is_file():
                sys.exit(f"Not a file: {raw}")
            if not is_test(relative) and relative not in targets:
                targets.append(relative)
    return targets


class Runner:
    def __init__(
        self, godot: str, workspaces: list[Workspace], args: argparse.Namespace
    ):
        self.godot = godot
        self.free = list(workspaces)
        self.lock = threading.Lock()
        self.ready = threading.Semaphore(len(workspaces))
        self.args = args

    def acquire(self) -> Workspace:
        self.ready.acquire()
        with self.lock:
            return self.free.pop()

    def release(self, workspace: Workspace) -> None:
        with self.lock:
            self.free.append(workspace)
        self.ready.release()

    def baseline(self, tests: list[str], cache: Baselines) -> tuple[GutSummary, float]:
        cached = cache.get(tests)
        if cached:
            return cached
        workspace = self.acquire()
        try:
            summary, code, timed_out, seconds = run_gut(
                self.godot, workspace, tests, 900
            )
        finally:
            self.release(workspace)
        if timed_out or code != 0 or summary.failing or not summary.passing:
            sys.exit(f"Baseline tests fail without mutation: {' '.join(tests)}")
        cache.put(tests, summary, seconds)
        return summary, seconds

    def mutant(
        self, plan: Plan, mutant: Mutant, baselines: list[tuple[GutSummary, float]]
    ) -> Result:
        workspace = self.acquire()
        target = workspace.path / mutant.path
        original = target.read_text(encoding="utf-8")
        start = time.monotonic()
        try:
            target.write_text(apply_mutant(original, mutant), encoding="utf-8")
            status, reason, used = "survived", "", []
            for tests, (summary, seconds) in zip(plan.stages, baselines, strict=True):
                timeout = seconds * self.args.timeout_factor + 20
                run, code, timed_out, _ = run_gut(self.godot, workspace, tests, timeout)
                status, reason = classify(run, summary, code, timed_out)
                used.extend(tests)
                if status != "survived":
                    break
        finally:
            target.write_text(original, encoding="utf-8")
            self.release(workspace)
        return Result(mutant, status, reason, time.monotonic() - start, used)


def score(results: list[Result]) -> float | None:
    killed = sum(r.status in ("killed", "timeout") for r in results)
    valid = killed + sum(r.status == "survived" for r in results)
    return None if valid == 0 else 100 * killed / valid


def summarize(results: list[Result], plans: list[Plan]) -> str:
    rows = [("File", "Mutants", "Killed", "Survived", "Timeout", "Invalid", "Score")]
    for plan in plans:
        mine = [r for r in results if r.mutant.path == plan.source]
        counts = [sum(r.status == s for r in mine) for s in STATUSES]
        value = score(mine)
        rows.append((plan.source, str(len(mine)), *map(str, counts), _percent(value)))
    value = score(results)
    counts = [sum(r.status == s for r in results) for s in STATUSES]
    rows.append(("Total", str(len(results)), *map(str, counts), _percent(value)))
    widths = [max(len(row[i]) for row in rows) for i in range(len(rows[0]))]
    table = [
        "  ".join(
            c.ljust(w) if i == 0 else c.rjust(w)
            for i, (c, w) in enumerate(zip(row, widths, strict=True))
        )
        for row in rows
    ]
    survivors = sorted(
        (r for r in results if r.status == "survived"),
        key=lambda r: (r.mutant.path, r.mutant.line, r.mutant.column),
    )
    lines = [*table, ""]
    if survivors:
        lines.append(f"Survivors ({len(survivors)}):")
    for r in survivors:
        m = r.mutant
        lines += [
            f"{m.path}:{m.line} [{m.operator}]",
            f"  - {m.original.strip()}",
            f"  + {m.mutated.strip()}",
        ]
    return "\n".join(lines)


STATUSES = ("killed", "survived", "timeout", "invalid")


def _percent(value: float | None) -> str:
    return "n/a" if value is None else f"{value:.1f}%"


def check_thresholds(thresholds: list[str], results: list[Result]) -> list[str]:
    """Messages for each --min-score (NN or path=NN) the results miss."""
    failures = []
    for item in thresholds:
        path, _, value = item.rpartition("=")
        mine = [r for r in results if not path or r.mutant.path == path]
        reached = score(mine)
        if reached is None:
            # A misspelled path or an all-invalid file must not switch its floor off
            failures.append(
                f"{path or 'Total'} has no scored mutants, so {value}% is unmet"
            )
        elif reached < float(value):
            failures.append(f"{path or 'Total'} scored {reached:.1f}%, below {value}%")
    return failures


def write_report(
    args: argparse.Namespace, plans: list[Plan], results: list[Result], seconds: float
) -> Path:
    RESULTS.mkdir(parents=True, exist_ok=True)
    report = {
        "command": sys.argv[1:],
        "seconds": round(seconds, 1),
        "score": score(results),
        "files": {
            plan.source: {
                "stages": plan.stages,
                "score": score([r for r in results if r.mutant.path == plan.source]),
            }
            for plan in plans
        },
        "mutants": [
            {
                **asdict(r.mutant),
                "status": r.status,
                "reason": r.reason,
                "seconds": round(r.seconds, 1),
            }
            for r in results
        ],
    }
    stamp = time.strftime("%Y%m%d-%H%M%S")
    path = RESULTS / f"report-{stamp}.json"
    text = json.dumps(report, indent=1)
    path.write_text(text)
    (RESULTS / "latest.json").write_text(text)
    return path


def parse_args(argv: list[str]) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument(
        "paths", nargs="*", help="GDScript files or folders (default: simulation rules)"
    )
    parser.add_argument("--sample", type=int, help="test a random sample of N mutants")
    parser.add_argument("--seed", type=int, default=0, help="seed for --sample")
    parser.add_argument("--since", help="mutate only lines changed since this git ref")
    parser.add_argument(
        "--operator", action="append", choices=OPERATORS, help="limit operators"
    )
    parser.add_argument(
        "--jobs", type=int, default=os.cpu_count() or 2, help="parallel Godot runs"
    )
    parser.add_argument(
        "--timeout-factor",
        type=float,
        default=3.0,
        help="timeout as a multiple of the baseline time",
    )
    parser.add_argument(
        "--min-score",
        action="append",
        default=[],
        metavar="[PATH=]PERCENT",
        help="fail below this score",
    )
    parser.add_argument("--godot", help="Godot binary")
    parser.add_argument(
        "--list", action="store_true", help="print mutants without running them"
    )
    return parser.parse_args(argv)


def main(argv: list[str]) -> int:
    args = parse_args(argv)
    files = project_files()
    plans = build_plans(args, files)
    mutants = [(plan, m) for plan in plans for m in plan.mutants]
    if args.list:
        for _, m in mutants:
            print(f"{m.path}:{m.line} [{m.operator}] {m.mutated.strip()}")
        print(f"{len(mutants)} mutants")
        return 0
    godot = find_godot(args.godot)
    started = time.monotonic()
    jobs = max(1, min(args.jobs, len(mutants) or 1))
    print(
        f"{len(mutants)} mutants in {len(plans)} files, {jobs} parallel runs",
        file=sys.stderr,
    )
    parent = Path(tempfile.mkdtemp(prefix="bastion-mutation-"))
    try:
        runner = Runner(godot, prepare_workspaces(godot, jobs, parent), args)
        cache = Baselines(tree_digest(files))
        pool = ThreadPoolExecutor(jobs)
        try:
            selections = {tuple(s) for plan in plans for s in plan.stages}
            done = dict(
                zip(
                    selections,
                    pool.map(lambda s: runner.baseline(list(s), cache), selections),
                    strict=True,
                )
            )
            futures = [
                pool.submit(
                    runner.mutant, plan, m, [done[tuple(s)] for s in plan.stages]
                )
                for plan, m in mutants
            ]
            results = []
            for index, future in enumerate(futures, 1):
                result = future.result()
                results.append(result)
                m = result.mutant
                print(
                    f"[{index}/{len(futures)}] {result.status:8} {m.path}:{m.line} {m.operator}",
                    file=sys.stderr,
                )
        except KeyboardInterrupt:
            # Drop queued mutants and kill running Godot processes, then stop
            pool.shutdown(wait=False, cancel_futures=True)
            stop_live_runs()
            print("Interrupted; stopped the running mutants.", file=sys.stderr)
            return 130
        pool.shutdown()
    finally:
        shutil.rmtree(parent, ignore_errors=True)
    elapsed = time.monotonic() - started
    print(summarize(results, plans))
    report = write_report(args, plans, results, elapsed)
    print(f"\nReport: {report.relative_to(ROOT)} ({elapsed:.0f} s)")
    failures = check_thresholds(args.min_score, results)
    for failure in failures:
        print(failure, file=sys.stderr)
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
