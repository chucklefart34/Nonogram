class_name Effects
extends RefCounted
## The data-driven effect engine shared by relics, classes, upgrades,
## consumables and events.
##
## * Stats: numeric modifiers summed from the class, relics, upgrades and
##   permanent unlocks (e.g. "mistake_tolerance": 1).
## * Triggers: {"on": event, "if": {conditions}, "do": action, ...params}
##   fired from game events (puzzle_start, puzzle_complete, correct_fill,
##   line_complete, mistake, would_die, stage_start).
## * Actions: shared vocabulary executed by execute(); see docs/MODDING.md.


static func stat(run: RunState, key: String) -> float:
	var total := 0.0
	var cls: Dictionary = DB.class_def(run.class_id)
	total += float(cls.get("stats", {}).get(key, 0.0))
	for rid in run.relics:
		var rd: Dictionary = DB.relic(str(rid))
		total += float(rd.get("stats", {}).get(key, 0.0))
	for uid in run.upgrades:
		var ud: Dictionary = DB.upgrade(str(uid))
		total += float(ud.get("stats", {}).get(key, 0.0)) * float(run.upgrades[uid])
	total += float(run.meta_stats.get(key, 0.0))
	total += run.synergy_stat(key)
	return total


## Every definition that can carry triggers, tagged with a source id.
static func _sources(run: RunState) -> Array:
	var out := []
	var cls: Dictionary = DB.class_def(run.class_id)
	out.append({"src": "class_" + run.class_id, "def": cls})
	for rid in run.relics:
		out.append({"src": str(rid), "def": DB.relic(str(rid))})
	return out


## Fires an event. Returns reward lines produced: [{label, coins}] (coins are
## deferred when ctx.defer_coins is set so Rewards can apply multipliers).
static func fire(run: RunState, event: String, ctx: Dictionary = {}) -> Array:
	var lines := []
	ctx["lines"] = lines
	for s in _sources(run):
		var def: Dictionary = s["def"]
		for t in def.get("triggers", []):
			if str(t.get("on", "")) != event:
				continue
			if not _check(run, t.get("if", {}), ctx, str(s["src"]) + ":" + event):
				continue
			execute(run, t, ctx, str(def.get("name", "")))
	return lines


static func _check(run: RunState, cond: Dictionary, ctx: Dictionary, key: String) -> bool:
	if cond.has("perfect") and bool(ctx.get("perfect", false)) != bool(cond["perfect"]):
		return false
	if cond.has("boss") and (str(ctx.get("type", "")) == "boss") != bool(cond["boss"]):
		return false
	if cond.has("elite") and (str(ctx.get("type", "")) == "elite") != bool(cond["elite"]):
		return false
	if cond.has("min_cells") and int(ctx.get("cells", 0)) < int(cond["min_cells"]):
		return false
	if cond.has("streak_at_least") and run.streak < int(cond["streak_at_least"]):
		return false
	if cond.has("once_per_run"):
		if run.relic_state.has(key + ":used"):
			return false
	if cond.has("every"):
		var ck := key + ":count"
		var count := int(run.relic_state.get(ck, 0)) + 1
		run.relic_state[ck] = count
		if count % maxi(1, int(cond["every"])) != 0:
			return false
	if cond.has("chance") and not roll_chance(run, float(cond["chance"])):
		return false
	if cond.has("once_per_run"):
		run.relic_state[key + ":used"] = true
	return true


## Luck makes chance-based effects roll multiple times.
static func roll_chance(run: RunState, p: float) -> bool:
	var tries := 1 + int(stat(run, "luck"))
	for i in tries:
		if run.roll() < p:
			return true
	return false


## Executes one action dictionary. Returns a short human-readable result.
static func execute(run: RunState, a: Dictionary, ctx: Dictionary, label: String) -> String:
	var amount := int(a.get("amount", 1))
	var session: PuzzleSession = ctx.get("session", null)
	match str(a.get("do", "")):
		"coins":
			return _give_coins(run, ctx, label, amount)
		"interest":
			var per := maxi(1, int(a.get("per", 10)))
			var gain := mini(int(a.get("max", 5)), run.coins / per)
			if gain > 0:
				return _give_coins(run, ctx, label, gain)
			return ""
		"heal":
			var healed := run.heal(amount)
			return "+%d heart%s" % [healed, "" if healed == 1 else "s"]
		"max_hearts":
			run.base_max_hearts += amount
			if amount > 0:
				run.hearts += amount
			run.hearts = clampi(run.hearts, 0, run.max_hearts())
			return ("+%d max heart" % amount) if amount >= 0 else ("%d max heart" % amount)
		"hints":
			run.hints += amount
			return "+%d hint%s" % [amount, "" if amount == 1 else "s"]
		"score":
			run.score += amount
			return "+%d score" % amount
		"random_bonus":
			var roll := run.rand_int(0, 3)
			match roll:
				0:
					return _give_coins(run, ctx, label + " (coins)", run.rand_int(6, 14))
				1:
					run.hints += 1
					_note(ctx, label + ": +1 hint")
					return "+1 hint"
				2:
					run.heal(1)
					_note(ctx, label + ": +1 heart")
					return "+1 heart"
				_:
					run.score += 300
					_note(ctx, label + ": +300 score")
					return "+300 score"
		"forgive":
			if session != null:
				session.forgive_charges += amount
			return ""
		"reveal":
			if session != null:
				session.reveal_random(amount)
			return ""
		"mark_line":
			if session != null:
				for i in amount:
					session.mark_random_line_empties()
			return ""
		"solve_line":
			if session != null:
				for i in amount:
					session.solve_random_line()
			return ""
		"add_time":
			if session != null and session.time_limit > 0.0:
				session.time_left += float(amount)
			return "+%ds" % amount
		"revive":
			run.hearts = mini(run.max_hearts(), amount)
			ctx["revived"] = true
			return "Revived"
		"relic":
			var rid := RunGenerator.roll_relic(run, str(a.get("rarity", "random")), [])
			if rid.is_empty():
				return _give_coins(run, ctx, label, 30)
			run.add_relic(rid)
			ctx["gained_relic"] = rid
			return "Gained %s" % str(DB.relic(rid).get("name", rid))
		"consumable":
			var cid: String = run.pick(DB.consumable_order)
			if run.add_consumable(cid):
				return "Gained %s" % str(DB.consumable(cid).get("name", cid))
			return _give_coins(run, ctx, label, 8)
		"upgrade_choice":
			ctx["upgrade_choice"] = true
			return "Choose an upgrade"
		"challenge_puzzle":
			ctx["challenge"] = a
			return "The challenge begins"
	return ""


static func _give_coins(run: RunState, ctx: Dictionary, label: String, amount: int) -> String:
	if bool(ctx.get("defer_coins", false)):
		var lines: Array = ctx.get("lines", [])
		lines.append({"label": label, "coins": amount})
	else:
		run.coins += amount
		run.add_stat("coins_earned", amount)
		_note(ctx, "%s: +%d coins" % [label, amount])
	return "+%d coins" % amount


static func _note(ctx: Dictionary, text: String) -> void:
	var notes: Array = ctx.get("notes", [])
	notes.append(text)
	ctx["notes"] = notes
