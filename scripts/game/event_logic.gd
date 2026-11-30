class_name EventLogic
extends RefCounted
## Resolves map events (risk/reward choices) defined in data/events.json.


static func can_afford(run: RunState, choice: Dictionary) -> bool:
	var cost: Dictionary = choice.get("cost", {})
	if run.coins < int(cost.get("coins", 0)):
		return false
	# Paying hearts may never kill you outright.
	if int(cost.get("hearts", 0)) > 0 and run.hearts <= int(cost.get("hearts", 0)):
		return false
	if int(cost.get("max_hearts", 0)) > 0 and run.max_hearts() <= int(cost.get("max_hearts", 0)):
		return false
	return true


static func cost_text(choice: Dictionary) -> String:
	var cost: Dictionary = choice.get("cost", {})
	var parts := []
	if int(cost.get("coins", 0)) > 0:
		parts.append("%d coins" % int(cost["coins"]))
	if int(cost.get("hearts", 0)) > 0:
		parts.append("%d heart" % int(cost["hearts"]))
	if int(cost.get("max_hearts", 0)) > 0:
		parts.append("%d max heart" % int(cost["max_hearts"]))
	return ", ".join(parts)


## Returns {"text": String, "upgrade_choice": bool, "challenge": Dictionary}
static func resolve(run: RunState, event: Dictionary, choice_idx: int) -> Dictionary:
	var choices: Array = event.get("choices", [])
	if choice_idx < 0 or choice_idx >= choices.size():
		return {"text": ""}
	var choice: Dictionary = choices[choice_idx]
	if not can_afford(run, choice):
		return {"text": "You can't afford that."}
	var cost: Dictionary = choice.get("cost", {})
	run.coins -= int(cost.get("coins", 0))
	run.hearts -= int(cost.get("hearts", 0))
	if int(cost.get("max_hearts", 0)) > 0:
		run.base_max_hearts -= int(cost["max_hearts"])
		run.hearts = mini(run.hearts, run.max_hearts())
	var success := true
	if choice.has("chance"):
		success = Effects.roll_chance(run, float(choice["chance"]))
	var actions: Array = choice.get("gain", []) if success else choice.get("fail", [])
	var ctx := {}
	var results := []
	for a in actions:
		var r := Effects.execute(run, a, ctx, str(event.get("name", "")))
		if not r.is_empty():
			results.append(r)
	var text := ""
	if choice.has("chance"):
		text = "Fortune smiles on you. " if success else "Luck was not on your side. "
	if not results.is_empty():
		text += ", ".join(results) + "."
	elif text.is_empty():
		text = "You move on."
	return {
		"text": text,
		"upgrade_choice": bool(ctx.get("upgrade_choice", false)),
		"challenge": ctx.get("challenge", {}),
	}
