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
var achievements := {}   # achievement id -> unix time earned
var class_stats := {}    # class id -> {runs, wins, best_score, time, damage, best_hit, attacks}
var diff_stats := {}     # difficulty id -> {runs, wins, fastest_win}
var history: Array = []  # most recent runs first (capped at HISTORY_MAX)
var styles_played := {}  # style id -> runs started with it

const HISTORY_MAX := 40

const STAT_KEYS := ["runs_started", "runs_won", "puzzles_solved", "perfect_puzzles", "bosses_defeated",
	"best_score", "best_streak", "total_time", "cells_filled", "mistakes", "endless_best_stage", "lumens_earned",
	"damage_dealt", "best_hit", "attacks", "perfect_attacks", "enemies_defeated", "elites_defeated", "blessings",
	"streak_triggers", "hearts_lost", "hints_used", "coins_earned", "gold_cells", "fastest_perfect_ms",
	"win_streak", "best_win_streak", "best_set", "upgrades_taken", "runs_lost"]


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
	var src := Achievements.style_source(theme_id)
	if not src.is_empty():
		return achievements.has(str(src.get("id", "")))
	for id in DB.unlock_order:
		var u: Dictionary = DB.unlock(id)
		if str(u.get("theme", "")) == theme_id:
			return is_unlocked(id)
	return false


func available_styles() -> Array:
	var out := []
	for id in DB.STYLE_ORDER:
		if theme_available(str(id)):
			out.append(str(id))
	return out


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


## Records a finished run into per-character, per-difficulty and history stats.
func record_run(r: RunState, won: bool, lumens_gained: int) -> void:
	var t := int(float(r.stats.get("time", 0.0)))
	var cs: Dictionary = class_stats.get(r.class_id, {})
	cs["runs"] = int(cs.get("runs", 0)) + 1
	cs["wins"] = int(cs.get("wins", 0)) + (1 if won else 0)
	cs["best_score"] = maxi(int(cs.get("best_score", 0)), r.score)
	cs["time"] = int(cs.get("time", 0)) + t
	cs["damage"] = int(cs.get("damage", 0)) + int(r.stats.get("damage_dealt", 0))
	cs["best_hit"] = maxi(int(cs.get("best_hit", 0)), int(r.stats.get("best_hit", 0)))
	cs["attacks"] = int(cs.get("attacks", 0)) + int(r.stats.get("style_attacks", 0))
	class_stats[r.class_id] = cs
	var dk := r.difficulty if not r.difficulty.is_empty() else "hard"
	var ds: Dictionary = diff_stats.get(dk, {})
	ds["runs"] = int(ds.get("runs", 0)) + 1
	if won:
		ds["wins"] = int(ds.get("wins", 0)) + 1
		if t > 0 and (int(ds.get("fastest_win", 0)) <= 0 or t < int(ds.get("fastest_win", 0))):
			ds["fastest_win"] = t
	diff_stats[dk] = ds
	if won:
		add_stat("win_streak", 1)
		max_stat("best_win_streak", int(stats.get("win_streak", 0)))
	else:
		stats["win_streak"] = 0
		add_stat("runs_lost", 1)
	max_stat("best_hit", int(r.stats.get("best_hit", 0)))
	max_stat("best_set", int(r.stats.get("max_set", 0)))
	var ups := 0
	for uid in r.upgrades:
		ups += int(r.upgrades[uid])
	add_stat("upgrades_taken", ups)
	var fp := int(r.stats.get("fastest_perfect_ms", 0))
	if fp > 0 and (int(stats.get("fastest_perfect_ms", 0)) <= 0 or fp < int(stats.get("fastest_perfect_ms", 0))):
		stats["fastest_perfect_ms"] = fp
	history.push_front({
		"when": int(Time.get_unix_time_from_system()), "class_id": r.class_id, "difficulty": dk, "mode": r.mode,
		"won": won, "stage": r.stage, "stages": r.stage_count(), "score": r.score, "time": t,
		"attacks": int(r.stats.get("style_attacks", 0)), "damage": int(r.stats.get("damage_dealt", 0)),
		"best_hit": int(r.stats.get("best_hit", 0)), "hearts_lost": int(r.stats.get("hearts_lost", 0)),
		"perfect": int(r.stats.get("perfect_attacks", 0)), "mistakes": int(r.stats.get("mistakes", 0)),
		"style_set": r.top_style(), "style": r.style, "lumens": lumens_gained, "heat": r.heat,
	})
	while history.size() > HISTORY_MAX:
		history.pop_back()


func to_dict() -> Dictionary:
	return {
		"lumens": lumens, "lifetime_lumens": lifetime_lumens, "unlocked": unlocked,
		"discovered_relics": discovered_relics, "max_heat": max_heat, "stats": stats,
		"wins_by_class": wins_by_class, "daily_best": daily_best, "class_levels": class_levels, "scrap": scrap, "class_xp": class_xp, "feats_done": feats_done,
		"achievements": achievements, "class_stats": class_stats, "diff_stats": diff_stats, "history": history,
		"styles_played": styles_played,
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
	var ach: Dictionary = d.get("achievements", {})
	for k in ach:
		p.achievements[str(k)] = int(ach[k])
	var cst: Dictionary = d.get("class_stats", {})
	for k in cst:
		p.class_stats[str(k)] = cst[k]
	var dst: Dictionary = d.get("diff_stats", {})
	for k in dst:
		p.diff_stats[str(k)] = dst[k]
	var hist: Array = d.get("history", [])
	p.history = hist.duplicate(true)
	var sp: Dictionary = d.get("styles_played", {})
	for k in sp:
		p.styles_played[str(k)] = int(sp[k])
	var cl: Dictionary = d.get("class_levels", {})
	for k in cl:
		p.class_levels[str(k)] = int(cl[k])
	return p
