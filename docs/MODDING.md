# Adding Content

Almost all content is data in `data/*.json`. The data is loaded by the `DB` autoload, and whole numbers are normalized to ints. Restart the game after editing.

## Relics — `data/relics.json`

```json
{"id": "golden_pencil", "name": "Golden Pencil", "rarity": "common", "glyph": "GP",
 "desc": "Perfect puzzles grant +6 coins.",
 "unlock": "relics_arcane",
 "stats": {"mistake_tolerance": 1},
 "triggers": [{"on": "puzzle_complete", "if": {"perfect": true}, "do": "coins", "amount": 6}]}
```

- `rarity`: `common` | `uncommon` | `rare` | `legendary`. This sets drop weight and shop price.
- `glyph`: 1–2 characters drawn on the medallion.
- `unlock` *(optional)*: id of an unlock in `unlocks.json` that must be bought before the relic can appear.
- `stats` and `triggers`: see below. Use either or both.

## Stats

Stats are summed across the class, relics, upgrades (× count) and bought unlocks.

| Stat | Meaning |
|---|---|
| `max_hearts` | Extra max hearts (gaining one also heals one) |
| `mistake_tolerance` | Free mistakes per puzzle (base 2) |
| `hints_per_stage` / `hints_per_puzzle` | Hints granted at stage / puzzle start |
| `puzzle_start_reveal` | Correct cells revealed when a puzzle starts |
| `coin_mult` | Additive coin multiplier (0.5 = +50%) |
| `elite_boss_coin_mult` | Coin multiplier on elite, boss and challenge puzzles |
| `timed_coin_mult` | Coin multiplier on timed puzzles |
| `coins_from_mult` | If > 0, the score multiplier also multiplies coins |
| `coin_variance` | If > 0, coin rewards are randomized 0.5×–2× |
| `score_mult` | Added to the score multiplier |
| `cell_score_mult` | Extra points per correct cell (1 = double) |
| `streak_mult` | Perfect streaks raise the multiplier faster |
| `streak_keep` | If > 0, a broken streak is halved instead of reset |
| `speed_bonus_mult` / `perfect_bonus_mult` | Boost those reward lines |
| `shop_discount` | Fractional discount (capped at 60%) |
| `shop_slots` | Extra relics in shops |
| `free_rerolls` | Free shop rerolls per shop |
| `fog_reduce` / `fog_extra` | Fewer / more hidden clues |
| `timer_mult` | Longer timers |
| `luck` | Chance effects roll this many extra times |
| `consumable_slots` | Extra consumable slots (base 3) |

To add a new stat, read it with `Effects.stat(run, "your_stat")` wherever it matters.

## Triggers

`{"on": EVENT, "if": {CONDITIONS}, "do": ACTION, ...params}`

**Events**: `stage_start`, `puzzle_start`, `correct_fill`, `line_complete`, `mistake`, `puzzle_complete`, `would_die`.

**Conditions** (all optional, all must pass):

| Key | Passes when |
|---|---|
| `perfect: true/false` | The puzzle was (not) perfect (`puzzle_complete`) |
| `boss: true` / `elite: true` | Encounter type |
| `min_cells: N` | Puzzle has at least N cells |
| `streak_at_least: N` | Current perfect streak ≥ N |
| `every: N` | Every Nth time this trigger's event fires (counted per run) |
| `chance: P` | Random roll (affected by `luck`) |
| `once_per_run: true` | Only the first time |

## Actions

These are shared by triggers, upgrades (`on_take`), consumables and events.

| `do` | Params | Effect |
|---|---|---|
| `coins` | `amount` | Gain coins (multiplied on `puzzle_complete`) |
| `interest` | `per`, `max` | 1 coin per `per` coins held, up to `max` |
| `heal` | `amount` | Restore hearts |
| `max_hearts` | `amount` | Change max hearts |
| `hints` | `amount` | Gain hints |
| `score` | `amount` | Gain score |
| `random_bonus` | | Coins, a hint, a heart or score |
| `forgive` | `amount` | Next N mistakes this puzzle are forgiven |
| `reveal` | `amount` | Reveal N correct cells |
| `mark_line` | `amount` | Mark the empty cells of N random rows |
| `solve_line` | `amount` | Solve N random unfinished lines |
| `add_time` | `amount` | Add seconds to the timer |
| `revive` | `amount` | Set hearts to N (use on `would_die`) |
| `relic` | `rarity` | Grant a relic (`common`...`legendary`, or `random`/`elite`/`boss` tiers) |
| `consumable` | | Grant a random consumable |
| `upgrade_choice` | | (events) Offer 3 upgrades |
| `challenge_puzzle` | `modifiers`, `reward` | (events) Start a special puzzle |

New action: add a `match` branch in `Effects.execute()`.

## Upgrades — `data/upgrades.json`

```json
{"id": "steady_hand", "name": "Steady Hand", "rarity": "uncommon", "max": 3,
 "desc": "+1 free mistake per puzzle.", "stats": {"mistake_tolerance": 1},
 "on_take": [{"do": "heal", "amount": 1}]}
```

`max` caps stacking. `stats` scale with the number owned.

## Consumables — `data/consumables.json`

```json
{"id": "clarity_flask", "name": "Clarity Flask", "glyph": "CF", "price": 15, "needs": "puzzle",
 "desc": "Reveal 3 correct cells.", "do": "reveal", "amount": 3}
```

`needs`: `puzzle`, `timer` (only usable with a timer) or `any`.

## Modifiers — `data/modifiers.json`

```json
{"id": "fog", "name": "Fog", "glyph": "FG", "min_stage": 0, "weight": 10, "coins": 4,
 "desc": "...", "params": {"fraction": 0.2}, "elite_only": false}
```

The built-in ids (`fog`, `rush`, `fragile`, `inverted`, `locked`, `heavy`, `perfect_run`, `double_trouble`) have behaviour in `PuzzleSession`. To add a new mechanic:

1. Add the JSON entry.
2. Implement it in `PuzzleSession._load_part()` (setup) and/or `act()`/`tick()` (rules).
3. **Keep it fair.** If it hides or restricts information, verify solvability with `NonogramSolver.solve(..., hidden_rows, hidden_cols)` as Fog does.
4. Draw it in `BoardView` if it needs visuals.

## Bosses — `data/bosses.json`

```json
{"id": "clockmaker", "name": "The Clockmaker", "title": "Keeper of Hours", "color": "#4f86e8",
 "stages": [0, 1, 2], "desc": "...", "parts": 1, "size_bonus": 0,
 "modifiers": ["rush"], "time_factor": 0.85, "line_time_bonus": 4, "coins": 20}
```

Boss-specific keys: `parts` (multi-puzzle), `size_bonus`, `time_factor`, `line_time_bonus`, `trickster_interval`, `locked_fraction`. `stages` uses 0-based stage indices (3 = final stage; Endless reuses stage 3 bosses).

## Events — `data/events.json`

```json
{"id": "gamble_table", "name": "The Gambling Table", "weight": 8, "text": "...",
 "choices": [{"label": "Bet 15 coins", "cost": {"coins": 15}, "chance": 0.5,
              "gain": [{"do": "coins", "amount": 40}], "fail": []}]}
```

`cost` can include `coins`, `hearts` and `max_hearts`. Choices the player can't afford are disabled, and costs can never kill the player.

## Classes — `data/classes.json`

`base` sets starting `hearts`, `hints` and `coins`. `stats`, `triggers` and `start_relics` work like relics. `unlock` links to an unlock id.

## Unlocks — `data/unlocks.json`

Unlock entries have an `id`, `category`, `name`, `cost`, `desc`, an optional `requires`, and optional `stats`/`base` bonuses applied to every new run. `theme` links a board theme. Class and relic unlock ids are referenced from `classes.json`/`relics.json`.

## Board themes

Themes are in `DB.BOARD_THEMES` (`scripts/autoload/db.gd`). Add a palette there and an unlock with `"theme": "your_id"`.

## Audio

Put files in `assets/audio/`: `music.ogg`, or `sfx/<name>.wav|.ogg` where `<name>` is one of `click fill mark mistake line complete coin reward boss hint unlock heart buy error`. Missing files fall back to the synthesized sounds.
