class_name PuzzleSession
extends RefCounted
## Rules for one encounter. In attack mode (the default) the encounter is a
## fight: each attack is a fresh puzzle the player fills and submits, dealing
## damage to the enemy. Legacy mode (attack_mode = false) validates every
## fill instantly and supports multi-part puzzles. Pure logic: the UI drives it through
## act()/use_hint()/tick() and listens to its signals. Platform independent.

signal cells_changed(indices: Array)
signal mistake_made(index: int, penalized: bool, forgiven: bool)
signal line_completed(is_row: bool, idx: int)
signal clues_changed
signal resources_changed
signal toast(text: String, kind: String)
signal hint_shown(is_row: bool, idx: int, indices: Array)
signal cells_unlocked(indices: Array)
signal part_completed(part: int)
signal completed
## Attack mode: the Rush timer ran out, the UI should submit now.
signal time_up
## Cells placed for free by an upgrade (filled or X), drawn in its color.
signal bonus_placed(indices: Array, color: String, label: String)
signal failed
## Class modes report events to the UI (e.g. "level_up").
signal mode_event(kind: String, data: Dictionary)

enum Result { NONE, CHANGED, MISTAKE, BLOCKED }

var run: RunState
var node := {}
var puzzle: NonogramPuzzle
var board: BoardState
var mods: Array = []
var boss := {}
var part := 0
var parts := 1
var rng := RandomNumberGenerator.new()

var tolerance := 2
var heart_cost := 1
var mistakes := 0
var unforgiven := 0
var part_unforgiven := 0
var penalized := 0
var forgive_charges := 0
var hints_used := 0
var elapsed := 0.0
var time_limit := 0.0
var time_left := 0.0
var line_time_bonus := 0.0
var trickster_interval := 0.0
var trickster_timer := 0.0
var hidden_rows := PackedByteArray()
var hidden_cols := PackedByteArray()
var inverted_rows := PackedByteArray()
var inverted_cols := PackedByteArray()
var row_done := PackedByteArray()
var col_done := PackedByteArray()
var score_gained := 0
var cells_filled := 0
var total_cells := 0
var finished := false
var success := false
var paused := false
var resumed := false

# --- Attack mode -------------------------------------------------------------
# Each encounter is a fight: the player solves a fresh puzzle per attack and
# submits it. Damage = max(0, correct - wrong) x speed multiplier.
var attack_mode := true
var enemy := {}           # name, hp, max_hp, hit
var attack_no := 0
var attack_elapsed := 0.0
var attack_par_total := 0.0
var awaiting_next := false
var last_attack := {}
var bonus := {}            # cell index -> color hex, cells placed by upgrades
var fill_streak := 0       # correct fills in a row this attack (before submit)
var streak_triggers := 0   # streak upgrades fired this attack
var streak_forgives := 0   # wrong fills forgiven for the streak this attack
# Pictures, intents and special cells (attack mode).
var extras_enabled := true # tests turn this off for exact-number checks
var coins_gained := 0      # coins from Gold Leaf and blessings this encounter
var mode: ClassMode = null # class game mode (Sapper, Tinkerer, Survivor) or null
var glyph_id := ""         # hidden picture of the current puzzle ("" = random)
var last_glyph := ""
var special := {}          # cell index -> "gold" | "seal"
var intent := ""           # enemy intent for the current attack
var fight_mult := 0.0      # Moon blessings: +damage for the rest of the fight
var next_damage := 0.0     # pending blessing effects for the next attack
var next_shield := 0
var next_cells := 0
var next_floor := 0.0
var attack_shield := 0     # active this attack
var attack_floor := 0.0
var attack_damage_bonus := 0.0


func start(p_run: RunState, p_node: Dictionary) -> void:
	run = p_run
	node = p_node
	var node_mods: Array = node.get("mods", [])
	mods = node_mods.duplicate()
	var bid := str(node.get("boss", ""))
	boss = DB.boss(bid) if not bid.is_empty() else {}
	parts = maxi(1, int(node.get("parts", 1)))
	rng.seed = int(node.get("seed", 1)) + 7
	tolerance = 0 if mods.has("fragile") else run.tolerance()
	heart_cost = 2 if mods.has("heavy") else 1
	line_time_bonus = float(boss.get("line_time_bonus", 0))
	trickster_interval = float(boss.get("trickster_interval", 0))
	trickster_timer = trickster_interval
	if attack_mode:
		parts = 1
	if attack_mode:
		mode = ClassMode.create(str(DB.class_def(run.class_id).get("mode", "")), self)
	_load_part(0)
	if attack_mode:
		_setup_enemy()
		_begin_attack()


func node_type() -> String:
	return str(node.get("type", "puzzle"))


func is_boss() -> bool:
	return node_type() == "boss"


func has_mod(id: String) -> bool:
	return mods.has(id)


func par_time() -> float:
	if attack_mode:
		return maxf(attack_par_total, 1.0) if attack_par_total > 0.0 else attack_par()
	return float(total_cells) * 1.6 + 15.0 * float(parts)


## Par time for the current attack's puzzle.
func attack_par() -> float:
	var base := float(puzzle.filled_count()) * DB.combat_num("par_per_filled_cell", 1.0) \
		+ float(puzzle.cell_count()) * DB.combat_num("par_per_cell", 0.35) + DB.combat_num("par_base", 4.0)
	var rush := 0.7 if intent == "rush" else 1.0
	return base * (1.0 + Effects.stat(run, "par_mult")) * rush


## Damage multiplier from speed: par / seconds taken, clamped.
func speed_multiplier(seconds: float = -1.0) -> float:
	if attack_mode and Effects.stat(run, "fixed_speed") > 0.0:
		return 1.0
	var t := maxf((attack_elapsed if seconds < 0.0 else seconds) - Effects.stat(run, "grace_seconds"), 1.0)
	var lo := maxf(maxf(DB.combat_num("speed_min", 0.5), Effects.stat(run, "speed_floor")), attack_floor)
	var hi := maxf(lo, DB.combat_num("speed_max", 3.0) + Effects.stat(run, "speed_cap_bonus"))
	if attack_mode and has_trait("slippery"):
		hi = maxf(lo, minf(hi, float(trait_def("slippery").get("speed_cap", 1.5))))
	var m := clampf(attack_par() / t, lo, hi)
	return snappedf(m, 0.05)


func is_perfect() -> bool:
	return unforgiven == 0


func free_mistakes_left() -> int:
	return maxi(0, tolerance + attack_shield - part_unforgiven)


# --- Setup ------------------------------------------------------------------

func _load_part(p: int) -> void:
	part = p
	var w := int(node.get("w", 5))
	var h := int(node.get("h", 5))
	var seed_value := int(node.get("seed", 1)) + p * 7919
	puzzle = _make_puzzle(w, h, seed_value)
	board = BoardState.new(puzzle)
	total_cells += puzzle.cell_count()
	part_unforgiven = 0
	_reset_masks()
	if mods.has("fog"):
		var frac := float(DB.modifier("fog").get("params", {}).get("fraction", 0.2))
		var count := int(round(float(w + h) * frac)) - int(Effects.stat(run, "fog_reduce"))
		_setup_fog(count)
	if Effects.stat(run, "fog_extra") > 0.0:
		_setup_fog(_hidden_count() + int(Effects.stat(run, "fog_extra")) - int(Effects.stat(run, "fog_reduce")))
	if mods.has("inverted"):
		_roll_inverted()
	if mods.has("locked"):
		var lf := float(boss.get("locked_fraction", DB.modifier("locked").get("params", {}).get("fraction", 0.34)))
		_setup_locks(lf)
	if mods.has("rush"):
		var tf := float(boss.get("time_factor", DB.modifier("rush").get("params", {}).get("time_factor", 1.0)))
		time_limit = (float(puzzle.cell_count()) * 1.3 + 25.0) * tf * (1.0 + Effects.stat(run, "timer_mult"))
		time_left = time_limit
	# Start-of-puzzle effects.
	var ctx := {"session": self, "type": node_type(), "cells": puzzle.cell_count()}
	Effects.fire(run, "puzzle_start", ctx)
	var reveal := int(Effects.stat(run, "puzzle_start_reveal"))
	if reveal > 0:
		reveal_random(reveal)
	var hp := int(Effects.stat(run, "hints_per_puzzle"))
	if hp > 0 and p == 0:
		run.hints += hp
	if attack_mode:
		bonus = {}
		fill_streak = 0
		streak_triggers = 0
		streak_forgives = 0
		_apply_start_upgrades()


## Attack puzzles are hidden pictures when the size has any; else random.
func _make_puzzle(w: int, h: int, seed_value: int) -> NonogramPuzzle:
	glyph_id = ""
	var pool: Array = DB.glyphs.get(str(w), []) if attack_mode and w == h else []
	if bool(DB.class_def(run.class_id).get("random_boards", false)):
		pool = []  # The Purist plays classic random puzzles
	if pool.is_empty():
		return PuzzleGenerator.generate(w, h, seed_value, float(node.get("smoothing", 0.5)))
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	var g: Dictionary = pool[r.randi_range(0, pool.size() - 1)]
	for k in 6:
		if str(g.get("id", "")) != last_glyph:
			break
		g = pool[r.randi_range(0, pool.size() - 1)]
	var sol := PackedInt32Array()
	for row in g.get("rows", []):
		for ch in str(row):
			sol.append(1 if ch == "#" else 0)
	glyph_id = str(g.get("id", ""))
	last_glyph = glyph_id
	return NonogramPuzzle.from_solution(w, h, sol)


func _reset_masks() -> void:
	for arr_name in ["hidden_rows", "inverted_rows", "row_done"]:
		var a := PackedByteArray()
		a.resize(puzzle.height)
		a.fill(0)
		set(arr_name, a)
	for arr_name in ["hidden_cols", "inverted_cols", "col_done"]:
		var a := PackedByteArray()
		a.resize(puzzle.width)
		a.fill(0)
		set(arr_name, a)


func _hidden_count() -> int:
	var c := 0
	for v in hidden_rows:
		c += v
	for v in hidden_cols:
		c += v
	return c


## Hides up to `count` clue lines, keeping only hides that leave the puzzle
## solvable by pure logic. Fog can never make a puzzle unfair.
func _setup_fog(count: int) -> void:
	if count <= _hidden_count():
		return
	var lines := []
	for y in puzzle.height:
		if hidden_rows[y] == 0:
			lines.append(Vector2i(0, y))
	for x in puzzle.width:
		if hidden_cols[x] == 0:
			lines.append(Vector2i(1, x))
	for i in range(lines.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: Vector2i = lines[i]
		lines[i] = lines[j]
		lines[j] = t
	var tests := 0
	for l in lines:
		if _hidden_count() >= count or tests > count * 3 + 6:
			break
		var line: Vector2i = l
		tests += 1
		if line.x == 0:
			hidden_rows[line.y] = 1
		else:
			hidden_cols[line.y] = 1
		var r := NonogramSolver.solve(puzzle.width, puzzle.height, puzzle.row_clues, puzzle.col_clues,
				PackedInt32Array(), hidden_rows, hidden_cols)
		if int(r["status"]) != NonogramSolver.Status.SOLVED:
			if line.x == 0:
				hidden_rows[line.y] = 0
			else:
				hidden_cols[line.y] = 0


func _roll_inverted() -> void:
	var frac := float(DB.modifier("inverted").get("params", {}).get("fraction", 0.3))
	inverted_rows.fill(0)
	inverted_cols.fill(0)
	for y in puzzle.height:
		if puzzle.row_clues[y].size() > 1 and rng.randf() < frac:
			inverted_rows[y] = 1
	for x in puzzle.width:
		if puzzle.col_clues[x].size() > 1 and rng.randf() < frac:
			inverted_cols[x] = 1


## Locks at most one cell per row and column (also across repeated Bind
## intents), so every lock can always be opened. A lock opens once the other
## picture cells of its row or column are inked, or the rest of that line is
## fully decided, so the player never has to cross out empty cells.
func _setup_locks(fraction: float) -> void:
	var count := maxi(1, int(round(float(mini(puzzle.width, puzzle.height)) * fraction)))
	var used_rows := {}
	var used_cols := {}
	for i in board.locked.size():
		if board.locked[i] == 1:
			used_rows[i / puzzle.width] = true
			used_cols[i % puzzle.width] = true
	var rows := range(puzzle.height)
	var cols := range(puzzle.width)
	_shuffle(rows)
	_shuffle(cols)
	var placed := 0
	for y in rows:
		if placed >= count:
			break
		if used_rows.has(y):
			continue
		for x in cols:
			if used_cols.has(x):
				continue
			var i := puzzle.index(int(x), int(y))
			if board.cells[i] != BoardState.UNKNOWN or special.has(i) or bonus.has(i):
				continue
			if puzzle.solution[i] == 1 and not _lock_openable(i):
				continue
			board.locked[i] = 1
			used_rows[y] = true
			used_cols[x] = true
			placed += 1
			break


## A locked picture cell needs another picture cell in its row or column,
## otherwise the "ink the rest of the line" rule could never open it.
func _lock_openable(i: int) -> bool:
	var x := i % puzzle.width
	var y := i / puzzle.width
	for xx in puzzle.width:
		if xx != x and puzzle.solution[y * puzzle.width + xx] == 1:
			return true
	for yy in puzzle.height:
		if yy != y and puzzle.solution[yy * puzzle.width + x] == 1:
			return true
	return false


## True when every other picture cell of the line through `i` is inked.
func _line_inked(i: int, is_row: bool) -> bool:
	var x := i % puzzle.width
	var y := i / puzzle.width
	var others := 0
	var n := puzzle.width if is_row else puzzle.height
	for k in n:
		var j := (y * puzzle.width + k) if is_row else (k * puzzle.width + x)
		if j == i or puzzle.solution[j] == 0:
			continue
		others += 1
		if board.cells[j] != BoardState.FILLED:
			return false
	return others > 0


func _shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: Variant = arr[i]
		arr[i] = arr[j]
		arr[j] = t


# --- Player actions --------------------------------------------------------

func begin_stroke() -> void:
	board.begin_stroke()


func end_stroke() -> void:
	board.end_stroke()


## action: "fill" | "mark" | "unmark"
func act(i: int, action: String) -> int:
	if finished or paused or i < 0 or i >= board.cells.size():
		return Result.NONE
	if board.is_locked(i):
		return Result.BLOCKED
	var c := board.get_cell(i)
	if mode != null and attack_mode:
		var mr := mode.act(i, action)
		if mr >= 0:
			return mr
	match action:
		"fill":
			if c != BoardState.UNKNOWN:
				return Result.NONE
			if attack_mode:
				# No feedback until the attack is submitted.
				board.set_cell(i, BoardState.FILLED)
				cells_changed.emit([i])
				_check_locks()
				_track_streak(puzzle.solution[i] == 1)
				return Result.CHANGED
			if puzzle.solution[i] == 1:
				board.set_cell(i, BoardState.FILLED)
				cells_filled += 1
				run.add_stat("cells_filled", 1)
				var mult := 1.0 + Effects.stat(run, "cell_score_mult")
				score_gained += int(10.0 * mult)
				cells_changed.emit([i])
				Effects.fire(run, "correct_fill", {"session": self})
				_after_change(i)
				return Result.CHANGED
			board.set_cell(i, BoardState.ERROR, false)
			cells_changed.emit([i])
			_on_mistake(i)
			if not finished:
				_check_locks()
			return Result.MISTAKE
		"mark":
			if c != BoardState.UNKNOWN:
				return Result.NONE
			board.set_cell(i, BoardState.MARKED)
			cells_changed.emit([i])
			_check_locks()
			return Result.CHANGED
		"unfill":
			if c != BoardState.FILLED or not attack_mode or bonus.has(i):
				return Result.NONE
			board.set_cell(i, BoardState.UNKNOWN)
			cells_changed.emit([i])
			return Result.CHANGED
		"unmark":
			if c != BoardState.MARKED or bonus.has(i):
				return Result.NONE
			board.set_cell(i, BoardState.UNKNOWN)
			cells_changed.emit([i])
			return Result.CHANGED
	return Result.NONE


func undo() -> bool:
	if finished:
		return false
	var changed := board.undo()
	if changed.is_empty():
		return false
	# Lines may no longer be complete if a fill was undone.
	for i in changed:
		var x: int = i % puzzle.width
		var y: int = i / puzzle.width
		if row_done[y] == 1 and not board.row_complete(y):
			row_done[y] = 0
		if col_done[x] == 1 and not board.col_complete(x):
			col_done[x] = 0
	cells_changed.emit(changed)
	return true


func _after_change(i: int) -> void:
	if attack_mode:
		_check_locks()
		return
	var x := i % puzzle.width
	var y := i / puzzle.width
	_check_line(true, y)
	_check_line(false, x)
	_check_locks()
	if not finished and not paused and board.is_solved():
		_complete_part()


func _check_line(is_row: bool, idx: int) -> void:
	if finished:
		return
	var done := row_done if is_row else col_done
	if done[idx] == 1:
		return
	var complete := board.row_complete(idx) if is_row else board.col_complete(idx)
	if not complete:
		return
	if is_row:
		row_done[idx] = 1
	else:
		col_done[idx] = 1
	var auto := []
	var n := puzzle.width if is_row else puzzle.height
	for k in n:
		var i := idx * puzzle.width + k if is_row else k * puzzle.width + idx
		if board.cells[i] == BoardState.UNKNOWN:
			board.set_cell(i, BoardState.MARKED, false)
			auto.append(i)
		if board.locked[i] == 1 and puzzle.solution[i] == 0:
			board.locked[i] = 0
	if not auto.is_empty():
		cells_changed.emit(auto)
	score_gained += 25
	if line_time_bonus > 0.0 and time_limit > 0.0:
		time_left += line_time_bonus
	line_completed.emit(is_row, idx)
	Effects.fire(run, "line_complete", {"session": self})


func _check_locks() -> void:
	var opened := []
	for i in board.locked.size():
		if board.locked[i] == 0:
			continue
		var x := i % puzzle.width
		var y := i / puzzle.width
		var row_ok := true
		for xx in puzzle.width:
			var j := y * puzzle.width + xx
			if j != i and board.cells[j] == BoardState.UNKNOWN:
				row_ok = false
				break
		var col_ok := true
		if not row_ok:
			for yy in puzzle.height:
				var j := yy * puzzle.width + x
				if j != i and board.cells[j] == BoardState.UNKNOWN:
					col_ok = false
					break
		if row_ok or col_ok or _line_inked(i, true) or _line_inked(i, false):
			board.locked[i] = 0
			opened.append(i)
	if not opened.is_empty():
		cells_unlocked.emit(opened)


func _on_mistake(i: int) -> void:
	mistakes += 1
	run.add_stat("mistakes", 1)
	if forgive_charges > 0:
		forgive_charges -= 1
		mistake_made.emit(i, false, true)
		toast.emit("Mistake forgiven", "good")
		return
	unforgiven += 1
	part_unforgiven += 1
	var pen := part_unforgiven > tolerance
	mistake_made.emit(i, pen, false)
	Effects.fire(run, "mistake", {"session": self})
	if pen:
		penalized += 1
		lose_hearts(heart_cost, "Mistake")


func lose_hearts(n: int, reason: String) -> void:
	if finished:
		return
	run.hearts -= n
	run.add_stat("hearts_lost", n)
	toast.emit("%s: -%d heart%s" % [reason, n, "" if n == 1 else "s"], "bad")
	if run.hearts <= 0:
		var ctx := {"session": self}
		Effects.fire(run, "would_die", ctx)
		if bool(ctx.get("revived", false)):
			toast.emit("Phoenix Feather! Revived", "good")
	resources_changed.emit()
	if run.hearts <= 0:
		run.hearts = 0
		finished = true
		success = false
		failed.emit()


# --- Help -------------------------------------------------------------------

func use_hint() -> bool:
	if finished or paused or run.hints <= 0:
		return false
	# 0) In attack mode, a wrong fill is the most valuable thing to point out.
	if attack_mode:
		for i in board.cells.size():
			if board.cells[i] == BoardState.FILLED and puzzle.solution[i] == 0:
				board.set_cell(i, BoardState.UNKNOWN, false)
				_spend_hint()
				cells_changed.emit([i])
				hint_shown.emit(true, i / puzzle.width, [i])
				toast.emit("Hint: one of your fills was wrong", "info")
				return true
	# 1) A wrong X mark is the most valuable thing to point out.
	for i in board.cells.size():
		if board.cells[i] == BoardState.MARKED and puzzle.solution[i] == 1:
			board.set_cell(i, BoardState.UNKNOWN, false)
			_spend_hint()
			cells_changed.emit([i])
			hint_shown.emit(true, i / puzzle.width, [i])
			toast.emit("Hint: one of your X marks was wrong", "info")
			return true
	# 2) Find a line where pure logic reveals something new.
	var know := board.knowledge()
	var lines := []
	for y in puzzle.height:
		if row_done[y] == 0:
			lines.append(Vector2i(0, y))
	for x in puzzle.width:
		if col_done[x] == 0:
			lines.append(Vector2i(1, x))
	_shuffle(lines)
	var empty_line := Vector2i(-1, -1)
	var empty_cells := []
	for l in lines:
		var line: Vector2i = l
		var r := NonogramSolver.deduce_line(puzzle, know, line.x == 0, line.y)
		var fills: Array = r["fills"]
		if not fills.is_empty():
			var i: int = fills[rng.randi_range(0, fills.size() - 1)]
			_spend_hint()
			hint_shown.emit(line.x == 0, line.y, [i])
			_reveal_cell(i)
			return true
		var empties: Array = r["empties"]
		if empty_cells.is_empty() and not empties.is_empty():
			empty_line = line
			empty_cells = empties
	if not empty_cells.is_empty():
		_spend_hint()
		for i in empty_cells:
			board.set_cell(int(i), BoardState.MARKED, false)
		cells_changed.emit(empty_cells)
		hint_shown.emit(empty_line.x == 0, empty_line.y, empty_cells)
		_check_locks()
		return true
	# 3) Fallback: reveal any correct cell.
	var any := _unfilled_solution_cells()
	if any.is_empty():
		return false
	_spend_hint()
	var c: int = any[rng.randi_range(0, any.size() - 1)]
	hint_shown.emit(true, c / puzzle.width, [c])
	_reveal_cell(c)
	return true


func _spend_hint() -> void:
	run.hints -= 1
	hints_used += 1
	run.add_stat("hints_used", 1)
	resources_changed.emit()


func _unfilled_solution_cells() -> Array:
	var out := []
	for i in board.cells.size():
		if puzzle.solution[i] == 1 and board.cells[i] != BoardState.FILLED:
			out.append(i)
	return out


func _reveal_cell(i: int) -> void:
	if finished:
		return
	board.locked[i] = 0
	board.set_cell(i, BoardState.FILLED, false)
	cells_changed.emit([i])
	_after_change(i)


func reveal_random(count: int) -> void:
	for k in count:
		var cells := _unfilled_solution_cells()
		if cells.is_empty() or finished:
			return
		_reveal_cell(int(cells[rng.randi_range(0, cells.size() - 1)]))


func mark_random_line_empties() -> void:
	var rows := []
	for y in puzzle.height:
		if row_done[y] == 0:
			rows.append(y)
	_shuffle(rows)
	for y in rows:
		var changed := []
		for x in puzzle.width:
			var i := puzzle.index(x, int(y))
			if puzzle.solution[i] == 0 and board.cells[i] == BoardState.UNKNOWN:
				board.set_cell(i, BoardState.MARKED, false)
				changed.append(i)
		if not changed.is_empty():
			cells_changed.emit(changed)
			_check_locks()
			return


func solve_random_line() -> void:
	var lines := []
	for y in puzzle.height:
		if row_done[y] == 0:
			lines.append(Vector2i(0, y))
	for x in puzzle.width:
		if col_done[x] == 0:
			lines.append(Vector2i(1, x))
	if lines.is_empty():
		return
	var line: Vector2i = lines[rng.randi_range(0, lines.size() - 1)]
	var n := puzzle.width if line.x == 0 else puzzle.height
	hint_shown.emit(line.x == 0, line.y, [])
	for k in n:
		if finished:
			return
		var i := line.y * puzzle.width + k if line.x == 0 else k * puzzle.width + line.y
		if puzzle.solution[i] == 1 and board.cells[i] != BoardState.FILLED:
			_reveal_cell(i)


func use_consumable(slot: int) -> bool:
	if finished or slot < 0 or slot >= run.consumables.size():
		return false
	var id := str(run.consumables[slot])
	var d: Dictionary = DB.consumable(id)
	if str(d.get("needs", "")) == "timer" and time_limit <= 0.0:
		toast.emit("No timer to extend here", "info")
		return false
	run.consumables.remove_at(slot)
	Effects.execute(run, d, {"session": self}, str(d.get("name", "")))
	toast.emit("Used %s" % str(d.get("name", id)), "good")
	resources_changed.emit()
	return true


# --- Time -------------------------------------------------------------------

func tick(delta: float) -> void:
	if finished or paused:
		return
	elapsed += delta
	attack_elapsed += delta
	run.add_stat("time", delta)
	if mode != null and attack_mode and not awaiting_next:
		mode.tick(delta)
		if finished:
			return
	if time_limit > 0.0:
		time_left -= delta
		if attack_mode and time_left <= 0.0:
			time_left = 0.0
			time_up.emit()
		elif time_left <= 0.0:
			time_left = 30.0 * (1.0 + Effects.stat(run, "timer_mult"))
			lose_hearts(1, "Time's up")
	if trickster_interval > 0.0:
		trickster_timer -= delta
		if trickster_timer <= 0.0:
			trickster_timer = trickster_interval
			_roll_inverted()
			clues_changed.emit()
			toast.emit("%s reshuffles the reversed clues!" % str(boss.get("name", "The Trickster")), "boss")


# --- Completion ----------------------------------------------------------------

func _complete_part() -> void:
	var auto := []
	for i in board.cells.size():
		if board.cells[i] == BoardState.UNKNOWN:
			board.set_cell(i, BoardState.MARKED, false)
			auto.append(i)
		board.locked[i] = 0
	for y in puzzle.height:
		row_done[y] = 1
	for x in puzzle.width:
		col_done[x] = 1
	if not auto.is_empty():
		cells_changed.emit(auto)
	run.add_stat("puzzles_solved", 1)
	if part + 1 < parts:
		paused = true
		part_completed.emit(part)
	else:
		finished = true
		success = true
		completed.emit()


## Called by the UI after the part-complete celebration.
func next_part() -> void:
	paused = false
	_load_part(part + 1)
	clues_changed.emit()
	cells_changed.emit([])
	resources_changed.emit()


# --- Attack mode -------------------------------------------------------------

func _setup_enemy() -> void:
	var type := node_type()
	var expected := float(puzzle.filled_count())
	var mult := float(DB.combat_for("hp_attacks", type, 1.3))
	mult *= float(DB.difficulty(run.difficulty).get("hp_mult", 1.0)) if not run.difficulty.is_empty() else 1.0
	if mode != null:
		mult *= mode.hp_mult()
	var hp := int(ceil(expected * mult * (1.0 + DB.combat_num("hp_per_stage", 0.08) * float(run.stage))))
	var name := ""
	if is_boss():
		name = str(boss.get("name", "Boss"))
	else:
		var names: Variant = DB.combat_for("enemy_names", type, [])
		if names is Array and not (names as Array).is_empty():
			name = str((names as Array)[rng.randi_range(0, (names as Array).size() - 1)])
		else:
			name = "Ink Blot"
	var traits := _roll_traits(type)
	var patience := int(DB.combat_for("patience", type, 3)) + int(Effects.stat(run, "patience_bonus"))
	for t in traits:
		patience += int(DB.combat.get("enemy_traits", {}).get(t, {}).get("patience", 0))
	enemy = {"name": name, "hp": maxi(1, hp), "max_hp": maxi(1, hp), "traits": traits,
		"patience": maxi(1, patience), "lash": int(DB.combat_for("lash_hearts", type, 1)) * heart_cost,
		"lash_warded": false}


## Rolls this enemy's traits from trait_count[type][stage] (fractional part =
## chance of one more), using the encounter's own seed so it's reproducible.
func _roll_traits(type: String) -> Array:
	var counts: Variant = DB.combat_for("trait_count", type, [0])
	if not (counts is Array) or (counts as Array).is_empty():
		return []
	var arr: Array = counts
	var expected := float(arr[mini(run.stage, arr.size() - 1)])
	var n := int(floor(expected))
	var r := RandomNumberGenerator.new()
	r.seed = int(node.get("seed", 1)) * 31 + 17
	if r.randf() < expected - float(n):
		n += 1
	var pool: Array = DB.combat.get("enemy_traits", {}).keys()
	pool.sort()
	var out := []
	while out.size() < n and not pool.is_empty():
		var t: String = pool[r.randi_range(0, pool.size() - 1)]
		pool.erase(t)
		out.append(t)
	return out


func has_trait(id: String) -> bool:
	return (enemy.get("traits", []) as Array).has(id)


func trait_def(id: String) -> Dictionary:
	return DB.combat.get("enemy_traits", {}).get(id, {})


## Armor after the run's armor piercing.
func enemy_armor() -> int:
	if not has_trait("armored"):
		return 0
	var d := trait_def("armored")
	var a := int(d.get("armor", 3)) + int(d.get("armor_per_stage", 1)) * run.stage
	return maxi(0, a - int(Effects.stat(run, "armor_pierce")))


## Attacks left before the enemy starts lashing out (0 = enraged).
func patience_left() -> int:
	return maxi(0, int(enemy.get("patience", 3)) - attack_no)


## Human-readable trait description with numbers filled in.
func trait_text(id: String) -> String:
	var d := trait_def(id)
	var txt := str(d.get("desc", ""))
	txt = txt.replace("{armor}", str(enemy_armor()))
	txt = txt.replace("{regen_pct}", str(int(round(float(d.get("regen", 0.12)) * 100.0))))
	return txt


## Armor this attack, including a Harden intent.
func attack_armor() -> int:
	var a := enemy_armor()
	if intent == "harden":
		a += int(DB.combat_num("harden_armor", 3)) + int(DB.combat_num("harden_per_stage", 1)) * run.stage
	return a


func intent_def() -> Dictionary:
	return DB.combat.get("intents", {}).get(intent, {})


func intent_text() -> String:
	var t := str(intent_def().get("desc", ""))
	var h := int(DB.combat_num("harden_armor", 3)) + int(DB.combat_num("harden_per_stage", 1)) * run.stage
	return t.replace("{harden}", str(h))


## Start-of-attack setup: blessing carry-overs, the enemy's intent and special cells.
func _begin_attack() -> void:
	attack_shield = next_shield
	attack_floor = next_floor
	attack_damage_bonus = next_damage
	next_shield = 0
	next_floor = 0.0
	next_damage = 0.0
	intent = ""
	special = {}
	if mode != null:
		mode.begin_attack()
	if not extras_enabled:
		return
	_roll_intent()
	match intent:
		"fog":
			_setup_fog(_hidden_count() + 1)
		"bind":
			_setup_locks(0.2)
	_roll_special()
	if next_cells > 0:
		var cells := _free_solution_cells()
		_shuffle(cells)
		_place(cells.slice(0, next_cells), "#2f5d8a", "Ink Drop")
		next_cells = 0


func _roll_intent() -> void:
	var weights: Dictionary = DB.combat.get("intent_weights", {}).get(node_type(), DB.combat.get("intent_weights", {}).get("puzzle", {}))
	var r := RandomNumberGenerator.new()
	r.seed = int(node.get("seed", 1)) * 13 + attack_no * 101 + 5
	var total := 0.0
	var keys: Array = weights.keys()
	keys.sort()
	for k in keys:
		total += float(weights[k])
	var roll := r.randf() * total
	for k in keys:
		roll -= float(weights[k])
		if roll <= 0.0:
			intent = str(k)
			return
	intent = "watch"


func _roll_special() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = int(node.get("seed", 1)) * 7 + attack_no * 31 + 11
	var free := []
	for i in board.cells.size():
		if not bonus.has(i) and board.cells[i] == BoardState.UNKNOWN:
			free.append(i)
	for kind in ["gold", "seal"]:
		var n := int(DB.combat.get("special_cells", {}).get(kind, {}).get("count", 1)) + int(Effects.stat(run, "extra_" + kind))
		for k in n:
			if free.is_empty():
				return
			var idx: int = free[r.randi_range(0, free.size() - 1)]
			free.erase(idx)
			special[idx] = kind


## Records how the player is playing (feeds style-matched offers and feats).
func _track_style(res: Dictionary, par: float) -> void:
	run.add_stat("style_attacks", 1)
	var dmg := int(res["damage"])
	run.add_stat("damage_dealt", maxi(0, dmg))
	run.stats["best_hit"] = maxi(int(run.stats.get("best_hit", 0)), dmg)
	run.add_stat("cells_correct", int(res["correct"]))
	if bool(res["killed"]):
		run.add_stat("enemies_defeated", 1)
		if node_type() == "elite" or node_type() == "challenge":
			run.add_stat("elites_defeated", 1)
	if bool(res["perfect"]):
		var ms := int(float(res["time"]) * 1000.0)
		var prev := int(run.stats.get("fastest_perfect_ms", 0))
		if prev <= 0 or ms < prev:
			run.stats["fastest_perfect_ms"] = ms
	run.stats["style_speed_sum"] = float(run.stats.get("style_speed_sum", 0.0)) + float(res["speed"])
	if float(res["time"]) > par:
		run.add_stat("style_slow", 1)
	if bool(res["perfect"]):
		run.add_stat("perfect_attacks", 1)
		if float(res["time"]) > par:
			run.add_stat("patient_perfects", 1)
	var hi := DB.combat_num("speed_max", 2.0) + Effects.stat(run, "speed_cap_bonus")
	if float(res["speed"]) >= hi - 0.01 and int(res["correct"]) > 0 and Effects.stat(run, "fixed_speed") <= 0.0:
		run.add_stat("max_speed_attacks", 1)
	if int(res.get("gold", 0)) > 0:
		run.add_stat("style_gold", 1)
	run.add_stat("streak_triggers", streak_triggers)
	run.stats["max_coins"] = maxi(int(run.stats.get("max_coins", 0)), run.coins)


func _apply_blessing(b: Dictionary) -> void:
	var v: float = float(b.get("value", 1))
	match str(b.get("effect", "")):
		"heal":
			run.hearts = mini(run.max_hearts(), run.hearts + int(v))
		"hint_coins":
			run.hints += int(v)
			run.coins += 5
			coins_gained += 5
		"coins":
			run.coins += int(v)
			coins_gained += int(v)
		"hint":
			run.hints += int(v)
		"next_damage":
			next_damage += v
		"next_shield":
			next_shield += int(v)
		"next_cells":
			next_cells += int(v)
		"next_floor":
			next_floor = maxf(next_floor, v)
		"stun":
			enemy["patience"] = int(enemy.get("patience", 3)) + int(v)
		"calm":
			enemy["calm"] = true
		"fight_damage":
			fight_mult += v
		"strip_trait":
			var tr: Array = enemy.get("traits", [])
			if not tr.is_empty():
				tr.remove_at(rng.randi_range(0, tr.size() - 1))
				enemy["traits"] = tr
		"lumens":
			run.stats["star_lumens"] = int(run.stats.get("star_lumens", 0)) + int(v)
	resources_changed.emit()


## An immediate mistake from a class mode (a mine, a mite bite...).
func mode_mistake(i: int, label: String) -> void:
	if finished:
		return
	mistakes += 1
	unforgiven += 1
	part_unforgiven += 1
	run.add_stat("mistakes", 1)
	var pen := part_unforgiven > tolerance + attack_shield
	mistake_made.emit(i, pen, false)
	if pen:
		penalized += 1
		lose_hearts(heart_cost, label)
	else:
		toast.emit("%s Shield -1" % label, "info")
		resources_changed.emit()


func enemy_alive() -> bool:
	return int(enemy.get("hp", 0)) > 0


## Scores the current board as an attack. Wrong fills are revealed (ERROR),
## damage is dealt, and wrong fills count as mistakes (hearts past the shield). The UI shows
## the result, then calls conclude_attack().
func submit() -> Dictionary:
	if finished or awaiting_next or not attack_mode:
		return {}
	var correct := 0
	var wrong := 0
	var total := 0
	var errs := []
	for i in board.cells.size():
		var sol := puzzle.solution[i] == 1
		if sol:
			total += 1
		if board.cells[i] == BoardState.FILLED:
			if sol:
				correct += 1
			else:
				wrong += 1
				board.set_cell(i, BoardState.ERROR, false)
				errs.append(i)
	var par := attack_par()
	var speed := speed_multiplier()
	var forgiven := mini(wrong, forgive_charges)
	forgive_charges -= forgiven
	# Flat damage: cells, then upgrade bonuses.
	var per_cell := 1.0 + Effects.stat(run, "damage_per_cell")
	var free_cells := 0
	for k in bonus:
		var bi := int(k)
		if board.cells[bi] == BoardState.FILLED and puzzle.solution[bi] == 1:
			free_cells += 1
	var exact := exact_lines()
	var extras := []
	var fc_dmg := Effects.stat(run, "free_cell_damage")
	if fc_dmg > 0.0 and free_cells > 0:
		extras.append({"label": "Gilded cells x%d" % free_cells, "amount": fc_dmg * free_cells})
	var st_dmg := Effects.stat(run, "streak_damage")
	if st_dmg > 0.0 and streak_triggers > 0:
		extras.append({"label": "Combo x%d" % streak_triggers, "amount": st_dmg * streak_triggers})
	var ln_dmg := Effects.stat(run, "line_damage")
	if ln_dmg > 0.0 and exact > 0:
		extras.append({"label": "Exact lines x%d" % exact, "amount": ln_dmg * exact})
	if mode != null:
		extras.append_array(mode.extras())
	var cd := Effects.stat(run, "coin_damage")
	if cd > 0.0 and run.coins >= 10:
		extras.append({"label": "Golden coins", "amount": cd * float(run.coins / 10)})
	var thorns := Effects.stat(run, "thorns")
	if thorns > 0.0 and wrong > 0:
		var blocked := mini(wrong - forgiven, maxi(0, tolerance + attack_shield - part_unforgiven))
		if blocked > 0:
			extras.append({"label": "Thorns x%d" % blocked, "amount": thorns * blocked})
	var flat := 0.0
	for e in extras:
		flat += float(e["amount"])
	var base_f := maxf(0.0, float(correct) * per_cell - float(wrong - forgiven) + flat)
	var base := int(round(base_f))
	var perfect := wrong == 0 and correct == total
	var dmg_mult := 1.0 + Effects.stat(run, "damage_mult")
	if perfect:
		dmg_mult *= 1.0 + Effects.stat(run, "perfect_damage_mult")
	dmg_mult *= 1.0 + Effects.stat(run, "fight_momentum") * float(attack_no)
	dmg_mult *= (1.0 + fight_mult) * (1.0 + attack_damage_bonus)
	if mode != null:
		dmg_mult *= mode.damage_mult()
	var calm := 0.0
	var calm_rate := Effects.stat(run, "calm_damage")
	if calm_rate > 0.0:
		calm = minf(DB.combat_num("calm_cap", 0.6) + Effects.stat(run, "calm_cap"), calm_rate * attack_elapsed)
		dmg_mult *= 1.0 + calm
	if speed >= 2.0:
		dmg_mult *= 1.0 + Effects.stat(run, "swift_burst")
	dmg_mult *= 1.0 + Effects.stat(run, "hint_damage") * float(run.hints)
	var rd := Effects.stat(run, "rounded_damage")
	if rd > 0.0:
		dmg_mult *= 1.0 + rd * float(run.tag_counts().size())
	dmg_mult *= 1.0 + Effects.stat(run, "blessing_damage") * float(int(run.stats.get("blessings", 0)))
	if intent == "brace" and not perfect:
		dmg_mult *= 0.5
	# Special cells: Vermilion Seals crit, Gold Leaf pays coins.
	var crit := 1.0
	var gold_coins := 0
	for k in special:
		var si := int(k)
		if board.cells[si] == BoardState.FILLED and puzzle.solution[si] == 1:
			if special[k] == "seal":
				crit += float(DB.combat.get("special_cells", {}).get("seal", {}).get("crit", 0.5))
			elif special[k] == "gold":
				var gd: Dictionary = DB.combat.get("special_cells", {}).get("gold", {})
				gold_coins += int(gd.get("coins", 3)) + int(gd.get("coins_per_stage", 1)) * run.stage
	dmg_mult *= crit
	if gold_coins > 0:
		run.coins += gold_coins
		coins_gained += gold_coins
	var warded := has_trait("warded") and attack_no == 0
	if warded:
		dmg_mult *= float(trait_def("warded").get("first_hit", 0.5))
	var raw := int(round(base_f * speed * dmg_mult))
	var armor := attack_armor()
	var damage := maxi(0, raw - armor)
	var near := Effects.stat(run, "near_blessing") > 0.0 and wrong == 0 and total - correct <= 1
	var blessing: Dictionary = DB.blessings.get(glyph_id, {}) if (perfect or near) and extras_enabled and not glyph_id.is_empty() else {}
	var burn := 0
	if str(blessing.get("effect", "")) == "burn":
		burn = int(round(float(damage) * float(blessing.get("value", 0.25))))
		damage += burn
	var hp_before := int(enemy.get("hp", 0))
	enemy["hp"] = maxi(0, hp_before - damage)
	mistakes += wrong
	unforgiven += wrong - forgiven
	cells_filled += correct
	score_gained += damage * 10
	attack_par_total += par
	run.add_stat("cells_filled", correct)
	if wrong > 0:
		run.add_stat("mistakes", wrong)
	var res := {
		"attack": attack_no + 1, "correct": correct, "wrong": wrong, "total": total,
		"base": base, "per_cell": per_cell, "extras": extras, "free_cells": free_cells,
		"forgiven": forgiven, "time": attack_elapsed, "par": par, "speed": speed, "bonus": dmg_mult,
		"damage": damage, "hp_before": hp_before, "hp_after": int(enemy["hp"]),
		"perfect": perfect, "killed": int(enemy["hp"]) <= 0,
		"hearts_lost": 0, "shielded": 0, "player_dead": false,
		"raw": raw, "armor": mini(armor, raw), "warded": warded, "regen": 0, "lash": 0,
		"mistake_weight": 1,
		"glyph": glyph_id, "blessing": blessing, "burn": burn, "crit": crit, "gold": gold_coins,
		"intent": intent, "mend": 0, "calm": calm,
	}
	paused = true
	awaiting_next = true
	if not errs.is_empty():
		cells_changed.emit(errs)
	if res["killed"]:
		run.add_stat("puzzles_solved", 1)
	# Enemies never attack: wrong fills are mistakes, and mistakes beyond the
	# free-mistake shield cost hearts.
	var counted := wrong - forgiven
	if has_trait("thorny") and Effects.stat(run, "thorn_ward") <= 0.0:
		counted *= 2
		res["mistake_weight"] = 2
	part_unforgiven += counted
	var over := maxi(0, counted - (tolerance + attack_shield))
	res["shielded"] = counted - over
	if over > 0:
		var lost := over * heart_cost
		penalized += over
		res["hearts_lost"] = lost
		res["mistake_hearts"] = lost
		run.add_stat("hearts_lost", lost)
		run.hearts -= lost
		if run.hearts <= 0:
			var ctx := {"session": self}
			Effects.fire(run, "would_die", ctx)
			if bool(ctx.get("revived", false)):
				res["revived"] = true
		if run.hearts <= 0:
			run.hearts = 0
			res["player_dead"] = true
	if wrong > 0:
		Effects.fire(run, "mistake", {"session": self})
	if mode != null:
		mode.after_submit(res)
	if not blessing.is_empty():
		var times := 2 if Effects.stat(run, "double_blessing") > 0.0 else 1
		for k in times:
			_apply_blessing(blessing)
		run.add_stat("blessings", 1)
		var bc := int(Effects.stat(run, "blessing_coins"))
		if bc > 0:
			run.coins += bc
			coins_gained += bc
	if res["killed"]:
		var hpf := int(Effects.stat(run, "heal_per_fight"))
		if hpf > 0:
			run.hearts = mini(run.max_hearts(), run.hearts + hpf)
			res["healed"] = hpf
	_track_style(res, par)
	# A surviving enemy may regenerate, and lashes out once its patience is spent.
	if not res["killed"] and not res["player_dead"]:
		if intent == "mend":
			var mh := mini(int(ceil(float(enemy["max_hp"]) * 0.15)), int(enemy["max_hp"]) - int(enemy["hp"]))
			enemy["hp"] = int(enemy["hp"]) + mh
			res["mend"] = mh
			res["hp_after"] = int(enemy["hp"])
		if has_trait("regenerating"):
			var heal := int(ceil(float(enemy["max_hp"]) * float(trait_def("regenerating").get("regen", 0.12))))
			heal = mini(heal, int(enemy["max_hp"]) - int(enemy["hp"]))
			enemy["hp"] = int(enemy["hp"]) + heal
			res["regen"] = heal
			res["hp_after"] = int(enemy["hp"])
		if attack_no + 1 >= int(enemy.get("patience", 3)) and bool(enemy.get("calm", false)):
			enemy["calm"] = false
			res["calmed"] = true
		elif attack_no + 1 >= int(enemy.get("patience", 3)):
			var lash := int(enemy.get("lash", 1))
			if Effects.stat(run, "lash_ward") > 0.0 and not bool(enemy.get("lash_warded", false)):
				enemy["lash_warded"] = true
				lash = maxi(0, lash - 1)
				res["lash_warded"] = true
			res["lash"] = lash
			if lash > 0:
				run.add_stat("hearts_lost", lash)
				run.hearts -= lash
				res["hearts_lost"] = int(res["hearts_lost"]) + lash
				if run.hearts <= 0:
					var ctx2 := {"session": self}
					Effects.fire(run, "would_die", ctx2)
					if bool(ctx2.get("revived", false)):
						res["revived"] = true
				if run.hearts <= 0:
					run.hearts = 0
					res["player_dead"] = true
	resources_changed.emit()
	last_attack = res
	return res


## Called by the UI once the attack result has been shown.
func conclude_attack() -> void:
	if not awaiting_next:
		return
	if bool(last_attack.get("player_dead", false)) or run.hearts <= 0:
		awaiting_next = false
		finished = true
		success = false
		failed.emit()
	elif bool(last_attack.get("killed", false)):
		awaiting_next = false
		finished = true
		success = true
		completed.emit()
	else:
		next_attack()


## Loads a fresh puzzle for the next attack. The UI runs the countdown and
## unpauses the session when it ends.
func next_attack() -> void:
	awaiting_next = false
	attack_no += 1
	attack_elapsed = 0.0
	paused = true
	_load_part(attack_no)
	_begin_attack()
	clues_changed.emit()
	cells_changed.emit([])
	resources_changed.emit()


# --- Upgrade board effects -----------------------------------------------------

## Board-affecting upgrade definitions owned by the run, with stack counts.
func _board_defs() -> Array:
	var out := []
	for uid in run.upgrades:
		var d: Dictionary = DB.upgrade(str(uid))
		if d.has("board"):
			out.append({"def": d, "count": int(run.upgrades[uid])})
	for rid in run.relics:
		var d: Dictionary = DB.relic(str(rid))
		if d.has("board"):
			out.append({"def": d, "count": 1})
	return out


func _apply_start_upgrades() -> void:
	for e in _board_defs():
		var d: Dictionary = e["def"]
		var n: int = e["count"]
		var b: Dictionary = d["board"]
		var col := str(d.get("color", "#4f86e8"))
		var label := str(d.get("name", ""))
		if b.has("start_overlap"):
			_place(_overlap_cells(), col, label)
		if b.has("start_line"):
			for k in n:
				_place(_biggest_line(str(b["start_line"]) == "row"), col, label)
		if b.has("start_block"):
			for k in n:
				_place(_longest_block(), col, label)
		if b.has("start_corners"):
			var corners := []
			for i in [0, puzzle.width - 1, puzzle.cell_count() - puzzle.width, puzzle.cell_count() - 1]:
				if puzzle.solution[i] == 1:
					corners.append(i)
			_place(corners, col, label)
		if b.has("start_reveal"):
			var cells := _free_solution_cells()
			_shuffle(cells)
			_place(cells.slice(0, int(b["start_reveal"]) * n), col, label)
		if b.has("start_empty_line"):
			for k in int(b["start_empty_line"]) * n:
				_place_marks_random_row(col, label)


## Fills the given cells (only empty, correct ones) as free upgrade cells.
func _place(cells: Array, color: String, label: String) -> Array:
	var placed := []
	for c in cells:
		var i := int(c)
		if puzzle.solution[i] != 1 or board.cells[i] == BoardState.FILLED:
			continue
		board.locked[i] = 0
		board.set_cell(i, BoardState.FILLED, false)
		bonus[i] = color
		placed.append(i)
	if not placed.is_empty():
		cells_changed.emit(placed)
		_check_locks()
		bonus_placed.emit(placed, color, label)
	return placed


func _place_marks_random_row(color: String, label: String) -> void:
	var rows := []
	for y in puzzle.height:
		for x in puzzle.width:
			var i := puzzle.index(x, y)
			if puzzle.solution[i] == 0 and board.cells[i] == BoardState.UNKNOWN:
				rows.append(y)
				break
	if rows.is_empty():
		return
	var y: int = rows[rng.randi_range(0, rows.size() - 1)]
	var placed := []
	for x in puzzle.width:
		var i := puzzle.index(x, y)
		if puzzle.solution[i] == 0 and board.cells[i] == BoardState.UNKNOWN:
			board.set_cell(i, BoardState.MARKED, false)
			bonus[i] = color
			placed.append(i)
	cells_changed.emit(placed)
	_check_locks()
	bonus_placed.emit(placed, color, label)


func _free_solution_cells() -> Array:
	var out := []
	for i in board.cells.size():
		if puzzle.solution[i] == 1 and board.cells[i] == BoardState.UNKNOWN:
			out.append(i)
	return out


## Unfilled solution cells of the line with the largest clue sum.
func _biggest_line(is_row: bool) -> Array:
	var best := -1
	var best_idx := -1
	var n := puzzle.height if is_row else puzzle.width
	for k in n:
		var cl: PackedInt32Array = puzzle.row_clues[k] if is_row else puzzle.col_clues[k]
		var sum := 0
		for v in cl:
			sum += v
		var cells := _line_cells(is_row, k)
		var open := 0
		for i in cells:
			if puzzle.solution[i] == 1 and board.cells[i] != BoardState.FILLED:
				open += 1
		if open > 0 and sum > best:
			best = sum
			best_idx = k
	return _line_cells(is_row, best_idx) if best_idx >= 0 else []


func _line_cells(is_row: bool, k: int) -> Array:
	var out := []
	var n := puzzle.width if is_row else puzzle.height
	for j in n:
		out.append(puzzle.index(j, k) if is_row else puzzle.index(k, j))
	return out


## Cells of the longest single block (row or column) not yet fully filled.
func _longest_block() -> Array:
	var best := []
	for is_row in [true, false]:
		var n := puzzle.height if is_row else puzzle.width
		for k in n:
			var run_cells := []
			for i in _line_cells(is_row, k) + [-1]:
				if i >= 0 and puzzle.solution[i] == 1:
					run_cells.append(i)
					continue
				var open := false
				for c in run_cells:
					if board.cells[c] != BoardState.FILLED:
						open = true
				if open and run_cells.size() > best.size():
					best = run_cells.duplicate()
				run_cells = []
	return best


## Cells provable from each line's clue alone on an empty board.
func _overlap_cells() -> Array:
	var out := []
	for is_row in [true, false]:
		var n := puzzle.height if is_row else puzzle.width
		for k in n:
			if (is_row and hidden_rows[k] == 1) or (not is_row and hidden_cols[k] == 1):
				continue
			var cells := _line_cells(is_row, k)
			var line := PackedInt32Array()
			for i in cells:
				line.append(LineSolver.UNKNOWN)
			var cl: PackedInt32Array = puzzle.row_clues[k] if is_row else puzzle.col_clues[k]
			var r := LineSolver.solve_line(line, cl)
			for j in r.size():
				if r[j] == LineSolver.FILLED and not out.has(cells[j]):
					out.append(cells[j])
	return out


## Streak upgrades: every N correct fills in a row places free correct cells.
func _track_streak(correct: bool) -> void:
	if not correct:
		if streak_forgives < int(Effects.stat(run, "streak_forgive")):
			streak_forgives += 1
		else:
			fill_streak = 0
		return
	_bump_streak(0)


func _bump_streak(depth: int) -> void:
	fill_streak += 1
	if depth > 12:
		return
	var reduce := int(Effects.stat(run, "streak_reduce"))
	var chain := Effects.stat(run, "streak_chain") > 0.0
	for e in _board_defs():
		var d: Dictionary = e["def"]
		var st: Variant = d["board"].get("streak", null)
		if not (st is Dictionary):
			continue
		var every := maxi(2, int(st.get("every", 5)) - reduce)
		if fill_streak % every != 0:
			continue
		var cells := _free_solution_cells()
		_shuffle(cells)
		var want := int(st.get("cells", 1)) + int(e["count"]) - 1
		var placed := _place(cells.slice(0, want), str(d.get("color", "#5ec98a")), str(d.get("name", "")))
		if placed.is_empty():
			continue
		streak_triggers += 1
		if chain:
			for k in placed.size():
				_bump_streak(depth + 1)


## Rows + columns whose filled cells exactly match the solution right now.
func exact_lines() -> int:
	var n := 0
	for y in puzzle.height:
		if line_exact(true, y):
			n += 1
	for x in puzzle.width:
		if line_exact(false, x):
			n += 1
	return n


func line_exact(is_row: bool, k: int) -> bool:
	for i in _line_cells(is_row, k):
		var filled: bool = board.cells[i] == BoardState.FILLED
		if filled != (puzzle.solution[i] == 1):
			return false
	return true


# --- Persistence -------------------------------------------------------------

func to_save() -> Dictionary:
	return {
		"part": part, "puzzle": puzzle.to_dict(), "board": board.to_dict(),
		"mistakes": mistakes, "unforgiven": unforgiven, "part_unforgiven": part_unforgiven,
		"penalized": penalized, "forgive_charges": forgive_charges, "hints_used": hints_used,
		"elapsed": elapsed, "time_limit": time_limit, "time_left": time_left,
		"trickster_timer": trickster_timer, "score_gained": score_gained, "cells_filled": cells_filled,
		"total_cells": total_cells,
		"hidden_rows": Array(hidden_rows), "hidden_cols": Array(hidden_cols),
		"inverted_rows": Array(inverted_rows), "inverted_cols": Array(inverted_cols),
		"row_done": Array(row_done), "col_done": Array(col_done),
		"rng_state": str(rng.state),
		"attack_mode": attack_mode, "enemy": enemy, "attack_no": attack_no,
		"attack_elapsed": attack_elapsed, "attack_par_total": attack_par_total,
		"awaiting_next": awaiting_next, "last_attack": last_attack,
		"bonus": bonus, "fill_streak": fill_streak, "streak_triggers": streak_triggers,
		"streak_forgives": streak_forgives,
		"extras_enabled": extras_enabled, "glyph_id": glyph_id, "last_glyph": last_glyph, "special": special,
		"intent": intent, "fight_mult": fight_mult, "next_damage": next_damage, "next_shield": next_shield,
		"next_cells": next_cells, "next_floor": next_floor, "attack_shield": attack_shield,
		"attack_floor": attack_floor, "attack_damage_bonus": attack_damage_bonus,
		"mode": mode.to_save() if mode != null else {},
	}


## Restores an in-progress encounter without re-firing start effects.
func resume(p_run: RunState, p_node: Dictionary, s: Dictionary) -> void:
	run = p_run
	node = p_node
	var node_mods: Array = node.get("mods", [])
	mods = node_mods.duplicate()
	var bid := str(node.get("boss", ""))
	boss = DB.boss(bid) if not bid.is_empty() else {}
	parts = maxi(1, int(node.get("parts", 1)))
	tolerance = 0 if mods.has("fragile") else run.tolerance()
	heart_cost = 2 if mods.has("heavy") else 1
	line_time_bonus = float(boss.get("line_time_bonus", 0))
	trickster_interval = float(boss.get("trickster_interval", 0))
	part = int(s.get("part", 0))
	puzzle = NonogramPuzzle.from_dict(s.get("puzzle", {}))
	board = BoardState.new(puzzle)
	board.load_dict(s.get("board", {}))
	mistakes = int(s.get("mistakes", 0))
	unforgiven = int(s.get("unforgiven", 0))
	part_unforgiven = int(s.get("part_unforgiven", 0))
	penalized = int(s.get("penalized", 0))
	forgive_charges = int(s.get("forgive_charges", 0))
	hints_used = int(s.get("hints_used", 0))
	elapsed = float(s.get("elapsed", 0.0))
	time_limit = float(s.get("time_limit", 0.0))
	time_left = float(s.get("time_left", 0.0))
	trickster_timer = float(s.get("trickster_timer", trickster_interval))
	score_gained = int(s.get("score_gained", 0))
	cells_filled = int(s.get("cells_filled", 0))
	total_cells = int(s.get("total_cells", puzzle.cell_count()))
	hidden_rows = _mask_from(s.get("hidden_rows", []), puzzle.height)
	hidden_cols = _mask_from(s.get("hidden_cols", []), puzzle.width)
	inverted_rows = _mask_from(s.get("inverted_rows", []), puzzle.height)
	inverted_cols = _mask_from(s.get("inverted_cols", []), puzzle.width)
	row_done = _mask_from(s.get("row_done", []), puzzle.height)
	col_done = _mask_from(s.get("col_done", []), puzzle.width)
	attack_mode = bool(s.get("attack_mode", attack_mode))
	if attack_mode:
		parts = 1
	enemy = s.get("enemy", {})
	attack_no = int(s.get("attack_no", 0))
	attack_elapsed = float(s.get("attack_elapsed", 0.0))
	attack_par_total = float(s.get("attack_par_total", 0.0))
	awaiting_next = bool(s.get("awaiting_next", false))
	last_attack = s.get("last_attack", {})
	bonus = {}
	var bsrc: Dictionary = s.get("bonus", {})
	for k in bsrc:
		bonus[int(k)] = str(bsrc[k])
	fill_streak = int(s.get("fill_streak", 0))
	streak_triggers = int(s.get("streak_triggers", 0))
	streak_forgives = int(s.get("streak_forgives", 0))
	extras_enabled = bool(s.get("extras_enabled", true))
	glyph_id = str(s.get("glyph_id", ""))
	last_glyph = str(s.get("last_glyph", ""))
	special = {}
	var sp: Dictionary = s.get("special", {})
	for k in sp:
		special[int(k)] = str(sp[k])
	intent = str(s.get("intent", ""))
	fight_mult = float(s.get("fight_mult", 0.0))
	next_damage = float(s.get("next_damage", 0.0))
	next_shield = int(s.get("next_shield", 0))
	next_cells = int(s.get("next_cells", 0))
	next_floor = float(s.get("next_floor", 0.0))
	attack_shield = int(s.get("attack_shield", 0))
	attack_floor = float(s.get("attack_floor", 0.0))
	attack_damage_bonus = float(s.get("attack_damage_bonus", 0.0))
	if attack_mode:
		mode = ClassMode.create(str(DB.class_def(run.class_id).get("mode", "")), self)
		if mode != null:
			mode.load_save(s.get("mode", {}))
	if attack_mode and enemy.is_empty():
		_setup_enemy()
	rng.seed = int(node.get("seed", 1)) + 7
	var st := str(s.get("rng_state", ""))
	if st.is_valid_int():
		rng.state = st.to_int()
	resumed = true


func _mask_from(src: Array, n: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(n)
	out.fill(0)
	if src.size() == n:
		for i in n:
			out[i] = int(src[i])
	return out
