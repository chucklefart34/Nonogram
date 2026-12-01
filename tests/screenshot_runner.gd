extends Node
## Visual smoke test. Boots the real game, walks through the main screens and
## an attack, and saves screenshots. Needs a display (CI uses xvfb):
##   godot --path . --rendering-method gl_compatibility --resolution 590x1278 \
##         res://tests/screenshot_runner.tscn
## Screenshots are written to user://screenshots/ and, when --print-shots is
## passed after "--", printed to stdout as base64 between SHOT markers.

var _print := false
var _out := "user://screenshots"


func _ready() -> void:
	_print = OS.get_cmdline_user_args().has("--print-shots")
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	if OS.get_cmdline_user_args().has("--stress-only"):
		var main0: Node = load("res://scenes/main.tscn").instantiate()
		get_tree().root.add_child(main0)
		await _wait(0.8)
		Game.settings["seen_tutorial"] = true
		Game.settings["seen_patience_tip"] = true
		Game.settings["seen_loop_tip"] = true
		await _stress_shots(true)
		print("SCREENSHOTS DONE")
		get_tree().quit(0)
		return
	Game.settings["seen_tutorial"] = true
	Game.settings["seen_patience_tip"] = true
	Game.settings["seen_loop_tip"] = true
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _wait(0.8)
	await _shot("01_menu")
	Game.goto("class_select")
	await _wait(0.6)
	await _shot("02_class_select")
	Game.goto("menu")
	await _wait(0.6)
	await _shot("03_menu_again")
	Game.profile.lumens = 400
	Game.profile.class_levels["appr_coins"] = 2
	Game.goto("unlocks")
	await _wait(0.4)
	Game.main.current.set("_tab", "classes")
	Game.main.current.call("rebuild")
	await _wait(0.5)
	await _shot("03b_classes")
	var gal := Control.new()
	gal.set_script(load("res://tests/icon_gallery.gd"))
	get_tree().root.add_child(gal)
	await _wait(0.4)
	await _shot("03c_icons")
	gal.queue_free()
	Game.goto("menu")
	await _wait(0.4)
	Game.new_run("apprentice", "standard", 0, "hardest")
	for u in ["ink_momentum", "line_reader", "empty_eye", "head_start", "proofreader", "line_breaker"]:
		Game.run.add_upgrade(u)
	await _wait(0.6)
	await _shot("04_map")

	var opts: Array = Game.run.map[Game.run.step]
	var idx := 0
	for i in opts.size():
		if str(opts[i].get("type", "")) == "puzzle":
			idx = i
	Game.choose_node(idx)
	Game.session.enemy["traits"] = ["armored", "thorny"]
	Game.session.intent = "harden"
	Game.main.current.call("rebuild")
	await _wait(1.3)
	await _shot("05_countdown")
	await _wait(2.4)
	await _shot("06_board")

	var s: PuzzleSession = Game.session
	var wrong := 0
	var skipped := 0
	for i in s.puzzle.cell_count():
		if s.puzzle.solution[i] == 1:
			if skipped < 2:
				skipped += 1
				continue
			s.act(i, "fill")
		elif wrong < 3:
			s.act(i, "fill")
			wrong += 1
	await _wait(0.4)
	await _shot("07_filled")
	Game.main.current.call("_submit")
	await _wait(1.0)
	await _shot("08_result")
	Game.main.current.call("_continue")
	await _wait(0.5)
	await _shot("09_next_countdown")
	await _wait(3.0)

	DisplayServer.window_set_size(Vector2i(1600, 900))
	await _wait(1.0)
	await _shot("10_desktop_puzzle")
	Game.save_and_quit_to_menu()
	await _wait(0.6)
	await _shot("11_desktop_menu")
	Game.continue_run()
	await _wait(0.6)
	await _shot("12_desktop_resumed")
	await _mode_shots()
	await _stats_shots()
	await _stress_shots()
	await _scroll_and_account_shots()
	print("SCREENSHOTS DONE")
	get_tree().quit(0)


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout
	await RenderingServer.frame_post_draw


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := "%s/%s.png" % [_out, name]
	img.save_png(path)
	print("shot: ", name, " ", img.get_size())
	if _print:
		var small := img.duplicate() as Image
		small.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_BILINEAR)
		var b64 := Marshalls.raw_to_base64(small.save_png_to_buffer())
		print("SHOT_BEGIN ", name)
		var i := 0
		while i < b64.length():
			print(b64.substr(i, 3000))
			i += 3000
		print("SHOT_END ", name)


func _mode_shots() -> void:
	DisplayServer.window_set_size(Vector2i(590, 1278))
	for cid in ["sapper", "tinkerer", "survivor"]:
		Game.main.clear_overlays()
		Game.new_run(cid, "standard", 0, "hardest")
		await _wait(0.4)
		Game.choose_node(0)
		await _wait(3.8)
		var s: PuzzleSession = Game.session
		if cid == "tinkerer":
			(s.mode as TinkererMode).state()["ink"] = 400.0
			(s.mode as TinkererMode).buy("ledger")
			(s.mode as TinkererMode).buy("quill")
		if cid == "survivor":
			var n := 0
			for i in s.puzzle.cell_count():
				if s.puzzle.solution[i] == 1 and n < 2:
					s.act(i, "fill")
					n += 1
			await _wait(3.0)
		await _shot("13_mode_%s" % cid)
		if cid == "tinkerer":
			Game.main.current.call("_open_workshop")
			await _wait(0.5)
			await _shot("14_workshop")
			Game.main.clear_overlays()


## Fake a lived-in profile, then capture the style picker and stats screens.
func _stats_shots() -> void:
	if Game.run != null:
		Game.save_and_quit_to_menu()
	DisplayServer.window_set_size(Vector2i(590, 1278))
	await _wait(0.8)
	var p: MetaProfile = Game.profile
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var classes := ["apprentice", "purist", "scholar", "sapper", "calligrapher", "survivor"]
	var diffs := ["easy", "hard", "hardest"]
	var sets := ["swift", "deliberate", "precise", "picture", "fortune"]
	for i in 18:
		var r := RunState.create(str(classes[i % classes.size()]), "standard", 0, 100 + i, p)
		r.difficulty = str(diffs[i % 3])
		r.score = rng.randi_range(800, 9000)
		r.stats["time"] = rng.randf_range(200.0, 1500.0)
		r.stats["damage_dealt"] = rng.randi_range(200, 1400)
		r.stats["best_hit"] = rng.randi_range(12, 70)
		r.stats["style_attacks"] = rng.randi_range(12, 40)
		r.stats["perfect_attacks"] = rng.randi_range(3, 15)
		r.stats["hearts_lost"] = rng.randi_range(0, 4)
		r.stats["style_" + str(sets[i % sets.size()])] = 5
		r.add_upgrade("blitz" if i % 2 == 0 else "deep_focus")
		var won := rng.randf() < 0.6
		if won:
			p.wins_by_class[r.class_id] = int(p.wins_by_class.get(r.class_id, 0)) + 1
		p.record_run(r, won, rng.randi_range(40, 220))
		p.class_xp[r.class_id] = int(p.class_xp.get(r.class_id, 0)) + 120
		p.styles_played[str(DB.STYLE_ORDER[i % 4])] = int(p.styles_played.get(str(DB.STYLE_ORDER[i % 4]), 0)) + 1
	var fake := {"runs_started": 18, "runs_won": 11, "total_time": 14000, "enemies_defeated": 140, "damage_dealt": 14200,
		"perfect_attacks": 160, "cells_filled": 5200, "mistakes": 210, "bosses_defeated": 9, "attacks": 480,
		"puzzles_solved": 120, "blessings": 40, "gold_cells": 55, "best_streak": 9, "fastest_perfect_ms": 2900}
	for k in fake:
		p.stats[k] = int(fake[k])
	p.unlocked["theme_midnight"] = true
	Achievements.check(p)
	p.achievements["win_hard"] = int(Time.get_unix_time_from_system())
	Game.set_style("autumn")
	Game.goto("class_select")
	await _wait(1.4)
	await _shot("15_class_select_style")
	for t in ["overview", "characters", "records", "history", "achievements"]:
		Game.goto("stats", {"tab": t})
		await _wait(0.7)
		await _shot("16_stats_%s" % t)
	Game.set_style("midnight")
	Game.goto("menu")
	await _wait(1.4)
	await _shot("17_menu_midnight")
	Game.set_style("classic")


## A huge build (dozens of upgrades and relics) at a small desktop window and
## at phone size: every button must stay inside the window.
func _stress_shots(current_only: bool = false) -> void:
	var ups := ["sharp_ink", "keen_eye", "swiftness", "momentum", "ink_momentum", "hot_streak", "chain_ink",
		"head_start", "line_reader", "column_scout", "big_brush", "proofreader", "sharp_nib", "heavy_ink",
		"perfect_strike", "gilded_cells", "combo_strike", "steady_pace", "adrenaline", "patience", "piercing_nib",
		"drumbeat", "flash_ink", "blitz", "rapid_fire", "deep_focus", "tea_ceremony", "golden_nib", "lucky_find",
		"keen_seal", "curator", "bulwark", "field_medic", "vitality", "mend", "focus", "study", "bargain"]
	var relics := ["golden_pencil", "lucky_eraser", "magnifying_glass", "timekeeper", "double_ink", "piggy_bank",
		"spare_nib", "ink_reservoir", "bookmark", "glasses", "combo_machine", "metronome", "lantern", "ledger"]
	var sizes: Array = [DisplayServer.window_get_size()] if current_only else [Vector2i(590, 1278)]
	for sz in sizes:
		var vps := get_viewport().get_visible_rect().size
		var tag := "%dx%d" % [int(vps.x), int(vps.y)]
		if not current_only:
			DisplayServer.window_set_size(sz)
		Game.main.clear_overlays()
		Game.new_run("apprentice", "standard", 0, "hardest")
		for u in ups:
			Game.run.add_upgrade(str(u))
			Game.run.add_upgrade(str(u))
		for r in relics:
			if not Game.run.relics.has(r):
				Game.run.relics.append(r)
		Game.main.current.call("rebuild")
		await _wait(1.0)
		_check_fit("map " + tag)
		await _shot("18_stress_map_" + tag)
		var opts: Array = Game.run.map[Game.run.step]
		var idx := 0
		for i in opts.size():
			if str(opts[i].get("type", "")) == "puzzle":
				idx = i
		Game.choose_node(idx)
		Game.session.enemy["traits"] = ["armored", "thorny", "regenerating"]
		Game.main.current.call("rebuild")
		await _wait(3.8)
		_check_fit("puzzle " + tag)
		var s: PuzzleSession = Game.session
		var wrong := 0
		for i in s.puzzle.cell_count():
			if s.puzzle.solution[i] == 1 and i % 5 != 0:
				s.act(i, "fill")
			elif s.puzzle.solution[i] == 0 and wrong < 2:
				s.act(i, "fill")
				wrong += 1
		Game.main.current.call("_submit")
		await _wait(1.2)
		_check_fit("result " + tag)
		await _shot("18_stress_result_" + tag)
		Game.save_and_quit_to_menu()
		await _wait(0.4)


func _check_fit(tag: String) -> void:
	var vp := get_viewport().get_visible_rect().grow(2.0)
	var bad := []
	_collect_overflow(Game.main.current, vp, bad)
	var sc := float(Game.main.current.get("fit_scale"))
	var need: Vector2 = Game.main.current.call("content_min_size")
	print("FIT %s scale=%.2f need=%s view=%s overflow=%d %s" % [tag, sc, str(need), str(get_viewport().get_visible_rect().size), bad.size(), ", ".join(bad)])


func _collect_overflow(n: Node, vp: Rect2, bad: Array) -> void:
	for c in n.get_children():
		if c is ScrollContainer:
			continue
		if c is Button and (c as Button).is_visible_in_tree():
			var r := (c as Button).get_global_rect()
			if not vp.encloses(r):
				var b := c as Button
				bad.append("'%s'@%s" % [b.text if not b.text.is_empty() else b.tooltip_text, str(r)])
		_collect_overflow(c, vp, bad)


## Touch-drag scrolling on a long summary, scroll memory across a rebuild,
## and the Account screen.
func _scroll_and_account_shots() -> void:
	DisplayServer.window_set_size(Vector2i(590, 1278))
	Game.main.clear_overlays()
	var lines := []
	for i in 12:
		lines.append(["Bonus line %d" % (i + 1), 5 + i])
	Game.last_summary = {"won": true, "class_id": "tinkerer", "stage_name": "The Inkwood", "score": 14615, "mode": "standard",
		"stats": {"puzzles_solved": 8, "perfect_puzzles": 6, "time": 69.0}, "lumen_lines": lines, "lumens": 180,
		"class_xp": 120, "achievements": ["first_ink", "win_easy", "hit_25", "slayer_25"],
		"relics": ["golden_pencil", "lucky_eraser", "timekeeper", "double_ink", "piggy_bank", "spare_nib"]}
	Game.goto("summary")
	await _wait(1.0)
	var sc := _first_scroll(Game.main.current)
	if sc == null:
		print("SCROLLTEST summary FAIL no scroll")
	else:
		var r := sc.get_global_rect()
		var k := Vector2(DisplayServer.window_get_size()) / get_viewport().get_visible_rect().size
		var start := r.position + Vector2(r.size.x * 0.5, r.size.y * 0.8)
		var ev := InputEventScreenTouch.new()
		ev.index = 0
		ev.pressed = true
		ev.position = start * k
		Input.parse_input_event(ev)
		await get_tree().process_frame
		var pos := start
		for i in 12:
			var d := InputEventScreenDrag.new()
			d.index = 0
			var nxt := pos + Vector2(0, -45)
			d.position = nxt * k
			d.relative = (nxt - pos) * k
			pos = nxt
			Input.parse_input_event(d)
			await get_tree().process_frame
		var up := InputEventScreenTouch.new()
		up.index = 0
		up.pressed = false
		up.position = pos * k
		Input.parse_input_event(up)
		await _wait(0.3)
		print("SCROLLTEST summary drag %s scroll=%d screen=%s" % ["ok" if sc.scroll_vertical > 150 else "FAIL", sc.scroll_vertical, Game.main.current.get_script().resource_path.get_file()])
		await _shot("19_summary_scrolled")
	# Scroll position survives a rebuild (e.g. after buying an upgrade).
	Game.goto("unlocks", {"tab": "classes"})
	await _wait(0.8)
	var us := _first_scroll(Game.main.current)
	if us != null:
		us.scroll_vertical = 700
		await _wait(0.2)
		var before := us.scroll_vertical
		Game.main.current.call("rebuild")
		await _wait(0.3)
		var after := _first_scroll(Game.main.current).scroll_vertical
		print("SCROLLTEST keep %s before=%d after=%d" % ["ok" if before > 0 and absi(after - before) <= 2 else "FAIL", before, after])
	# Account screen: sign-in form (pretend a server is configured).
	var real_url: String = Online.server_url
	Online.server_url = "https://example.invalid"
	Game.goto("account")
	await _wait(0.8)
	await _shot("20_account_login")
	Online.server_url = real_url


func _first_scroll(n: Node) -> ScrollContainer:
	for c in n.find_children("*", "ScrollContainer", true, false):
		var s := c as ScrollContainer
		if s != null and s.is_visible_in_tree() and s.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
			return s
	return null
