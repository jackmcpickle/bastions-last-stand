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
| server | Formatting, lint, type or test failures in the online save Worker in `server/`. It runs offline with made-up settings. |
| workflows | actionlint, ShellCheck, zizmor auditor findings or a nonconventional PR title |
| assets | Pixel or audio files that differ from regeneration in a temporary directory |
| security | Staged snapshot secrets or high and critical Trivy findings, including development dependencies |
| mutation | Optional and slow, not part of `all`. Fails only below a `--min-score` you pass |

### Parallel tests

`godot-tests` splits the GUT files over one Godot process per CPU core, at most four. Set `GUT_PARTS` to choose another number; `GUT_PARTS=1` runs everything in one process. Each process gets an empty home folder, so tests cannot reach your saves or each other's. New test files are picked up automatically. The run ends with a summary of each part and the name of every failed test, and `results/` keeps a log per part.

Parts are balanced by the rough times in `WEIGHTS` in `scripts/run_gut.py`. Add a file there when it shows up among the slowest files a run prints. One file cannot be split, so keep long simulations in separate files. A test must not rely on another file having run before it.

### Balance simulations

`scripts/montecarlo.py` plays simulated campaign battles over one Godot process per CPU core, at most four, and prints the tables quoted in `docs/demo.md`. Every battle has a fixed seed, so the numbers do not depend on the number of processes. `parts=N` chooses another number. Import the project first; `scripts/verify godot-tests` does that.

```sh
mise exec -- balance_ai/.venv/bin/python scripts/montecarlo.py levels=1-10 runs=100
```

The other options are listed in `tests/helpers/campaign_montecarlo_cli.gd`. The balance optimizer in `balance_ai` splits its runs the same way.

The `test_campaign_guide_*.gd` suites play every level with the habits in [docs/winning-setups](docs/winning-setups/README.md) instead of fixed builds. They should survive ordinary balance changes and fail when sensible play stops winning.

### Battle rules

`tests/helpers/battle_rules.gd` plays campaign levels and Quick play with a random player and checks rules that must hold in every battle after each tick: gold adds up, no enemy is killed or leaked twice, health stays in range, structures and the path map agree, every wave ends and the same seed gives the same battle. The tests play 22 battles. After changing combat or the economy, play more:

```sh
mise exec -- godot --headless -s tests/helpers/battle_rules_cli.gd -- levels=1-10 seeds=100-199
```

A broken rule prints its level, seed, round and tick, and `BattleRules.play(level, seed)` replays it. The checks cannot tell whether a battle is balanced or fun.

### Mutation testing

Line coverage shows which code ran; mutation testing shows whether a test would notice a bug in it. `scripts/mutate.py` copies the project to temporary directories, makes one small change at a time (a flipped comparison, a swapped operator, a constant off by one, a deleted statement and so on) and runs the GUT tests for that file. Tests that fail kill the mutant. A survivor is a change no test notices.

```sh
mise exec -- scripts/verify mutation simulation/systems/economy.gd
mise exec -- scripts/verify mutation --since origin/main --sample 50 --seed 1
mise exec -- scripts/verify mutation --min-score simulation/systems/economy.gd=90
```

With no paths it mutates the simulation rules listed in `DEFAULT_TARGETS`. Each file first runs the tests that name it, then the tests that reach it through other scripts. Runs go in parallel with one copy per CPU core. A full run of the default files (27 files, about 3,100 mutants) takes about two hours on eight cores, and one small file takes a minute or two. The table and each survivor print at the end, and the JSON report goes to `results/mutation/`. Mutants that do not compile are reported as invalid and left out of the score. A weekly workflow runs the default files in four parallel groups (combat, entities, core rules, game and saves) with per-file minimum scores. Raise those scores when tests improve. When you accept a survivor, give the reason in your pull request: either it changes no behaviour or it only affects debug text.

Run `mise exec -- uv run --project balance_ai --locked ruff format balance_ai scripts` and `mise exec -- uv run --project balance_ai --locked gdformat game maps resources simulation tests ui visuals main.gd` to format locally. Review `ruff check --fix` changes before committing.

Update tool pins in `mise.toml` and run `mise lock --platform linux-x64,macos-arm64`. Update Python dependencies in `balance_ai/pyproject.toml` and run `mise exec -- uv lock --project balance_ai`. The resolver requires wheels and applies a three-day release delay. uv also checks packages against the OSV malware list, so `uv run` and `uv sync` stop when OSV cannot be reached. Offline, or during an outage, set `UV_MALWARE_CHECK=0` for that command. Keep action SHA comments and the mise Linux binary checksum in sync with their releases.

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

## Desktop releases

Every PR must add a uniquely named Markdown file under `.changeset/`, including dependency updates. Write one nonempty line describing the effect for players. For example, `.changeset/patch-pause-menu.md` could contain “Fixed the pause menu covering the resume button.” Keep published files unchanged. CI validates this in the required workflows check.

Choose `patch-` for fixes and maintenance, `minor-` for new features or `major-` for breaking changes. The highest bump since the last reachable stable version tag wins. The first minor release is `v0.1.0`. Each GitHub release contains the changelog for that version. No release commit is needed.

PR builds provide a temporary desktop artifact. After the checks and desktop export pass on main, GitHub Actions tags the tested commit and publishes the three ZIPs and SHA256SUMS. Only the current main tip publishes. Rapid merges roll outstanding notes into the next release. Rerunning an already tagged commit skips publication.

To reproduce locally on macOS or Linux, run `mise exec -- scripts/build-game desktop`. The script downloads the pinned Godot export templates (about 1.35 GB) and writes to `results/desktop/`. Set `TEMPLATE_ARCHIVE` to reuse a downloaded archive. The build verifies its SHA-256 before extraction.

## iPhone build

On macOS with Xcode, run `IOS_TEAM_ID=YOURTEAMID mise exec -- scripts/build-game ios`. It exports an Xcode project to `results/ios/` but does not build or install the app. The 10-character Apple team ID goes only into the temporary project copy, and the build stops if it is missing. The temporary copy also turns on ETC2/ASTC texture import, which iOS needs. Set `TEMPLATE_ARCHIVE` to reuse the downloaded templates, as for the desktop build.

Open `results/ios/Bastion.xcodeproj` in Xcode, choose your iPhone and press Run. To compile from the command line instead, run:

```sh
xcodebuild -project results/ios/Bastion.xcodeproj -scheme Bastion -configuration Release \
    -destination 'generic/platform=iOS' -derivedDataPath results/ios/DerivedData \
    -allowProvisioningUpdates CODE_SIGN_STYLE=Automatic DEVELOPMENT_TEAM=YOURTEAMID \
    CODE_SIGN_IDENTITY="Apple Development" build
```

The app lands in `results/ios/DerivedData/Build/Products/Release-iphoneos/Bastion.app`. Automatic signing needs an Apple Development certificate in your keychain whose key codesign may use.

Add `GAME_CENTER=1` to include Game Center sign-in. The build then compiles `ios/game_center.m` into the temporary project copy and asks for the Game Center entitlement. Only a team in the paid Apple Developer Program can sign that app, and players can only sign in once it also exists in App Store Connect. A free personal team has to leave it out.

Game Center cannot work in the browser, as Apple offers it only to native apps. On a Mac it needs the Mac App Store: Apple does not allow it in apps that players download elsewhere, like ours.

## Online saves

`server/` is the Cloudflare Worker that signs players in and keeps their online save. [Its README](server/README.md) covers how it works, how to run it and how to deploy it. The game shows the Account tab only when it has the server's address. Exported games get it from `cloud/api_url.template` in `project.godot`. The editor and the tests have none, so they stay offline unless a debug build gets one from `BASTION_API_URL`. In tests, use `FakeCloud`, never a real server.

## Browser demo

Run `mise exec -- scripts/build-game web`, then `python3 -m http.server 8000 --bind 127.0.0.1 --directory results/web`. Open http://127.0.0.1:8000/ in a WebGL 2 browser. The export uses a single thread so Pages needs no cross-origin isolation headers. Only the temporary web project uses the Compatibility renderer.

With Google Chrome installed, run `mise exec -- uv run --project balance_ai --locked --group web python scripts/check_web.py` to test the menu, the first level and building a tower by touch. CI runs this on PRs. Successful main builds deploy only the contents of results/web to GitHub Pages.
