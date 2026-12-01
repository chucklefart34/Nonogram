extends BaseScreen
## Stage map: shows progress through the stage and lets the player pick the
## next encounter (risk/reward routing).

const NODE_INFO := {
	"puzzle": {"title": "Puzzle", "letter": "P", "color": "#2f5d8a"},
	"elite": {"title": "Elite Puzzle", "letter": "E", "color": "#c2412d"},
	"boss": {"title": "Boss", "letter": "B", "color": "#a8701a"},
	"shop": {"title": "Shop", "letter": "$", "color": "#4c8a37"},
	"event": {"title": "Unknown Event", "letter": "?", "color": "#3f7fb8"},
	"rest": {"title": "Campfire", "letter": "R", "color": "#d9822b"},
	"challenge": {"title": "Challenge", "letter": "!", "color": "#7a3d8f"},
}

var hud: HudBar
var _first_card: Control


func build() -> void:
	var run: RunState = Game.run
	if run == null:
		Game.goto("menu")
		return
	Game.main.set_bg_tint(UIKit.PURPLE if run.stage % 2 == 0 else UIKit.BLUE)
	var root := UIKit.margin(24, 18, 24, 18)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	var top := UIKit.hbox(12)
	hud = HudBar.make()
	UIKit.expand(hud)
	top.add_child(hud)
	var menu_btn := UIKit.button("Menu", _pause, "GhostButton", 72)
	menu_btn.tooltip_text = "Pause (Esc)"
	top.add_child(menu_btn)
	hud.refresh(run)

	var center := UIKit.vbox(16)
	var stage_txt := "Stage %d of %d" % [run.stage + 1, run.stage_count()] if run.mode != "endless" else "Stage %d" % (run.stage + 1)
	if run.mode == "daily":
		stage_txt = "Daily  ·  " + stage_txt
	center.add_child(UIKit.label(stage_txt.to_upper(), UIKit.FS_SMALL, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	center.add_child(UIKit.title(run.stage_name(), UIKit.FS_TITLE))
	center.add_child(_track(run))
	center.add_child(UIKit.label("Choose your path", UIKit.FS_BODY, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER))

	var cards := UIKit.vbox(14)
	_first_card = null
	var opts: Array = run.map[run.step] if run.step < run.map.size() else []
	for i in opts.size():
		var card := _node_card(run, opts[i])
		card.pressed.connect(func() -> void: Game.choose_node(i))
		cards.add_child(card)
		if _first_card == null:
			_first_card = card
	center.add_child(cards)
	center.add_child(StyleUI.sets_panel(run))

	if wide:
		var v := UIKit.vbox(16)
		root.add_child(v)
		v.add_child(top)
		var h := UIKit.hbox(24)
		UIKit.expand(h, true, true)
		v.add_child(h)
		var left := _relic_panel(run, true)
		left.custom_minimum_size.x = 420
		h.add_child(left)
		var mid := UIKit.scroll(center)
		mid.size_flags_stretch_ratio = 1.6
		h.add_child(mid)
		var right := _run_panel(run)
		right.custom_minimum_size.x = 380
		h.add_child(right)
	else:
		var v := UIKit.vbox(14)
		root.add_child(v)
		v.add_child(top)
		center.add_child(_relic_panel(run, false))
		center.add_child(_upgrade_strip(run))
		v.add_child(UIKit.scroll(center))


func _track(run: RunState) -> Control:
	var t := MapTrack.new()
	t.run = run
	t.custom_minimum_size = Vector2(0, 92)
	return t


func _node_card(run: RunState, node: Dictionary) -> ChoiceCard:
	var type := str(node.get("type", "puzzle"))
	var info: Dictionary = NODE_INFO.get(type, NODE_INFO["puzzle"])
	var color := Color(str(info["color"]))
	var title_text := str(info["title"])
	var body := ""
	var footer := ""
	var w := int(node.get("w", 0))
	var h := int(node.get("h", 0))
	match type:
		"puzzle":
			title_text = "Puzzle  ·  %dx%d" % [w, h]
			footer = "Reward: coins + choose an upgrade"
		"elite":
			title_text = "Elite Puzzle  ·  %dx%d" % [w, h]
			footer = "Reward: bonus coins + choose a relic"
		"boss":
			var b: Dictionary = DB.boss(str(node.get("boss", "")))
			color = Color(str(b.get("color", "#e0b85a")))
			title_text = "%s  ·  %dx%d" % [b.get("name", "Boss"), w, h]
			body = str(b.get("desc", ""))
			footer = "Reward: big coins, 2 hearts, choose a relic" if not (run.is_final_stage() and run.mode != "endless") else "Defeat it to win the run"
		"shop":
			body = "Spend coins on relics, upgrades and supplies."
		"event":
			body = "Something stirs in the margins... risk or reward."
		"rest":
			body = "Rest to recover hearts, or practice for hints and coins."
	var mods: Array = node.get("mods", [])
	var mod_names := []
	for m in mods:
		mod_names.append(str(DB.modifier(str(m)).get("name", m)))
	if not mod_names.is_empty():
		body = (body + "\n" if not body.is_empty() else "") + "Modifiers: " + ", ".join(mod_names)
	if int(node.get("parts", 1)) > 1 and type != "boss":
		body += "  (%d puzzles)" % int(node["parts"])
	var ikey := str(DB.combat.get("node_icons", {}).get(type, "grid"))
	if type == "boss":
		ikey = str(DB.boss(str(node.get("boss", ""))).get("icon", "crown"))
	var icon := RelicIcon.for_icon(ikey, color, 72)
	var card := ChoiceCard.make(title_text, body, color, icon, footer)
	if not mods.is_empty():
		var tips := []
		for m in mods:
			var md: Dictionary = DB.modifier(str(m))
			tips.append("%s: %s" % [md.get("name", m), md.get("desc", "")])
		card.tooltip_text = "\n".join(tips)
	return card


func _relic_panel(run: RunState, detailed: bool) -> Control:
	var p := UIKit.panel(UIKit.PANEL, 20, 14)
	var v := UIKit.vbox(10)
	p.add_child(v)
	var head := UIKit.hbox(8)
	var hl := UIKit.label("Relics (%d)" % run.relics.size(), UIKit.FS_BODY, UIKit.GOLD)
	UIKit.expand(hl)
	head.add_child(hl)
	head.add_child(UIKit.button("View all", func() -> void: Dialogs.inventory(Game.run), "GhostButton", 60))
	v.add_child(head)
	if detailed:
		var list := UIKit.vbox(12)
		for rid in run.relics:
			var d: Dictionary = DB.relic(str(rid))
			list.add_child(Dialogs.item_row(RelicIcon.for_relic(str(rid), 52), str(d.get("name", rid)), str(d.get("desc", "")), DB.rarity_color(str(d.get("rarity", "common")))))
		if run.relics.is_empty():
			list.add_child(UIKit.label("None yet. Elites and bosses drop relics.", UIKit.FS_SMALL, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, true))
		var sc := UIKit.scroll(list)
		v.add_child(sc)
		UIKit.expand(p, false, true)
	else:
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 8)
		flow.add_theme_constant_override("v_separation", 8)
		for rid in run.relics:
			var ic := RelicIcon.for_relic(str(rid), 52)
			ic.pressed.connect(func() -> void: Dialogs.inventory(Game.run))
			flow.add_child(ic)
		for cid in run.consumables:
			flow.add_child(RelicIcon.for_consumable(str(cid), 52))
		if run.relics.is_empty() and run.consumables.is_empty():
			flow.add_child(UIKit.label("No relics yet.", UIKit.FS_SMALL, UIKit.TEXT_DIM))
		v.add_child(flow)
	return p


func _run_panel(run: RunState) -> Control:
	var p := UIKit.panel(UIKit.PANEL, 20, 18)
	UIKit.expand(p, false, true)
	var v := UIKit.vbox(10)
	p.add_child(v)
	var cls: Dictionary = DB.class_def(run.class_id)
	v.add_child(UIKit.label(str(cls.get("name", "")), UIKit.FS_LARGE, Color(str(cls.get("color", "#ffffff")))))
	if run.heat > 0:
		v.add_child(UIKit.label("Heat %d" % run.heat, UIKit.FS_BODY, UIKit.RED))
	var stats := [
		["Score", str(run.score)],
		["Perfect streak", str(run.streak)],
		["Score multiplier", "x%.1f" % run.score_multiplier()],
		["Free mistakes / puzzle", str(run.tolerance())],
		["Puzzles solved", str(int(run.stats.get("puzzles_solved", 0)))],
		["Perfect puzzles", str(int(run.stats.get("perfect_puzzles", 0)))],
		["Time", UIKit.format_time(float(run.stats.get("time", 0.0)))],
	]
	for s in stats:
		var row := UIKit.hbox(8)
		var l := UIKit.label(str(s[0]), UIKit.FS_SMALL + 2, UIKit.TEXT_DIM)
		UIKit.expand(l)
		row.add_child(l)
		row.add_child(UIKit.label(str(s[1]), UIKit.FS_BODY, UIKit.TEXT))
		v.add_child(row)
	v.add_child(UIKit.label("Upgrades (%d)" % _upgrade_count(run), UIKit.FS_BODY, UIKit.GOLD))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	for uid in run.upgrades:
		flow.add_child(RelicIcon.for_upgrade(str(uid), 48))
	for cid in run.consumables:
		flow.add_child(RelicIcon.for_consumable(str(cid), 48))
	# Scrolls on its own so a big build never pushes the page off-screen.
	v.add_child(UIKit.scroll(flow))
	return p


func _upgrade_count(run: RunState) -> int:
	var n := 0
	for uid in run.upgrades:
		n += int(run.upgrades[uid])
	return n


## Portrait: owned upgrades as a compact icon strip.
func _upgrade_strip(run: RunState) -> Control:
	var p := UIKit.panel(UIKit.PANEL, 20, 14)
	var v := UIKit.vbox(8)
	p.add_child(v)
	v.add_child(UIKit.label("Upgrades (%d)" % _upgrade_count(run), UIKit.FS_BODY, UIKit.GOLD))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	for uid in run.upgrades:
		flow.add_child(RelicIcon.for_upgrade(str(uid), 44))
	if run.upgrades.is_empty():
		flow.add_child(UIKit.label("None yet. Win fights to choose upgrades.", UIKit.FS_SMALL, UIKit.TEXT_DIM))
	v.add_child(flow)
	return p


func default_focus() -> Control:
	return _first_card


func _pause() -> void:
	Dialogs.pause()


func on_back() -> void:
	_pause()


func _unhandled_input(event: InputEvent) -> void:
	super(event)
	if event.is_action_pressed("show_relics") and Game.run != null:
		Dialogs.inventory(Game.run)


## Horizontal track of the stage's steps.
class MapTrack:
	extends Control
	var run: RunState

	func _draw() -> void:
		if run == null:
			return
		var n := run.map.size()
		if n == 0:
			return
		var pad := 50.0
		var y := size.y * 0.5
		var step_w := (size.x - pad * 2.0) / float(maxi(1, n - 1))
		draw_line(Vector2(pad, y), Vector2(size.x - pad, y), Color(UIKit.INK, 0.18), 3.0)
		draw_line(Vector2(pad, y), Vector2(pad + step_w * run.step, y), UIKit.GOLD, 4.0)
		for i in n:
			var c := Vector2(pad + step_w * i, y)
			var opts: Array = run.map[i]
			var letter := "?"
			var col := Color(UIKit.INK, 0.2)
			var r := 20.0
			if i < run.step and i < run.path.size():
				var t := str(run.path[i])
				letter = str(NODE_INFO.get(t, {}).get("letter", "?"))
				col = Color(str(NODE_INFO.get(t, {}).get("color", "#888888")))
			elif i == run.step:
				r = 26.0
				col = UIKit.GOLD
				letter = ""
			if opts.size() == 1 and str(opts[0].get("type", "")) == "boss":
				letter = "B"
				if i > run.step:
					col = Color(UIKit.GOLD, 0.6)
				r = maxf(r, 26.0)
			draw_circle(c, r + 3.0, UIKit.BG)
			var key := ""
			if letter == "B":
				key = "crown"
			elif i < run.step and i < run.path.size():
				key = str(DB.combat.get("node_icons", {}).get(str(run.path[i]), ""))
			if key.is_empty():
				draw_circle(c, r, col)
			else:
				draw_circle(c, r, col.lightened(0.7))
				Pictogram.paint(self, key, Rect2(c - Vector2(r, r) * 0.68, Vector2(r, r) * 1.36), col, col.a)
			draw_arc(c, r, 0, TAU, 32, Color(UIKit.INK, 0.7), 2.0, true)
			if i == run.step:
				draw_arc(c, r + 7.0, 0, TAU, 32, Color(UIKit.GOLD, 0.4), 3.0, true)
