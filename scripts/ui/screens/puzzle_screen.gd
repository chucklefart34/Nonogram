extends BaseScreen
## The main gameplay screen. Portrait: HUD on top, board in the middle,
## big touch toolbar at the bottom. Wide (desktop/landscape): relics on the
## left, board centered, encounter info + controls on the right.

var session: PuzzleSession
var board: BoardView
var hud: HudBar
var shield_chip: StatChip
var timer_chip: StatChip
var tool_btn: Button
var hint_btn: Button
var undo_btn: Button
var cons_bar: HFlowContainer
var title_label: Label
var _lines_this_puzzle := 0
var _ending := false
var _intro_shown := false


func _ready() -> void:
	session = Game.session
	if session == null:
		Game.goto("map")
		return
	session.resources_changed.connect(_refresh)
	session.mistake_made.connect(_on_mistake)
	session.line_completed.connect(_on_line)
	session.toast.connect(_on_toast)
	session.hint_shown.connect(_on_hint)
	session.cells_unlocked.connect(_on_unlocked)
	session.part_completed.connect(_on_part_completed)
	session.completed.connect(_on_completed)
	session.failed.connect(_on_failed)
	super()
	_maybe_intro.call_deferred()


func _exit_tree() -> void:
	if session == null:
		return
	for pair in [[session.resources_changed, _refresh], [session.mistake_made, _on_mistake],
			[session.line_completed, _on_line], [session.toast, _on_toast], [session.hint_shown, _on_hint],
			[session.cells_unlocked, _on_unlocked], [session.part_completed, _on_part_completed],
			[session.completed, _on_completed], [session.failed, _on_failed]]:
		var sig: Signal = pair[0]
		var cb: Callable = pair[1]
		if sig.is_connected(cb):
			sig.disconnect(cb)


func build() -> void:
	if session == null:
		return
	var run: RunState = Game.run
	if session.is_boss():
		Game.main.set_bg_tint(Color(str(session.boss.get("color", "#e0b85a"))))
	var root := UIKit.margin(16 if not wide else 24, 12, 16 if not wide else 24, 12)
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	board = BoardView.new()
	UIKit.expand(board, true, true)
	board.set_session(session)
	board.tool = str(Game.settings.get("last_tool", "fill"))
	board.action_result.connect(_on_action_result)

	hud = HudBar.make(UIKit.FS_BODY if not wide else UIKit.FS_BODY - 2)
	shield_chip = StatChip.make("shield", "", UIKit.FS_BODY, "Free mistakes left in this puzzle")
	timer_chip = StatChip.make("clock", "", UIKit.FS_BODY, "Time")
	title_label = UIKit.label(_title_text(), UIKit.FS_LARGE, _title_color())
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UIKit.expand(title_label)

	if wide:
		_build_wide(root, run)
	else:
		_build_portrait(root, run)
	_refresh()


func _build_portrait(root: Control, _run: RunState) -> void:
	var v := UIKit.vbox(10)
	root.add_child(v)
	var top := UIKit.hbox(10)
	UIKit.expand(hud)
	top.add_child(hud)
	top.add_child(_pause_button())
	v.add_child(top)
	var info := UIKit.hbox(10)
	info.add_child(title_label)
	info.add_child(shield_chip)
	info.add_child(timer_chip)
	v.add_child(info)
	var mods := _modifier_row()
	if mods != null:
		v.add_child(mods)
	v.add_child(board)
	v.add_child(_toolbar(true))
	cons_bar = HFlowContainer.new()
	cons_bar.add_theme_constant_override("h_separation", 10)
	cons_bar.alignment = FlowContainer.ALIGNMENT_CENTER
	v.add_child(cons_bar)


func _build_wide(root: Control, run: RunState) -> void:
	var h := UIKit.hbox(22)
	root.add_child(h)
	# Left: relics
	var left := UIKit.panel(UIKit.PANEL, 20, 14)
	left.custom_minimum_size.x = 380
	UIKit.expand(left, false, true)
	var lv := UIKit.vbox(10)
	left.add_child(lv)
	lv.add_child(UIKit.label("Relics (%d)" % run.relics.size(), UIKit.FS_BODY, UIKit.GOLD))
	var list := UIKit.vbox(10)
	for rid in run.relics:
		var d: Dictionary = DB.relic(str(rid))
		list.add_child(Dialogs.item_row(RelicIcon.for_relic(str(rid), 48), str(d.get("name", rid)), str(d.get("desc", "")), DB.rarity_color(str(d.get("rarity", "common")))))
	if run.relics.is_empty():
		list.add_child(UIKit.label("No relics yet.", UIKit.FS_SMALL, UIKit.TEXT_DIM))
	if not run.upgrades.is_empty():
		list.add_child(UIKit.label("Upgrades", UIKit.FS_BODY, UIKit.GOLD))
		var flow := HFlowContainer.new()
		for uid in run.upgrades:
			flow.add_child(RelicIcon.for_upgrade(str(uid), 44))
		list.add_child(flow)
	lv.add_child(UIKit.scroll(list))
	h.add_child(left)

	# Center: board
	var center := UIKit.vbox(10)
	UIKit.expand(center, true, true)
	var info := UIKit.hbox(12)
	info.add_child(title_label)
	info.add_child(_pause_button())
	center.add_child(info)
	center.add_child(board)
	center.add_child(_toolbar(false))
	h.add_child(center)

	# Right: info
	var right := UIKit.panel(UIKit.PANEL, 20, 16)
	right.custom_minimum_size.x = 400
	UIKit.expand(right, false, true)
	var rv := UIKit.vbox(12)
	right.add_child(rv)
	rv.add_child(hud)
	var chips := UIKit.hbox(10)
	chips.add_child(shield_chip)
	chips.add_child(timer_chip)
	rv.add_child(chips)
	var mod_list := UIKit.vbox(8)
	for m in session.mods:
		var md: Dictionary = DB.modifier(str(m))
		mod_list.add_child(Dialogs.item_row(RelicIcon.for_modifier(str(m), 44), str(md.get("name", m)), str(md.get("desc", "")), UIKit.RED.lerp(UIKit.GOLD, 0.3)))
	if session.is_boss():
		rv.add_child(UIKit.label(str(session.boss.get("desc", "")), UIKit.FS_SMALL, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, true))
	rv.add_child(mod_list)
	rv.add_child(UIKit.label("Objectives", UIKit.FS_BODY, UIKit.GOLD))
	rv.add_child(UIKit.label("•  Perfect (no mistakes): streak + bonus coins\n•  Par time %s: speed bonus" % UIKit.format_time(session.par_time()), UIKit.FS_SMALL, UIKit.TEXT, HORIZONTAL_ALIGNMENT_LEFT, true))
	rv.add_child(UIKit.label("Consumables", UIKit.FS_BODY, UIKit.GOLD))
	cons_bar = HFlowContainer.new()
	cons_bar.add_theme_constant_override("h_separation", 10)
	rv.add_child(cons_bar)
	rv.add_child(UIKit.spacer(true))
	rv.add_child(UIKit.label("Left click: fill   Right click: X\nDrag: paint line   Wheel: zoom\nArrows/WASD + Space/X: keyboard play\nZ undo · H hint · T tool · R relics · Esc pause",
		UIKit.FS_SMALL - 2, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, true))
	h.add_child(right)


func _pause_button() -> Button:
	var b := UIKit.button("II", _pause, "GhostButton", 72)
	b.custom_minimum_size.x = 76
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = "Pause (Esc)"
	return b


func _modifier_row() -> Control:
	if session.mods.is_empty():
		return null
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	for m in session.mods:
		var ic := RelicIcon.for_modifier(str(m), 46)
		var md: Dictionary = DB.modifier(str(m))
		ic.pressed.connect(func() -> void: toast("%s: %s" % [md.get("name", m), md.get("desc", "")], "info"))
		flow.add_child(ic)
	var names := []
	for m in session.mods:
		names.append(str(DB.modifier(str(m)).get("name", m)))
	var l := UIKit.label(", ".join(names), UIKit.FS_SMALL, UIKit.TEXT_DIM)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	flow.add_child(l)
	return flow


func _toolbar(touch_size: bool) -> Control:
	var h := UIKit.hbox(10)
	var bh := 100.0 if touch_size else 76.0
	tool_btn = UIKit.button("", _toggle_tool, "ToolButton", bh)
	tool_btn.focus_mode = Control.FOCUS_NONE
	tool_btn.tooltip_text = "Tap tool: fill or mark X (T)"
	UIKit.expand(tool_btn)
	h.add_child(tool_btn)
	undo_btn = UIKit.button("Undo", _undo, "ToolButton", bh)
	undo_btn.focus_mode = Control.FOCUS_NONE
	undo_btn.tooltip_text = "Undo (Ctrl+Z)"
	UIKit.expand(undo_btn)
	h.add_child(undo_btn)
	hint_btn = UIKit.button("Hint", _hint, "ToolButton", bh)
	hint_btn.focus_mode = Control.FOCUS_NONE
	hint_btn.tooltip_text = "Reveal a logical step (H)"
	UIKit.expand(hint_btn)
	h.add_child(hint_btn)
	if session.puzzle.width >= 10 or session.puzzle.height >= 10 or not touch_size:
		var zi := UIKit.button("+", func() -> void: board.zoom_by(1.35, board.size / 2.0), "ToolButton", bh)
		zi.custom_minimum_size.x = bh * 0.8
		zi.focus_mode = Control.FOCUS_NONE
		zi.tooltip_text = "Zoom in (+)"
		h.add_child(zi)
		var zo := UIKit.button("-", func() -> void: board.zoom_by(1.0 / 1.35, board.size / 2.0), "ToolButton", bh)
		zo.custom_minimum_size.x = bh * 0.8
		zo.focus_mode = Control.FOCUS_NONE
		zo.tooltip_text = "Zoom out (-)"
		h.add_child(zo)
	_update_tool_btn()
	return h


func _title_text() -> String:
	var run: RunState = Game.run
	var t := str(session.node_type())
	var size_txt := "%dx%d" % [session.puzzle.width, session.puzzle.height]
	var part_txt := "  ·  %d/%d" % [session.part + 1, session.parts] if session.parts > 1 else ""
	match t:
		"boss":
			return "%s  ·  %s%s" % [session.boss.get("name", "Boss"), size_txt, part_txt]
		"elite":
			return "Elite  ·  %s%s" % [size_txt, part_txt]
		"challenge":
			return "Challenge  ·  %s" % size_txt
	return "Stage %d  ·  %s%s" % [run.stage + 1, size_txt, part_txt]


func _title_color() -> Color:
	if session.is_boss():
		return Color(str(session.boss.get("color", "#e0b85a")))
	if session.node_type() == "elite":
		return UIKit.RED.lightened(0.2)
	return UIKit.TEXT


# --- Updates -------------------------------------------------------------------

func _process(delta: float) -> void:
	if session == null or _ending:
		return
	if not Game.main.has_overlay():
		session.tick(delta)
	if timer_chip != null:
		if session.time_limit > 0.0:
			timer_chip.visible = true
			timer_chip.set_value(UIKit.format_time(session.time_left), UIKit.RED if session.time_left < 15.0 else UIKit.TEXT)
		else:
			timer_chip.visible = bool(Game.settings.get("show_timer", true))
			timer_chip.set_value(UIKit.format_time(session.elapsed), UIKit.TEXT_DIM if session.elapsed > session.par_time() else UIKit.TEXT)


func _refresh() -> void:
	if hud == null or session == null:
		return
	hud.refresh(Game.run)
	var left := session.free_mistakes_left()
	shield_chip.set_value("%d" % left, UIKit.RED if left == 0 else UIKit.TEXT)
	if hint_btn != null:
		hint_btn.text = "Hint (%d)" % Game.run.hints
		hint_btn.disabled = Game.run.hints <= 0
	if title_label != null:
		title_label.text = _title_text()
	_rebuild_consumables()


func _rebuild_consumables() -> void:
	if cons_bar == null:
		return
	UIKit.clear(cons_bar)
	var run: RunState = Game.run
	for i in run.consumables.size():
		var cid := str(run.consumables[i])
		var ic := RelicIcon.for_consumable(cid, 64 if not wide else 56)
		ic.tooltip_text += "\n(Tap or press %d to use)" % (i + 1)
		ic.pressed.connect(func() -> void: _use_consumable(i))
		cons_bar.add_child(ic)


func _update_tool_btn() -> void:
	if tool_btn == null:
		return
	UIKit.clear(tool_btn)
	tool_btn.text = "     Fill" if board.tool == "fill" else "     Mark X"
	var ic := GameIcon.make("fill" if board.tool == "fill" else "mark", 30, UIKit.CREAM if board.tool == "fill" else UIKit.TEXT)
	ic.position = Vector2(22, (tool_btn.custom_minimum_size.y - 30.0) / 2.0)
	tool_btn.add_child(ic)


# --- Actions -------------------------------------------------------------------

func _toggle_tool() -> void:
	board.tool = "mark" if board.tool == "fill" else "fill"
	Game.settings["last_tool"] = board.tool
	_update_tool_btn()


func _undo() -> void:
	if session.undo():
		AudioManager.play("mark", 0.8)
	else:
		AudioManager.play("error", 1.0, -6.0)


func _hint() -> void:
	if not session.use_hint():
		AudioManager.play("error", 1.0, -6.0)
		toast("No hints left" if Game.run.hints <= 0 else "Nothing to hint", "info")


func _use_consumable(i: int) -> void:
	if session.use_consumable(i):
		AudioManager.play("reward", 1.2, -4.0)
		Haptics.medium()


func _pause() -> void:
	Dialogs.pause()


func on_back() -> void:
	_pause()


func _unhandled_input(event: InputEvent) -> void:
	if session == null or _ending:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_pause()
		return
	if Game.main.has_overlay():
		return
	var handled := true
	if event.is_action_pressed("board_up", true):
		board.move_cursor(0, -1)
	elif event.is_action_pressed("board_down", true):
		board.move_cursor(0, 1)
	elif event.is_action_pressed("board_left", true):
		board.move_cursor(-1, 0)
	elif event.is_action_pressed("board_right", true):
		board.move_cursor(1, 0)
	elif event.is_action_pressed("board_fill"):
		board.keyboard_action(false)
	elif event.is_action_pressed("board_mark"):
		board.keyboard_action(true)
	elif event.is_action_pressed("undo", true):
		_undo()
	elif event.is_action_pressed("hint"):
		_hint()
	elif event.is_action_pressed("toggle_tool"):
		_toggle_tool()
	elif event.is_action_pressed("zoom_in", true):
		board.zoom_by(1.2, board.size / 2.0)
	elif event.is_action_pressed("zoom_out", true):
		board.zoom_by(1.0 / 1.2, board.size / 2.0)
	elif event.is_action_pressed("show_relics"):
		Dialogs.inventory(Game.run)
	else:
		handled = false
		for k in 5:
			if event.is_action_pressed("consumable_%d" % (k + 1)):
				_use_consumable(k)
				handled = true
	if handled:
		get_viewport().set_input_as_handled()


# --- Session feedback ----------------------------------------------------------

func _on_action_result(_i: int, _res: int) -> void:
	pass


func _on_mistake(index: int, penalized: bool, forgiven: bool) -> void:
	AudioManager.play("mistake", 1.0, -2.0)
	Haptics.error()
	if board != null and toasts != null:
		var pos := board.cell_center_global(index) - get_global_rect().position
		if forgiven:
			toasts.float_text("Forgiven", pos, UIKit.GREEN, UIKit.FS_BODY)
		elif not penalized:
			toasts.float_text("Shield -1", pos, UIKit.BLUE, UIKit.FS_BODY)
	if penalized:
		AudioManager.play("heart", 1.0, -2.0)
	_refresh()


func _on_line(_is_row: bool, _idx: int) -> void:
	_lines_this_puzzle += 1
	AudioManager.play("line", 1.0 + minf(_lines_this_puzzle, 12) * 0.03, -3.0)
	Haptics.medium()


func _on_toast(text: String, kind: String) -> void:
	toast(text, kind)


func _on_hint(_is_row: bool, _idx: int, _indices: Array) -> void:
	AudioManager.play("hint")
	_refresh()


func _on_unlocked(_indices: Array) -> void:
	AudioManager.play("coin", 0.7, -6.0)


func _on_part_completed(part: int) -> void:
	AudioManager.play("complete", 1.0, -2.0)
	Haptics.success()
	board.celebrate()
	toast("Part %d of %d complete!" % [part + 1, session.parts], "gold")
	get_tree().create_timer(1.5).timeout.connect(_next_part)


func _next_part() -> void:
	if session == null or session.finished:
		return
	session.next_part()
	_lines_this_puzzle = 0
	rebuild()


func _on_completed() -> void:
	_ending = true
	AudioManager.play("complete")
	Haptics.success()
	board.celebrate()
	var center := board.get_global_rect().get_center() - get_global_rect().position
	Burst.spawn(self, center, UIKit.GOLD, 40, 520.0)
	Burst.spawn(self, center, UIKit.PURPLE, 28, 420.0)
	toast("Perfect!" if session.is_perfect() else "Solved!", "gold")
	get_tree().create_timer(1.7).timeout.connect(func() -> void: Game.puzzle_completed())


func _on_failed() -> void:
	_ending = true
	AudioManager.play("heart", 0.7)
	Haptics.heavy()
	toast("Out of hearts...", "bad")
	get_tree().create_timer(1.8).timeout.connect(func() -> void: Game.end_run(false))


func _maybe_intro() -> void:
	if session == null or _intro_shown:
		return
	_intro_shown = true
	if not bool(Game.settings.get("seen_tutorial", false)):
		Game.settings["seen_tutorial"] = true
		Game.save_settings()
		var ov := Overlay.create("Quick Start", true, 700, false)
		var how := "Tap a cell to fill it. Long-press (or switch to Mark) to place an X.\nDrag to paint a whole line." if Game.is_touch() \
			else "Left-click fills a cell, right-click places an X. Drag to paint a line.\nKeyboard: arrows + Space / X."
		ov.body.add_child(UIKit.label("Numbers show the runs of filled cells in each row and column, in order.\n\n" + how + "\n\nWrong fills are mistakes: you have a small shield of free mistakes per puzzle, then each one costs a heart.", UIKit.FS_BODY, UIKit.TEXT, HORIZONTAL_ALIGNMENT_LEFT, true))
		ov.body.add_child(UIKit.button("Let's go", ov.close, "PrimaryButton"))
		Game.main.push_overlay(ov)
	if session.is_boss() and not session.resumed and session.elapsed <= 0.01 and session.part == 0:
		AudioManager.play("boss")
		AudioManager.set_mood("boss")
		Haptics.heavy()
		var b := session.boss
		var ov2 := Overlay.create("", true, 720, false)
		var col := Color(str(b.get("color", "#e0b85a")))
		ov2.body.add_child(UIKit.label("BOSS ENCOUNTER", UIKit.FS_SMALL, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER))
		ov2.body.add_child(UIKit.title(str(b.get("name", "Boss")), UIKit.FS_HUGE - 12, col))
		ov2.body.add_child(UIKit.label(str(b.get("title", "")), UIKit.FS_LARGE, col.lightened(0.3), HORIZONTAL_ALIGNMENT_CENTER))
		ov2.body.add_child(UIKit.label(str(b.get("desc", "")), UIKit.FS_BODY, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER, true))
		ov2.body.add_child(UIKit.button("Face the boss", ov2.close, "GoldButton", 96))
		Game.main.push_overlay(ov2)
		Game.main.set_bg_tint(col)
