extends BaseScreen
## End-of-run summary with Lumens payout.

var _first: Control


func build() -> void:
	var s: Dictionary = Game.last_summary
	var won := bool(s.get("won", false))
	Game.main.set_bg_tint(UIKit.GOLD if won else UIKit.RED)
	var v := page(1100.0 if wide else 860.0, 14)
	var heading := "VICTORY" if won else ("RUN ABANDONED" if bool(s.get("abandoned", false)) else "THE INK RUNS DRY")
	v.add_child(UIKit.title(heading, UIKit.FS_HUGE - (0 if won else 14), UIKit.GOLD if won else UIKit.RED.darkened(0.2)))
	var cls: Dictionary = DB.class_def(str(s.get("class_id", "apprentice")))
	var sub := "%s  ·  reached %s" % [cls.get("name", ""), s.get("stage_name", "")]
	if str(s.get("mode", "")) == "daily":
		sub = "Daily Challenge  ·  " + sub
	elif str(s.get("mode", "")) == "endless":
		sub = "Endless  ·  " + sub
	if int(s.get("heat", 0)) > 0:
		sub += "  ·  Heat %d" % int(s["heat"])
	v.add_child(UIKit.label(sub, UIKit.FS_BODY, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, true))

	var content := UIKit.vbox(14)
	var score_l := UIKit.title("%d" % int(s.get("score", 0)), UIKit.FS_HUGE, UIKit.INK)
	content.add_child(score_l)
	content.add_child(UIKit.label("final score" + ("  ·  new daily best!" if bool(s.get("new_daily_best", false)) else ""), UIKit.FS_SMALL, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER))

	var cols: BoxContainer = HBoxContainer.new() if wide else VBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	var st: Dictionary = s.get("stats", {})
	var sp := UIKit.panel(UIKit.PANEL, 22, 18)
	UIKit.expand(sp, true, false)
	var sv := UIKit.vbox(6)
	sp.add_child(sv)
	sv.add_child(UIKit.label("Run Stats", UIKit.FS_LARGE, UIKit.GOLD))
	for pair in [["Puzzles solved", int(st.get("puzzles_solved", 0))], ["Perfect puzzles", int(st.get("perfect_puzzles", 0))],
			["Bosses defeated", int(st.get("bosses_defeated", 0))], ["Best streak", int(st.get("best_streak", 0))],
			["Mistakes", int(st.get("mistakes", 0))], ["Hints used", int(st.get("hints_used", 0))],
			["Coins earned", int(st.get("coins_earned", 0))], ["Time", UIKit.format_time(float(st.get("time", 0.0)))]]:
		sv.add_child(_row(str(pair[0]), str(pair[1])))
	cols.add_child(sp)

	var lp := UIKit.panel(UIKit.PANEL, 22, 18)
	UIKit.expand(lp, true, false)
	var lv := UIKit.vbox(6)
	lp.add_child(lv)
	lv.add_child(UIKit.label("Lumens Earned", UIKit.FS_LARGE, UIKit.BLUE))
	for l in s.get("lumen_lines", []):
		lv.add_child(_row(str(l[0]), "+%d" % int(l[1])))
	var tot := UIKit.hbox(10)
	tot.add_child(GameIcon.make("lumen", 40))
	var tl := UIKit.label("+%d Lumens" % int(s.get("lumens", 0)), UIKit.FS_TITLE - 8, UIKit.BLUE)
	tot.add_child(tl)
	lv.add_child(tot)
	lv.add_child(UIKit.label("Total: %d Lumens" % Game.profile.lumens, UIKit.FS_SMALL, UIKit.TEXT_DIM))
	if int(s.get("scrap", 0)) > 0:
		var sc := UIKit.hbox(10)
		sc.add_child(RelicIcon.for_icon("gear", UIKit.GREEN, 40))
		var sl := UIKit.label("+%d Scrap  (total %d)" % [int(s["scrap"]), Game.profile.scrap], UIKit.FS_BODY, UIKit.GREEN.darkened(0.2))
		sl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		sc.add_child(sl)
		lv.add_child(sc)
	# Character XP and feats.
	var cid := str(s.get("class_id", ""))
	if not cid.is_empty():
		var cd: Dictionary = DB.class_def(cid)
		var xrow := UIKit.hbox(10)
		xrow.add_child(RelicIcon.for_icon(str(cd.get("icon", "brush")), Color(str(cd.get("color", "#6f6553"))), 40))
		var xt := "%s  +%d XP  ·  %s" % [cd.get("name", cid), int(s.get("class_xp", 0)), StyleUI.class_level_text(cid)]
		if int(s.get("levels_gained", 0)) > 0:
			xt += "\nLevel up! Now level %d." % int(s.get("class_level", 1))
			if int(s.get("class_level", 1)) >= int(DB.class_levels.get("signature_level", 3)) and int(s.get("class_level", 1)) - int(s.get("levels_gained", 0)) < int(DB.class_levels.get("signature_level", 3)):
				xt += " Signature upgrade unlocked!"
		var xl := UIKit.label(xt, UIKit.FS_SMALL + 2, UIKit.PURPLE, HORIZONTAL_ALIGNMENT_LEFT, true)
		xl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		UIKit.expand(xl)
		xrow.add_child(xl)
		lv.add_child(xrow)
	for aid in s.get("achievements", []):
		var ad := Achievements.get_def(str(aid))
		var arow := UIKit.hbox(10)
		arow.add_child(RelicIcon.for_icon(str(ad.get("icon", "star")), Achievements.tier_color(str(ad.get("tier", "bronze"))), 40))
		var at := "Achievement: %s  (+%d Lumens)" % [ad.get("name", aid), int(ad.get("lumens", 0))]
		if ad.has("style"):
			at += "\nNew style unlocked: %s" % str(DB.BOARD_THEMES.get(str(ad["style"]), {}).get("name", ad["style"]))
		var al := UIKit.label(at, UIKit.FS_SMALL + 2, Achievements.tier_color(str(ad.get("tier", "bronze"))).darkened(0.2), HORIZONTAL_ALIGNMENT_LEFT, true)
		al.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		UIKit.expand(al)
		arow.add_child(al)
		lv.add_child(arow)
	for fid in s.get("feats", []):
		var fd := DB.feat(str(fid))
		lv.add_child(UIKit.label("Feat: %s! A new Masterwork can now appear." % fd.get("name", fid), UIKit.FS_SMALL + 2, DB.rarity_color("masterwork").darkened(0.2), HORIZONTAL_ALIGNMENT_LEFT, true))
	cols.add_child(lp)
	content.add_child(cols)

	var relics: Array = s.get("relics", [])
	if not relics.is_empty():
		content.add_child(UIKit.label("Relics", UIKit.FS_BODY, UIKit.GOLD))
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 8)
		for rid in relics:
			flow.add_child(RelicIcon.for_relic(str(rid), 56))
		content.add_child(flow)
	if _affordable_unlocks() > 0:
		content.add_child(UIKit.label("You can afford %d new unlock%s!" % [_affordable_unlocks(), "" if _affordable_unlocks() == 1 else "s"], UIKit.FS_BODY, UIKit.GREEN, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UIKit.scroll(content))

	var row := UIKit.hbox(12)
	var again := UIKit.button("New Run", func() -> void: Game.goto("class_select", {"mode": str(s.get("mode", "standard")) if str(s.get("mode", "")) != "daily" else "standard"}), "PrimaryButton", 96)
	UIKit.expand(again)
	var unl := UIKit.button("Unlocks", func() -> void: Game.goto("unlocks"), "GoldButton", 96)
	UIKit.expand(unl)
	var menu := UIKit.button("Menu", func() -> void: Game.goto("menu"), "Button", 96)
	UIKit.expand(menu)
	row.add_child(again)
	row.add_child(unl)
	row.add_child(menu)
	v.add_child(row)
	_first = again
	AudioManager.play("complete" if won else "heart", 1.0 if won else 0.8)


func _affordable_unlocks() -> int:
	var n := 0
	for id in DB.unlock_order:
		if Game.profile.can_buy(str(id)):
			n += 1
	return n


func _row(a: String, b: String) -> HBoxContainer:
	var h := UIKit.hbox(8)
	var l := UIKit.label(a, UIKit.FS_BODY - 2, UIKit.TEXT_DIM)
	UIKit.expand(l)
	h.add_child(l)
	h.add_child(UIKit.label(b, UIKit.FS_BODY, UIKit.TEXT))
	return h


func default_focus() -> Control:
	return _first


func on_back() -> void:
	Game.goto("menu")
