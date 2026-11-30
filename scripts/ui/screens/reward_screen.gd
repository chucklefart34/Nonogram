extends BaseScreen
## Post-puzzle payout tally and the reward choice (upgrade or relic).

var hud: HudBar
var _cards: Array = []
var _continue: Button
var _skip: Button
var _anim_rows: Array = []


func build() -> void:
	var run: RunState = Game.run
	if run == null:
		Game.goto("menu")
		return
	var pend: Dictionary = run.pending
	var summary: Dictionary = pend.get("summary", {})
	var v := page(1100.0 if wide else 860.0, 14)
	hud = HudBar.make()
	hud.refresh(run)
	v.add_child(hud)

	var heading := str(pend.get("title", ""))
	if heading.is_empty():
		match str(summary.get("type", "")):
			"boss":
				heading = "Boss Defeated!"
			_:
				heading = "Perfect Solve!" if bool(summary.get("perfect", false)) else "Puzzle Solved!"
	v.add_child(UIKit.title(heading, UIKit.FS_HUGE - 18))

	var content := UIKit.vbox(14)
	if not summary.is_empty():
		content.add_child(_summary_panel(summary))
	var kind := str(pend.get("offer_kind", ""))
	var offers: Array = pend.get("offers", [])
	var taken := bool(pend.get("taken", false))
	_cards.clear()
	if not kind.is_empty() and not offers.is_empty():
		content.add_child(UIKit.label("Choose a relic" if kind == "relic" else "Choose an upgrade", UIKit.FS_LARGE, UIKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
		var grid := GridContainer.new()
		grid.columns = mini(3, offers.size()) if wide else 1
		grid.add_theme_constant_override("h_separation", 14)
		grid.add_theme_constant_override("v_separation", 12)
		for i in offers.size():
			var id := str(offers[i])
			var card := _offer_card(kind, id)
			UIKit.expand(card)
			card.disabled = taken
			card.pressed.connect(func() -> void: _take(i))
			grid.add_child(card)
			_cards.append(card)
		content.add_child(grid)
		_skip = UIKit.button("Skip  (+5 coins)", func() -> void: _take(-1), "GhostButton", 72)
		_skip.disabled = taken
		content.add_child(_skip)
	v.add_child(UIKit.scroll(content))
	_continue = UIKit.button("Continue", _on_continue, "PrimaryButton", 96)
	_continue.disabled = not taken and not offers.is_empty()
	v.add_child(_continue)
	if not taken:
		_animate_rows()


func _summary_panel(s: Dictionary) -> Control:
	var p := UIKit.panel(UIKit.PANEL, 22, 18)
	var v := UIKit.vbox(6)
	p.add_child(v)
	_anim_rows.clear()
	for l in s.get("lines", []):
		var row := _row(str(l.get("label", "")), "+%d" % int(l.get("coins", 0)), UIKit.TEXT, UIKit.GOLD)
		v.add_child(row)
		_anim_rows.append(row)
	var mult := float(s.get("mult", 1.0))
	if absf(mult - 1.0) > 0.01:
		var gamble := float(s.get("gamble", 1.0))
		var lbl := "Coin multiplier" + ("  (gamble x%.2f)" % gamble if absf(gamble - 1.0) > 0.01 else "")
		var row := _row(lbl, "x%.2f" % mult, UIKit.TEXT_DIM, UIKit.BLUE.lightened(0.3))
		v.add_child(row)
		_anim_rows.append(row)
	var sep := HSeparator.new()
	sep.add_theme_constant_override("separation", 10)
	v.add_child(sep)
	var total := UIKit.hbox(10)
	var ic := GameIcon.make("coin", 40)
	total.add_child(ic)
	var tl := UIKit.label("+%d coins" % int(s.get("coins", 0)), UIKit.FS_TITLE - 6, UIKit.GOLD)
	UIKit.expand(tl)
	total.add_child(tl)
	var sc := UIKit.label("+%d score" % int(s.get("score", 0)), UIKit.FS_LARGE, UIKit.TEXT)
	total.add_child(sc)
	v.add_child(total)
	_anim_rows.append(total)
	var extra := []
	if int(s.get("streak", 0)) >= 2:
		extra.append("Perfect streak %d  (score x%.1f)" % [int(s["streak"]), float(s.get("score_mult", 1.0))])
	extra.append("Time %s  ·  par %s  ·  mistakes %d" % [UIKit.format_time(float(s.get("time", 0))), UIKit.format_time(float(s.get("par", 0))), int(s.get("mistakes", 0))])
	if bool(s.get("boss_heal", false)):
		extra.append("Boss loot: +2 hearts restored")
	for n in s.get("notes", []):
		extra.append(str(n))
	var el := UIKit.label("\n".join(extra), UIKit.FS_SMALL, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, true)
	v.add_child(el)
	_anim_rows.append(el)
	return p


func _row(left: String, right: String, lc: Color, rc: Color) -> HBoxContainer:
	var h := UIKit.hbox(10)
	var l := UIKit.label(left, UIKit.FS_BODY, lc)
	UIKit.expand(l)
	h.add_child(l)
	h.add_child(UIKit.label(right, UIKit.FS_BODY, rc))
	return h


func _animate_rows() -> void:
	var delay := 0.15
	for i in _anim_rows.size():
		var c: Control = _anim_rows[i]
		c.modulate.a = 0.0
		var tw := c.create_tween()
		tw.tween_interval(delay)
		tw.tween_property(c, "modulate:a", 1.0, 0.15)
		var last := i == _anim_rows.size() - 2
		tw.tween_callback(_row_shown.bind(i, last))
		delay += 0.12


func _row_shown(i: int, last: bool) -> void:
	AudioManager.play("reward" if last else "coin", 1.0 + 0.04 * i, -4.0)
	if last:
		Burst.spawn(self, Vector2(size.x / 2.0, size.y * 0.35), UIKit.GOLD, 30, 420.0)


func _offer_card(kind: String, id: String) -> ChoiceCard:
	if kind == "relic":
		var d: Dictionary = DB.relic(id)
		var rar := str(d.get("rarity", "common"))
		return ChoiceCard.make(str(d.get("name", id)), str(d.get("desc", "")), DB.rarity_color(rar), RelicIcon.for_relic(id, 76), rar.capitalize())
	var u: Dictionary = DB.upgrade(id)
	var urar := str(u.get("rarity", "common"))
	var run: RunState = Game.run
	var owned := run.upgrade_count(id)
	var foot := urar.capitalize() + ("  ·  owned x%d" % owned if owned > 0 else "")
	return ChoiceCard.make(str(u.get("name", id)), str(u.get("desc", "")), DB.rarity_color(urar).lerp(UIKit.PURPLE, 0.4), RelicIcon.for_upgrade(id, 76), foot)


func _take(i: int) -> void:
	if bool(Game.run.pending.get("taken", false)):
		return
	Game.take_offer(i)
	AudioManager.play("unlock" if i >= 0 else "coin")
	Haptics.success()
	for k in _cards.size():
		var c: ChoiceCard = _cards[k]
		c.disabled = true
		if k == i:
			c.modulate = Color.WHITE
			c.accent = UIKit.GOLD
			c._refresh()
			c.modulate = Color(1.15, 1.1, 0.9)
	if _skip != null:
		_skip.disabled = true
	_continue.disabled = false
	hud.refresh(Game.run)
	if not Game.is_touch():
		_continue.grab_focus()


func _on_continue() -> void:
	Game.advance()


func default_focus() -> Control:
	if _cards.size() > 0 and not (_cards[0] as ChoiceCard).disabled:
		return _cards[0]
	return _continue


func on_back() -> void:
	Dialogs.pause()
