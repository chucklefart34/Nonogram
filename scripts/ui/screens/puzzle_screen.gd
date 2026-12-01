extends BaseScreen
## The main gameplay screen. Each encounter is a fight: a short countdown,
## then a fresh puzzle; the player fills cells and presses Submit to attack.
## Portrait: HUD on top, board in the middle,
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

# Attack loop UI
var enemy_bar: EnemyBar
var enemy_name_label: Label
var attack_label: Label
var submit_btn: Button
var board_stack: Control
var countdown_label: Label
var toolbar_box: Control
var result_box: VBoxContainer
var _countdown := -1.0
var trait_row: HFlowContainer
var mode_label: Label
var mode_bar: EnemyBar
var patience_label: Label
var _last_count := -1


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
	session.time_up.connect(_on_time_up)
	session.bonus_placed.connect(_on_bonus_placed)
	session.mode_event.connect(_on_mode_event)
	if session.attack_mode and not session.awaiting_next and not session.finished:
		_start_countdown()
	super()
	_maybe_intro.call_deferred()


func _exit_tree() -> void:
	if session == null:
		return
	for pair in [[session.resources_changed, _refresh], [session.mistake_made, _on_mistake],
			[session.line_completed, _on_line], [session.toast, _on_toast], [session.hint_shown, _on_hint],
			[session.cells_unlocked, _on_unlocked], [session.part_completed, _on_part_completed],
			[session.completed, _on_completed], [session.failed, _on_failed],
			[session.time_up, _on_time_up], [session.bonus_placed, _on_bonus_placed],
			[session.mode_event, _on_mode_event]]:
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
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	board = BoardView.new()
	UIKit.expand(board, true, true)
	board.set_session(session)
	board.tool = str(Game.settings.get("last_tool", "fill"))
	board.action_result.connect(_on_action_result)

	hud = HudBar.make(UIKit.FS_BODY if not wide else UIKit.FS_BODY - 2)
	shield_chip = StatChip.make("shield", "", UIKit.FS_BODY, "Free mistakes left in this puzzle")
	timer_chip = StatChip.make("clock", "", UIKit.FS_BODY, "Time")
	title_label = null  # the enemy panel shows the encounter title

	# Board + countdown share one area.
	board_stack = Control.new()
	UIKit.expand(board_stack, true, true)
	board_stack.add_child(board)
	board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	countdown_label = UIKit.title("", 220, UIKit.GOLD)
	countdown_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	countdown_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	countdown_label.add_theme_constant_override("outline_size", 14)
	countdown_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board_stack.add_child(countdown_label)

	submit_btn = UIKit.button("Submit attack", _submit, "GoldButton", 100.0 if not wide else 84.0)
	submit_btn.focus_mode = Control.FOCUS_NONE
	submit_btn.tooltip_text = "Score this board and attack (Enter)"
	result_box = UIKit.vbox(10)
	result_box.visible = false

	if wide:
		_build_wide(root, run)
	else:
		_build_portrait(root, run)
	_apply_countdown_visibility()
	_refresh()
	if session.awaiting_next and not session.last_attack.is_empty():
		_show_result(session.last_attack, false)


func _build_portrait(root: Control, _run: RunState) -> void:
	var v := UIKit.vbox(10)
	root.add_child(v)
	var top := UIKit.hbox(10)
	UIKit.expand(hud)
	top.add_child(hud)
	top.add_child(_pause_button())
	v.add_child(top)
	v.add_child(_enemy_panel())
	var mp := _mode_panel()
	if mp != null:
		v.add_child(mp)
	var mods := _modifier_row()
	if mods != null:
		v.add_child(mods)
	v.add_child(board_stack)
	toolbar_box = UIKit.vbox(10)
	toolbar_box.add_child(_toolbar(true))
	toolbar_box.add_child(submit_btn)
	v.add_child(toolbar_box)
	v.add_child(result_box)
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
	var ep := _enemy_panel()
	UIKit.expand(ep)
	info.add_child(ep)
	info.add_child(_pause_button())
	center.add_child(info)
	var mp := _mode_panel()
	if mp != null:
		center.add_child(mp)
	center.add_child(board_stack)
	toolbar_box = UIKit.hbox(10)
	var tb := _toolbar(false)
	UIKit.expand(tb)
	toolbar_box.add_child(tb)
	submit_btn.custom_minimum_size.x = 300
	toolbar_box.add_child(submit_btn)
	center.add_child(toolbar_box)
	center.add_child(result_box)
	h.add_child(center)

	# Right: info (scrolls so long modifier/trait lists never push it off-screen)
	var right := UIKit.panel(UIKit.PANEL, 20, 16)
	right.custom_minimum_size.x = 400
	UIKit.expand(right, false, true)
	var rv := UIKit.vbox(12)
	right.add_child(UIKit.scroll(rv))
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
	rv.add_child(UIKit.label("How attacks work", UIKit.FS_BODY, UIKit.GOLD))
	rv.add_child(UIKit.label("•  Damage = correct cells - wrong cells\n•  x speed: par %s / your time (x%.1f to x%.1f)\n•  Wrong cells are mistakes: past your shield, each costs a heart\n•  Enemies lash out once their patience runs out" % [
		UIKit.format_time(session.attack_par()), DB.combat_num("speed_min", 0.5), DB.combat_num("speed_max", 3.0)],
		UIKit.FS_SMALL, UIKit.TEXT, HORIZONTAL_ALIGNMENT_LEFT, true))
	rv.add_child(UIKit.label("Consumables", UIKit.FS_BODY, UIKit.GOLD))
	cons_bar = HFlowContainer.new()
	cons_bar.add_theme_constant_override("h_separation", 10)
	rv.add_child(cons_bar)
	rv.add_child(UIKit.label("Left click: fill / clear   Right click: X\nDrag: paint line   Wheel: zoom\nArrows/WASD + Space/X: keyboard play\nEnter submit · Z undo · H hint · T tool · R relics · Esc pause",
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
		return UIKit.RED.darkened(0.2)
	return UIKit.TEXT


# --- Updates -------------------------------------------------------------------

func _process(delta: float) -> void:
	if session == null or _ending:
		return
	if _countdown >= 0.0:
		if not Game.main.has_overlay():
			_tick_countdown(delta)
	elif not Game.main.has_overlay():
		session.tick(delta)
	_update_mode_panel()
	if timer_chip != null:
		if session.time_limit > 0.0:
			timer_chip.visible = true
			timer_chip.set_value(UIKit.format_time(session.time_left), UIKit.RED if session.time_left < 15.0 else UIKit.TEXT)
		else:
			timer_chip.visible = bool(Game.settings.get("show_timer", true))
			if session.attack_mode:
				var t := session.attack_elapsed
				timer_chip.set_value("%s  x%.2f" % [UIKit.format_time(t), session.speed_multiplier()],
					UIKit.GOLD if t <= session.attack_par() else UIKit.TEXT_DIM)
			else:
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
	_refresh_enemy()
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
	var mlabel := session.mode.mark_label() if session.mode != null else "Mark X"
	tool_btn.text = "     Fill" if board.tool == "fill" else "     " + mlabel
	var ic := GameIcon.make("fill" if board.tool == "fill" else "mark", 30, UIKit.INK if board.tool == "fill" else UIKit.TEXT)
	tool_btn.add_child(ic)
	ic.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 22)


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
	if event.is_action_pressed("submit") and session.attack_mode:
		get_viewport().set_input_as_handled()
		if session.awaiting_next:
			_continue()
		else:
			_submit()
		return
	if _countdown >= 0.0 or session.awaiting_next:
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
		var pos := (board.cell_center_global(index) if index >= 0 else board.get_global_rect().get_center()) - get_global_rect().position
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
	if bool(Game.settings.get("seen_tutorial", false)) and not bool(Game.settings.get("seen_loop_tip", false)):
		Game.settings["seen_loop_tip"] = true
		Game.settings["seen_patience_tip"] = true
		Game.save_settings()
		var lt := Overlay.create("New: Pictures, Intents & Special Cells", true, 720, false)
		lt.body.add_child(UIKit.label("Every puzzle hides a picture: a heart, a coin, a sword... Solve it perfectly to claim its blessing.\n\nEnemies now show an Intent for each attack, like Harden, Fog or Rush. Plan around it.\n\nWatch for special cells: a gold diamond (Gold Leaf) pays coins and a red stamp (Vermilion Seal) adds +50% damage, but only if that cell really belongs in the picture.",
			UIKit.FS_BODY, UIKit.TEXT, HORIZONTAL_ALIGNMENT_LEFT, true))
		lt.body.add_child(UIKit.button("Let's draw", lt.close, "PrimaryButton"))
		Game.main.push_overlay(lt)
	if bool(Game.settings.get("seen_tutorial", false)) and not bool(Game.settings.get("seen_patience_tip", false)):
		Game.settings["seen_patience_tip"] = true
		Game.save_settings()
		var tip := Overlay.create("New: Patience & Traits", true, 700, false)
		tip.body.add_child(UIKit.label("Enemies are tougher now.\n\nEach one is patient for a few attacks (shown under its health bar). Once that runs out, every attack that doesn't finish it makes it lash out for a heart.\n\nSome enemies have traits like Armored, Regenerating or Thorny. Tap a trait tag to see what it does. New upgrades can counter them.",
			UIKit.FS_BODY, UIKit.TEXT, HORIZONTAL_ALIGNMENT_LEFT, true))
		tip.body.add_child(UIKit.button("Got it", tip.close, "PrimaryButton"))
		Game.main.push_overlay(tip)
	if not bool(Game.settings.get("seen_tutorial", false)):
		Game.settings["seen_tutorial"] = true
		Game.settings["seen_patience_tip"] = true
		Game.settings["seen_loop_tip"] = true
		Game.save_settings()
		var ov := Overlay.create("Quick Start", true, 700, false)
		var how := "Tap a cell to fill it, tap again to clear it. Long-press (or switch to Mark) to place an X.\nDrag to paint a whole line." if Game.is_touch() \
			else "Left-click fills a cell, right-click places an X. Drag to paint a line.\nKeyboard: arrows + Space / X."
		ov.body.add_child(UIKit.label("Numbers show the runs of filled cells in each row and column, in order.\n\n" + how + "\n\nEach attack starts with a 3 second countdown. Fill what you think is right, then press Submit: correct cells deal damage, wrong cells take damage away, and speed multiplies it.\n\nWrong cells are also mistakes: your shield absorbs a few per attack, then each one costs a heart.\n\nEnemies are patient for a few attacks. Once their patience runs out, every attack that doesn't finish them makes them lash out for a heart, so hit hard and fast. Tap an enemy's trait tags to see what they do.\n\nEvery puzzle hides a picture: solve it perfectly to claim its blessing. Watch the enemy's Intent, and grab Gold Leaf (coins) and Vermilion Seal (crit) cells when they belong in the picture.", UIKit.FS_BODY, UIKit.TEXT, HORIZONTAL_ALIGNMENT_LEFT, true))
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
		ov2.body.add_child(UIKit.label(str(b.get("title", "")), UIKit.FS_LARGE, col.darkened(0.3), HORIZONTAL_ALIGNMENT_CENTER))
		ov2.body.add_child(UIKit.label(str(b.get("desc", "")), UIKit.FS_BODY, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER, true))
		ov2.body.add_child(UIKit.button("Face the boss", ov2.close, "GoldButton", 96))
		Game.main.push_overlay(ov2)
		Game.main.set_bg_tint(col)


# --- Attack loop ---------------------------------------------------------------

func _enemy_panel() -> Control:
	var p := UIKit.panel(UIKit.PANEL, 18, 12)
	var v := UIKit.vbox(8)
	p.add_child(v)
	var row := UIKit.hbox(10)
	var ekey := str(session.boss.get("icon", "crown")) if session.is_boss() \
		else str(DB.combat.get("enemy_icons", {}).get(str(session.enemy.get("name", "")), "drop"))
	var ecol := Color(str(session.boss.get("color", "#c2412d"))) if session.is_boss() \
		else (UIKit.RED if session.node_type() == "elite" else UIKit.PURPLE)
	row.add_child(RelicIcon.for_icon(ekey, ecol, 54))
	enemy_name_label = UIKit.label("", UIKit.FS_LARGE, _title_color())
	enemy_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	enemy_name_label.clip_text = true
	enemy_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	UIKit.expand(enemy_name_label)
	row.add_child(enemy_name_label)
	attack_label = UIKit.label("", UIKit.FS_SMALL, UIKit.TEXT_DIM)
	attack_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(attack_label)
	v.add_child(row)
	var row2 := UIKit.hbox(10)
	enemy_bar = EnemyBar.new()
	var col := Color(str(session.boss.get("color", "#e05a6a"))) if session.is_boss() else UIKit.RED
	enemy_bar.setup(int(session.enemy.get("hp", 1)), int(session.enemy.get("max_hp", 1)), col)
	enemy_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UIKit.expand(enemy_bar)
	row2.add_child(enemy_bar)
	row2.add_child(shield_chip)
	row2.add_child(timer_chip)
	v.add_child(row2)
	# Traits + patience.
	var row3 := UIKit.hbox(10)
	trait_row = HFlowContainer.new()
	trait_row.add_theme_constant_override("h_separation", 8)
	trait_row.add_theme_constant_override("v_separation", 6)
	UIKit.expand(trait_row)
	row3.add_child(trait_row)
	patience_label = UIKit.label("", UIKit.FS_SMALL, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	patience_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row3.add_child(patience_label)
	v.add_child(row3)
	for t in session.enemy.get("traits", []):
		trait_row.add_child(_trait_tag(str(t)))
	if not session.intent.is_empty():
		var idef := session.intent_def()
		var irow := UIKit.hbox(8)
		var icol := Color(str(idef.get("color", "#6f6553")))
		irow.add_child(RelicIcon.for_icon(str(idef.get("icon", "eye")), icol, 34))
		var il := UIKit.label("Intent · %s: %s" % [idef.get("name", session.intent), session.intent_text()], UIKit.FS_SMALL, icol.darkened(0.3), HORIZONTAL_ALIGNMENT_LEFT, true)
		il.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		UIKit.expand(il)
		irow.add_child(il)
		v.add_child(irow)
	return p


func _trait_tag(id: String) -> Control:
	var d := session.trait_def(id)
	var col := Color(str(d.get("color", "#6f6553")))
	var b := Button.new()
	b.text = str(d.get("name", id))
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", UIKit.FS_SMALL)
	for st in ["normal", "hover", "pressed"]:
		var sbx := UIKit.sb(col.lightened(0.72) if st != "hover" else col.lightened(0.6), 12, 2, col, 6)
		sbx.content_margin_left = 12
		sbx.content_margin_right = 12
		b.add_theme_stylebox_override(st, sbx)
	for fc in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(fc, col.darkened(0.35))
	b.tooltip_text = session.trait_text(id)
	if d.has("icon"):
		var ic := RelicIcon.for_icon(str(d["icon"]), col, 30)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.position = Vector2(4, 3)
		b.add_child(ic)
		for st in ["normal", "hover", "pressed"]:
			(b.get_theme_stylebox(st) as StyleBoxFlat).content_margin_left = 38
	b.pressed.connect(func() -> void: toast("%s: %s" % [d.get("name", id), session.trait_text(id)], "info"))
	return b


func _refresh_enemy() -> void:
	if enemy_name_label == null or session == null or not session.attack_mode:
		return
	var type := session.node_type()
	var prefix := "" if type == "puzzle" or session.is_boss() else type.capitalize() + "  ·  "
	enemy_name_label.text = prefix + str(session.enemy.get("name", "Enemy"))
	attack_label.text = "Attack %d  ·  %dx%d" % [session.attack_no + 1, session.puzzle.width, session.puzzle.height]
	if patience_label != null:
		var left := session.patience_left()
		if left > 1:
			patience_label.text = "Lashes out in %d attacks" % left
			patience_label.add_theme_color_override("font_color", UIKit.TEXT_DIM)
		elif left == 1:
			patience_label.text = "Last attack before it lashes out!"
			patience_label.add_theme_color_override("font_color", UIKit.GOLD)
		else:
			patience_label.text = "Enraged: -%d heart per attack" % int(session.enemy.get("lash", 1))
			patience_label.add_theme_color_override("font_color", UIKit.RED)
	shield_chip.tooltip_text = "Free mistakes left this attack"
	if submit_btn != null:
		submit_btn.disabled = _countdown >= 0.0 or session.awaiting_next or session.finished


func _start_countdown() -> void:
	_countdown = DB.combat_num("countdown_seconds", 3.0)
	_last_count = -1
	session.paused = true
	_apply_countdown_visibility()


func _apply_countdown_visibility() -> void:
	if board == null or countdown_label == null:
		return
	var counting := _countdown >= 0.0
	board.visible = not counting
	countdown_label.visible = counting
	if counting:
		countdown_label.text = str(maxi(1, int(ceil(_countdown))))
	if submit_btn != null:
		submit_btn.disabled = counting or session.awaiting_next or session.finished


func _tick_countdown(delta: float) -> void:
	_countdown -= delta
	var n := int(ceil(_countdown))
	if _countdown <= 0.0:
		_countdown = -1.0
		session.paused = false
		AudioManager.play("line", 1.3)
		Haptics.medium()
		_apply_countdown_visibility()
		board.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(board, "modulate:a", 1.0, 0.15)
		return
	if n != _last_count:
		_last_count = n
		countdown_label.text = str(n)
		AudioManager.play("click", 0.8 + 0.1 * float(3 - n))
		Haptics.light()
		countdown_label.pivot_offset = countdown_label.size / 2.0
		countdown_label.scale = Vector2(1.35, 1.35)
		countdown_label.modulate.a = 0.4
		var tw := create_tween().set_parallel(true)
		tw.tween_property(countdown_label, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(countdown_label, "modulate:a", 1.0, 0.2)


func _on_time_up() -> void:
	if session != null and not session.awaiting_next and not session.finished:
		toast("Time's up!", "bad")
		_submit()


func _submit() -> void:
	if session == null or _ending or _countdown >= 0.0 or session.awaiting_next or session.finished:
		return
	board.end_stroke_if_any()
	var res := session.submit()
	if res.is_empty():
		return
	var dmg := int(res["damage"])
	enemy_bar.set_hp(int(res["hp_after"]))
	var at := enemy_bar.get_global_rect().get_center() - get_global_rect().position
	toasts.float_text("-%d" % dmg, at + Vector2(0, -10), UIKit.GOLD, UIKit.FS_HUGE)
	if dmg > 0:
		AudioManager.play("complete" if bool(res["killed"]) else "line", 0.9, -2.0)
		if bool(res["killed"]):
			Haptics.success()
		else:
			Haptics.medium()
		Burst.spawn(self, at, UIKit.GOLD, 18 + mini(dmg, 40), 360.0)
	if int(res.get("hearts_lost", 0)) > 0:
		AudioManager.play("heart", 1.0, -2.0)
		Haptics.error()
	elif int(res["wrong"]) > 0:
		AudioManager.play("mistake", 1.0, -4.0)
	_refresh()
	_show_result(res, true)


func _show_result(res: Dictionary, animate: bool) -> void:
	if result_box == null:
		return
	toolbar_box.visible = false
	result_box.visible = true
	UIKit.clear(result_box)
	var p := UIKit.panel(UIKit.PANEL_HI, 18, 14, UIKit.GOLD_DIM)
	var v := UIKit.vbox(6)
	p.add_child(v)
	var line1 := "%d correct   ·   %d wrong   ·   %d missed" % [int(res["correct"]), int(res["wrong"]), int(res["total"]) - int(res["correct"])]
	v.add_child(UIKit.label(line1, UIKit.FS_SMALL + 2, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER, true))
	var per_cell := float(res.get("per_cell", 1.0))
	var cells_txt := str(int(res["correct"])) if is_equal_approx(per_cell, 1.0) else "%dx%s" % [int(res["correct"]), str(snappedf(per_cell, 0.1))]
	var base_txt := "%s - %d" % [cells_txt, int(res["wrong"]) - int(res.get("forgiven", 0))]
	var extra_total := 0.0
	var extras: Array = res.get("extras", [])
	for e in extras:
		extra_total += float(e["amount"])
	if extra_total > 0.0:
		base_txt += " + %d" % int(round(extra_total))
	var mult := float(res["speed"]) * float(res.get("bonus", 1.0))
	var line2 := "(%s) x%.2f  =  %d damage" % [base_txt, mult, int(res["damage"])]
	v.add_child(UIKit.label(line2, UIKit.FS_BODY, UIKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER, true))
	if not extras.is_empty() or int(res.get("free_cells", 0)) > 0 or float(res.get("bonus", 1.0)) > 1.0:
		var bits := []
		if int(res.get("free_cells", 0)) > 0:
			bits.append("%d free cell%s" % [int(res["free_cells"]), "" if int(res["free_cells"]) == 1 else "s"])
		for e in extras:
			bits.append("%s +%d" % [e["label"], int(round(float(e["amount"])))])
		if float(res.get("bonus", 1.0)) > 1.0:
			bits.append("damage x%.2f" % float(res["bonus"]))
		v.add_child(UIKit.label("  ·  ".join(bits), UIKit.FS_SMALL, UIKit.PURPLE.darkened(0.35), HORIZONTAL_ALIGNMENT_CENTER, true))
	v.add_child(UIKit.label("%s  (par %s)" % [UIKit.format_time(float(res["time"])), UIKit.format_time(float(res["par"]))],
		UIKit.FS_SMALL, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	var bits2 := []
	if res.has("ink"):
		bits2.append("+%s Ink" % TinkererMode.fmt(float(res["ink"])))
	if int(res.get("drained", 0)) > 0:
		bits2.append("Ledgers drained %s" % TinkererMode.fmt(float(res["drained"])))
	if res.has("kills"):
		bits2.append("%d mites slain (-%d HP)" % [int(res["kills"]), int(res.get("kill_damage", 0))])
	if int(res.get("bites", 0)) > 0:
		bits2.append("%d bites" % int(res["bites"]))
	if float(res.get("crit", 1.0)) > 1.0:
		bits2.append("Seal crit x%.1f" % float(res["crit"]))
	if int(res.get("gold", 0)) > 0:
		bits2.append("Gold leaf +%d coins" % int(res["gold"]))
	if int(res.get("burn", 0)) > 0:
		bits2.append("Flame +%d" % int(res["burn"]))
	if not bits2.is_empty():
		v.add_child(UIKit.label("  ·  ".join(bits2), UIKit.FS_SMALL + 2, UIKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER, true))
	var defense := []
	if str(res.get("intent", "")) == "brace" and not bool(res.get("perfect", false)):
		defense.append("Braced: half damage")
	if bool(res.get("warded", false)):
		defense.append("Warded: half damage")
	if int(res.get("armor", 0)) > 0:
		defense.append("Armor blocked %d" % int(res["armor"]))
	if not defense.is_empty():
		v.add_child(UIKit.label("  ·  ".join(defense), UIKit.FS_SMALL + 2, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, true))
	var note := ""
	var note_col := UIKit.TEXT
	var btn_text := "Next attack"
	var btn_var := "PrimaryButton"
	var lost := int(res.get("mistake_hearts", 0))
	var mistakes_txt := ""
	if int(res["wrong"]) > 0:
		var parts := []
		if int(res.get("forgiven", 0)) > 0:
			parts.append("%d forgiven" % int(res["forgiven"]))
		if int(res.get("shielded", 0)) > 0:
			parts.append("%d blocked by shield" % int(res["shielded"]))
		if int(res.get("mistake_weight", 1)) > 1:
			parts.append("Thorny: x2")
		if lost > 0:
			parts.append("-%d heart%s" % [lost, "" if lost == 1 else "s"])
		mistakes_txt = "Mistakes: " + ", ".join(parts)
	if bool(res.get("player_dead", false)):
		note = "You're out of hearts..."
		note_col = UIKit.RED
		btn_text = "Continue"
		btn_var = "DangerButton"
	elif bool(res["killed"]):
		note = "%s is defeated!" % str(session.enemy.get("name", "Enemy"))
		note_col = UIKit.GREEN
		btn_text = "Victory!"
		btn_var = "GoldButton"
	else:
		note = "%s has %d HP left" % [str(session.enemy.get("name", "Enemy")), int(res["hp_after"])]
		if int(res.get("regen", 0)) > 0:
			note += " (regenerated %d)" % int(res["regen"])
		if int(res.get("mend", 0)) > 0:
			note += " (mended %d)" % int(res["mend"])
		if bool(res.get("calmed", false)):
			note += "\nThe Teacup calms it: no lash-out this time."
		if int(res.get("lash", 0)) > 0:
			note += "\nIt lashes out!  -%d heart%s" % [int(res["lash"]), "" if int(res["lash"]) == 1 else "s"]
			note_col = UIKit.RED
		elif bool(res.get("lash_warded", false)):
			note += "\nIt lashes out, but Steady Nerves holds."
	if bool(res.get("perfect", false)):
		note = "PERFECT!  " + note
		note_col = UIKit.GOLD if not bool(res.get("player_dead", false)) else note_col
	if not mistakes_txt.is_empty():
		v.add_child(UIKit.label(mistakes_txt, UIKit.FS_SMALL + 2, UIKit.RED if lost > 0 else UIKit.BLUE, HORIZONTAL_ALIGNMENT_CENTER, true))
	v.add_child(UIKit.label(note, UIKit.FS_BODY, note_col, HORIZONTAL_ALIGNMENT_CENTER, true))
	# The hidden picture and its blessing.
	var gid := str(res.get("glyph", ""))
	if not gid.is_empty():
		var bd: Dictionary = DB.blessings.get(gid, {})
		var prow := UIKit.hbox(10)
		var got := not (res.get("blessing", {}) as Dictionary).is_empty()
		var pic := RelicIcon.for_icon(str(bd.get("icon", "star")), UIKit.GOLD if got else UIKit.TEXT_DIM, 48)
		pic.dim = not got
		prow.add_child(pic)
		var txt := ("The picture was a %s!  %s" % [bd.get("name", gid), bd.get("text", "")]) if got \
			else ("The picture was a %s. Solve one perfectly to claim its blessing: %s" % [bd.get("name", gid), str(bd.get("text", "")).to_lower()])
		var pl := UIKit.label(txt, UIKit.FS_SMALL + 2, UIKit.GREEN.darkened(0.1) if got else UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, true)
		pl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		UIKit.expand(pl)
		prow.add_child(pl)
		v.add_child(prow)
	result_box.add_child(p)
	var b := UIKit.button(btn_text + ("   (Enter)" if not Game.is_touch() else ""), _continue, btn_var, 96.0 if not wide else 80.0)
	b.focus_mode = Control.FOCUS_NONE
	result_box.add_child(b)
	if animate:
		result_box.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(result_box, "modulate:a", 1.0, 0.2)


func _continue() -> void:
	if session == null or _ending or not session.awaiting_next:
		return
	session.conclude_attack()
	if session.finished:
		return  # completed / failed handlers take over
	_lines_this_puzzle = 0
	_start_countdown()
	rebuild()


func _on_bonus_placed(indices: Array, color: String, label: String) -> void:
	if board == null or toasts == null or indices.is_empty() or _countdown >= 0.0:
		return
	var c := Color(color)
	var i: int = indices[0]
	var pos := board.cell_center_global(i) - get_global_rect().position
	toasts.float_text("+%s" % label if indices.size() == 1 else "+%d %s" % [indices.size(), label], pos, c.darkened(0.2), UIKit.FS_BODY)
	AudioManager.play("coin", 1.1, -4.0)
	Haptics.medium()


# --- Class modes -----------------------------------------------------------------

func _mode_panel() -> Control:
	var m := session.mode
	if m == null:
		mode_label = null
		mode_bar = null
		return null
	var p := UIKit.panel(UIKit.PANEL_HI, 16, 10)
	var row := UIKit.hbox(10)
	p.add_child(row)
	var cd: Dictionary = DB.class_def(session.run.class_id)
	var col := Color(str(cd.get("color", "#6f6553")))
	row.add_child(RelicIcon.for_icon(str(cd.get("icon", "grid")), col, 40))
	var mid := UIKit.vbox(4)
	UIKit.expand(mid)
	mode_label = UIKit.label("", UIKit.FS_SMALL, col.darkened(0.3), HORIZONTAL_ALIGNMENT_LEFT, true)
	mid.add_child(mode_label)
	mode_bar = null
	if m is SurvivorMode:
		mode_bar = EnemyBar.new()
		mode_bar.custom_minimum_size = Vector2(0, 22)
		var st: Dictionary = m.state()
		mode_bar.setup(int(st.get("xp", 0)), (m as SurvivorMode).xp_needed(), UIKit.GREEN)
		mid.add_child(mode_bar)
	row.add_child(mid)
	if m is TinkererMode:
		var wb := UIKit.button("Workshop", _open_workshop, "GoldButton", 64)
		wb.focus_mode = Control.FOCUS_NONE
		row.add_child(wb)
	_update_mode_panel()
	return p


func _update_mode_panel() -> void:
	if mode_label == null or session == null or session.mode == null:
		return
	var m := session.mode
	var txt := ""
	if m is SapperMode:
		var sm := m as SapperMode
		txt = "Dig to reveal ink counts.  Safe digs: %d  ·  Mines hit: %d" % [sm.dug, sm.booms]
	elif m is TinkererMode:
		var tm := m as TinkererMode
		txt = "Ink %s   (+%s/cell" % [TinkererMode.fmt(tm.ink()), TinkererMode.fmt(tm.ink_per_cell())]
		if tm.ink_per_sec() > 0.0:
			txt += ", +%s/s" % str(snappedf(tm.ink_per_sec(), 0.1))
		txt += ")"
		if tm.drain_per_sec() > 0.0:
			txt += "\nLedgers drain %s HP/s" % str(snappedf(tm.drain_per_sec(), 0.1))
		if tm.scribe_interval() > 0.0:
			txt += "   ·   Auto-Scribe every %ss" % str(snappedf(tm.scribe_interval(), 0.1))
	elif m is SurvivorMode:
		var sv := m as SurvivorMode
		var st: Dictionary = sv.state()
		txt = "Level %d   ·   %d mites on the page   ·   Kills %d   ·   Scrap %d" % [int(st.get("level", 1)), sv.mobs.size(), int(st.get("kills", 0)), int(st.get("scrap", 0))]
		if mode_bar != null:
			mode_bar.max_hp = sv.xp_needed()
			mode_bar.set_hp(int(st.get("xp", 0)))
	if mode_label.text != txt:
		mode_label.text = txt


func _on_mode_event(kind: String, _data: Dictionary) -> void:
	if kind == "level_up" and session.mode is SurvivorMode:
		AudioManager.play("reward")
		Haptics.success()
		_show_perk_choice.call_deferred()


func _show_perk_choice() -> void:
	var sv := session.mode as SurvivorMode
	if sv == null or sv.pending_levels <= 0 or session.finished:
		return
	var choices := sv.perk_choices()
	if choices.is_empty():
		sv.pending_levels = 0
		return
	var ov := Overlay.create("Level %d!  Choose a perk" % int(sv.state().get("level", 1)), false, 760, false)
	for d in choices:
		var pid := str(d["id"])
		var lvl := sv.perk(pid)
		var card := ChoiceCard.make("%s%s" % [d.get("name", pid), "  (Lv %d)" % (lvl + 1) if lvl > 0 else ""], str(d.get("desc", "")),
			UIKit.GREEN, RelicIcon.for_icon(str(d.get("icon", "star")), UIKit.GREEN, 56), "")
		card.pressed.connect(func() -> void:
			sv.take_perk(pid)
			ov.close()
			AudioManager.play("unlock")
			if sv.pending_levels > 0:
				_show_perk_choice.call_deferred())
		ov.body.add_child(card)
	Game.main.push_overlay(ov)


func _open_workshop() -> void:
	var tm := session.mode as TinkererMode
	if tm == null:
		return
	var ov := Overlay.create("Workshop", true, 820, false)
	var ink_l := UIKit.label("", UIKit.FS_LARGE, UIKit.PURPLE, HORIZONTAL_ALIGNMENT_CENTER)
	ov.body.add_child(ink_l)
	var list := UIKit.vbox(10)
	ov.body.add_child(list)
	var rebuild_list := func(self_ref: Callable) -> void:
		ink_l.text = "Ink: %s" % TinkererMode.fmt(tm.ink())
		UIKit.clear(list)
		for g in tm.generators():
			var gid := str(g["id"])
			var lvl := tm.level(gid)
			var c := tm.cost(gid)
			var col := Color(str(g.get("color", "#6f6553")))
			var card := ChoiceCard.make("%s   Lv %d" % [g.get("name", gid), lvl], str(g.get("desc", "")), UIKit.GOLD if tm.can_buy(gid) else UIKit.TEXT_DIM,
				RelicIcon.for_icon(str(g.get("icon", "gear")), col, 52, true), "Buy: %s Ink" % TinkererMode.fmt(c))
			card.disabled = not tm.can_buy(gid)
			card.pressed.connect(func() -> void:
				if tm.buy(gid):
					AudioManager.play("buy")
					Haptics.light()
					self_ref.call(self_ref)
					_refresh())
			list.add_child(card)
	rebuild_list.call(rebuild_list)
	ov.body.add_child(UIKit.button("Back to work", ov.close, "PrimaryButton"))
	Game.main.push_overlay(ov)
