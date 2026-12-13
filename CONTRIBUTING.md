# Contributing

## Code Style

- Follow [GDScript Style Guide](https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/gdscript_styleguide.html)
- Use `gdformat` for formatting, `gdlint` for linting
- Max line length: 100 characters
- Use tabs for indentation

## Setup

Run from the repository root. Review the configuration before trusting it. The development group uses Python 3.13. The standalone balance optimizer still supports Python 3.10 with `uv sync --locked --no-dev` in `balance_ai`.

```sh
mise trust
mise install --locked
mise exec -- uv sync --project balance_ai --locked
mise exec -- uv run --project balance_ai --locked pre-commit install
mise exec -- scripts/verify all
```

The Git hooks check staged code, workflow files, secrets and conventional commit subjects. Run `mise exec -- uv run --project balance_ai --locked pre-commit run --all-files` to check all tracked files. Codex hooks in `.codex/hooks.json` are opt-in via the host’s hook review. They check edited sources after patch operations and run lint and both suites before stopping.

## Verification

Use `mise exec -- scripts/verify CHECK` with a name below or `all`. No API keys are needed.

| Check | What fails |
|---|---|
| lint | Unformatted or invalid GDScript, Ruff findings and ty warnings or errors |
| godot-tests | Import and script loading errors, GUT warnings, missing tests or test failures. The installer verifies a pinned GUT archive on a fresh checkout. |
| python-tests | pytest failures or warnings, line coverage under 90%, or a CRAP score over 10 for any balance function. The score combines Radon complexity and uncovered lines. |
| workflows | actionlint, ShellCheck, zizmor auditor findings or a nonconventional PR title |
| assets | Pixel or audio files that differ from regeneration in a temporary directory |
| security | Staged snapshot secrets or high and critical Trivy findings, including development dependencies |

Run `mise exec -- uv run --project balance_ai --locked ruff format balance_ai scripts` and `mise exec -- uv run --project balance_ai --locked gdformat game maps resources simulation tests ui visuals main.gd` to format locally. Review `ruff check --fix` changes before committing.

Update tool pins in `mise.toml` and run `mise lock --platform linux-x64,macos-arm64`. Update Python dependencies in `balance_ai/pyproject.toml` and run `mise exec -- uv lock --project balance_ai`. The resolver requires wheels and applies a three-day release delay. Keep action SHA comments and the mise Linux binary checksum in sync with their releases.

Use PR titles such as `fix(ui): clear tower selection`. After the first successful hosted run, require the six job names above in the main branch ruleset. Trivy SARIF uploads run on pushes to main.

## Testing Requirements

- New features need unit tests
- Bug fixes need regression tests
- Tests go in `tests/` directory
- Use GUT framework

## PR Process

1. Create feature branch: `feature/your-feature`
2. Make changes with tests
3. Run linters and tests
4. Push and create PR
5. Wait for CI to pass
6. Request review
