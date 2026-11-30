class_name Shop
extends RefCounted
## Randomized but balanced shop: relics, upgrades, consumables, healing and
## rerolls. The inventory lives in run.pending so it survives reloads.


static func price(run: RunState, base: int) -> int:
	var discount := clampf(Effects.stat(run, "shop_discount"), 0.0, 0.6)
	var heat_mult := 1.25 if run.heat >= 4 else 1.0
	var stage_mult := 1.0 + 0.08 * float(mini(run.stage, 6))
	return maxi(1, int(round(float(base) * (1.0 - discount) * heat_mult * stage_mult)))


static func build(run: RunState) -> Dictionary:
	var shop := {"heals_bought": 0, "rerolls": 0, "free_rerolls": int(Effects.stat(run, "free_rerolls"))}
	_stock(run, shop)
	return shop


static func _stock(run: RunState, shop: Dictionary) -> void:
	var relic_count := 3 + int(Effects.stat(run, "shop_slots"))
	var relics := []
	for id in RunGenerator.roll_relic_choices(run, relic_count, "shop"):
		var rar := str(DB.relic(id).get("rarity", "common"))
		relics.append({"id": id, "price": price(run, int(DB.RELIC_PRICES.get(rar, 40))), "sold": false})
	shop["relics"] = relics
	var ups := []
	for id in RunGenerator.roll_upgrade_choices(run, 2):
		var rar := str(DB.upgrade(id).get("rarity", "common"))
		ups.append({"id": id, "price": price(run, int(DB.UPGRADE_PRICES.get(rar, 25))), "sold": false})
	shop["upgrades"] = ups
	var cons := []
	var pool: Array = run.shuffled(DB.consumable_order)
	for i in mini(2, pool.size()):
		var id := str(pool[i])
		cons.append({"id": id, "price": price(run, int(DB.consumable(id).get("price", 12))), "sold": false})
	shop["consumables"] = cons


static func heal_price(run: RunState, shop: Dictionary) -> int:
	return price(run, 14 + 6 * int(shop.get("heals_bought", 0)))


static func reroll_price(run: RunState, shop: Dictionary) -> int:
	if int(shop.get("free_rerolls", 0)) > 0:
		return 0
	return price(run, 8 + 4 * int(shop.get("rerolls", 0)))


## Returns "" on success or an error message.
static func buy(run: RunState, shop: Dictionary, kind: String, idx: int) -> String:
	if kind == "heal":
		if run.hearts >= run.max_hearts():
			return "Already at full health"
		var hp := heal_price(run, shop)
		if run.coins < hp:
			return "Not enough coins"
		run.coins -= hp
		run.heal(1)
		shop["heals_bought"] = int(shop.get("heals_bought", 0)) + 1
		return ""
	var list: Array = shop.get(kind, [])
	if idx < 0 or idx >= list.size():
		return "Invalid item"
	var item: Dictionary = list[idx]
	if bool(item.get("sold", false)):
		return "Sold out"
	if run.coins < int(item["price"]):
		return "Not enough coins"
	var id := str(item["id"])
	match kind:
		"relics":
			run.add_relic(id)
		"upgrades":
			run.add_upgrade(id)
		"consumables":
			if not run.add_consumable(id):
				return "Consumable slots full"
	run.coins -= int(item["price"])
	item["sold"] = true
	return ""


static func reroll(run: RunState, shop: Dictionary) -> String:
	var cost := reroll_price(run, shop)
	if run.coins < cost:
		return "Not enough coins"
	run.coins -= cost
	if int(shop.get("free_rerolls", 0)) > 0:
		shop["free_rerolls"] = int(shop["free_rerolls"]) - 1
	else:
		shop["rerolls"] = int(shop.get("rerolls", 0)) + 1
	_stock(run, shop)
	return ""
