# Inkbound

**A nonogram roguelite.** Solve procedurally generated picross puzzles, build a run out of relics and upgrades, survive modifiers and bosses, and unlock new ways to play. One shared Godot 4 codebase for **Windows PC** and **iPhone**.

![Main menu](docs/screenshots/menu.png)
![Gameplay (desktop)](docs/screenshots/gameplay-desktop.png)
![Gameplay (iPhone)](docs/screenshots/gameplay-iphone.png)

> Screenshot placeholders: add images to `docs/screenshots/` after your first build.

## Features

- **Attack loop.** Every fight is an enemy with HP. Each attack: a 3-second countdown, a fresh puzzle, fill what you think is right, then Submit. Damage = (correct − wrong) × a speed multiplier. Wrong cells are mistakes; past your shield, each one costs a heart.
- **Pick your difficulty.** Easy 4×4, Hard 5×5 or Hardest 6×6 for every fight in the run.
- **Fair, generated puzzles.** Every puzzle is generated from a seed and verified by a line-logic solver: exactly one solution, reachable by pure logic with no guessing.
- **Roguelite runs.** 4 stages with branching paths: puzzles, elites, events, shops, a campfire, and a boss at the end of each stage.
- **30 relics** (common → legendary) with real synergies, **40 stacking upgrades**, including streak upgrades that place free cells in their own colour,, **5 consumables**.
- **8 puzzle modifiers**: Fog, Rush, Fragile, Inverted, Locked Cells, Heavy Ink, Perfect Run and Double Trouble. Each one is designed so the puzzle stays logically solvable.
- **6 bosses** with their own mechanics: the Collector, Clockmaker, Trickster, Corrupted Grid, Archivist and the Grand Weaver.
- **6 classes**: Apprentice, Purist (classic random puzzles for pure practice), Scholar, Gambler, Perfectionist, Speedrunner, each with its own permanent upgrade tree.
- **Meta progression**: earn Lumens every run. Spend them on classes, relic sets, starting bonuses, board themes, the Daily Challenge, Endless Mode and Heat challenge levels.
- **Streaks and combos**: perfect puzzles build a multiplier that boosts score and, with the right relics, coins.
- **Adaptive UI**: a touch-first portrait layout on iPhone, and a three-column desktop layout on PC (relics | board | info). The layout switches automatically when the window is resized.
- **Mouse, touch and keyboard**: tap or long-press, drag-to-paint, pinch zoom, right-click to mark, full keyboard play.
- **Field-journal look.** Watercolour paper, ink linework, sky and sap-green washes, vermilion seal stamps and red dragonflies drifting over the hills. Hand-lettered fonts (Klee One, Kalam).
- **Zero required audio assets**: wood, brush, kalimba, temple-bell and wind-chime effects and a summer-field music loop are all synthesized at runtime. You can drop in your own audio files to replace them.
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

[MIT](LICENSE). All code, data, art and generated audio are original.

Fonts are under the SIL Open Font License 1.1 (see `assets/fonts/`):
- [Klee One](https://fonts.google.com/specimen/Klee+One) by Fontworks Inc. (subset to Latin + 墨)
- [Kalam](https://fonts.google.com/specimen/Kalam) by Indian Type Foundry
