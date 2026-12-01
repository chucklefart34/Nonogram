extends Node
## Game flow controller: owns the profile, settings and current run, routes
## between screens and persists state at every meaningful step.

signal settings_changed
signal profile_changed

const SCREENS := {
	"menu": "res://scripts/ui/screens/main_menu.gd",
	"class_select": "res://scripts/ui/screens/class_select.gd",
	"map": "res://scripts/ui/screens/map_screen.gd",
	"puzzle": "res://scripts/ui/screens/puzzle_screen.gd",
	"reward": "res://scripts/ui/screens/reward_screen.gd",
	"shop": "res://scripts/ui/screens/shop_screen.gd",
	"event": "res://scripts/ui/screens/event_screen.gd",
	"summary": "res://scripts/ui/screens/summary_screen.gd",
	"unlocks": "res://scripts/ui/screens/unlocks_screen.gd",
	"stats": "res://scripts/ui/screens/stats_screen.gd",
	"account": "res://scripts/ui/screens/account_screen.gd",
}

const DEFAULT_SETTINGS := {
	"master": 0.9, "music": 0.55, "sfx": 0.8, "sound": true, "haptics": true,
	"fullscreen": false, "vsync": true, "theme": "classic", "style_random": false, "show_timer": true,
	"seen_tutorial": false,
}

var main: Node
var profile: MetaProfile
var settings := {}
var run: RunState = null
var session: PuzzleSession = null
var last_summary := {}
var _autosave_timer := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	profile = MetaProfile.from_dict(Saves.load_profile())
	settings = DEFAULT_SETTINGS.duplicate()
	var loaded: Dictionary = Saves.load_settings()
	for k in loaded:
		settings[k] = loaded[k]
	_setup_input_map()
	apply_settings()


func _process(delta: float) -> void:
	if session != null and run != null and not session.finished:
		_autosave_timer += delta
		if _autosave_timer >= 15.0:
			_autosave_timer = 0.0
			save_now()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED \
			or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		save_now()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen") and is_desktop():
		settings["fullscreen"] = not bool(settings.get("fullscreen", false))
		apply_settings()
		save_settings()
		get_viewport().set_input_as_handled()


# --- Platform -------------------------------------------------------------

func is_mobile() -> bool:
	return OS.has_feature("ios") or OS.has_feature("android") or OS.has_feature("web_ios") or OS.has_feature("web_android")


func is_desktop() -> bool:
	return not is_mobile()


func is_touch() -> bool:
	return is_mobile() or DisplayServer.is_touchscreen_available()


# --- Settings -------------------------------------------------------------

func apply_settings() -> void:
	AudioManager.apply_settings(settings)
	Haptics.enabled = bool(settings.get("haptics", true))
	if is_desktop():
		var fs := bool(settings.get("fullscreen", false))
		var mode := DisplayServer.window_get_mode()
		if fs and mode != DisplayServer.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		elif not fs and mode == DisplayServer.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_vsync_mode(
			DisplayServer.VSYNC_ENABLED if bool(settings.get("vsync", true)) else DisplayServer.VSYNC_DISABLED)
	settings_changed.emit()


func save_settings() -> void:
	Saves.save_settings(settings)


func save_profile() -> void:
	Saves.save_profile(profile.to_dict())
	profile_changed.emit()


func save_now() -> void:
	save_profile()
	save_settings()
	if run != null and not run.finished:
		if session != null and run.phase == "puzzle" and not session.finished:
			run.puzzle_save = session.to_save()
		Saves.save_run(run.to_dict())


func _setup_input_map() -> void:
	var map := {
		"undo": [_key(KEY_Z, true), _key(KEY_Z), _key(KEY_BACKSPACE)],
		"hint": [_key(KEY_H)],
		"toggle_tool": [_key(KEY_T), _key(KEY_TAB)],
		"board_fill": [_key(KEY_SPACE), _key(KEY_J)],
		"board_mark": [_key(KEY_X), _key(KEY_K)],
		"board_up": [_key(KEY_UP), _key(KEY_W)],
		"board_down": [_key(KEY_DOWN), _key(KEY_S)],
		"board_left": [_key(KEY_LEFT), _key(KEY_A)],
		"board_right": [_key(KEY_RIGHT), _key(KEY_D)],
		"zoom_in": [_key(KEY_EQUAL), _key(KEY_KP_ADD)],
		"zoom_out": [_key(KEY_MINUS), _key(KEY_KP_SUBTRACT)],
		"show_relics": [_key(KEY_R)],
		"submit": [_key(KEY_ENTER), _key(KEY_KP_ENTER)],
		"consumable_1": [_key(KEY_1)],
		"consumable_2": [_key(KEY_2)],
		"consumable_3": [_key(KEY_3)],
		"consumable_4": [_key(KEY_4)],
		"consumable_5": [_key(KEY_5)],
		"toggle_fullscreen": [_key(KEY_F11), _key(KEY_ENTER, false, true)],
	}
	for action in map:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for ev in map[action]:
			InputMap.action_add_event(action, ev)


func _key(code: Key, ctrl: bool = false, alt: bool = false) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.ctrl_pressed = ctrl
	e.alt_pressed = alt
	return e


# --- Navigation -------------------------------------------------------------

func goto(screen: String, params: Dictionary = {}) -> void:
	if main == null or not SCREENS.has(screen):
		return
	var script: GDScript = load(str(SCREENS[screen]))
	var s: Control = script.new()
	s.set("params", params)
	main.call("show_screen", s)


func boot() -> void:
	goto("menu")


# --- Run lifecycle ----------------------------------------------------------

func has_saved_run() -> bool:
	return Saves.has_run()


func new_run(class_id: String, mode: String = "standard", heat: int = 0, difficulty: String = "") -> void:
	if difficulty.is_empty():
		difficulty = str(settings.get("difficulty", DB.combat.get("default_difficulty", "hard")))
	var seed_value: int
	if mode == "daily":
		seed_value = daily_seed()
		class_id = "apprentice"
		heat = 0
	else:
		seed_value = int(Time.get_unix_time_from_system() * 1000.0) % 2000000000 + randi() % 1000
	run = RunState.create(class_id, mode, heat, seed_value, profile)
	run.difficulty = difficulty
	run.style = pick_run_style()
	profile.styles_played[run.style] = int(profile.styles_played.get(run.style, 0)) + 1
	for rid in run.relics:
		profile.discovered_relics[rid] = true
	profile.add_stat("runs_started", 1)
	session = null
	RunGenerator.begin_stage(run)
	run.phase = "map"
	save_now()
	AudioManager.set_mood("normal")
	goto("map")


## The style the next run uses: the chosen one, or a random unlocked one.
func pick_run_style() -> String:
	var avail := profile.available_styles()
	var cur := str(settings.get("theme", "classic"))
	if bool(settings.get("style_random", false)) and avail.size() > 1:
		var pool := avail.duplicate()
		pool.erase(cur)
		cur = str(pool[randi() % pool.size()])
		settings["theme"] = cur
	if not avail.has(cur):
		cur = "classic"
	return cur


## Style currently on screen: the run's own style while a run is active.
func current_style() -> String:
	if run != null and not run.style.is_empty():
		return run.style
	return str(settings.get("theme", "classic"))


func set_style(id: String) -> void:
	settings["theme"] = id
	if run != null:
		run.style = id
	settings_changed.emit()


func daily_seed() -> int:
	var d := Time.get_date_dict_from_system()
	return int(d["year"]) * 10000 + int(d["month"]) * 100 + int(d["day"])


func daily_key() -> String:
	return str(daily_seed())


func continue_run() -> void:
	var data: Dictionary = Saves.load_run()
	if data.is_empty():
		goto("menu")
		return
	run = RunState.from_dict(data)
	session = null
	_route_phase()


func _route_phase() -> void:
	match run.phase:
		"puzzle":
			session = PuzzleSession.new()
			if run.puzzle_save.is_empty():
				session.start(run, run.current_node)
			else:
				session.resume(run, run.current_node, run.puzzle_save)
			goto("puzzle")
		"reward":
			goto("reward")
		"shop":
			goto("shop")
		"event":
			goto("event")
		_:
			run.phase = "map"
			goto("map")


func choose_node(idx: int) -> void:
	if run == null or run.step >= run.map.size():
		return
	var opts: Array = run.map[run.step]
	if idx < 0 or idx >= opts.size():
		return
	var node: Dictionary = opts[idx]
	run.current_node = node
	run.path.append(str(node.get("type", "")))
	match str(node.get("type", "puzzle")):
		"puzzle", "elite", "boss":
			_start_puzzle(node)
		"shop":
			run.pending = {"shop": Shop.build(run)}
			run.phase = "shop"
			save_now()
			goto("shop")
		"event", "rest":
			run.pending = {"event": str(node.get("event", "")), "result": ""}
			run.phase = "event"
			save_now()
			goto("event")


func _start_puzzle(node: Dictionary) -> void:
	run.current_node = node
	run.phase = "puzzle"
	run.puzzle_save = {}
	session = PuzzleSession.new()
	session.start(run, node)
	_autosave_timer = 0.0
	save_now()
	goto("puzzle")


func puzzle_completed() -> void:
	if run == null or session == null:
		return
	var summary := Rewards.settle(run, session)
	var type := str(run.current_node.get("type", "puzzle"))
	var offers := []
	var kind := ""
	match type:
		"puzzle":
			kind = "upgrade"
			offers = RunGenerator.roll_upgrade_choices(run, 3)
		"elite":
			kind = "relic"
			offers = RunGenerator.roll_relic_choices(run, 3, "elite")
		"challenge":
			kind = "relic"
			offers = RunGenerator.roll_relic_choices(run, 3, str(run.current_node.get("reward", "rare")))
		"boss":
			if not (run.is_final_stage() and run.mode != "endless"):
				kind = "relic"
				offers = RunGenerator.roll_relic_choices(run, 3, "boss")
	run.pending = {"summary": summary, "offer_kind": kind, "offers": offers, "taken": offers.is_empty()}
	run.puzzle_save = {}
	run.phase = "reward"
	_sync_profile_stats()
	session = null
	save_now()
	goto("reward")


func take_offer(idx: int) -> void:
	if run == null or bool(run.pending.get("taken", false)):
		return
	var offers: Array = run.pending.get("offers", [])
	if idx >= 0 and idx < offers.size():
		var id := str(offers[idx])
		if str(run.pending.get("offer_kind", "")) == "relic":
			run.add_relic(id)
			profile.discovered_relics[id] = true
		else:
			run.add_upgrade(id)
	else:
		run.coins += 5
	run.pending["taken"] = true
	save_now()


func advance() -> void:
	if run == null:
		return
	var was_boss := str(run.current_node.get("type", "")) == "boss"
	run.pending = {}
	run.current_node = {}
	if was_boss:
		run.add_stat("stages_cleared", 1)
		if run.is_final_stage() and run.mode != "endless":
			end_run(true)
			return
		run.stage += 1
		RunGenerator.begin_stage(run)
		AudioManager.set_mood("normal")
	else:
		run.step += 1
		if run.step >= run.map.size():
			run.step = run.map.size() - 1
	run.phase = "map"
	save_now()
	goto("map")


func event_choice(idx: int) -> Dictionary:
	var ev: Dictionary = DB.event_def(str(run.pending.get("event", "")))
	var res := EventLogic.resolve(run, ev, idx)
	for rid in run.relics:
		profile.discovered_relics[rid] = true
	var challenge: Dictionary = res.get("challenge", {})
	if not challenge.is_empty():
		var r := RunGenerator.size_range(run.stage)
		var node := {
			"type": "challenge", "w": r.y, "h": r.y, "mods": challenge.get("modifiers", []),
			"boss": "", "parts": 1, "seed": run.derive_seed("challenge:%d:%d" % [run.stage, run.step]),
			"smoothing": RunGenerator.smoothing_for(run.stage), "reward": str(challenge.get("reward", "rare")),
		}
		_start_puzzle(node)
		return res
	if bool(res.get("upgrade_choice", false)):
		run.pending = {"summary": {}, "offer_kind": "upgrade", "offers": RunGenerator.roll_upgrade_choices(run, 3), "taken": false, "title": str(ev.get("name", ""))}
		run.phase = "reward"
		save_now()
		goto("reward")
		return res
	run.pending["result"] = str(res.get("text", ""))
	run.pending["resolved"] = true
	if run.hearts <= 0:
		end_run(false)
		return res
	save_now()
	return res


func end_run(won: bool, abandoned: bool = false) -> void:
	if run == null:
		return
	run.finished = true
	run.won = won
	session = null
	var st := run.stats
	var stages_cleared := int(st.get("stages_cleared", 0))
	var lines := []
	lines.append(["Run completed", 5])
	if stages_cleared > 0:
		lines.append(["Stages cleared x%d" % stages_cleared, stages_cleared * 4])
	if int(st.get("puzzles_solved", 0)) > 0:
		lines.append(["Puzzles solved x%d" % int(st["puzzles_solved"]), int(st["puzzles_solved"])])
	if int(st.get("perfect_puzzles", 0)) > 0:
		lines.append(["Perfect puzzles x%d" % int(st["perfect_puzzles"]), int(st["perfect_puzzles"])])
	if int(st.get("bosses_defeated", 0)) > 0:
		lines.append(["Bosses defeated x%d" % int(st["bosses_defeated"]), int(st["bosses_defeated"]) * 8])
	if won:
		lines.append(["Victory!", 30])
	if int(st.get("star_lumens", 0)) > 0:
		lines.append(["Star blessings", int(st["star_lumens"])])
	var score_l := run.score / 2500
	if score_l > 0:
		lines.append(["Score bonus", score_l])
	var total := 0
	for l in lines:
		total += int(l[1])
	if run.heat > 0:
		var bonus := int(round(total * 0.25 * run.heat))
		lines.append(["Heat %d bonus" % run.heat, bonus])
		total += bonus
	var dmult := float(DB.difficulty(run.difficulty).get("lumens_mult", 1.0))
	if dmult > 1.0:
		var dbonus := int(round(total * (dmult - 1.0)))
		lines.append(["%s difficulty" % str(DB.difficulty(run.difficulty).get("name", "")), dbonus])
		total += dbonus
	if abandoned:
		total = int(total / 2)
		lines.append(["Abandoned (halved)", 0])

	profile.lumens += total
	profile.lifetime_lumens += total
	profile.add_stat("lumens_earned", total)
	# Character XP (bigger for harder difficulties and deeper runs).
	var dm := float(DB.difficulty(run.difficulty).get("lumens_mult", 1.0))
	var xp := int(round((10.0 * int(st.get("puzzles_solved", 0)) + 25.0 * run.stage + (60.0 if won else 0.0)) * dm))
	var levels_gained := profile.add_class_xp(run.class_id, xp)
	# Feats unlock Masterwork upgrades.
	var counts := run.tag_counts()
	var max_set := 0
	for t in counts:
		max_set = maxi(max_set, run.set_tier(str(t), counts))
	run.stats["max_set"] = max_set
	# Survivor loot is banked whether the run was won or lost.
	var scrap := int(run.mode_state.get("survivor", {}).get("scrap", 0))
	profile.scrap += scrap
	if won:
		profile.add_stat("runs_won", 1)
		profile.wins_by_class[run.class_id] = int(profile.wins_by_class.get(run.class_id, 0)) + 1
		if profile.heat_available():
			profile.max_heat = clampi(maxi(profile.max_heat, run.heat + 1), 0, DB.heat_levels.size())
	_sync_profile_stats()
	var new_feats := check_feats(run, won)
	profile.record_run(run, won, total)
	profile.max_stat("best_score", run.score)
	if run.mode == "endless":
		profile.max_stat("endless_best_stage", run.stage + 1)
	var new_ach := Achievements.check(profile, run, won)
	var new_daily_best := false
	if run.mode == "daily":
		var key := daily_key()
		if run.score > int(profile.daily_best.get(key, -1)):
			profile.daily_best[key] = run.score
			new_daily_best = true
	last_summary = {
		"won": won, "abandoned": abandoned, "mode": run.mode, "class_id": run.class_id, "heat": run.heat,
		"stage": run.stage, "stage_name": run.stage_name(), "score": run.score, "coins": run.coins,
		"relics": run.relics.duplicate(), "stats": run.stats.duplicate(), "lumens": total,
		"lumen_lines": lines, "new_daily_best": new_daily_best, "scrap": scrap,
		"class_xp": xp, "levels_gained": levels_gained, "class_level": profile.class_level(run.class_id),
		"feats": new_feats, "achievements": new_ach, "difficulty": run.difficulty,
	}
	Saves.clear_run()
	save_profile()
	run = null
	AudioManager.set_mood("normal")
	goto("summary")


## Marks any newly completed feats; returns their ids.
func check_feats(r: RunState, won: bool) -> Array:
	var out := []
	for f in DB.feats:
		var id := str(f.get("id", ""))
		if profile.feat_done(id):
			continue
		var ok := false
		match str(f.get("type", "")):
			"win":
				ok = won
			"win_difficulty":
				ok = won and r.difficulty == str(f.get("value", ""))
			"class_wins":
				var n := 0
				for c in profile.wins_by_class:
					if int(profile.wins_by_class[c]) > 0:
						n += 1
				ok = n >= int(f.get("value", 3))
			"run_stat":
				ok = float(r.stats.get(str(f.get("stat", "")), 0)) >= float(f.get("value", 1))
			"no_damage_win":
				ok = won and int(r.stats.get("hearts_lost", 0)) == 0
		if ok:
			profile.feats_done[id] = true
			out.append(id)
	return out


## Pushes run-level stats into the lifetime profile (idempotent per run via deltas).
func _sync_profile_stats() -> void:
	if run == null:
		return
	var synced: Dictionary = run.relic_state.get("_synced", {})
	for k in ["puzzles_solved", "perfect_puzzles", "bosses_defeated", "cells_filled", "mistakes", "damage_dealt",
			"perfect_attacks", "enemies_defeated", "elites_defeated", "blessings", "streak_triggers", "hearts_lost",
			"hints_used", "coins_earned"]:
		var cur := int(run.stats.get(k, 0))
		var prev := int(synced.get(k, 0))
		if cur > prev:
			profile.add_stat(k, cur - prev)
		synced[k] = cur
	var att := int(run.stats.get("style_attacks", 0))
	if att > int(synced.get("style_attacks", 0)):
		profile.add_stat("attacks", att - int(synced.get("style_attacks", 0)))
	synced["style_attacks"] = att
	var gold := int(run.stats.get("style_gold", 0))
	if gold > int(synced.get("style_gold", 0)):
		profile.add_stat("gold_cells", gold - int(synced.get("style_gold", 0)))
	synced["style_gold"] = gold
	var t := int(run.stats.get("time", 0.0))
	var prev_t := int(synced.get("time", 0))
	if t > prev_t:
		profile.add_stat("total_time", t - prev_t)
	synced["time"] = t
	run.relic_state["_synced"] = synced
	profile.max_stat("best_streak", int(run.stats.get("best_streak", 0)))


func abandon_run() -> void:
	if run != null:
		end_run(false, true)


func save_and_quit_to_menu() -> void:
	save_now()
	run = null
	session = null
	AudioManager.set_mood("normal")
	goto("menu")


## Lifetime-only achievement check (after purchases etc.); toasts each one.
func check_achievements() -> Array:
	var got := Achievements.check(profile)
	for id in got:
		var a := Achievements.get_def(str(id))
		if main != null and main.current != null and main.current.has_method("toast"):
			main.current.toast("Achievement: %s  (+%d Lumens)" % [a.get("name", id), int(a.get("lumens", 0))], "gold")
	return got


func buy_unlock(id: String) -> bool:
	if profile.buy(id):
		check_achievements()
		save_profile()
		return true
	return false


func buy_track(id: String) -> bool:
	if profile.buy_track(id):
		check_achievements()
		save_profile()
		return true
	return false


func reset_progress() -> void:
	profile = MetaProfile.new()
	Saves.clear_run()
	run = null
	session = null
	save_profile()
