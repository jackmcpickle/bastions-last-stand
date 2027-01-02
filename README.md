# Bastion's Last Stand

A pixel art tower defense where angels and demons fight a steampunk war. Pick a side, build a maze of towers and walls, and keep your castle standing. Built with Godot 4.8.

[**Play in your browser**](https://bastions-last-stand.mcpickle.com.au/) · [Download desktop builds](https://github.com/jackmcpickle/bastions-last-stand/releases/latest)

![Towers of the Radiant Order hold a causeway between two chasms in level 8, Shadow Strike](docs/demo.png)

## Features

- **Learn to play**: three short lessons go through every tower, the wall and fourteen enemies.
- **Ten campaign levels**, each with its own full-screen map. From level 4 the maps run past the screen: a valley, an island, a causeway between chasms, a star.
- **Two sides**, the Radiant Order and the Shadow Covenant. Each has its own towers, castle, music, talents and story told in comics.
- **Six towers and a wall**, each with branching upgrades. Block a road and the enemy finds another, or breaks through.
- **Omens** from level 3: take one of three cards, each a power paired with a threat.
- **Talents** earned by winning levels, spent on a branching map around your castle.
- **Phone and desktop**: play by touch or mouse, in landscape or upright.

| Omens | Talents |
| --- | --- |
| ![Three omen cards to choose from between waves](docs/omens.png) | ![The Radiant Order's talent map](docs/talents.png) |

| Choose a level | Upright on a phone |
| --- | --- |
| ![The level list with five of ten levels cleared](docs/levels.png) | <img src="docs/phone.png" alt="The Shadow Covenant defending level 10 on an upright screen" width="260"> |

## How to play

New to the game? Pick a side, choose **Learn to play** and follow the notes. Otherwise:

1. Open the game in a browser with WebGL 2, pick a side and choose **First Steps**.
2. Tap a tile near the road to open the build wheel, then tap a tower.
3. Press **Start wave**, or Space. You can keep building while enemies come. After each wave the next one starts by itself in 20 seconds, or sooner for extra gold if you press the button.
4. Tap a tower to see its details, or hold it to upgrade it from the wheel.

Pinch, turn the mouse wheel or use **+** and **-** (hidden on touchscreens) to zoom, and drag to move around the map. Red arrows point to enemy gates out of sight. **Settings** has 1× to 4× speed. Progress is stored in this browser, and a save code in **Settings** on the level list moves it to another device. [Controls and design decisions](docs/demo.md) has the rest.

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

Choose **First Steps** to start the campaign, which has ten waves per level, or **Endless play** for a siege with no last wave on the largest map, with three enemy gates and every tower open.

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
