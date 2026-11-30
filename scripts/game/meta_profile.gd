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


func add_stat(key: String, amount: int) -> void:
	stats[key] = int(stats.get(key, 0)) + amount


func max_stat(key: String, value: int) -> void:
	stats[key] = maxi(int(stats.get(key, 0)), value)


func to_dict() -> Dictionary:
	return {
		"lumens": lumens, "lifetime_lumens": lifetime_lumens, "unlocked": unlocked,
		"discovered_relics": discovered_relics, "max_heat": max_heat, "stats": stats,
		"wins_by_class": wins_by_class, "daily_best": daily_best,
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
	return p
