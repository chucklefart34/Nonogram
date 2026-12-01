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
				if s.puzzle.solution[i] == 1 and n < 8:
					s.act(i, "fill")
					n += 1
			await _wait(4.0)
		await _shot("13_mode_%s" % cid)
		if cid == "tinkerer":
			Game.main.current.call("_open_workshop")
			await _wait(0.5)
			await _shot("14_workshop")
			Game.main.clear_overlays()
