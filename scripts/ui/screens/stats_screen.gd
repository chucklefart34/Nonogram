extends BaseScreen
## Lifetime statistics and achievements: an overview with charts, every
## character's record, personal bests, recent run history and the full
## achievement list with progress.

var _tab := "overview"
const TABS := [["overview", "Overview"], ["characters", "Scribes"], ["records", "Records"],
	["history", "History"], ["achievements", "Achievements"]]


func build() -> void:
	if params.has("tab"):
		_tab = str(params["tab"])
		params.erase("tab")
	var v := page(1300.0 if wide else 900.0, 14)
	var head := header("Stats & Achievements" if wide else "Stats", on_back)
	var p: MetaProfile = Game.profile
	head.add_child(StatChip.make("star", "%d/%d" % [Achievements.count_done(p), Achievements.all().size()], UIKit.FS_BODY, "Achievements earned"))
	v.add_child(head)
	var tabs := HFlowContainer.new()
	tabs.add_theme_constant_override("h_separation", 8)
	tabs.add_theme_constant_override("v_separation", 8)
	for t in TABS:
		var b := UIKit.button(str(t[1]), _set_tab.bind(str(t[0])), "PrimaryButton" if _tab == t[0] else "Button", 68)
		b.custom_minimum_size.x = 150 if not wide else 200
		tabs.add_child(b)
	v.add_child(tabs)
	var content := UIKit.vbox(14)
	match _tab:
		"overview":
			_build_overview(content)
		"characters":
			_build_characters(content)
		"records":
			_build_records(content)
		"history":
			_build_history(content)
		"achievements":
			_build_achievements(content)
	v.add_child(UIKit.scroll(content))


func _set_tab(t: String) -> void:
	_tab = t
	rebuild(false)


# --- Helpers ---------------------------------------------------------------------

func _section(text: String) -> Label:
	return UIKit.label(text, UIKit.FS_LARGE, UIKit.GOLD)


func _tile(icon: String, value: String, caption: String, col: Color) -> Control:
	var p := UIKit.panel(UIKit.PANEL, 16, 12)
	var h := UIKit.hbox(10)
	p.add_child(h)
	h.add_child(RelicIcon.for_icon(icon, col, 48))
	var tv := UIKit.vbox(0)
	tv.add_child(UIKit.label(value, UIKit.FS_LARGE, UIKit.TEXT))
	tv.add_child(UIKit.label(caption, UIKit.FS_SMALL - 2, UIKit.TEXT_DIM))
	UIKit.expand(tv)
	h.add_child(tv)
	UIKit.expand(p)
	return p


func _grid(cols: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 12)
	return g


func _row(a: String, b: String, col: Color = UIKit.TEXT) -> HBoxContainer:
	var h := UIKit.hbox(8)
	var l := UIKit.label(a, UIKit.FS_BODY - 2, UIKit.TEXT_DIM)
	UIKit.expand(l)
	h.add_child(l)
	h.add_child(UIKit.label(b, UIKit.FS_BODY - 2, col))
	return h


func _num(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + s + out


func _pct(a: int, b: int) -> String:
	return "–" if b <= 0 else "%d%%" % int(round(100.0 * a / b))


func _diff_name(d: String) -> String:
	return str(DB.difficulty(d).get("name", d.capitalize()))


func _empty(text: String) -> Control:
	var p := UIKit.panel(UIKit.PANEL, 22, 20)
	p.add_child(UIKit.label(text, UIKit.FS_BODY, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, true))
	return p


func _ago(when: int) -> String:
	var d := int(Time.get_unix_time_from_system()) - when
	if d < 90:
		return "just now"
	if d < 3600:
		return "%d min ago" % int(d / 60.0)
	if d < 86400:
		return "%d h ago" % int(d / 3600.0)
	return "%d d ago" % int(d / 86400.0)


# --- Overview --------------------------------------------------------------------

func _build_overview(content: VBoxContainer) -> void:
	var p: MetaProfile = Game.profile
	var s := p.stats
	var runs := int(s.get("runs_started", 0))
	var wins := int(s.get("runs_won", 0))
	var finished := wins + int(s.get("runs_lost", 0))
	# Headline: win-rate ring + key tiles.
	var top := UIKit.hbox(14)
	var rp := UIKit.panel(UIKit.PANEL, 16, 12)
	var rv := UIKit.vbox(4)
	rp.add_child(rv)
	rv.add_child(MiniChart.ring(0.0 if finished <= 0 else float(wins) / float(finished), _pct(wins, finished), UIKit.GREEN, 150.0))
	rv.add_child(UIKit.label("win rate", UIKit.FS_SMALL - 2, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	top.add_child(rp)
	var tg := _grid(2)
	UIKit.expand(tg)
	tg.add_child(_tile("page", _num(runs), "runs started", UIKit.PURPLE))
	tg.add_child(_tile("crown", _num(wins), "runs won", UIKit.GOLD))
	tg.add_child(_tile("hourglass", UIKit.format_time(float(s.get("total_time", 0))), "time played", UIKit.BLUE))
	tg.add_child(_tile("campfire", "%d (best %d)" % [int(s.get("win_streak", 0)), int(s.get("best_win_streak", 0))], "win streak", UIKit.RED))
	top.add_child(tg)
	content.add_child(top)

	var g := _grid(4 if wide else 2)
	g.add_child(_tile("sword", _num(int(s.get("enemies_defeated", 0))), "enemies defeated", UIKit.RED))
	g.add_child(_tile("drop", _num(int(s.get("damage_dealt", 0))), "damage dealt", UIKit.PURPLE))
	g.add_child(_tile("bolt", _num(int(s.get("best_hit", 0))), "biggest hit", Color("#d9822b")))
	g.add_child(_tile("star", _num(int(s.get("perfect_attacks", 0))), "perfect attacks", UIKit.GOLD))
	g.add_child(_tile("grid", _num(int(s.get("cells_filled", 0))), "cells inked", UIKit.INK))
	var cf := int(s.get("cells_filled", 0))
	var acc := "–" if cf <= 0 else "%.1f%%" % (100.0 * maxf(0.0, 1.0 - float(s.get("mistakes", 0)) / float(cf)))
	g.add_child(_tile("target", acc, "accuracy", UIKit.GREEN))
	g.add_child(_tile("mask", _num(int(s.get("bosses_defeated", 0))), "bosses defeated", Color("#7a3d8f")))
	g.add_child(_tile("gem", _num(int(s.get("lumens_earned", 0))), "Lumens earned", UIKit.BLUE))
	content.add_child(g)

	# Wins by difficulty.
	content.add_child(_section("By difficulty"))
	var dp := UIKit.panel(UIKit.PANEL, 18, 14)
	var dv := UIKit.vbox(8)
	dp.add_child(dv)
	var dvals := []
	var dlabels := []
	var dcols := []
	var palette := [UIKit.GREEN, UIKit.GOLD, UIKit.RED]
	var i := 0
	for d in DB.difficulty_order():
		var ds: Dictionary = p.diff_stats.get(str(d), {})
		dvals.append(int(ds.get("wins", 0)))
		dlabels.append("%s %d/%d" % [_diff_name(str(d)), int(ds.get("wins", 0)), int(ds.get("runs", 0))])
		dcols.append(palette[i % palette.size()])
		i += 1
	dv.add_child(UIKit.label("Wins (won / played)", UIKit.FS_SMALL, UIKit.TEXT_DIM))
	dv.add_child(MiniChart.bars(dvals, dlabels, dcols, 180.0))
	content.add_child(dp)

	# Play styles across recent runs.
	var style_counts := {}
	for h in p.history:
		var st := str(h.get("style_set", ""))
		if not st.is_empty():
			style_counts[st] = int(style_counts.get(st, 0)) + 1
	if not style_counts.is_empty():
		content.add_child(_section("Your play styles"))
		var sp := UIKit.panel(UIKit.PANEL, 18, 14)
		var sv := UIKit.vbox(8)
		sp.add_child(sv)
		var svals := []
		var slabels := []
		var scols := []
		for t in DB.synergy_order():
			if style_counts.has(t):
				var sd := DB.synergy(str(t))
				svals.append(int(style_counts[t]))
				slabels.append(str(sd.get("name", t)))
				scols.append(Color(str(sd.get("color", "#6f6553"))))
		sv.add_child(UIKit.label("Leading style per run (last %d runs)" % p.history.size(), UIKit.FS_SMALL, UIKit.TEXT_DIM))
		sv.add_child(MiniChart.bars(svals, slabels, scols, 170.0))
		content.add_child(sp)

	# Recent scores.
	if p.history.size() >= 2:
		content.add_child(_section("Recent runs"))
		var lp := UIKit.panel(UIKit.PANEL, 18, 14)
		var lv := UIKit.vbox(6)
		lp.add_child(lv)
		var vals := []
		var cols := []
		var n := mini(20, p.history.size())
		for k in range(n - 1, -1, -1):
			var h: Dictionary = p.history[k]
			vals.append(int(h.get("score", 0)))
			cols.append(UIKit.GREEN if bool(h.get("won", false)) else UIKit.RED)
		lv.add_child(UIKit.label("Score, oldest to newest  (green = won, red = lost)", UIKit.FS_SMALL, UIKit.TEXT_DIM))
		lv.add_child(MiniChart.line(vals, cols, 140.0))
		content.add_child(lp)
	if runs == 0:
		content.add_child(_empty("Play a run and your story starts filling these pages."))


# --- Characters ------------------------------------------------------------------

func _build_characters(content: VBoxContainer) -> void:
	var p: MetaProfile = Game.profile
	# Runs per character chart.
	var vals := []
	var labels := []
	var cols := []
	for cid in DB.class_order:
		var cs: Dictionary = p.class_stats.get(str(cid), {})
		if int(cs.get("runs", 0)) > 0:
			vals.append(int(cs.get("runs", 0)))
			labels.append(str(DB.class_def(str(cid)).get("name", cid)).replace("The ", "").left(6))
			cols.append(Color(str(DB.class_def(str(cid)).get("color", "#6f6553"))))
	if not vals.is_empty():
		var cp := UIKit.panel(UIKit.PANEL, 18, 14)
		var cv := UIKit.vbox(6)
		cp.add_child(cv)
		cv.add_child(UIKit.label("Runs per scribe", UIKit.FS_SMALL, UIKit.TEXT_DIM))
		cv.add_child(MiniChart.bars(vals, labels, cols, 170.0))
		content.add_child(cp)
	var g := _grid(2 if wide else 1)
	for cid in DB.class_order:
		g.add_child(_class_card(str(cid)))
	content.add_child(g)


func _class_card(cid: String) -> Control:
	var p: MetaProfile = Game.profile
	var d: Dictionary = DB.class_def(cid)
	var col := Color(str(d.get("color", "#6f6553")))
	var avail := p.class_available(cid)
	var cs: Dictionary = p.class_stats.get(cid, {})
	var panel := UIKit.panel(UIKit.PANEL, 18, 14)
	UIKit.expand(panel)
	var v := UIKit.vbox(6)
	panel.add_child(v)
	var head := UIKit.hbox(10)
	var ic := RelicIcon.for_icon(str(d.get("icon", "brush")), col if avail else UIKit.TEXT_DIM, 56)
	ic.dim = not avail
	head.add_child(ic)
	var hv := UIKit.vbox(2)
	hv.add_child(UIKit.label(str(d.get("name", cid)), UIKit.FS_LARGE, col.darkened(0.15) if avail else UIKit.TEXT_DIM))
	var pr := p.class_progress(cid)
	hv.add_child(UIKit.label(StyleUI.class_level_text(cid) if avail else "Locked", UIKit.FS_SMALL, UIKit.TEXT_DIM))
	if avail:
		hv.add_child(MiniChart.meter(1.0 if pr.y <= 0 else float(pr.x) / float(pr.y), col, 12.0))
	UIKit.expand(hv)
	head.add_child(hv)
	v.add_child(head)
	if not avail:
		return panel
	var runs := int(cs.get("runs", 0))
	var wins := int(cs.get("wins", 0))
	if runs == 0:
		v.add_child(UIKit.label("Not played yet.", UIKit.FS_SMALL, UIKit.TEXT_DIM))
		return panel
	v.add_child(_row("Runs / wins", "%d / %d  (%s)" % [runs, wins, _pct(wins, runs)]))
	v.add_child(_row("Best score", _num(int(cs.get("best_score", 0)))))
	v.add_child(_row("Biggest hit", _num(int(cs.get("best_hit", 0)))))
	var att := int(cs.get("attacks", 0))
	v.add_child(_row("Avg damage / attack", "–" if att <= 0 else "%.1f" % (float(cs.get("damage", 0)) / att)))
	v.add_child(_row("Time played", UIKit.format_time(float(cs.get("time", 0)))))
	var m := p.class_mastery(cid)
	if m.y > 0:
		v.add_child(_row("Upgrade mastery", "%d / %d" % [m.x, m.y]))
	return panel


# --- Records ---------------------------------------------------------------------

func _build_records(content: VBoxContainer) -> void:
	var p: MetaProfile = Game.profile
	var s := p.stats
	content.add_child(_section("Personal bests"))
	var bp := UIKit.panel(UIKit.PANEL, 22, 18)
	var bv := UIKit.vbox(8)
	bp.add_child(bv)
	var fp := int(s.get("fastest_perfect_ms", 0))
	var best_set := int(s.get("best_set", 0))
	var rows := [
		["Best score", _num(int(s.get("best_score", 0)))],
		["Biggest single hit", _num(int(s.get("best_hit", 0)))],
		["Fastest perfect attack", "–" if fp <= 0 else "%.1f s" % (fp / 1000.0)],
		["Longest perfect streak", str(int(s.get("best_streak", 0)))],
		["Longest win streak", str(int(s.get("best_win_streak", 0)))],
		["Highest style-set tier", "–" if best_set <= 0 else "Tier %d" % best_set],
		["Highest Heat unlocked", str(p.max_heat)],
		["Endless best stage", str(int(s.get("endless_best_stage", 0)))],
	]
	for r in rows:
		bv.add_child(_row(str(r[0]), str(r[1]), UIKit.PURPLE))
	content.add_child(bp)

	content.add_child(_section("Fastest wins"))
	var fwp := UIKit.panel(UIKit.PANEL, 22, 18)
	var fwv := UIKit.vbox(8)
	fwp.add_child(fwv)
	for d in DB.difficulty_order():
		var ds: Dictionary = p.diff_stats.get(str(d), {})
		var fw := int(ds.get("fastest_win", 0))
		fwv.add_child(_row(_diff_name(str(d)), "–" if fw <= 0 else UIKit.format_time(float(fw)), UIKit.GREEN.darkened(0.2)))
	content.add_child(fwp)

	content.add_child(_section("Lifetime totals"))
	var tp := UIKit.panel(UIKit.PANEL, 22, 18)
	var tv := UIKit.vbox(8)
	tp.add_child(tv)
	var att := int(s.get("attacks", 0))
	var totals := [
		["Attacks made", _num(att)],
		["Average damage per attack", "–" if att <= 0 else "%.1f" % (float(s.get("damage_dealt", 0)) / att)],
		["Perfect attack rate", _pct(int(s.get("perfect_attacks", 0)), att)],
		["Puzzles solved", _num(int(s.get("puzzles_solved", 0)))],
		["Elites & challenges beaten", _num(int(s.get("elites_defeated", 0)))],
		["Mistakes", _num(int(s.get("mistakes", 0)))],
		["Hearts lost", _num(int(s.get("hearts_lost", 0)))],
		["Hints used", _num(int(s.get("hints_used", 0)))],
		["Blessings claimed", _num(int(s.get("blessings", 0)))],
		["Gold cells inked", _num(int(s.get("gold_cells", 0)))],
		["Streak bonuses triggered", _num(int(s.get("streak_triggers", 0)))],
		["Upgrades taken", _num(int(s.get("upgrades_taken", 0)))],
		["Coins earned", _num(int(s.get("coins_earned", 0)))],
		["Relics discovered", "%d / %d" % [p.discovered_relics.size(), DB.relic_order.size()]],
		["Feats completed", "%d / %d" % [p.feats_done.size(), DB.feats.size()]],
		["Unlocks bought", str(p.unlocked.size())],
		["Scrap banked", _num(p.scrap)],
		["Lumens (now / lifetime)", "%s / %s" % [_num(p.lumens), _num(p.lifetime_lumens)]],
	]
	for r in totals:
		tv.add_child(_row(str(r[0]), str(r[1])))
	content.add_child(tp)

	if not p.styles_played.is_empty():
		content.add_child(_section("Styles played"))
		var sp := UIKit.panel(UIKit.PANEL, 18, 14)
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 12)
		flow.add_theme_constant_override("v_separation", 12)
		for sid in DB.STYLE_ORDER:
			if not p.styles_played.has(sid):
				continue
			var sv := UIKit.vbox(4)
			var sw := StyleSwatch.make(str(sid))
			sw.custom_minimum_size = Vector2(110, 70)
			sv.add_child(sw)
			sv.add_child(UIKit.label("%s ×%d" % [DB.BOARD_THEMES[sid]["name"], int(p.styles_played[sid])], UIKit.FS_SMALL - 4, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER))
			flow.add_child(sv)
		sp.add_child(flow)
		content.add_child(sp)


# --- History ---------------------------------------------------------------------

func _build_history(content: VBoxContainer) -> void:
	var p: MetaProfile = Game.profile
	if p.history.is_empty():
		content.add_child(_empty("No finished runs yet. Your last %d runs will be logged here." % MetaProfile.HISTORY_MAX))
		return
	var tp := UIKit.panel(UIKit.PANEL, 18, 14)
	var tv := UIKit.vbox(6)
	tp.add_child(tv)
	var mins := []
	var cols := []
	for k in range(mini(20, p.history.size()) - 1, -1, -1):
		var h: Dictionary = p.history[k]
		mins.append(snappedf(float(h.get("time", 0)) / 60.0, 0.1))
		cols.append(UIKit.GREEN if bool(h.get("won", false)) else UIKit.RED)
	tv.add_child(UIKit.label("Run length in minutes, oldest to newest", UIKit.FS_SMALL, UIKit.TEXT_DIM))
	tv.add_child(MiniChart.line(mins, cols, 120.0))
	content.add_child(tp)
	for h in p.history:
		content.add_child(_history_row(h))


func _history_row(h: Dictionary) -> Control:
	var won := bool(h.get("won", false))
	var cid := str(h.get("class_id", ""))
	var cd: Dictionary = DB.class_def(cid)
	var panel := UIKit.panel(UIKit.PANEL, 16, 12, UIKit.GREEN if won else UIKit.PANEL_LINE)
	var row := UIKit.hbox(12)
	panel.add_child(row)
	row.add_child(RelicIcon.for_icon(str(cd.get("icon", "brush")), Color(str(cd.get("color", "#6f6553"))), 52))
	var v := UIKit.vbox(2)
	UIKit.expand(v)
	var title := "%s  ·  %s  ·  %s" % ["Victory" if won else "Fell at stage %d/%d" % [int(h.get("stage", 0)) + 1, int(h.get("stages", 0))],
		str(cd.get("name", cid)).replace("The ", ""), _diff_name(str(h.get("difficulty", "")))]
	v.add_child(UIKit.label(title, UIKit.FS_BODY - 2, UIKit.GREEN.darkened(0.25) if won else UIKit.TEXT))
	var bits := ["score %s" % _num(int(h.get("score", 0))), UIKit.format_time(float(h.get("time", 0))),
		"%d attacks" % int(h.get("attacks", 0)), "best hit %d" % int(h.get("best_hit", 0)),
		"%d perfect" % int(h.get("perfect", 0)), "%d hearts lost" % int(h.get("hearts_lost", 0))]
	var st := str(h.get("style_set", ""))
	if not st.is_empty():
		bits.append("%s style" % DB.synergy(st).get("name", st))
	v.add_child(UIKit.label("  ·  ".join(bits), UIKit.FS_SMALL - 2, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, true))
	row.add_child(v)
	var rv := UIKit.vbox(2)
	rv.add_child(UIKit.label("+%d" % int(h.get("lumens", 0)), UIKit.FS_SMALL, UIKit.BLUE, HORIZONTAL_ALIGNMENT_RIGHT))
	rv.add_child(UIKit.label(_ago(int(h.get("when", 0))), UIKit.FS_SMALL - 4, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT))
	row.add_child(rv)
	return panel


# --- Achievements ----------------------------------------------------------------

func _build_achievements(content: VBoxContainer) -> void:
	var p: MetaProfile = Game.profile
	var all := Achievements.all()
	var done := Achievements.count_done(p)
	var earned_l := 0
	var total_l := 0
	for a in all:
		total_l += int(a.get("lumens", 0))
		if p.achievements.has(str(a.get("id", ""))):
			earned_l += int(a.get("lumens", 0))
	var top := UIKit.panel(UIKit.PANEL, 18, 14)
	var th := UIKit.hbox(16)
	top.add_child(th)
	th.add_child(MiniChart.ring(float(done) / float(maxi(1, all.size())), "%d" % done, UIKit.GOLD, 130.0))
	var tv := UIKit.vbox(4)
	UIKit.expand(tv)
	tv.add_child(UIKit.label("%d of %d achievements" % [done, all.size()], UIKit.FS_LARGE, UIKit.TEXT))
	tv.add_child(UIKit.label("%s / %s Lumens earned from achievements" % [_num(earned_l), _num(total_l)], UIKit.FS_SMALL, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, true))
	tv.add_child(UIKit.label("Some unlock new styles for the board and scenery.", UIKit.FS_SMALL, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, true))
	th.add_child(tv)
	content.add_child(top)
	var cats := []
	for a in all:
		var c := str(a.get("category", "Other"))
		if not cats.has(c):
			cats.append(c)
	for c in cats:
		var n := 0
		var nd := 0
		for a in all:
			if str(a.get("category", "")) == c:
				n += 1
				if p.achievements.has(str(a.get("id", ""))):
					nd += 1
		content.add_child(_section("%s  %d/%d" % [c, nd, n]))
		var g := _grid(2 if wide else 1)
		for a in all:
			if str(a.get("category", "")) == c:
				g.add_child(_achievement_card(a))
		content.add_child(g)


func _achievement_card(a: Dictionary) -> Control:
	var p: MetaProfile = Game.profile
	var id := str(a.get("id", ""))
	var got := p.achievements.has(id)
	var tier := str(a.get("tier", "bronze"))
	var col := Achievements.tier_color(tier)
	var panel := UIKit.panel(UIKit.PANEL_HI if got else UIKit.PANEL, 16, 12, col if got else UIKit.PANEL_LINE)
	UIKit.expand(panel)
	var row := UIKit.hbox(12)
	panel.add_child(row)
	var ic := RelicIcon.for_icon(str(a.get("icon", "star")), col if got else UIKit.TEXT_DIM, 56)
	ic.dim = not got
	row.add_child(ic)
	var v := UIKit.vbox(3)
	UIKit.expand(v)
	var name_row := UIKit.hbox(6)
	var nl := UIKit.label(str(a.get("name", id)), UIKit.FS_BODY, col.darkened(0.2) if got else UIKit.TEXT)
	UIKit.expand(nl)
	name_row.add_child(nl)
	name_row.add_child(UIKit.label(tier.capitalize(), UIKit.FS_SMALL - 4, col, HORIZONTAL_ALIGNMENT_RIGHT))
	v.add_child(name_row)
	v.add_child(UIKit.label(str(a.get("desc", "")), UIKit.FS_SMALL - 2, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, true))
	var reward := "+%d Lumens" % int(a.get("lumens", 0))
	if a.has("style"):
		reward += "  ·  Style: %s" % str(DB.BOARD_THEMES.get(str(a["style"]), {}).get("name", a["style"]))
	if got:
		var when := int(p.achievements[id])
		var dt := Time.get_date_dict_from_unix_time(when) if when > 0 else {}
		reward += "  ·  earned %s" % ("" if dt.is_empty() else "%d-%02d-%02d" % [int(dt["year"]), int(dt["month"]), int(dt["day"])])
		v.add_child(UIKit.label(reward, UIKit.FS_SMALL - 4, UIKit.GREEN.darkened(0.2), HORIZONTAL_ALIGNMENT_LEFT, true))
	else:
		var pr := Achievements.progress(p, a)
		if pr.y > 1:
			var mh := UIKit.hbox(8)
			var m := MiniChart.meter(float(pr.x) / float(pr.y), col, 12.0)
			m.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			UIKit.expand(m)
			mh.add_child(m)
			mh.add_child(UIKit.label("%s/%s" % [_num(pr.x), _num(pr.y)], UIKit.FS_SMALL - 4, UIKit.TEXT_DIM))
			v.add_child(mh)
		v.add_child(UIKit.label(reward, UIKit.FS_SMALL - 4, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, true))
	row.add_child(v)
	return panel


func on_back() -> void:
	Game.goto("menu")
