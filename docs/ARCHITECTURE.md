# Architecture

Inkbound is one Godot 4 project with one GDScript codebase. All rules, generation, progression, economy and saving are shared between platforms. Platform differences are limited to input and layout, and they are decided at runtime.

## Why GDScript (not C#)

Godot 4's C#/.NET support for iOS export is still experimental. GDScript exports cleanly to both Windows and iOS with no extra toolchain, so the whole game is written in it.

## Layers

```
┌──────────────────────────────────────────────────────────────┐
│ UI (scripts/ui)                                              │
│   main.gd · screens/* · components/* (BoardView, cards, HUD) │
├──────────────────────────────────────────────────────────────┤
│ Flow (scripts/autoload/game.gd)                              │
│   screen routing, run lifecycle, autosave                    │
├──────────────────────────────────────────────────────────────┤
│ Game rules (scripts/game)                                    │
│   RunState · RunGenerator · PuzzleSession · Effects          │
│   Rewards · Shop · EventLogic · MetaProfile                  │
├──────────────────────────────────────────────────────────────┤
│ Puzzle core (scripts/core) — no engine nodes, no autoloads   │
│   LineSolver · NonogramSolver · PuzzleGenerator              │
│   NonogramPuzzle · BoardState                                │
├──────────────────────────────────────────────────────────────┤
│ Data (data/*.json via DB) · Persistence (Saves + SaveBackend)│
└──────────────────────────────────────────────────────────────┘
```

Each layer only depends on the layers below it. The core and game layers never touch nodes or input, so they run in the headless tests.

## Puzzle generation & fairness

`PuzzleGenerator.generate(w, h, seed, smoothing, density)`:

1. Seeded random noise at ~56% density.
2. Optional neighbourhood smoothing. More smoothing makes picture-like blobs, which are easier, so early stages use more of it.
3. **Repair loop**: run `NonogramSolver` (iterated exact line deduction). While it gets stuck, take an undetermined cell and toggle it in the solution (empty → filled first), then re-solve. Every repair adds information, and a full grid is trivially solvable, so the loop always ends.

A puzzle is accepted only when the solver reaches `SOLVED` from a blank board. That proves the solution is **unique** and **reachable by logic alone**. The tests confirm this, including brute-force enumeration of every 4×4 grid.

`LineSolver.solve_line` uses a forward/backward dynamic program to find the cells that are fixed in every valid placement of a line's blocks. It costs O(n²·k) per line.

Modifiers keep puzzles fair:

- **Fog** hides clues one at a time and re-runs the solver with those lines masked. A hide that breaks solvability is undone.
- **Locked cells** use at most one cell per row and column, so a lock can always be opened by resolving its row.
- **Inverted** clues change only how the clue is drawn, and they are visibly flagged.

## Run model

`RunState` is a plain serialisable object holding the seed, stage map, resources, relics, upgrades, stats and the current `phase` (`map`, `puzzle`, `reward`, `shop`, `event`). All randomness comes from its seeded RNG. The RNG state is saved as a string, so it survives JSON without precision loss. Node seeds come from `derive_seed()`.

`PuzzleSession` runs a single encounter (possibly multi-part). The UI calls `act(index, "fill"|"mark"|"unmark")`, `use_hint()`, `undo()` and `tick(delta)`, and listens to signals (`cells_changed`, `mistake_made`, `line_completed`, `completed`, `failed`...). It can be saved and resumed mid-puzzle with `to_save()` / `resume()`.

`Rewards.settle()` runs exactly once per encounter. The result is stored in `run.pending`, so reloading the reward screen never pays twice.

## Effects engine

Relics, classes, upgrades, consumables and events share one vocabulary (`scripts/game/effects.gd`):

- **Stats**: numbers summed from the class, relics, upgrades × count, and permanent unlocks (`Effects.stat(run, "mistake_tolerance")`).
- **Triggers**: `{"on": event, "if": {conditions}, "do": action, ...}`, fired by `Effects.fire(run, event, ctx)`.
- **Actions**: `coins`, `heal`, `hints`, `reveal`, `forgive`, `solve_line`, `revive`, `relic`...

See [MODDING.md](MODDING.md) for the full list.

## Saving

`Saves` writes versioned JSON envelopes (`{schema, saved_at, platform, data}`) through a `SaveBackend`:

- `LocalFileBackend` writes to `user://saves/` (`%APPDATA%\Inkbound\saves` on Windows; the app sandbox on iOS). Writes are atomic: temp file, then `.bak` of the previous file, then rename. Reads fall back to `.bak`.
- To add cloud saves, subclass `SaveBackend` (for example, iCloud key-value or a REST service), call `Saves.set_backend()`, and use `saved_at` to resolve conflicts. Game code doesn't change.

Slots: `profile` (Lumens, unlocks, collection, stats), `settings`, `run` (including mid-puzzle state). The game saves at every phase change, every 15 s during puzzles, and when the app is backgrounded or closed.

## UI & platforms

- **One responsive UI.** `BaseScreen` decides between *portrait* and *wide* layouts from the available size, and rebuilds when that changes. Wide layouts use the extra space: relics on the left, the board in the centre, encounter info and controls on the right. They don't just stretch the phone UI.
- **Stretch settings.** Base viewport 720×1280, `canvas_items` stretch, `expand` aspect. The UI scales with the shorter screen dimension and gains extra space on the longer one.
- **Safe area.** On iOS, `main.gd` applies `DisplayServer.get_display_safe_area()` margins.
- **Input.** `BoardView` handles mouse (left/right/drag/wheel/middle-pan), touch (tap, long-press, drag, two-finger pinch/pan; emulated mouse events are told apart by `InputEvent.DEVICE_ID_EMULATION`) and keyboard (cursor actions from the input map that `Game` registers at startup).
- **Feedback.** `AudioManager` synthesizes every sound at startup, plus a music loop generated on a worker thread. `Haptics` wraps `Input.vibrate_handheld` and does nothing on desktop.

## Tests

`tests/test_runner.tscn` covers the line solver, generator validity and uniqueness, determinism, brute-force uniqueness, undo, mistakes and hearts, fog solvability, locks, hint progress, save/load round-trips, and a full simulated run won by a bot. CI runs it on every push.
