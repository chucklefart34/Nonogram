class_name StyleUI
extends RefCounted
## UI helpers for playstyle systems: style sets, "fits your style" badges and
## character levels.


## Card footer for an upgrade offer: rarity, style tag with set progress, and
## a badge when it matches how the player is playing.
static func upgrade_footer(run: RunState, id: String) -> String:
	var u: Dictionary = DB.upgrade(id)
	var bits := [str(u.get("rarity", "common")).capitalize()]
	var counts := run.tag_counts()
	for t in u.get("tags", []):
		var sd := DB.synergy(str(t))
		var have := int(counts.get(t, 0))
		bits.append("%s %d→%d" % [sd.get("name", t), have, have + 1])
	var owned := run.upgrade_count(id)
	if owned > 0:
		bits.append("owned x%d" % owned)
	if RunGenerator.fits_style(run, id):
		bits.append("★ Fits your style")
	return "  ·  ".join(bits)


## Panel listing the player's style sets: pieces, active tier and next tier.
static func sets_panel(run: RunState, title := true) -> Control:
	var counts := run.tag_counts()
	var p := UIKit.panel(UIKit.PANEL, 16, 14)
	var v := UIKit.vbox(6)
	p.add_child(v)
	if title:
		var head := UIKit.hbox(8)
		head.add_child(UIKit.label("Style Sets", UIKit.FS_BODY, UIKit.GOLD))
		var top := run.top_style()
		if not top.is_empty():
			var tl := UIKit.label("Your style: %s" % DB.synergy(top).get("name", top), UIKit.FS_SMALL, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT)
			UIKit.expand(tl)
			head.add_child(tl)
		v.add_child(head)
	var any := false
	for t in DB.synergy_order():
		var n := int(counts.get(t, 0))
		if n <= 0:
			continue
		any = true
		var sd := DB.synergy(str(t))
		var col := Color(str(sd.get("color", "#6f6553")))
		var row := UIKit.hbox(8)
		row.add_child(RelicIcon.for_icon(str(sd.get("icon", "star")), col, 34))
		var tier := run.set_tier(str(t), counts)
		var next := 0
		for k in sd.get("tiers", {}):
			if int(k) > n and (next == 0 or int(k) < next):
				next = int(k)
		var txt := "%s %d" % [sd.get("name", t), n]
		if tier > 0:
			txt += "  ✓ " + str(sd["tiers"][str(tier)].get("desc", ""))
		if next > 0:
			txt += "  ·  at %d: %s" % [next, sd["tiers"][str(next)].get("desc", "")]
		var l := UIKit.label(txt, UIKit.FS_SMALL, col.darkened(0.25) if tier > 0 else UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, true)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		UIKit.expand(l)
		row.add_child(l)
		v.add_child(row)
	if not any:
		v.add_child(UIKit.label("Every upgrade belongs to a style. Collect 2, 4 and 6 of one style for set bonuses.", UIKit.FS_SMALL, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, true))
	return p


## "Lv 4  ·  120/180 XP" line for a character.
static func class_level_text(class_id: String) -> String:
	var lvl := Game.profile.class_level(class_id)
	var pr := Game.profile.class_progress(class_id)
	if pr.y <= 0:
		return "Level %d (max)" % lvl
	return "Level %d  ·  %d/%d XP" % [lvl, pr.x, pr.y]
