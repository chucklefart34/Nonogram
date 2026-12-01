extends BaseScreen
## Title screen.

var _first: Control


func build() -> void:
	Game.main.set_bg_tint(UIKit.PURPLE)
	var m := UIKit.margin(32, 28, 32, 28)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(m)
	var brand := _brand()
	var menu := _menu()
	if wide:
		var h := UIKit.hbox(60)
		h.alignment = BoxContainer.ALIGNMENT_CENTER
		m.add_child(h)
		var left := CenterContainer.new()
		UIKit.expand(left, true, true)
		left.add_child(brand)
		h.add_child(left)
		var right := CenterContainer.new()
		UIKit.expand(right, true, true)
		menu.custom_minimum_size.x = 560
		right.add_child(menu)
		h.add_child(right)
	else:
		var v := UIKit.vbox(22)
		m.add_child(v)
		v.add_child(UIKit.spacer(true))
		var bc := CenterContainer.new()
		bc.add_child(brand)
		v.add_child(bc)
		v.add_child(UIKit.spacer(true))
		v.add_child(UIKit.max_width(menu, 560))
		v.add_child(UIKit.spacer(true, 8))
	var foot := UIKit.hbox(8)
	var lum := StatChip.make("lumen", "%d Lumens" % Game.profile.lumens, UIKit.FS_SMALL, "Lumens: spend them on permanent unlocks")
	foot.add_child(lum)
	add_child(foot)
	foot.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	foot.grow_vertical = Control.GROW_DIRECTION_BEGIN
	foot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 20)


func _brand() -> Control:
	var v := UIKit.vbox(10)
	var logo := LogoGrid.new()
	var s := 300.0 if wide else 240.0
	logo.custom_minimum_size = Vector2(s, s)
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(logo)
	v.add_child(UIKit.spacer(false, 12))
	v.add_child(UIKit.title("INKBOUND", UIKit.FS_HUGE + (16 if wide else 0)))
	v.add_child(UIKit.label("a nonogram roguelite", UIKit.FS_LARGE, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	return v


func _menu() -> VBoxContainer:
	var v := UIKit.vbox(14)
	var has_run: bool = Game.has_saved_run()
	if has_run:
		_first = UIKit.button("Continue Run", Game.continue_run, "GoldButton", 96)
		v.add_child(_first)
	var nr := UIKit.button("New Run", _on_new_run, "Button" if has_run else "PrimaryButton", 96)
	v.add_child(nr)
	if _first == null:
		_first = nr
	var p: MetaProfile = Game.profile
	var daily := UIKit.button("Daily Challenge", _on_daily, "Button")
	if not p.is_unlocked("mode_daily"):
		daily.text = "Daily Challenge  (locked)"
		daily.disabled = true
		daily.tooltip_text = "Unlock in Collection & Unlocks"
	elif p.daily_best.has(Game.daily_key()):
		daily.text = "Daily Challenge  (best %d)" % int(p.daily_best[Game.daily_key()])
	v.add_child(daily)
	var endless := UIKit.button("Endless Mode", func() -> void: Game.goto("class_select", {"mode": "endless"}), "Button")
	if not p.is_unlocked("mode_endless"):
		endless.text = "Endless Mode  (locked)"
		endless.disabled = true
		endless.tooltip_text = "Unlock in Collection & Unlocks"
	v.add_child(endless)
	var row := UIKit.hbox(12)
	var col := UIKit.button("Collection", func() -> void: Game.goto("unlocks"), "Button")
	UIKit.expand(col)
	row.add_child(col)
	var how := UIKit.button("How to Play", func() -> void: Dialogs.how_to_play(), "Button")
	UIKit.expand(how)
	row.add_child(how)
	v.add_child(UIKit.button("Stats & Achievements  (%d/%d)" % [Achievements.count_done(p), Achievements.all().size()],
		func() -> void: Game.goto("stats"), "Button"))
	v.add_child(row)
	var row2 := UIKit.hbox(12)
	var acct := UIKit.button(Online.username if Online.logged_in() else "Account", func() -> void: Game.goto("account"), "GhostButton")
	UIKit.expand(acct)
	row2.add_child(acct)
	var st := UIKit.button("Settings", func() -> void: Dialogs.settings(), "GhostButton")
	UIKit.expand(st)
	row2.add_child(st)
	if Game.is_desktop():
		var q := UIKit.button("Quit", _on_quit, "GhostButton")
		UIKit.expand(q)
		row2.add_child(q)
	v.add_child(row2)
	return v


func default_focus() -> Control:
	return _first


func _on_new_run() -> void:
	if Game.has_saved_run():
		Dialogs.confirm("Start a new run?", "Your current run will be abandoned.", "Start new", func() -> void:
			_abandon_saved()
			Game.goto("class_select", {"mode": "standard"}))
	else:
		Game.goto("class_select", {"mode": "standard"})


func _on_daily() -> void:
	if Game.has_saved_run():
		Dialogs.confirm("Start the Daily Challenge?", "Your current run will be abandoned.", "Start daily", func() -> void:
			_abandon_saved()
			Game.new_run("apprentice", "daily", 0))
	else:
		Game.new_run("apprentice", "daily", 0)


func _abandon_saved() -> void:
	Saves.clear_run()
	Game.run = null
	Game.session = null


func _on_quit() -> void:
	Game.save_now()
	get_tree().quit()


func on_back() -> void:
	if Game.is_desktop() and not Game.main.has_overlay():
		Dialogs.confirm("Quit Inkbound?", "Your progress is saved.", "Quit", _on_quit, false)
