class_name Achievements
extends RefCounted
## Achievement rules (data/achievements.json). Checked at the end of every run
## and after purchases; each grants Lumens and sometimes a new visual style.


static func all() -> Array:
	return DB.achievements


static func get_def(id: String) -> Dictionary:
	for a in DB.achievements:
		if str(a.get("id", "")) == id:
			return a
	return {}


static func done(p: MetaProfile, id: String) -> bool:
	return p.achievements.has(id)


static func count_done(p: MetaProfile) -> int:
	var n := 0
	for a in DB.achievements:
		if p.achievements.has(str(a.get("id", ""))):
			n += 1
	return n


## Style id -> achievement that unlocks it.
static func style_source(style_id: String) -> Dictionary:
	for a in DB.achievements:
		if str(a.get("style", "")) == style_id:
			return a
	return {}


static func _target(a: Dictionary) -> int:
	var v := int(a.get("value", 1)) if typeof(a.get("value", 1)) != TYPE_STRING else 1
	match str(a.get("type", "")):
		"distinct_class_wins":
			return v if v > 0 else DB.class_order.size()
		"feats":
			return v if v > 0 else DB.feats.size()
		"relics":
			return v if v > 0 else DB.relic_order.size()
		"no_damage_win", "win_difficulty", "win_class", "fast_win", "win_run_stat_max", "run_stat_below":
			return 1
	return maxi(1, v)


## Lifetime progress toward an achievement: Vector2i(current, target).
static func progress(p: MetaProfile, a: Dictionary) -> Vector2i:
	var target := _target(a)
	if p.achievements.has(str(a.get("id", ""))):
		return Vector2i(target, target)
	var cur := 0
	var key := str(a.get("stat", ""))
	match str(a.get("type", "")):
		"stat":
			cur = int(p.stats.get(key, 0))
		"run_stat":
			# Best single-run values we keep lifetime maxima for.
			match key:
				"best_hit":
					cur = int(p.stats.get("best_hit", 0))
				"max_set":
					cur = int(p.stats.get("best_set", 0))
				"best_streak":
					cur = int(p.stats.get("best_streak", 0))
		"distinct_class_wins":
			cur = _distinct_wins(p)
		"class_level":
			for cid in DB.class_order:
				cur = maxi(cur, p.class_level(str(cid)))
		"feats":
			cur = p.feats_done.size()
		"relics":
			cur = p.discovered_relics.size()
		"unlocks":
			cur = p.unlocked.size()
		"styles_played":
			cur = p.styles_played.size()
		"achievements":
			cur = count_done(p)
		"heat":
			cur = p.max_heat
	return Vector2i(mini(cur, target), target)


static func _distinct_wins(p: MetaProfile) -> int:
	var n := 0
	for c in p.wins_by_class:
		if int(p.wins_by_class[c]) > 0:
			n += 1
	return n


static func _met(p: MetaProfile, a: Dictionary, r: RunState, won: bool) -> bool:
	var key := str(a.get("stat", ""))
	var target := _target(a)
	match str(a.get("type", "")):
		"run_stat":
			if r != null and int(r.stats.get(key, 0)) >= target:
				return true
		"run_stat_below":
			if r != null:
				var v := int(r.stats.get(key, 0))
				return v > 0 and v <= int(a.get("value", 0))
			return false
		"win_run_stat_max":
			return r != null and won and int(r.stats.get(key, 0)) <= int(a.get("value", 0))
		"win_difficulty":
			return r != null and won and r.difficulty == str(a.get("value", ""))
		"win_class":
			return int(p.wins_by_class.get(str(a.get("value", "")), 0)) > 0
		"fast_win":
			return r != null and won and r.difficulty == str(a.get("difficulty", "")) \
				and float(r.stats.get("time", 0.0)) > 0.0 and float(r.stats.get("time", 0.0)) <= float(a.get("value", 0))
		"no_damage_win":
			var d := str(a.get("difficulty", ""))
			return r != null and won and int(r.stats.get("hearts_lost", 0)) == 0 and (d.is_empty() or r.difficulty == d)
	var pr := progress(p, a)
	return pr.x >= pr.y


## Awards every newly met achievement; returns their ids. `r` may be null
## (e.g. after buying an unlock) - then only lifetime rules are checked.
static func check(p: MetaProfile, r: RunState = null, won: bool = false) -> Array:
	var out := []
	# Two passes so "achievements" counts include ones earned this check.
	for pass_i in 2:
		for a in DB.achievements:
			var id := str(a.get("id", ""))
			if p.achievements.has(id):
				continue
			if _met(p, a, r, won):
				p.achievements[id] = int(Time.get_unix_time_from_system())
				var l := int(a.get("lumens", 0))
				p.lumens += l
				p.lifetime_lumens += l
				out.append(id)
	return out


static func tier_color(tier: String) -> Color:
	return Color(str(DB.achievement_tiers.get(tier, "#a8701a")))
