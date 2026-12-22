# Bastion's Last Stand

Tower defense game with dynamic maze building and deep tower upgrade trees. Built with Godot 4.8.

[**Play in your browser**](https://jackmcpickle.github.io/bastions-last-stand/) · [Download desktop builds](https://github.com/jackmcpickle/bastions-last-stand/releases/latest)

Use a WebGL 2 browser with a mouse or trackpad. Choose **First Steps**, select the first tower, click a tile near a red gate and press Space to start. Build during waves, hold Shift to place several towers or walls, and click a structure to upgrade it. Use **Pause & settings** to choose 1× to 4× speed. Progress is stored in this browser.

## Download

Open [GitHub Releases](https://github.com/jackmcpickle/bastions-last-stand/releases/latest) and extract the ZIP for your system. Godot is included.

| Platform | Download | Launch |
| --- | --- | --- |
| macOS, Apple silicon or Intel | Bastion-macOS.zip | Open the app |
| Windows x64 | Bastion-Windows-x64.zip | Run Bastion.exe |
| Linux x64 | Bastion-Linux-x64.zip | Run ./Bastion.x86_64 |

Keep the executable and its .pck file together. Windows may show a publisher warning. The Mac app is ad hoc signed and has no Apple notarization, so Gatekeeper may block it.

## Quick Start

On macOS, double-click **Play Demo.command** with Godot 4.8 installed. On other platforms, import project.godot in Godot 4.8 and run main.tscn.

Choose **First Steps** to start the ten-level campaign with ten waves per level or **Quick play** for the standalone ten-wave siege. Place a bolt tower (the first in the list) near each red gate and press Space. See [controls and design decisions](docs/demo.md).

![A Seraph Ballista and a Brass Bulwark defending the castle in First Steps](docs/demo.png)

## Development Setup

Install [mise](https://mise.jdx.dev/) and review `mise.toml` before trusting the checkout.

```bash
mise trust
mise install --locked
mise exec -- scripts/verify all
```

The toolchain lock covers macOS ARM64 for local development and Linux x64 for CI. See [Contributing](CONTRIBUTING.md) for the individual checks, hooks and lockfile updates.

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
