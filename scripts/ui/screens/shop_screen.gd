extends BaseScreen
## Shop: relics, upgrades, consumables, healing and rerolls.

var hud: HudBar


func build() -> void:
	var run: RunState = Game.run
	if run == null:
		Game.goto("menu")
		return
	Game.main.set_bg_tint(UIKit.GREEN)
	var shop: Dictionary = run.pending.get("shop", {})
	var v := page(1300.0 if wide else 900.0, 14)
	var top := UIKit.hbox(10)
	hud = HudBar.make()
	UIKit.expand(hud)
	hud.refresh(run)
	top.add_child(hud)
	top.add_child(UIKit.button("Relics", func() -> void: Dialogs.inventory(Game.run), "GhostButton", 72))
	v.add_child(top)
	v.add_child(UIKit.title("The Ink Market", UIKit.FS_TITLE))
	v.add_child(UIKit.label("\"Everything has a price, scribe.\"", UIKit.FS_SMALL + 2, UIKit.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER))

	var content := UIKit.vbox(16)
	content.add_child(_section("Relics"))
	content.add_child(_grid(run, shop, "relics", 3))
	content.add_child(_section("Upgrades"))
	content.add_child(_grid(run, shop, "upgrades", 2))
	content.add_child(_section("Supplies  (%d/%d slots)" % [run.consumables.size(), run.consumable_slots()]))
	content.add_child(_grid(run, shop, "consumables", 2))

	var services := UIKit.hbox(12)
	var hp := Shop.heal_price(run, shop)
	var heal := UIKit.button("Heal 1 heart  ·  %d" % hp, func() -> void: _buy("heal", 0), "Button")
	heal.disabled = run.hearts >= run.max_hearts() or run.coins < hp
	UIKit.expand(heal)
	services.add_child(heal)
	var rp := Shop.reroll_price(run, shop)
	var reroll := UIKit.button("Reroll  ·  %s" % ("free" if rp == 0 else str(rp)), _reroll, "Button")
	reroll.disabled = run.coins < rp
	UIKit.expand(reroll)
	services.add_child(reroll)
	content.add_child(services)
	v.add_child(UIKit.scroll(content))
	v.add_child(UIKit.button("Leave Shop", func() -> void: Game.advance(), "PrimaryButton", 96))


func _section(t: String) -> Label:
	return UIKit.label(t, UIKit.FS_LARGE, UIKit.GOLD)


func _grid(run: RunState, shop: Dictionary, kind: String, wide_cols: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = wide_cols if wide else 1
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 12)
	var items: Array = shop.get(kind, [])
	for i in items.size():
		var item: Dictionary = items[i]
		var id := str(item["id"])
		var price := int(item["price"])
		var sold := bool(item.get("sold", false))
		var card: ChoiceCard
		match kind:
			"relics":
				var d: Dictionary = DB.relic(id)
				var rar := str(d.get("rarity", "common"))
				card = ChoiceCard.make(str(d.get("name", id)), str(d.get("desc", "")), DB.rarity_color(rar), RelicIcon.for_relic(id, 68), "%s  ·  %s" % [rar.capitalize(), "SOLD" if sold else "%d coins" % price])
			"upgrades":
				var u: Dictionary = DB.upgrade(id)
				card = ChoiceCard.make(str(u.get("name", id)), str(u.get("desc", "")), UIKit.PURPLE, RelicIcon.for_upgrade(id, 68), "SOLD" if sold else "%d coins  ·  %s" % [price, StyleUI.upgrade_footer(run, id)])
			_:
				var c: Dictionary = DB.consumable(id)
				card = ChoiceCard.make(str(c.get("name", id)), str(c.get("desc", "")), UIKit.BLUE, RelicIcon.for_consumable(id, 68), "SOLD" if sold else "%d coins" % price)
		UIKit.expand(card)
		card.disabled = sold or run.coins < price
		card.pressed.connect(func() -> void: _buy(kind, i))
		g.add_child(card)
	return g


func _buy(kind: String, i: int) -> void:
	var run: RunState = Game.run
	var err := Shop.buy(run, run.pending["shop"], kind, i)
	if err.is_empty():
		AudioManager.play("buy")
		Haptics.success()
		for rid in run.relics:
			Game.profile.discovered_relics[rid] = true
		Game.save_now()
		rebuild()
		toast("Purchased!", "good")
	else:
		AudioManager.play("error")
		toast(err, "bad")


func _reroll() -> void:
	var run: RunState = Game.run
	var err := Shop.reroll(run, run.pending["shop"])
	if err.is_empty():
		AudioManager.play("coin")
		Game.save_now()
		rebuild()
	else:
		toast(err, "bad")


func on_back() -> void:
	Dialogs.pause()
