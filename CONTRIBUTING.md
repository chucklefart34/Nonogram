# Contributing to Inkbound

Thanks for helping! Bug reports, balance feedback, new relics and code are all welcome.

## Setup

1. Install Godot **4.7.2** (standard, non-.NET).
2. Clone the repo and open `project.godot`.
3. Run the tests before and after your change:
   ```bash
   godot --headless --path . res://tests/test_runner.tscn
   ```

## Guidelines

- **Keep logic out of the UI.** Rules belong in `scripts/core` (puzzle logic) or `scripts/game` (roguelite rules). The UI calls into them and listens to signals.
- **Content is data.** New relics, upgrades, modifiers, bosses, events and unlocks should normally be JSON-only changes in `data/`. If a new mechanic needs code, add a generic stat, trigger or action to `Effects` rather than special-casing an id. See [docs/MODDING.md](docs/MODDING.md).
- **Never ship unfair puzzles.** Anything that changes what the player can see or do must keep the puzzle solvable by logic. Fog, for example, re-checks solvability for every clue it hides.
- **Deterministic randomness.** Use the run's RNG (`run.roll()`, `run.rand_int()`, `run.derive_seed()`) or a session RNG seeded from the node, never the global `randf()`, for anything that affects gameplay.
- **Both platforms.** Test at a portrait phone size (e.g. 390×844 window) *and* a desktop size. The layout switches automatically.
- **Style.** Tabs for indentation, static types where practical, `snake_case` names, one class per file.
- **Tests.** Add a test in `tests/test_runner.gd` for new rules.

## Pull requests

- Keep PRs focused. Describe *why* as well as *what*.
- Include balance notes for content changes (rarity, intended synergies).
- Don't commit build output, `.godot/`, signing certificates, provisioning profiles or secrets. The `.gitignore` already covers these.

## Reporting bugs

Include your platform (Windows version or iPhone model + iOS version), the run seed if relevant (shown in a save file under `saves/run.json`), and steps to reproduce.
