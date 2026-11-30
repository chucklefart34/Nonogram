class_name RunGenerator
extends RefCounted
## Builds stage maps, encounter nodes and randomized offers.
## Every function draws from the run's seeded RNG, so a run is reproducible.

## Each step offers `count` options drawn from `pool` (no duplicates).
const LAYOUT := [
	{"pool": ["puzzle"], "count": 1},
	{"pool": ["puzzle", "elite", "event"], "count": 2},
	{"pool": ["puzzle"], "count": 1},
	{"pool": ["shop", "event", "elite", "puzzle"], "count": 3},
	{"pool": ["puzzle", "elite"], "count": 2},
	{"pool": ["shop", "rest"], "count": 2},
	{"pool": ["boss"], "count": 1},
]

const RARITY_WEIGHTS := {
	"normal": {"common": 62, "uncommon": 28, "rare": 9, "legendary": 1},
	"elite": {"common": 35, "uncommon": 42, "rare": 20, "legendary": 3},
	"boss": {"common": 0, "uncommon": 35, "rare": 50, "legendary": 15},
	"shop": {"common": 50, "uncommon": 33, "rare": 14, "legendary": 3},
}


static func begin_stage(run: RunState) -> void:
	run.step = 0
	run.path = []
	run.map = []
	for s in LAYOUT.size():
		var spec: Dictionary = LAYOUT[s]
		var pool: Array = run.shuffled(spec["pool"])
		var opts := []
		for i in mini(int(spec["count"]), pool.size()):
			opts.append(make_node(run, str(pool[i]), s, i))
		run.map.append(opts)
	var extra := int(Effects.stat(run, "hints_per_stage"))
	if run.stage > 0 and extra > 0:
		run.hints += extra
	Effects.fire(run, "stage_start", {})


static func size_range(stage: int) -> Vector2i:
	match stage:
		0:
			return Vector2i(5, 7)
		1:
			return Vector2i(7, 10)
		2:
			return Vector2i(10, 12)
		3:
			return Vector2i(12, 15)
	var extra := stage - 4
	return Vector2i(mini(13 + extra, 18), mini(15 + extra, 20))


static func smoothing_for(stage: int) -> float:
	return maxf(0.15, 0.8 - 0.17 * float(stage))


static func make_node(run: RunState, type: String, step: int, opt: int) -> Dictionary:
	var stage := run.stage
	var node := {
		"type": type, "w": 0, "h": 0, "mods": [], "boss": "", "parts": 1,
		"seed": run.derive_seed("node:%d:%d:%d" % [stage, step, opt]),
		"smoothing": smoothing_for(stage),
	}
	var r := size_range(stage)
	match type:
		"puzzle":
			var w := run.rand_int(r.x, r.y)
			node["w"] = w
			node["h"] = clampi(w + (run.rand_int(0, 1) if run.roll() < 0.35 else 0), 5, 20)
			var chances: Array = [0.15, 0.35, 0.55, 0.7]
			var chance: float = float(chances[mini(stage, 3)]) + (0.25 if run.heat >= 2 else 0.0)
			if run.roll() < chance:
				node["mods"] = roll_modifiers(run, 1, false)
		"elite":
			node["w"] = mini(r.y + (1 if stage >= 4 else 0), 20)
			node["h"] = node["w"]
			var n := 1 + (1 if stage >= 2 and run.roll() < 0.5 else 0)
			node["mods"] = roll_modifiers(run, n, true)
			var rolled: Array = node["mods"]
			if rolled.has("double_trouble"):
				node["parts"] = 2
				node["w"] = maxi(5, int(node["w"]) - 2)
				node["h"] = node["w"]
		"boss":
			var bid := pick_boss(run)
			var b: Dictionary = DB.boss(bid)
			node["boss"] = bid
			node["parts"] = int(b.get("parts", 1))
			var size := clampi(r.y + int(b.get("size_bonus", 0)), 5, 20)
			node["w"] = size
			node["h"] = size
			var boss_mods: Array = b.get("modifiers", [])
			var mods: Array = boss_mods.duplicate()
			if run.heat >= 5:
				for m in roll_modifiers(run, 1, false):
					if not mods.has(m):
						mods.append(m)
			node["mods"] = mods
		"event":
			node["event"] = roll_event(run)
		"rest":
			node["event"] = str(DB.rest_event.get("id", "campfire"))
	# Difficulty fixes the grid size of every fight.
	var gs := run.grid_size()
	if gs > 0 and type in ["puzzle", "elite", "boss"]:
		node["w"] = gs
		node["h"] = gs
		node["parts"] = 1
	return node


static func roll_modifiers(run: RunState, count: int, elite: bool) -> Array:
	var pool := []
	var weights := []
	for id in DB.modifier_order:
		var m: Dictionary = DB.modifier(id)
		if int(m.get("min_stage", 0)) > run.stage:
			continue
		if bool(m.get("elite_only", false)) and not elite:
			continue
		pool.append(id)
		weights.append(int(m.get("weight", 1)))
	var out := []
	for i in count:
		var id := _weighted_pick(run, pool, weights)
		if id.is_empty():
			break
		out.append(id)
		var k := pool.find(id)
		pool.remove_at(k)
		weights.remove_at(k)
	return out


static func _weighted_pick(run: RunState, items: Array, weights: Array) -> String:
	var total := 0
	for w in weights:
		total += int(w)
	if total <= 0:
		return ""
	var roll := run.rand_int(1, total)
	for i in items.size():
		roll -= int(weights[i])
		if roll <= 0:
			return str(items[i])
	return str(items.back())


static func pick_boss(run: RunState) -> String:
	var stage_key := mini(run.stage, 3)
	var pool := []
	for id in DB.bosses:
		var stages: Array = DB.boss(id).get("stages", [])
		if stages.has(stage_key):
			pool.append(id)
	if pool.is_empty():
		return "clockmaker"
	pool.sort()
	return str(run.pick(pool))


static func roll_event(run: RunState) -> String:
	var weights := []
	for id in DB.event_order:
		weights.append(int(DB.event_def(id).get("weight", 1)))
	return _weighted_pick(run, DB.event_order, weights)


## Picks a relic the player doesn't own and that's unlocked in the profile.
static func roll_relic(run: RunState, rarity_or_tier: String, exclude: Array) -> String:
	var rarity := rarity_or_tier
	if RARITY_WEIGHTS.has(rarity_or_tier) or rarity_or_tier == "random":
		var tier := "normal" if rarity_or_tier == "random" else rarity_or_tier
		var table: Dictionary = RARITY_WEIGHTS[tier]
		var keys := []
		var ws := []
		for k in DB.RARITIES:
			keys.append(k)
			ws.append(int(table.get(k, 0)))
		rarity = _weighted_pick(run, keys, ws)
	var order: Array = DB.RARITIES
	var start := maxi(0, order.find(rarity))
	# Fall back to neighbouring rarities if the chosen one is exhausted.
	for offset in [0, -1, 1, -2, 2, -3, 3]:
		var idx: int = start + offset
		if idx < 0 or idx >= order.size():
			continue
		var candidates := _available_relics(run, str(order[idx]), exclude)
		if not candidates.is_empty():
			return str(run.pick(candidates))
	return ""


static func _available_relics(run: RunState, rarity: String, exclude: Array) -> Array:
	var out := []
	var profile: MetaProfile = Game.profile
	for id in DB.relic_order:
		var d: Dictionary = DB.relic(id)
		if str(d.get("rarity", "common")) != rarity:
			continue
		if run.relics.has(id) or exclude.has(id):
			continue
		if profile != null and not profile.relic_available(id):
			continue
		out.append(id)
	return out


static func roll_relic_choices(run: RunState, count: int, tier: String) -> Array:
	var out := []
	for i in count:
		var id := roll_relic(run, tier, out)
		if not id.is_empty():
			out.append(id)
	return out


static func roll_upgrade_choices(run: RunState, count: int) -> Array:
	var pool := []
	var weights := []
	for id in DB.upgrade_order:
		var u: Dictionary = DB.upgrade(id)
		if run.upgrade_count(id) >= int(u.get("max", 99)):
			continue
		pool.append(id)
		weights.append({"common": 10, "uncommon": 6, "rare": 2, "legendary": 1}.get(str(u.get("rarity", "common")), 5))
	var out := []
	for i in count:
		var id := _weighted_pick(run, pool, weights)
		if id.is_empty():
			break
		out.append(id)
		var k := pool.find(id)
		pool.remove_at(k)
		weights.remove_at(k)
	return out
