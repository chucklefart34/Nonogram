# Inkbound

**A nonogram roguelite.** Solve procedurally generated picross puzzles, build a run out of relics and upgrades, survive modifiers and bosses, and unlock new ways to play. One shared Godot 4 codebase for **Windows PC** and **iPhone**.

![Main menu](docs/screenshots/menu.png)
![Gameplay (desktop)](docs/screenshots/gameplay-desktop.png)
![Gameplay (iPhone)](docs/screenshots/gameplay-iphone.png)

> Screenshot placeholders: add images to `docs/screenshots/` after your first build.

## Features

- **Fair, generated puzzles.** Every puzzle is generated from a seed and verified by a line-logic solver: exactly one solution, reachable by pure logic with no guessing. Grids grow from 5×5 to 15×15 (up to 20×20 in Endless).
- **Roguelite runs.** 4 stages with branching paths: puzzles, elites, events, shops, a campfire, and a boss at the end of each stage.
- **30 relics** (common → legendary) with real synergies, **17 stacking upgrades**, **5 consumables**.
- **8 puzzle modifiers**: Fog, Rush, Fragile, Inverted, Locked Cells, Heavy Ink, Perfect Run and Double Trouble. Each one is designed so the puzzle stays logically solvable.
- **6 bosses** with their own mechanics: the Collector, Clockmaker, Trickster, Corrupted Grid, Archivist and the Grand Weaver.
- **5 classes**: Apprentice, Scholar, Gambler, Perfectionist, Speedrunner.
- **Meta progression**: earn Lumens every run. Spend them on classes, relic sets, starting bonuses, board themes, the Daily Challenge, Endless Mode and Heat challenge levels.
- **Streaks and combos**: perfect puzzles build a multiplier that boosts score and, with the right relics, coins.
- **Adaptive UI**: a touch-first portrait layout on iPhone, and a three-column desktop layout on PC (relics | board | info). The layout switches automatically when the window is resized.
- **Mouse, touch and keyboard**: tap or long-press, drag-to-paint, pinch zoom, right-click to mark, full keyboard play.
- **Zero required assets**: all sound effects and the music loop are synthesized at runtime. You can drop in your own audio files to replace them.
- **Crash-safe local saves** (JSON, versioned, with a backup copy). You can resume mid-puzzle, and the save layer is ready for a cloud backend.

## Quick start

1. Install **Godot 4.7.2** (standard edition, not .NET) from [godotengine.org](https://godotengine.org/download).
2. Clone this repository and open `project.godot` in Godot.
3. Press **F5** to play.

Run the tests from the command line:

```bash
godot --headless --path . res://tests/test_runner.tscn
```

## Building

| Platform | Guide |
|---|---|
| Windows `.exe` | [docs/BUILD_WINDOWS.md](docs/BUILD_WINDOWS.md) |
| iOS (Xcode, TestFlight, App Store) | [docs/BUILD_IOS.md](docs/BUILD_IOS.md) |

GitHub Actions (`.github/workflows/build.yml`) runs the test suite and exports a Windows build on every push. It uploads a zipped `.exe` as a build artifact and attaches it to releases when you push a `v*` tag.

## Documentation

- [Gameplay guide](docs/GAMEPLAY.md)
- [Controls](docs/CONTROLS.md)
- [Architecture](docs/ARCHITECTURE.md)
- [Adding relics, upgrades, modifiers, bosses and events](docs/MODDING.md)
- [Contributing](CONTRIBUTING.md)

## Project layout

```
data/              JSON content: relics, upgrades, consumables, modifiers, bosses, classes, events, unlocks
scenes/main.tscn   Entry scene
scripts/core/      Engine-agnostic puzzle logic: generator, line solver, board state
scripts/game/      Roguelite rules: run state, effects engine, rewards, shop, events, puzzle session
scripts/save/      Save backends (local file; cloud-ready interface)
scripts/autoload/  Singletons: DB, Saves, Game, AudioManager, Haptics
scripts/ui/        Screens and reusable UI components (built in code)
tests/             Headless test suite
docs/              Guides
```

## Status

This is an open-source project in active development. The Windows export and the test suite run in CI. The iOS export is configured, but it has not yet been built, signed or tested on a device. Follow [docs/BUILD_IOS.md](docs/BUILD_IOS.md) to do that yourself.

## License

[MIT](LICENSE). All code, data, and generated audio are original.
