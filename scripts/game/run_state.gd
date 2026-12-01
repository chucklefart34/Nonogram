class_name RunState
extends RefCounted
## Everything about one roguelite run. Fully serialisable to JSON so a run can
## be resumed at any phase (including mid-puzzle) and, because all randomness
## comes from the run seed, continued on another platform later.

const STAGE_NAMES := ["The Margins", "The Inkwood", "The Archive", "The Author's Desk"]
const STANDARD_STAGES := 4
const BASE_TOLERANCE := 2
const BASE_CONSUMABLE_SLOTS := 3

var seed_value: int = 0
var mode: String = "standard"  # standard | daily | endless
var class_id: String = "apprentice"
var heat: int = 0
var difficulty: String = ""  # easy | hard | hardest ("" = legacy growing grids)
var style: String = "classic"  # visual style (board + scenery) chosen for this run
var stage: int = 0
var step: int = 0
var map: Array = []
var path: Array = []
var hearts: int = 5
var base_max_hearts: int = 5
var coins: int = 0
var score: int = 0
var hints: int = 0
var streak: int = 0
var consumables: Array = []
var relics: Array = []
var upgrades := {}
var relic_state := {}
var meta_stats := {}
var mode_state := {}   # run-wide state for class game modes (Ink, XP, perks, Scrap...)
var phase: String = "map"
var current_node := {}
var puzzle_save := {}
var pending := {}
var stats := {
	"puzzles_solved": 0, "perfect_puzzles": 0, "mistakes": 0, "time": 0.0, "cells_filled": 0,
	"bosses_defeated": 0, "coins_earned": 0, "best_streak": 0, "stages_cleared": 0, "hints_used": 0,
}
var finished := false
var won := false

var _rng: RandomNumberGenerator


static func create(p_class: String, p_mode: String, p_heat: int, p_seed: int, profile: MetaProfile) -> RunState:
	var r := RunState.new()
	r.seed_value = p_seed
	r.mode = p_mode
	r.class_id = p_class
	r.heat = p_heat
	r._rng = RandomNumberGenerator.new()
	r._rng.seed = p_seed
	var cls: Dictionary = DB.class_def(p_class)
	var base: Dictionary = cls.get("base", {})
	var bonus_base := profile.bonus_base() if profile != null else {}
	r.meta_stats = profile.bonus_stats() if profile != null else {}
	if p_heat >= 1:
		r.meta_stats["max_hearts"] = float(r.meta_stats.get("max_hearts", 0.0)) - 1.0
	if p_heat >= 3:
		r.meta_stats["mistake_tolerance"] = float(r.meta_stats.get("mistake_tolerance", 0.0)) - 1.0
	# Class upgrades bought with Lumens.
	var cb := profile.class_bonus(p_class) if profile != null else {"base": {}, "stats": {}, "start_upgrades": []}
	for k in cb["stats"]:
		r.meta_stats[k] = float(r.meta_stats.get(k, 0.0)) + float(cb["stats"][k])
	r.base_max_hearts = int(base.get("hearts", 5)) + int(cb["base"].get("hearts", 0))
	r.coins = int(base.get("coins", 10)) + int(bonus_base.get("coins", 0)) + int(cb["base"].get("coins", 0))
	r.hints = int(base.get("hints", 2)) + int(bonus_base.get("hints", 0)) + int(cb["base"].get("hints", 0))
	for rid in cls.get("start_relics", []):
		r.relics.append(str(rid))
	for uid in cb["start_upgrades"]:
		r.add_upgrade(str(uid))
	for uid in cls.get("start_upgrades", []):
		r.add_upgrade(str(uid))
	# Character level: +damage per level with this class.
	if profile != null:
		var lvl := profile.class_level(p_class)
		if lvl > 1:
			r.meta_stats["damage_mult"] = float(r.meta_stats.get("damage_mult", 0.0)) + float(DB.class_levels.get("damage_per_level", 0.03)) * (lvl - 1)
	r.hearts = r.max_hearts()
	return r


# --- Derived values -------------------------------------------------------

## Fixed grid size for this run's fights, or 0 for legacy growing grids.
func grid_size() -> int:
	return int(DB.difficulty(difficulty).get("size", 0))


func max_hearts() -> int:
	return maxi(1, base_max_hearts + int(Effects.stat(self, "max_hearts")))


func tolerance() -> int:
	return maxi(0, BASE_TOLERANCE + int(Effects.stat(self, "mistake_tolerance")))


func consumable_slots() -> int:
	return BASE_CONSUMABLE_SLOTS + int(Effects.stat(self, "consumable_slots"))


func stage_count() -> int:
	if mode == "endless":
		return 999
	var d := DB.difficulty(difficulty)
	return int(d.get("stages", STANDARD_STAGES)) if not d.is_empty() else STANDARD_STAGES


# --- Style sets (synergies) -----------------------------------------------------

## Pieces owned per style tag (upgrade copies count), plus set_bonus_all.
func tag_counts() -> Dictionary:
	var out := {}
	var bonus := 0
	for uid in upgrades:
		var ud: Dictionary = DB.upgrade(str(uid))
		bonus += int(float(ud.get("stats", {}).get("set_bonus_all", 0.0))) * int(upgrades[uid])
		for t in ud.get("tags", []):
			out[t] = int(out.get(t, 0)) + int(upgrades[uid])
	if bonus > 0:
		for t in DB.synergy_order():
			if int(out.get(t, 0)) > 0:
				out[t] = int(out[t]) + bonus
	return out


## Highest active tier (0, 2, 4 or 6) for a tag.
func set_tier(tag: String, counts: Dictionary = {}) -> int:
	var n := int((counts if not counts.is_empty() else tag_counts()).get(tag, 0))
	var best := 0
	for k in DB.synergy(tag).get("tiers", {}):
		if n >= int(k):
			best = maxi(best, int(k))
	return best


## Sum of a stat over every active set tier (all tiers up to the highest).
func synergy_stat(key: String) -> float:
	if upgrades.is_empty():
		return 0.0
	var counts := tag_counts()
	var total := 0.0
	for tag in counts:
		var tiers: Dictionary = DB.synergy(str(tag)).get("tiers", {})
		for k in tiers:
			if int(counts[tag]) >= int(k):
				total += float(tiers[k].get("stats", {}).get(key, 0.0))
	return total


## How strongly the player's actual play matches each style, 0..1.
func style_scores() -> Dictionary:
	var n := maxf(1.0, float(stats.get("style_attacks", 0)))
	var avg_speed := float(stats.get("style_speed_sum", 0.0)) / n
	var sc := {
		"swift": clampf((avg_speed - 1.0) / 0.8, 0.0, 1.0),
		"deliberate": clampf(float(stats.get("style_slow", 0)) / n, 0.0, 1.0),
		"precise": clampf(float(stats.get("perfect_attacks", 0)) / n, 0.0, 1.0),
		"streak": clampf(float(stats.get("streak_triggers", 0)) / n / 1.5, 0.0, 1.0),
		"picture": clampf(float(stats.get("blessings", 0)) / n * 1.5, 0.0, 1.0),
		"fortune": clampf(float(stats.get("style_gold", 0)) / n + float(coins) / 150.0, 0.0, 1.0),
		"guardian": clampf(float(stats.get("mistakes", 0)) / n / 2.0, 0.0, 1.0),
	}
	if int(stats.get("style_attacks", 0)) < 2:
		for k in sc:
			sc[k] = 0.0
	return sc


## The player's leading style, combining how they play with what they pick.
func top_style() -> String:
	var sc := style_scores()
	var counts := tag_counts()
	var best := ""
	var bv := 0.25
	for t in DB.synergy_order():
		var v := float(sc.get(t, 0.0)) + 0.15 * float(counts.get(t, 0))
		if v > bv:
			bv = v
			best = str(t)
	return best


func stage_name() -> String:
	if stage < STAGE_NAMES.size():
		return STAGE_NAMES[stage]
	return "The Endless Folio %d" % (stage - STAGE_NAMES.size() + 1)


func score_multiplier(for_streak: int = -1) -> float:
	var s := streak if for_streak < 0 else for_streak
	var per := 0.1 * (1.0 + Effects.stat(self, "streak_mult"))
	return 1.0 + per * float(s) + Effects.stat(self, "score_mult")


func is_final_stage() -> bool:
	return stage >= stage_count() - 1


# --- Randomness -----------------------------------------------------------

func rng() -> RandomNumberGenerator:
	if _rng == null:
		_rng = RandomNumberGenerator.new()
		_rng.seed = seed_value
	return _rng


func roll() -> float:
	return rng().randf()


func rand_int(a: int, b: int) -> int:
	return rng().randi_range(a, b)


func pick(arr: Array) -> Variant:
	if arr.is_empty():
		return null
	return arr[rand_int(0, arr.size() - 1)]


func shuffled(arr: Array) -> Array:
	var out := arr.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := rand_int(0, i)
		var tmp: Variant = out[i]
		out[i] = out[j]
		out[j] = tmp
	return out


func derive_seed(key: String) -> int:
	return absi(("%d|%s" % [seed_value, key]).hash())


# --- Mutations ------------------------------------------------------------

func heal(n: int) -> int:
	var before := hearts
	hearts = mini(max_hearts(), hearts + n)
	return hearts - before


func add_relic(id: String) -> void:
	if id.is_empty() or relics.has(id):
		return
	var before := max_hearts()
	relics.append(id)
	var gained := max_hearts() - before
	if gained > 0:
		hearts += gained
	hearts = mini(hearts, max_hearts())


func add_upgrade(id: String) -> void:
	var before := max_hearts()
	upgrades[id] = int(upgrades.get(id, 0)) + 1
	var gained := max_hearts() - before
	if gained > 0:
		hearts += gained
	for a in DB.upgrade(id).get("on_take", []):
		Effects.execute(self, a, {}, str(DB.upgrade(id).get("name", "")))
	hearts = mini(hearts, max_hearts())


func upgrade_count(id: String) -> int:
	return int(upgrades.get(id, 0))


func add_consumable(id: String) -> bool:
	if consumables.size() >= consumable_slots():
		return false
	consumables.append(id)
	return true


func add_stat(key: String, amount: Variant) -> void:
	stats[key] = stats.get(key, 0) + amount


# --- Serialisation --------------------------------------------------------

func to_dict() -> Dictionary:
	return {
		"seed": seed_value, "mode": mode, "class_id": class_id, "heat": heat, "difficulty": difficulty, "style": style,
		"stage": stage, "step": step, "map": map, "path": path,
		"hearts": hearts, "base_max_hearts": base_max_hearts, "coins": coins, "score": score,
		"hints": hints, "streak": streak, "consumables": consumables, "relics": relics,
		"upgrades": upgrades, "relic_state": relic_state, "meta_stats": meta_stats, "mode_state": mode_state,
		"phase": phase, "current_node": current_node, "puzzle_save": puzzle_save,
		"pending": pending, "stats": stats, "finished": finished, "won": won,
		"rng_state": str(rng().state),
	}


static func from_dict(d: Dictionary) -> RunState:
	var r := RunState.new()
	r.seed_value = int(d.get("seed", 1))
	r.mode = str(d.get("mode", "standard"))
	r.class_id = str(d.get("class_id", "apprentice"))
	r.heat = int(d.get("heat", 0))
	r.difficulty = str(d.get("difficulty", ""))
	r.style = str(d.get("style", "classic"))
	r.stage = int(d.get("stage", 0))
	r.step = int(d.get("step", 0))
	r.map = d.get("map", [])
	r.path = d.get("path", [])
	r.hearts = int(d.get("hearts", 5))
	r.base_max_hearts = int(d.get("base_max_hearts", 5))
	r.coins = int(d.get("coins", 0))
	r.score = int(d.get("score", 0))
	r.hints = int(d.get("hints", 0))
	r.streak = int(d.get("streak", 0))
	r.consumables = d.get("consumables", [])
	r.relics = d.get("relics", [])
	r.upgrades = d.get("upgrades", {})
	r.relic_state = d.get("relic_state", {})
	r.meta_stats = d.get("meta_stats", {})
	r.mode_state = d.get("mode_state", {})
	r.phase = str(d.get("phase", "map"))
	r.current_node = d.get("current_node", {})
	r.puzzle_save = d.get("puzzle_save", {})
	r.pending = d.get("pending", {})
	var st: Dictionary = d.get("stats", {})
	for k in st:
		r.stats[k] = st[k]
	r.finished = bool(d.get("finished", false))
	r.won = bool(d.get("won", false))
	r._rng = RandomNumberGenerator.new()
	r._rng.seed = r.seed_value
	var state_str := str(d.get("rng_state", ""))
	if state_str.is_valid_int():
		r._rng.state = state_str.to_int()
	return r
