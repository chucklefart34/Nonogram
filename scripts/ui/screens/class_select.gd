extends BaseScreen
## Choose a class (and Heat level) before a run.

var _selected := "apprentice"
var _heat := 0
var _cards := {}
var _start: Button
var _heat_label: Label
var _heat_desc: Label
var _difficulty := ""
var _diff_buttons := {}
var _diff_desc: Label
var _style_buttons := {}
var _style_desc: Label


func build() -> void:
	var mode := str(params.get("mode", "standard"))
	var v := page(1300.0 if wide else 900.0, 16)
	v.add_child(header("Choose Your Scribe" if mode != "endless" else "Endless: Choose Your Scribe", on_back))

	var grid := GridContainer.new()
	grid.columns = 2 if wide else 1
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 14)
	_cards.clear()
	for id in DB.class_order:
		var d: Dictionary = DB.class_def(id)
		var available: bool = Game.profile.class_available(id)
		var body := str(d.get("desc", ""))
		for perk in d.get("perks", []):
			body += "\n•  " + str(perk)
		var footer := ""
		if not available:
			var u: Dictionary = DB.unlock(str(d.get("unlock", "")))
			footer = "Locked: unlock in Collection (%d Lumens)" % int(u.get("cost", 0))
		else:
			var mast := Game.profile.class_mastery(id)
			var bits := [StyleUI.class_level_text(id)]
			if mast.x > 0:
				bits.append("Mastery %d/%d" % [mast.x, mast.y])
			if int(Game.profile.wins_by_class.get(id, 0)) > 0:
				bits.append("Wins: %d" % int(Game.profile.wins_by_class[id]))
			footer = "  ·  ".join(bits)
		var icon := RelicIcon.for_icon(str(d.get("icon", "brush")), Color(str(d.get("color", "#b8b2c8"))), 76)
		var card := ChoiceCard.make(str(d.get("name", id)), body, Color(str(d.get("color", "#b8b2c8"))), icon, footer)
		UIKit.expand(card)
		card.disabled = not available
		card.pressed.connect(_select.bind(str(id)))
		grid.add_child(card)
		_cards[id] = card
	v.add_child(UIKit.scroll(grid))
	v.add_child(_difficulty_panel())
	v.add_child(_style_panel())

	if Game.profile.heat_available() and mode != "daily":
		var hp := UIKit.panel(UIKit.PANEL, 20, 16)
		var hv := UIKit.vbox(6)
		var row := UIKit.hbox(12)
		var minus := UIKit.button("-", func() -> void: _set_heat(_heat - 1), "Button", 72)
		minus.custom_minimum_size.x = 84
		var plus := UIKit.button("+", func() -> void: _set_heat(_heat + 1), "Button", 72)
		plus.custom_minimum_size.x = 84
		_heat_label = UIKit.label("", UIKit.FS_LARGE, UIKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		UIKit.expand(_heat_label)
		_heat_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(minus)
		row.add_child(_heat_label)
		row.add_child(plus)
		hv.add_child(row)
		_heat_desc = UIKit.label("", UIKit.FS_SMALL, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, true)
		hv.add_child(_heat_desc)
		hp.add_child(hv)
		v.add_child(hp)
		_set_heat(_heat)

	_start = UIKit.button("Begin Run", _begin, "PrimaryButton", 100)
	v.add_child(_start)
	_select(_selected)


func _difficulty_panel() -> Control:
	if _difficulty.is_empty():
		_difficulty = str(Game.settings.get("difficulty", DB.combat.get("default_difficulty", "hard")))
	var p := UIKit.panel(UIKit.PANEL, 20, 14)
	var dv := UIKit.vbox(8)
	p.add_child(dv)
	dv.add_child(UIKit.label("Difficulty", UIKit.FS_BODY, UIKit.GOLD))
	var row := UIKit.hbox(10)
	_diff_buttons.clear()
	for id in DB.difficulty_order():
		var d: Dictionary = DB.difficulty(str(id))
		var size := int(d.get("size", 5))
		var b := UIKit.button("%s  %dx%d" % [d.get("name", id), size, size], _set_difficulty.bind(str(id)), "Button", 84)
		UIKit.expand(b)
		b.tooltip_text = str(d.get("desc", ""))
		row.add_child(b)
		_diff_buttons[str(id)] = b
	dv.add_child(row)
	_diff_desc = UIKit.label("", UIKit.FS_SMALL, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, true)
	dv.add_child(_diff_desc)
	_set_difficulty(_difficulty)
	return p


func _style_panel() -> Control:
	var p := UIKit.panel(UIKit.PANEL, 20, 12)
	var sv := UIKit.vbox(8)
	p.add_child(sv)
	var head := UIKit.hbox(8)
	var t := UIKit.label("Style", UIKit.FS_BODY, UIKit.GOLD)
	UIKit.expand(t)
	head.add_child(t)
	_style_desc = UIKit.label("", UIKit.FS_SMALL, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	head.add_child(_style_desc)
	sv.add_child(head)
	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = 104
	var row := UIKit.hbox(8)
	scroll.add_child(row)
	_style_buttons.clear()
	var ids: Array = ["random"]
	ids.append_array(DB.STYLE_ORDER)
	for id in ids:
		var sid := str(id)
		var locked := sid != "random" and not Game.profile.theme_available(sid)
		var b := UIKit.button("", _pick_style.bind(sid), "Button", 92)
		b.custom_minimum_size = Vector2(112, 92)
		b.tooltip_text = _style_name(sid) if not locked else _style_lock_text(sid)
		var sw := StyleSwatch.make(sid, locked)
		b.add_child(sw)
		sw.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
		row.add_child(b)
		_style_buttons[sid] = b
	sv.add_child(scroll)
	_refresh_styles()
	return p


func _style_name(id: String) -> String:
	if id == "random":
		return "Surprise me"
	return str(DB.BOARD_THEMES.get(id, {}).get("name", id))


func _style_lock_text(id: String) -> String:
	var src := Achievements.style_source(id)
	if not src.is_empty():
		return "%s: earn the \"%s\" achievement (%s)" % [_style_name(id), src.get("name", ""), src.get("desc", "")]
	for uid in DB.unlock_order:
		var u: Dictionary = DB.unlock(uid)
		if str(u.get("theme", "")) == id:
			return "%s: unlock in Collection (%d Lumens)" % [_style_name(id), int(u.get("cost", 0))]
	return "%s: locked" % _style_name(id)


func _pick_style(id: String) -> void:
	if id == "random":
		Game.settings["style_random"] = not bool(Game.settings.get("style_random", false))
	elif not Game.profile.theme_available(id):
		toast(_style_lock_text(id))
		return
	else:
		Game.settings["style_random"] = false
		Game.set_style(id)
	_refresh_styles()


func _refresh_styles() -> void:
	var rnd := bool(Game.settings.get("style_random", false))
	for k in _style_buttons:
		var b: Button = _style_buttons[k]
		var on: bool = (k == "random" and rnd) or (k == Game.current_style() and not rnd)
		b.theme_type_variation = &"GoldButton" if on else &"Button"
	if _style_desc != null:
		_style_desc.text = "A random unlocked style each run" if rnd else _style_name(Game.current_style())


func _set_difficulty(id: String) -> void:
	if DB.difficulty(id).is_empty():
		id = str(DB.combat.get("default_difficulty", "hard"))
	_difficulty = id
	Game.settings["difficulty"] = id
	for k in _diff_buttons:
		var b: Button = _diff_buttons[k]
		b.theme_type_variation = &"GoldButton" if k == id else &"Button"
	if _diff_desc != null:
		var d: Dictionary = DB.difficulty(id)
		var bonus := int(round((float(d.get("lumens_mult", 1.0)) - 1.0) * 100.0))
		_diff_desc.text = str(d.get("desc", "")) + ("  Lumens +%d%%." % bonus if bonus > 0 else "")


func _select(id: String) -> void:
	if not Game.profile.class_available(id):
		return
	_selected = id
	for k in _cards:
		var c: ChoiceCard = _cards[k]
		c.accent = Color(str(DB.class_def(str(k)).get("color", "#ffffff")))
		if k == id:
			c.accent = UIKit.GOLD
		c._refresh()
	if _start != null:
		_start.text = "Begin Run as %s" % str(DB.class_def(id).get("name", id))


func _set_heat(h: int) -> void:
	_heat = clampi(h, 0, Game.profile.max_heat)
	if _heat_label == null:
		return
	_heat_label.text = "Heat %d  (max %d)" % [_heat, Game.profile.max_heat]
	var lines := []
	for hl in DB.heat_levels:
		if int(hl.get("level", 0)) <= _heat:
			lines.append(str(hl.get("desc", "")))
	_heat_desc.text = "No extra challenge. Win a run to unlock Heat 1." if _heat == 0 and Game.profile.max_heat == 0 \
		else ("Standard difficulty." if _heat == 0 else " ".join(lines) + "  Lumens +%d%%." % (_heat * 25))


func _begin() -> void:
	Game.save_settings()
	Game.new_run(_selected, str(params.get("mode", "standard")), _heat, _difficulty)


func default_focus() -> Control:
	return _start


func on_back() -> void:
	Game.goto("menu")
