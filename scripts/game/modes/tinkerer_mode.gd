class_name TinkererMode
extends ClassMode
## Incremental machine. Correct cells earn Ink; Ink buys generators in the
## Workshop (exponential costs). Generators fill cells for you, drain the
## enemy every second, earn Ink over time and multiply damage. Enemies grow
## hp_growth x tougher after every fight won, so the numbers keep climbing.

var _scribe_t := 0.0
var _drain_acc := 0.0
var drained := 0          # HP drained by Ledgers this attack
var ink_earned := 0.0     # Ink earned this attack


func setup() -> void:
	var st := state()
	if not st.has("ink"):
		st["ink"] = float(Effects.stat(s.run, "tink_start_ink"))
		st["levels"] = {}
		st["wins"] = 0


func ink() -> float:
	return float(state().get("ink", 0.0))


func level(gid: String) -> int:
	return int(state().get("levels", {}).get(gid, 0))


func generators() -> Array:
	return cfg().get("generators", [])


func gen(gid: String) -> Dictionary:
	for g in generators():
		if str(g.get("id", "")) == gid:
			return g
	return {}


func cost(gid: String) -> int:
	var g := gen(gid)
	var c := float(g.get("base_cost", 10)) * pow(float(g.get("growth", 1.5)), level(gid))
	c *= maxf(0.25, 1.0 - Effects.stat(s.run, "tink_discount"))
	return int(ceil(c))


func can_buy(gid: String) -> bool:
	return ink() >= cost(gid)


func buy(gid: String) -> bool:
	if not can_buy(gid):
		return false
	var st := state()
	st["ink"] = ink() - cost(gid)
	var lv: Dictionary = st.get("levels", {})
	lv[gid] = level(gid) + 1
	st["levels"] = lv
	s.resources_changed.emit()
	return true


func ink_per_cell() -> float:
	return 1.0 + level("well")


func ink_per_sec() -> float:
	return 0.5 * level("loom")


func drain_per_sec() -> float:
	return 0.5 * level("ledger") * (1.0 + 0.5 * s.run.stage) * (1.0 + Effects.stat(s.run, "tink_ledger"))


func scribe_interval() -> float:
	var l := level("quill")
	return 0.0 if l <= 0 else maxf(1.0, 7.0 / float(l))


func hp_mult() -> float:
	return pow(num("hp_growth", 1.2), int(state().get("wins", 0)))


func damage_mult() -> float:
	return pow(1.2, level("engine"))


func begin_attack() -> void:
	_scribe_t = 0.0
	_drain_acc = 0.0
	drained = 0
	ink_earned = 0.0


func tick(delta: float) -> void:
	var st := state()
	var gain := ink_per_sec() * delta
	st["ink"] = ink() + gain
	ink_earned += gain
	var iv := scribe_interval()
	if iv > 0.0:
		_scribe_t += delta
		if _scribe_t >= iv:
			_scribe_t = 0.0
			var cells := s._free_solution_cells()
			if not cells.is_empty():
				s._shuffle(cells)
				s._place([cells[0]], str(gen("quill").get("color", "#4c8a37")), "Auto-Scribe")
	var dps := drain_per_sec()
	if dps > 0.0 and s.enemy_alive():
		_drain_acc += dps * delta
		var whole := int(_drain_acc)
		if whole > 0:
			_drain_acc -= whole
			var hp := int(s.enemy["hp"])
			var take := mini(whole, hp - 1)   # Ledgers soften, the attack finishes
			if take > 0:
				s.enemy["hp"] = hp - take
				drained += take
				s.resources_changed.emit()


func extras() -> Array:
	var out := []
	var press := level("press")
	if press > 0:
		var correct := 0
		for i in s.board.cells.size():
			if s.board.cells[i] == BoardState.FILLED and s.puzzle.solution[i] == 1:
				correct += 1
		if correct > 0:
			out.append({"label": "Presses", "amount": 0.5 * press * correct})
	return out


func after_submit(res: Dictionary) -> void:
	var gain := float(int(res.get("correct", 0))) * ink_per_cell()
	state()["ink"] = ink() + gain
	ink_earned += gain
	res["ink"] = int(round(ink_earned))
	res["drained"] = drained
	if bool(res.get("killed", false)):
		state()["wins"] = int(state().get("wins", 0)) + 1


func animating() -> bool:
	return false


func to_save() -> Dictionary:
	return {"scribe_t": _scribe_t, "drain_acc": _drain_acc, "drained": drained, "ink_earned": ink_earned}


func load_save(d: Dictionary) -> void:
	_scribe_t = float(d.get("scribe_t", 0.0))
	_drain_acc = float(d.get("drain_acc", 0.0))
	drained = int(d.get("drained", 0))
	ink_earned = float(d.get("ink_earned", 0.0))


## Big-number formatting for the incremental UI: 1234 -> 1.2K.
static func fmt(v: float) -> String:
	var a := absf(v)
	if a < 1000.0:
		return str(int(floor(v)))
	var units := ["K", "M", "B", "T", "Qa", "Qi"]
	var u := -1
	while a >= 1000.0 and u < units.size() - 1:
		a /= 1000.0
		u += 1
	return "%s%s" % [str(snappedf(a, 0.1 if a < 100.0 else 1.0)), units[u]]
