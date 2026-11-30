class_name Dialogs
extends RefCounted
## Shared modal dialogs: confirm, settings, how-to-play, inventory and pause.


static func confirm(title_text: String, body_text: String, yes_label: String, on_yes: Callable, danger: bool = true) -> Overlay:
	var ov := Overlay.create(title_text, true, 640, false)
	ov.body.add_child(UIKit.label(body_text, UIKit.FS_BODY, UIKit.TEXT, HORIZONTAL_ALIGNMENT_LEFT, true))
	var row := UIKit.hbox(14)
	var no := UIKit.button("Cancel", ov.close, "Button")
	UIKit.expand(no)
	var do_yes := func() -> void:
		ov.close()
		on_yes.call()
	var yes := UIKit.button(yes_label, do_yes, "DangerButton" if danger else "PrimaryButton")
	UIKit.expand(yes)
	row.add_child(no)
	row.add_child(yes)
	ov.body.add_child(row)
	Game.main.push_overlay(ov)
	return ov


static func settings() -> Overlay:
	var ov := Overlay.create("Settings", true, 720)
	var b := ov.body
	var s: Dictionary = Game.settings

	b.add_child(_section("Audio"))
	b.add_child(_toggle("Sound", "sound"))
	for pair in [["Master volume", "master"], ["Music", "music"], ["Effects", "sfx"]]:
		b.add_child(_slider(str(pair[0]), str(pair[1])))
	if Game.is_mobile():
		b.add_child(_section("Feel"))
		b.add_child(_toggle("Haptics", "haptics"))
	if Game.is_desktop():
		b.add_child(_section("Display"))
		b.add_child(_toggle("Fullscreen (F11)", "fullscreen"))
		b.add_child(_toggle("V-Sync", "vsync"))
	b.add_child(_section("Gameplay"))
	b.add_child(_toggle("Show timer", "show_timer"))

	var themes := []
	for id in DB.BOARD_THEMES:
		if Game.profile.theme_available(str(id)):
			themes.append(str(id))
	var theme_row := UIKit.hbox(12)
	var tl := UIKit.label("Puzzle theme", UIKit.FS_BODY)
	UIKit.expand(tl)
	theme_row.add_child(tl)
	var tb := UIKit.button("", Callable(), "Button", 72)
	tb.custom_minimum_size.x = 280
	var set_label := func() -> void:
		tb.text = str(DB.BOARD_THEMES.get(str(s.get("theme", "classic")), {}).get("name", "Classic"))
	set_label.call()
	tb.pressed.connect(func() -> void:
		var idx := themes.find(str(s.get("theme", "classic")))
		s["theme"] = themes[(idx + 1) % themes.size()]
		set_label.call()
		Game.apply_settings())
	theme_row.add_child(tb)
	b.add_child(theme_row)
	if themes.size() <= 1:
		b.add_child(UIKit.label("Unlock more themes in Collection & Unlocks.", UIKit.FS_SMALL, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, true))

	b.add_child(_section("Data"))
	if Game.is_desktop():
		b.add_child(UIKit.label("Saves: " + Saves.save_location(), UIKit.FS_SMALL, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, true))
	var do_reset := func() -> void:
		Game.reset_progress()
		Game.goto("menu")
	var ask_reset := func() -> void:
		confirm("Reset progress?", "This permanently erases Lumens, unlocks, statistics and any run in progress.", "Erase everything", do_reset)
	b.add_child(UIKit.button("Reset all progress", ask_reset, "DangerButton", 72))
	b.add_child(UIKit.label("Inkbound v%s" % str(ProjectSettings.get_setting("application/config/version", "0.1")), UIKit.FS_SMALL, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	ov.closed.connect(func() -> void: Game.save_settings())
	Game.main.push_overlay(ov)
	return ov


static func _section(text: String) -> Label:
	var l := UIKit.label(text.to_upper(), UIKit.FS_SMALL, UIKit.GOLD)
	l.add_theme_constant_override("line_spacing", 0)
	return l


static func _toggle(text: String, key: String) -> Control:
	var row := UIKit.hbox(12)
	var l := UIKit.label(text, UIKit.FS_BODY)
	UIKit.expand(l)
	row.add_child(l)
	var cb := CheckButton.new()
	cb.button_pressed = bool(Game.settings.get(key, false))
	cb.custom_minimum_size = Vector2(90, 64)
	cb.toggled.connect(func(on: bool) -> void:
		Game.settings[key] = on
		Game.apply_settings()
		AudioManager.play("click"))
	row.add_child(cb)
	return row


static func _slider(text: String, key: String) -> Control:
	var v := UIKit.vbox(4)
	v.add_child(UIKit.label(text, UIKit.FS_SMALL + 2, UIKit.TEXT_DIM))
	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 1.0
	sl.step = 0.05
	sl.value = float(Game.settings.get(key, 0.8))
	sl.custom_minimum_size.y = 48
	sl.value_changed.connect(func(val: float) -> void:
		Game.settings[key] = val
		Game.apply_settings())
	sl.drag_ended.connect(func(_changed: bool) -> void: AudioManager.play("coin"))
	v.add_child(sl)
	return v


static func how_to_play() -> Overlay:
	var ov := Overlay.create("How to Play", true, 820)
	var t := [
		["The puzzle", "Each number is a run of filled cells in that row or column, in order, separated by at least one empty cell. Use logic to work out which cells are filled. Every puzzle has exactly one solution reachable by logic alone."],
		["Controls", "Touch: tap to fill, long-press to mark X, drag to paint a line, pinch to zoom. Switch the tap tool with the Fill/Mark button.\nMouse: left-click fills, right-click marks X, drag to paint, wheel zooms.\nKeyboard: arrows/WASD move, Space fills, X marks, Ctrl+Z/Z undo, H hint, T switch tool, R relics, 1-5 consumables, Esc pause, F11 fullscreen."],
		["Mistakes and hearts", "Filling a wrong cell is a mistake: it's revealed as empty. Each puzzle allows a few free mistakes (shield); beyond that every mistake costs a heart. Run out of hearts and the run ends."],
		["Runs", "Clear 4 stages of puzzles, events and shops, each ending in a boss. Perfect puzzles (no mistakes) build a streak that boosts score and coins."],
		["Relics and upgrades", "Upgrades come after regular puzzles, relics after elites and bosses. Combine them: many relics are modest alone but powerful together."],
		["Lumens", "Every run earns Lumens, win or lose. Spend them in Collection & Unlocks on classes, relic sets, starting bonuses, themes and modes."],
	]
	for pair in t:
		ov.body.add_child(UIKit.label(str(pair[0]), UIKit.FS_LARGE, UIKit.GOLD))
		ov.body.add_child(UIKit.label(str(pair[1]), UIKit.FS_BODY - 2, UIKit.TEXT, HORIZONTAL_ALIGNMENT_LEFT, true))
	Game.main.push_overlay(ov)
	return ov


static func inventory(run: RunState) -> Overlay:
	var ov := Overlay.create("Your Collection", true, 820)
	var b := ov.body
	b.add_child(_section("Relics (%d)" % run.relics.size()))
	if run.relics.is_empty():
		b.add_child(UIKit.label("No relics yet. Defeat elites and bosses or visit shops.", UIKit.FS_BODY - 2, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, true))
	for rid in run.relics:
		var d: Dictionary = DB.relic(str(rid))
		b.add_child(item_row(RelicIcon.for_relic(str(rid), 64), str(d.get("name", rid)), str(d.get("desc", "")), DB.rarity_color(str(d.get("rarity", "common")))))
	b.add_child(_section("Upgrades"))
	if run.upgrades.is_empty():
		b.add_child(UIKit.label("None yet.", UIKit.FS_BODY - 2, UIKit.TEXT_DIM))
	for uid in run.upgrades:
		var d: Dictionary = DB.upgrade(str(uid))
		var n := int(run.upgrades[uid])
		b.add_child(item_row(RelicIcon.for_upgrade(str(uid), 64), "%s%s" % [d.get("name", uid), (" x%d" % n) if n > 1 else ""], str(d.get("desc", "")), UIKit.PURPLE))
	b.add_child(_section("Consumables (%d/%d)" % [run.consumables.size(), run.consumable_slots()]))
	for cid in run.consumables:
		var d: Dictionary = DB.consumable(str(cid))
		b.add_child(item_row(RelicIcon.for_consumable(str(cid), 64), str(d.get("name", cid)), str(d.get("desc", "")), UIKit.BLUE))
	b.add_child(_section("Run"))
	var cls: Dictionary = DB.class_def(run.class_id)
	var info := "%s  ·  %s  ·  Heat %d\nScore %d  ·  Streak %d  ·  Free mistakes per puzzle: %d" % [
		cls.get("name", ""), run.stage_name(), run.heat, run.score, run.streak, run.tolerance()]
	b.add_child(UIKit.label(info, UIKit.FS_BODY - 2, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, true))
	Game.main.push_overlay(ov)
	return ov


static func item_row(icon: Control, name_text: String, desc: String, color: Color) -> Control:
	var row := UIKit.hbox(16)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var v := UIKit.vbox(2)
	UIKit.expand(v)
	v.add_child(UIKit.label(name_text, UIKit.FS_BODY, color.lightened(0.2)))
	v.add_child(UIKit.label(desc, UIKit.FS_SMALL, UIKit.TEXT, HORIZONTAL_ALIGNMENT_LEFT, true))
	row.add_child(v)
	return row


static func pause(on_resume: Callable = Callable()) -> Overlay:
	var ov := Overlay.create("Paused", true, 600, false)
	if on_resume.is_valid():
		ov.closed.connect(on_resume)
	var b := ov.body
	b.add_child(UIKit.button("Resume", ov.close, "PrimaryButton"))
	if Game.run != null:
		b.add_child(UIKit.button("Relics & Upgrades", func() -> void: inventory(Game.run)))
	b.add_child(UIKit.button("Settings", func() -> void: settings()))
	b.add_child(UIKit.button("How to Play", func() -> void: how_to_play()))
	if Game.run != null:
		b.add_child(UIKit.button("Save & Quit to Menu", func() -> void: Game.save_and_quit_to_menu()))
		var ask := func() -> void:
			confirm("Abandon run?", "The run ends now. You keep half of the Lumens earned so far.", "Abandon", func() -> void: Game.abandon_run())
		b.add_child(UIKit.button("Abandon Run", ask, "DangerButton"))
	Game.main.push_overlay(ov)
	return ov
