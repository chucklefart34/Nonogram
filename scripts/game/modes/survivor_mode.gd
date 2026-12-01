class_name SurvivorMode
extends ClassMode
## Survivors-like. Ink mites spawn at the page edges and crawl to the centre;
## a mite that arrives bites (a mistake past the shield). Every filled cell is
## a turret that shoots the nearest mite in range. Kills give XP (level up =
## pick a perk), hurt the enemy, and sometimes drop Scrap, which buys the
## Survivor's permanent upgrade tree.

var mobs: Array = []        # {p: Vector2 (cell coords), hp, max, spd, wob}
var shots: Array = []       # visual: {a: Vector2, b: Vector2, t}
var beams: Array = []       # visual: {row: bool, k: int, t}
var pops: Array = []        # visual: {p: Vector2, t}
var _spawn_acc := 0.0
var _fire_t := 0.0
var _beam_t := 0.0
var _time := 0.0
var _rng := RandomNumberGenerator.new()
var kills := 0              # this attack
var bites := 0
var kill_damage := 0
var pending_levels := 0     # level-ups waiting for a perk choice


func setup() -> void:
	var st := state()
	if not st.has("level"):
		st["level"] = 1
		st["xp"] = 0
		st["perks"] = {}
		st["scrap"] = 0
		st["kills"] = 0


func perk(pid: String) -> int:
	return int(state().get("perks", {}).get(pid, 0))


func perk_defs() -> Array:
	return cfg().get("perks", [])


func xp_needed() -> int:
	return int(num("xp_base", 5) + num("xp_step", 4) * (int(state()["level"]) - 1))


func begin_attack() -> void:
	mobs = []
	shots = []
	beams = []
	pops = []
	_spawn_acc = 0.0
	_fire_t = 0.0
	_beam_t = 0.0
	_time = 0.0
	kills = 0
	bites = 0
	kill_damage = 0
	_rng.seed = int(s.node.get("seed", 1)) * 3 + s.attack_no * 977 + 1
	s.attack_shield += perk("thick") + int(Effects.stat(s.run, "surv_bites"))


func center() -> Vector2:
	return Vector2(float(s.puzzle.width - 1) * 0.5, float(s.puzzle.height - 1) * 0.5)


func _spawn() -> void:
	var w := float(s.puzzle.width)
	var h := float(s.puzzle.height)
	var side := _rng.randi_range(0, 3)
	var t := _rng.randf()
	var p := Vector2.ZERO
	match side:
		0:
			p = Vector2(-0.9, t * (h - 1.0))
		1:
			p = Vector2(w - 0.1, t * (h - 1.0))
		2:
			p = Vector2(t * (w - 1.0), -0.9)
		_:
			p = Vector2(t * (w - 1.0), h - 0.1)
	var st := float(s.run.stage)
	var hp := num("mob_hp", 1.5) + num("mob_hp_per_stage", 0.7) * st
	mobs.append({"p": p, "hp": hp, "max": hp, "spd": num("mob_speed", 0.5) + num("mob_speed_per_stage", 0.06) * st, "wob": _rng.randf() * TAU})


func tick(delta: float) -> void:
	_time += delta
	# Spawning ramps up the longer an attack takes.
	var rate := num("spawn_base", 0.55) + num("spawn_per_stage", 0.15) * s.run.stage + num("spawn_ramp", 0.015) * _time
	if s.node_type() in ["elite", "boss"]:
		rate *= 1.4
	_spawn_acc += rate * delta
	while _spawn_acc >= 1.0:
		_spawn_acc -= 1.0
		if mobs.size() < int(num("max_mobs", 28)):
			_spawn()
	# Movement and bites.
	var c := center()
	var slow := 1.0 - 0.2 * perk("frost")
	for m in mobs.duplicate():
		var p: Vector2 = m["p"]
		var to := c - p
		if to.length() < 0.35:
			mobs.erase(m)
			bites += 1
			s.mode_mistake(-1, "A mite bites!")
			if s.finished:
				return
			continue
		m["wob"] = float(m["wob"]) + delta * 6.0
		m["p"] = p + to.normalized() * float(m["spd"]) * slow * delta
	# Turrets.
	_fire_t += delta
	var interval := num("fire_interval", 0.9) / ((1.0 + 0.25 * perk("quick")) * (1.0 + Effects.stat(s.run, "surv_rate")))
	if _fire_t >= interval:
		_fire_t = 0.0
		_fire()
	if perk("beam") > 0:
		_beam_t += delta
		if _beam_t >= 3.0:
			_beam_t = 0.0
			_fire_beams()
	for arr in [shots, beams, pops]:
		for e in (arr as Array).duplicate():
			e["t"] = float(e["t"]) - delta
			if float(e["t"]) <= 0.0:
				(arr as Array).erase(e)


func _damage() -> float:
	return num("damage", 1.0) * (1.0 + 0.4 * perk("sharp")) * (1.0 + Effects.stat(s.run, "surv_damage"))


func _range() -> float:
	return num("range", 1.7) + 0.5 * perk("reach") + Effects.stat(s.run, "surv_range")


func _fire() -> void:
	if mobs.is_empty():
		return
	var rng_r := _range()
	var dmg := _damage()
	for i in s.board.cells.size():
		if s.board.cells[i] != BoardState.FILLED:
			continue
		var tp := Vector2(i % s.puzzle.width, i / s.puzzle.width)
		var target := _nearest(tp, rng_r, [])
		if target.is_empty():
			continue
		var hit := [target]
		shots.append({"a": tp, "b": target["p"], "t": 0.12})
		_hurt(target, dmg)
		for k in perk("chain"):
			var nxt := _nearest(hit[-1]["p"], 1.5, hit)
			if nxt.is_empty():
				break
			shots.append({"a": hit[-1]["p"], "b": nxt["p"], "t": 0.12})
			hit.append(nxt)
			_hurt(nxt, dmg * 0.7)


func _fire_beams() -> void:
	for y in s.puzzle.height:
		if s.line_exact(true, y):
			beams.append({"row": true, "k": y, "t": 0.3})
			for m in mobs.duplicate():
				if absf(float(m["p"].y) - y) < 0.6:
					_hurt(m, 3.0 * perk("beam"))
	for x in s.puzzle.width:
		if s.line_exact(false, x):
			beams.append({"row": false, "k": x, "t": 0.3})
			for m in mobs.duplicate():
				if absf(float(m["p"].x) - x) < 0.6:
					_hurt(m, 3.0 * perk("beam"))


func _nearest(from: Vector2, max_d: float, exclude: Array) -> Dictionary:
	var best := {}
	var bd := max_d
	for m in mobs:
		if exclude.has(m) or float(m["hp"]) <= 0.0:
			continue
		var d := from.distance_to(m["p"])
		if d <= bd:
			bd = d
			best = m
	return best


func _hurt(m: Dictionary, dmg: float) -> void:
	if not mobs.has(m):
		return
	m["hp"] = float(m["hp"]) - dmg
	if float(m["hp"]) <= 0.0:
		_kill(m)


func _kill(m: Dictionary) -> void:
	mobs.erase(m)
	pops.append({"p": m["p"], "t": 0.35})
	kills += 1
	var st := state()
	st["kills"] = int(st.get("kills", 0)) + 1
	if perk("vamp") > 0 and int(st["kills"]) % maxi(1, 25 / perk("vamp")) == 0:
		s.run.hearts = mini(s.run.max_hearts(), s.run.hearts + 1)
		s.toast.emit("Leech Nib: +1 heart", "good")
	# Kills hurt the enemy (never below 1: the attack lands the final blow).
	var kd := int(num("kill_damage", 1)) + s.run.stage
	var hp := int(s.enemy.get("hp", 1))
	var take := mini(kd, hp - 1)
	if take > 0:
		s.enemy["hp"] = hp - take
		kill_damage += take
	if _rng.randf() < num("scrap_chance", 0.07) + Effects.stat(s.run, "surv_scrap"):
		st["scrap"] = int(st.get("scrap", 0)) + 1
		s.toast.emit("+1 Scrap", "gold")
	st["xp"] = int(st.get("xp", 0)) + 1
	while int(st["xp"]) >= xp_needed():
		st["xp"] = int(st["xp"]) - xp_needed()
		st["level"] = int(st["level"]) + 1
		pending_levels += 1
		s.mode_event.emit("level_up", {"level": st["level"]})
	if perk("bomb") > 0:
		for o in mobs.duplicate():
			if (o["p"] as Vector2).distance_to(m["p"]) < 1.1:
				_hurt(o, 1.0 * perk("bomb"))
	s.resources_changed.emit()


## Three random perk choices that aren't maxed.
func perk_choices() -> Array:
	var pool := []
	for d in perk_defs():
		if perk(str(d["id"])) < int(d.get("max", 3)):
			pool.append(d)
	var out := []
	while out.size() < 3 and not pool.is_empty():
		var d: Dictionary = pool[_rng.randi_range(0, pool.size() - 1)]
		pool.erase(d)
		out.append(d)
	return out


func take_perk(pid: String) -> void:
	var st := state()
	var pk: Dictionary = st.get("perks", {})
	pk[pid] = perk(pid) + 1
	st["perks"] = pk
	pending_levels = maxi(0, pending_levels - 1)
	if pid == "thick":
		s.attack_shield += 1
	s.resources_changed.emit()


func after_submit(res: Dictionary) -> void:
	res["kills"] = kills
	res["bites"] = bites
	res["kill_damage"] = kill_damage
	mobs = []
	shots = []


func animating() -> bool:
	return true


func draw_overlay(bv: Control) -> void:
	var cs: float = bv.call("cell_size")
	for b in beams:
		var a := clampf(float(b["t"]) / 0.3, 0.0, 1.0)
		var r: Rect2
		if bool(b["row"]):
			r = Rect2(bv.call("grid_to_local", Vector2(-0.5, float(b["k"]) - 0.5)), Vector2(cs * s.puzzle.width, cs))
		else:
			r = Rect2(bv.call("grid_to_local", Vector2(float(b["k"]) - 0.5, -0.5)), Vector2(cs, cs * s.puzzle.height))
		bv.draw_rect(r, Color(1.0, 0.85, 0.3, 0.45 * a))
	for sh in shots:
		var a2 := clampf(float(sh["t"]) / 0.12, 0.0, 1.0)
		bv.draw_line(bv.call("grid_to_local", sh["a"]), bv.call("grid_to_local", sh["b"]), Color(0.95, 0.7, 0.2, a2), maxf(1.5, cs * 0.06), true)
	for m in mobs:
		var p: Vector2 = bv.call("grid_to_local", m["p"])
		var rr := cs * 0.24
		var wob := sin(float(m["wob"])) * rr * 0.12
		var body := PackedVector2Array()
		for k in 10:
			var t := TAU * k / 10.0
			var rad := rr * (1.0 + 0.18 * sin(t * 3.0 + float(m["wob"])))
			body.append(p + Vector2(cos(t) * rad, sin(t) * rad + wob))
		bv.draw_colored_polygon(body, Color("#2b2722"))
		bv.draw_circle(p + Vector2(-rr * 0.35, -rr * 0.15), rr * 0.24, Color.WHITE)
		bv.draw_circle(p + Vector2(rr * 0.35, -rr * 0.15), rr * 0.24, Color.WHITE)
		bv.draw_circle(p + Vector2(-rr * 0.3, -rr * 0.1), rr * 0.11, Color("#2b2722"))
		bv.draw_circle(p + Vector2(rr * 0.4, -rr * 0.1), rr * 0.11, Color("#2b2722"))
		var hpf := clampf(float(m["hp"]) / float(m["max"]), 0.0, 1.0)
		if hpf < 1.0:
			bv.draw_rect(Rect2(p + Vector2(-rr, -rr * 1.6), Vector2(rr * 2.0, rr * 0.25)), Color(0, 0, 0, 0.3))
			bv.draw_rect(Rect2(p + Vector2(-rr, -rr * 1.6), Vector2(rr * 2.0 * hpf, rr * 0.25)), UIKit.RED)
	for pp in pops:
		var a3 := clampf(float(pp["t"]) / 0.35, 0.0, 1.0)
		bv.draw_arc(bv.call("grid_to_local", pp["p"]), cs * (0.45 - 0.25 * a3), 0, TAU, 16, Color(0.17, 0.15, 0.13, a3), 2.0, true)
	# The heart of the page: what the mites are after.
	var cp: Vector2 = bv.call("grid_to_local", center())
	bv.draw_arc(cp, cs * 0.32, 0, TAU, 24, Color(UIKit.RED, 0.55), maxf(1.5, cs * 0.05), true)


func to_save() -> Dictionary:
	return {"pending_levels": pending_levels}


func load_save(d: Dictionary) -> void:
	pending_levels = int(d.get("pending_levels", 0))
