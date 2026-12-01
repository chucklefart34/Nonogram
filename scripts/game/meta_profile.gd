class_name MetaProfile
extends RefCounted
## Permanent progression: Lumens, unlocks, relic collection and lifetime stats.

var lumens: int = 0
var lifetime_lumens: int = 0
var unlocked := {}
var discovered_relics := {}
var max_heat: int = 0
var stats := {}
var wins_by_class := {}
var daily_best := {}
var class_levels := {}   # class upgrade track id -> owned level
var scrap: int = 0       # Survivor loot: buys tracks whose currency is "scrap"
var class_xp := {}       # class id -> total XP earned playing it
var feats_done := {}     # feat id -> true

const STAT_KEYS := ["runs_started", "runs_won", "puzzles_solved", "perfect_puzzles", "bosses_defeated",
	"best_score", "best_streak", "total_time", "cells_filled", "mistakes", "endless_best_stage", "lumens_earned"]


func _init() -> void:
	for k in STAT_KEYS:
		stats[k] = 0


func is_unlocked(id: String) -> bool:
	if id.is_empty():
		return true
	return unlocked.has(id)


func can_buy(id: String) -> bool:
	var u: Dictionary = DB.unlock(id)
	if u.is_empty() or is_unlocked(id):
		return false
	var req := str(u.get("requires", ""))
	if not req.is_empty() and not is_unlocked(req):
		return false
	return lumens >= int(u.get("cost", 0))


func buy(id: String) -> bool:
	if not can_buy(id):
		return false
	lumens -= int(DB.unlock(id).get("cost", 0))
	unlocked[id] = true
	return true


func class_available(class_id: String) -> bool:
	return is_unlocked(str(DB.class_def(class_id).get("unlock", "")))


func relic_available(relic_id: String) -> bool:
	return is_unlocked(str(DB.relic(relic_id).get("unlock", "")))


func theme_available(theme_id: String) -> bool:
	if theme_id == "classic":
		return true
	for id in DB.unlock_order:
		var u: Dictionary = DB.unlock(id)
		if str(u.get("theme", "")) == theme_id:
			return is_unlocked(id)
	return false


func heat_available() -> bool:
	return is_unlocked("heat_system")


## Stats and starting resources granted by bought unlocks.
func bonus_stats() -> Dictionary:
	var out := {}
	for id in unlocked:
		var s: Dictionary = DB.unlock(id).get("stats", {})
		for k in s:
			out[k] = float(out.get(k, 0.0)) + float(s[k])
	return out


func bonus_base() -> Dictionary:
	var out := {}
	for id in unlocked:
		var s: Dictionary = DB.unlock(id).get("base", {})
		for k in s:
			out[k] = int(out.get(k, 0)) + int(s[k])
	return out


# --- Character levels & feats ---------------------------------------------------

## XP needed to go from `level` to level + 1.
static func xp_for_level(level: int) -> int:
	return int(round(float(DB.class_levels.get("base_xp", 80)) * pow(float(DB.class_levels.get("growth", 1.4)), level - 1)))


func class_level(class_id: String) -> int:
	var xp := int(class_xp.get(class_id, 0))
	var lvl := 1
	var mx := int(DB.class_levels.get("max", 10))
	while lvl < mx and xp >= xp_for_level(lvl):
		xp -= xp_for_level(lvl)
		lvl += 1
	return lvl


## [xp into the current level, xp needed for the next] (next = 0 at max).
func class_progress(class_id: String) -> Vector2i:
	var xp := int(class_xp.get(class_id, 0))
	var lvl := 1
	var mx := int(DB.class_levels.get("max", 10))
	while lvl < mx and xp >= xp_for_level(lvl):
		xp -= xp_for_level(lvl)
		lvl += 1
	return Vector2i(xp, xp_for_level(lvl) if lvl < mx else 0)


## Adds XP; returns how many levels were gained.
func add_class_xp(class_id: String, xp: int) -> int:
	var before := class_level(class_id)
	class_xp[class_id] = int(class_xp.get(class_id, 0)) + maxi(0, xp)
	return class_level(class_id) - before


func feat_done(id: String) -> bool:
	return bool(feats_done.get(id, false))


# --- Class upgrades -------------------------------------------------------------

func track_level(track_id: String) -> int:
	return int(class_levels.get(track_id, 0))


## Cost of the next level: round(base_cost * growth^level), or -1 when maxed.
func track_cost(track_id: String) -> int:
	var t: Dictionary = DB.track(track_id)
	var lvl := track_level(track_id)
	if t.is_empty() or lvl >= int(t.get("max", 1)):
		return -1
	return int(round(float(t.get("base_cost", 20)) * pow(float(t.get("growth", 2.0)), lvl)))


## "lumens" or "scrap".
func track_currency(track_id: String) -> String:
	return str(DB.track(track_id).get("currency", "lumens"))


func currency_amount(cur: String) -> int:
	return scrap if cur == "scrap" else lumens


func can_buy_track(track_id: String) -> bool:
	var cost := track_cost(track_id)
	return cost >= 0 and currency_amount(track_currency(track_id)) >= cost


func buy_track(track_id: String) -> bool:
	if not can_buy_track(track_id):
		return false
	if track_currency(track_id) == "scrap":
		scrap -= track_cost(track_id)
	else:
		lumens -= track_cost(track_id)
	class_levels[track_id] = track_level(track_id) + 1
	return true


## Combined class-upgrade effects for a class: {"base": {}, "stats": {}, "start_upgrades": []}.
func class_bonus(class_id: String) -> Dictionary:
	var base := {}
	var st := {}
	var ups := []
	for t in DB.tracks_for(class_id):
		var lvl := track_level(str(t.get("id", "")))
		if lvl <= 0:
			continue
		var per: Dictionary = t.get("per_level", {})
		for k in per.get("base", {}):
			base[k] = int(base.get(k, 0)) + int(per["base"][k]) * lvl
		for k in per.get("stats", {}):
			st[k] = float(st.get(k, 0.0)) + float(per["stats"][k]) * lvl
		for u in per.get("start_upgrades", []):
			for n in lvl:
				ups.append(str(u))
	return {"base": base, "stats": st, "start_upgrades": ups}


## Levels owned / available across a class's tracks.
func class_mastery(class_id: String) -> Vector2i:
	var have := 0
	var total := 0
	for t in DB.tracks_for(class_id):
		have += track_level(str(t.get("id", "")))
		total += int(t.get("max", 1))
	return Vector2i(have, total)


func add_stat(key: String, amount: int) -> void:
	stats[key] = int(stats.get(key, 0)) + amount


func max_stat(key: String, value: int) -> void:
	stats[key] = maxi(int(stats.get(key, 0)), value)


func to_dict() -> Dictionary:
	return {
		"lumens": lumens, "lifetime_lumens": lifetime_lumens, "unlocked": unlocked,
		"discovered_relics": discovered_relics, "max_heat": max_heat, "stats": stats,
		"wins_by_class": wins_by_class, "daily_best": daily_best, "class_levels": class_levels, "scrap": scrap, "class_xp": class_xp, "feats_done": feats_done,
	}


static func from_dict(d: Dictionary) -> MetaProfile:
	var p := MetaProfile.new()
	p.lumens = int(d.get("lumens", 0))
	p.lifetime_lumens = int(d.get("lifetime_lumens", 0))
	p.unlocked = d.get("unlocked", {})
	p.discovered_relics = d.get("discovered_relics", {})
	p.max_heat = int(d.get("max_heat", 0))
	var s: Dictionary = d.get("stats", {})
	for k in s:
		p.stats[k] = int(s[k])
	p.wins_by_class = d.get("wins_by_class", {})
	p.daily_best = d.get("daily_best", {})
	p.scrap = int(d.get("scrap", 0))
	var cx: Dictionary = d.get("class_xp", {})
	for k in cx:
		p.class_xp[str(k)] = int(cx[k])
	var fdn: Dictionary = d.get("feats_done", {})
	for k in fdn:
		p.feats_done[str(k)] = bool(fdn[k])
	var cl: Dictionary = d.get("class_levels", {})
	for k in cl:
		p.class_levels[str(k)] = int(cl[k])
	return p
