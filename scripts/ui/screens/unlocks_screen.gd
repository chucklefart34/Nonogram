extends BaseScreen
## Meta progression: spend Lumens on unlocks, browse the relic collection,
## and view lifetime statistics.

var _tab := "unlocks"
var _lumens: StatChip


func build() -> void:
	var v := page(1300.0 if wide else 900.0, 14)
	var head := header("Collection", on_back)
	_lumens = StatChip.make("lumen", "%d Lumens" % Game.profile.lumens, UIKit.FS_BODY)
	head.add_child(_lumens)
	v.add_child(head)
	var tabs := UIKit.hbox(10)
	for t in [["unlocks", "Unlocks"], ["relics", "Relics"], ["stats", "Statistics"]]:
		var b := UIKit.button(str(t[1]), _set_tab.bind(str(t[0])), "PrimaryButton" if _tab == t[0] else "Button", 76)
		UIKit.expand(b)
		tabs.add_child(b)
	v.add_child(tabs)
	var content := UIKit.vbox(12)
	match _tab:
		"unlocks":
			_build_unlocks(content)
		"relics":
			_build_relics(content)
		"stats":
			_build_stats(content)
	v.add_child(UIKit.scroll(content))


func _set_tab(t: String) -> void:
	_tab = t
	rebuild()


func _build_unlocks(content: VBoxContainer) -> void:
	var p: MetaProfile = Game.profile
	var categories := []
	for id in DB.unlock_order:
		var cat := str(DB.unlock(id).get("category", "Other"))
		if not categories.has(cat):
			categories.append(cat)
	for cat in categories:
		content.add_child(UIKit.label(str(cat), UIKit.FS_LARGE, UIKit.GOLD))
		var grid := GridContainer.new()
		grid.columns = 2 if wide else 1
		grid.add_theme_constant_override("h_separation", 14)
		grid.add_theme_constant_override("v_separation", 12)
		for id in DB.unlock_order:
			var u: Dictionary = DB.unlock(id)
			if str(u.get("category", "Other")) != cat:
				continue
			var owned := p.is_unlocked(id)
			var req := str(u.get("requires", ""))
			var foot := ""
			var color := UIKit.PURPLE
			if owned:
				foot = "Unlocked"
				color = UIKit.GREEN
			elif not req.is_empty() and not p.is_unlocked(req):
				foot = "Requires %s" % str(DB.unlock(req).get("name", req))
				color = UIKit.TEXT_DIM
			else:
				foot = "%d Lumens" % int(u.get("cost", 0))
				color = UIKit.GOLD if p.can_buy(id) else UIKit.PURPLE
			var icon := GameIcon.make("star" if owned else ("lumen" if p.can_buy(id) else "lock"), 56)
			var card := ChoiceCard.make(str(u.get("name", id)), str(u.get("desc", "")), color, icon, foot)
			UIKit.expand(card)
			card.disabled = owned or not p.can_buy(id)
			if owned:
				card.modulate = Color(1, 1, 1, 0.85)
			card.pressed.connect(_buy.bind(str(id)))
			grid.add_child(card)
		content.add_child(grid)


func _buy(id: String) -> void:
	if Game.buy_unlock(id):
		AudioManager.play("unlock")
		Haptics.success()
		Burst.spawn(self, size / 2.0, UIKit.GOLD, 36, 480.0)
		toast("Unlocked %s!" % str(DB.unlock(id).get("name", id)), "gold")
		rebuild()
	else:
		AudioManager.play("error")


func _build_relics(content: VBoxContainer) -> void:
	var p: MetaProfile = Game.profile
	content.add_child(UIKit.label("Discovered %d / %d relics. Relics are discovered by picking them up during runs." % [p.discovered_relics.size(), DB.relic_order.size()],
		UIKit.FS_SMALL, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, true))
	var grid := GridContainer.new()
	grid.columns = 2 if wide else 1
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 14)
	for id in DB.relic_order:
		var d: Dictionary = DB.relic(id)
		var known := p.discovered_relics.has(id)
		var available := p.relic_available(id)
		var icon := RelicIcon.for_relic(id, 60)
		var name_text := str(d.get("name", id)) if known else "???"
		var desc := str(d.get("desc", "")) if known else "Not yet discovered."
		if not available:
			icon.dim = true
			desc += "  (Locked: %s)" % str(DB.unlock(str(d.get("unlock", ""))).get("name", ""))
		if not known:
			icon.glyph = "?"
			icon.tooltip_text = ""
		var row := Dialogs.item_row(icon, name_text, desc, DB.rarity_color(str(d.get("rarity", "common"))) if known else UIKit.TEXT_DIM)
		UIKit.expand(row)
		grid.add_child(row)
	content.add_child(grid)


func _build_stats(content: VBoxContainer) -> void:
	var p: MetaProfile = Game.profile
	var s := p.stats
	var rows := [
		["Runs started", s.get("runs_started", 0)], ["Runs won", s.get("runs_won", 0)],
		["Puzzles solved", s.get("puzzles_solved", 0)], ["Perfect puzzles", s.get("perfect_puzzles", 0)],
		["Bosses defeated", s.get("bosses_defeated", 0)], ["Best score", s.get("best_score", 0)],
		["Best perfect streak", s.get("best_streak", 0)], ["Cells filled", s.get("cells_filled", 0)],
		["Mistakes", s.get("mistakes", 0)], ["Time played", UIKit.format_time(float(s.get("total_time", 0)))],
		["Lumens earned", s.get("lumens_earned", 0)], ["Highest Heat unlocked", p.max_heat],
		["Endless best stage", s.get("endless_best_stage", 0)],
	]
	var panel := UIKit.panel(UIKit.PANEL, 22, 20)
	var v := UIKit.vbox(8)
	panel.add_child(v)
	for r in rows:
		var h := UIKit.hbox(8)
		var l := UIKit.label(str(r[0]), UIKit.FS_BODY, UIKit.TEXT_DIM)
		UIKit.expand(l)
		h.add_child(l)
		h.add_child(UIKit.label(str(r[1]), UIKit.FS_BODY, UIKit.TEXT))
		v.add_child(h)
	content.add_child(panel)
	if not p.wins_by_class.is_empty():
		content.add_child(UIKit.label("Wins by class", UIKit.FS_LARGE, UIKit.GOLD))
		for cid in p.wins_by_class:
			content.add_child(UIKit.label("%s: %d" % [DB.class_def(str(cid)).get("name", cid), int(p.wins_by_class[cid])], UIKit.FS_BODY))


func on_back() -> void:
	Game.goto("menu")
