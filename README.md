# Bastion's Last Stand

Tower defense game with dynamic maze building and deep tower upgrade trees. Built with Godot 4.8.

## Quick Start

On macOS, double-click **Play Demo.command** with Godot 4.8 installed. On other platforms, import project.godot in Godot 4.8 and run main.tscn.

Choose **First Steps** to start the campaign or **Quick play** for the standalone ten-wave siege. Place an archer near each red gate and press Space. See [controls and design decisions](docs/demo.md).

![Two archers defending the shrine](docs/demo.png)

## Development Setup

### Requirements

- Godot 4.8+
- Python 3.10+ (for linting/balance AI)

### Linting

```bash
# Install gdtoolkit
python -m venv .tools/env
source .tools/env/bin/activate  # Windows: .tools\env\Scripts\activate
pip install -r requirements-dev.txt

# Format GDScript
gdformat simulation/ tests/ resources/ maps/ ui/ game/ visuals/ main.gd

# Lint GDScript
gdlint simulation/ tests/ resources/ maps/ ui/ game/ visuals/ main.gd

# Install pre-commit hooks
pre-commit install
```

### Testing

```bash
# First setup, from the project root
git clone --depth 1 --branch v9.6.1 https://github.com/bitwes/Gut.git .tools/gut
mkdir -p addons
cp -R .tools/gut/addons/gut addons/
godot --headless --import

# Run GUT tests (headless)
godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit
```

## Project Structure

```
├── simulation/      # Core game simulation (headless, testable)
│   ├── core/        # GameState, BalanceConfig, TickProcessor
│   ├── systems/     # Combat, Economy, Pathfinding, Targeting
│   ├── entities/    # SimTower, SimEnemy, SimGroundEffect
│   ├── ai/          # AI player for balance testing
│   └── runner/      # SimulationRunner for batch testing
├── visuals/         # 3D rendering system
│   ├── core/        # GridToWorld, VisualWorld, ModelLoader
│   ├── entities/    # VisualTower, VisualEnemy, VisualShrine
│   ├── materials/   # Toon shaders and materials
│   └── shaders/     # Post-processing (outlines)
├── assets/          # Pixel sprites, audio and 3D models
│   └── models/      # GLTF models (towers/, enemies/, shrines/)
├── game/            # Game managers and autoloads
├── tests/           # GUT unit/integration tests
├── ui/              # UI screens and components
├── resources/       # Game data (towers, enemies, waves)
├── maps/            # Map definitions
├── balance_ai/      # Python AI for auto-balance tuning
└── addons/          # GUT testing framework
```

## Documentation

- [Game Design Document](Bastion_Last_Stand_GDD.md)
- [Art Direction](Bastion_Art_Direction.md)
- [Simulation System](Bastion_Simulation_System.md)
- [Balance AI](balance_ai/README.md)

## License

Proprietary - All rights reserved
