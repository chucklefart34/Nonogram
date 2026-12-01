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
	for t in [["unlocks", "Unlocks"], ["classes", "Classes"], ["feats", "Feats"], ["relics", "Relics"], ["stats", "Stats"]]:
		var b := UIKit.button(str(t[1]), _set_tab.bind(str(t[0])), "PrimaryButton" if _tab == t[0] else "Button", 76)
		UIKit.expand(b)
		tabs.add_child(b)
	v.add_child(tabs)
	var content := UIKit.vbox(12)
	match _tab:
		"unlocks":
			_build_unlocks(content)
		"classes":
			_build_classes(content)
		"feats":
			_build_feats(content)
		"relics":
			_build_relics(content)
		"stats":
			_build_stats(content)
	v.add_child(UIKit.scroll(content))


func _set_tab(t: String) -> void:
	if t == "stats":
		Game.goto("stats")
		return
	_tab = t
	rebuild(false)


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
			var ic_col := UIKit.GREEN if owned else (UIKit.GOLD if p.can_buy(id) else UIKit.TEXT_DIM)
			var icon := RelicIcon.for_icon(str(u.get("icon", "star")), ic_col, 60)
			icon.dim = not owned and not p.can_buy(id)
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


func _build_classes(content: VBoxContainer) -> void:
	var p: MetaProfile = Game.profile
	content.add_child(UIKit.label("Permanent upgrades for each class. Every level costs more than the last.",
		UIKit.FS_SMALL, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, true))
	for cid in DB.class_order:
		var cd: Dictionary = DB.class_def(str(cid))
		var col := Color(str(cd.get("color", "#6f6553")))
		var available := p.class_available(str(cid))
		var m := p.class_mastery(str(cid))
		var head := UIKit.hbox(12)
		head.add_child(RelicIcon.for_icon(str(cd.get("icon", "brush")), col, 56))
		var name_l := UIKit.label(str(cd.get("name", cid)), UIKit.FS_LARGE, col.darkened(0.2))
		name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		UIKit.expand(name_l)
		head.add_child(name_l)
		var mtxt := "Mastery %d / %d" % [m.x, m.y] if available else "Locked"
		if str(cid) == "survivor":
			mtxt += "  ·  %d Scrap" % p.scrap
		var ml := UIKit.label(mtxt, UIKit.FS_SMALL, UIKit.GOLD if available else UIKit.TEXT_DIM)
		ml.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		head.add_child(ml)
		content.add_child(head)
		var grid := GridContainer.new()
		grid.columns = 2 if wide else 1
		grid.add_theme_constant_override("h_separation", 14)
		grid.add_theme_constant_override("v_separation", 12)
		for t in DB.tracks_for(str(cid)):
			var tid := str(t.get("id", ""))
			var lvl := p.track_level(tid)
			var mx := int(t.get("max", 1))
			var cost := p.track_cost(tid)
			var foot := ""
			var fcol := col
			if not available:
				foot = "Unlock the class first"
				fcol = UIKit.TEXT_DIM
			elif cost < 0:
				foot = "Maxed"
				fcol = UIKit.GREEN
			else:
				var cur := p.track_currency(tid)
				foot = "Level %d  ·  %d %s" % [lvl + 1, cost, "Scrap" if cur == "scrap" else "Lumens"]
				fcol = UIKit.GOLD if p.can_buy_track(tid) else UIKit.PURPLE
			var pips := ""
			for k in mx:
				pips += "●" if k < lvl else "○"
			var icon := RelicIcon.for_icon(str(t.get("icon", "star")), col, 56, true)
			icon.dim = lvl == 0
			var card := ChoiceCard.make("%s   %s" % [t.get("name", tid), pips], str(t.get("desc", "")), fcol, icon, foot)
			UIKit.expand(card)
			card.disabled = not available or cost < 0 or not p.can_buy_track(tid)
			card.pressed.connect(_buy_track.bind(tid))
			grid.add_child(card)
		content.add_child(grid)


func _build_feats(content: VBoxContainer) -> void:
	var p: MetaProfile = Game.profile
	var done := 0
	for f in DB.feats:
		if p.feat_done(str(f["id"])):
			done += 1
	content.add_child(UIKit.label("Feats unlock Masterwork upgrades: the rarest, most powerful upgrades in the game.  %d / %d completed" % [done, DB.feats.size()],
		UIKit.FS_SMALL, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, true))
	var grid := GridContainer.new()
	grid.columns = 2 if wide else 1
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 12)
	for f in DB.feats:
		var fid := str(f["id"])
		var mw := ""
		for uid in DB.upgrade_order:
			if str(DB.upgrade(uid).get("feat", "")) == fid:
				mw = str(uid)
		var md: Dictionary = DB.upgrade(mw)
		var ok := p.feat_done(fid)
		var icon := RelicIcon.for_upgrade(mw, 56) if not mw.is_empty() else RelicIcon.for_icon("star", UIKit.GOLD, 56)
		icon.dim = not ok
		var foot := ("Unlocked: %s" % md.get("name", mw)) if ok else ("Reward: %s" % md.get("name", mw))
		var card := ChoiceCard.make(("✓ " if ok else "") + str(f.get("name", fid)), str(f.get("desc", "")) + ("\n" + str(md.get("desc", "")) if not md.is_empty() else ""),
			UIKit.GREEN if ok else DB.rarity_color("masterwork"), icon, foot)
		UIKit.expand(card)
		card.disabled = true
		grid.add_child(card)
	content.add_child(grid)


func _buy_track(id: String) -> void:
	if Game.buy_track(id):
		AudioManager.play("unlock")
		Haptics.success()
		Burst.spawn(self, size / 2.0, UIKit.GOLD, 30, 420.0)
		var t: Dictionary = DB.track(id)
		toast("%s  Level %d!" % [t.get("name", id), Game.profile.track_level(id)], "gold")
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
