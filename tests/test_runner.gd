extends Node
## Headless test suite. Run with:
##   godot --headless --path . res://tests/test_runner.tscn
## Exits with code 0 when every test passes, 1 otherwise.

var _failures := 0
var _passes := 0
var _current := ""


func _ready() -> void:
	var tests := [
		"test_line_solver_basics",
		"test_line_solver_contradiction",
		"test_generator_valid_and_unique",
		"test_generator_deterministic",
		"test_bruteforce_uniqueness_small",
		"test_board_undo",
		"test_session_solve_and_mistakes",
		"test_fog_keeps_puzzle_solvable",
		"test_locks_unlock",
		"test_hint_progress",
		"test_save_roundtrip",
		"test_attack_damage_and_mistakes",
		"test_attack_speed_multiplier",
		"test_attack_defeats_enemy",
		"test_attack_resume",
		"test_full_run_completes",
	]
	for t in tests:
		_current = t
		var before := _failures
		call(t)
		if _failures == before:
			_passes += 1
			print("  PASS  ", t)
		else:
			print("  FAIL  ", t)
	print("\n%d passed, %d failed" % [_passes, _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func check(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		push_error("[%s] %s" % [_current, msg])
		print("      assertion failed: ", msg)


func _pa(a: Array) -> PackedInt32Array:
	var p := PackedInt32Array()
	for v in a:
		p.append(int(v))
	return p


# --- Core -----------------------------------------------------------------------

func test_line_solver_basics() -> void:
	var U := LineSolver.UNKNOWN
	var F := LineSolver.FILLED
	var E := LineSolver.EMPTY
	var r := LineSolver.solve_line(_pa([U, U, U, U, U]), _pa([5]))
	check(r == _pa([F, F, F, F, F]), "full block")
	r = LineSolver.solve_line(_pa([U, U, U, U, U]), _pa([3]))
	check(r == _pa([U, U, F, U, U]), "overlap of 3 in 5")
	r = LineSolver.solve_line(_pa([U, U, U, U, U]), _pa([]))
	check(r == _pa([E, E, E, E, E]), "empty clue")
	r = LineSolver.solve_line(_pa([U, U, U, U, U]), _pa([2, 2]))
	check(r == _pa([F, F, E, F, F]), "2 2 in 5 (unique fit)")
	r = LineSolver.solve_line(_pa([U, U, U, U, U, U]), _pa([3, 1]))
	check(r == _pa([U, F, F, U, U, U]), "3 1 in 6 overlap")
	r = LineSolver.solve_line(_pa([F, U, U, U, U]), _pa([2]))
	check(r == _pa([F, F, E, E, E]), "anchored block")
	check(LineSolver.clues_for(_pa([1, 1, 0, 1, 0, 1, 1, 1])) == _pa([2, 1, 3]), "clues_for")


func test_line_solver_contradiction() -> void:
	var F := LineSolver.FILLED
	var U := LineSolver.UNKNOWN
	check(LineSolver.solve_line(_pa([F, F, F, U]), _pa([2])).is_empty(), "too many filled")
	check(LineSolver.solve_line(_pa([U, U]), _pa([3])).is_empty(), "block longer than line")


func test_generator_valid_and_unique() -> void:
	for size in [5, 7, 10, 12, 15]:
		for k in 6:
			var w: int = size
			var h: int = size + (k % 2)
			var p := PuzzleGenerator.generate(w, h, 1000 + k * 31 + size, 0.4 if k % 2 == 0 else 0.0)
			check(p.matches_clues(p.solution), "solution matches clues %dx%d" % [w, h])
			var r := NonogramSolver.solve(w, h, p.row_clues, p.col_clues)
			check(int(r["status"]) == NonogramSolver.Status.SOLVED, "logic-solvable %dx%d seed %d" % [w, h, k])
			var g: PackedInt32Array = r["grid"]
			check(g == p.solution, "unique solution equals generated %dx%d" % [w, h])
			check(p.filled_count() > 0, "not empty")


func test_generator_deterministic() -> void:
	var a := PuzzleGenerator.generate(10, 10, 424242, 0.5)
	var b := PuzzleGenerator.generate(10, 10, 424242, 0.5)
	check(a.solution == b.solution, "same seed gives same puzzle")
	var c := PuzzleGenerator.generate(10, 10, 424243, 0.5)
	check(a.solution != c.solution, "different seed differs")


func test_bruteforce_uniqueness_small() -> void:
	for k in 8:
		var p := PuzzleGenerator.generate(4, 4, 77 + k, 0.3)
		var count := 0
		for bits in 1 << 16:
			var g := PackedInt32Array()
			g.resize(16)
			for i in 16:
				g[i] = (bits >> i) & 1
			if p.matches_clues(g):
				count += 1
				if count > 1:
					break
		check(count == 1, "4x4 puzzle %d has exactly one solution (found %d)" % [k, count])


func test_board_undo() -> void:
	var p := PuzzleGenerator.generate(5, 5, 5, 0.5)
	var b := BoardState.new(p)
	b.begin_stroke()
	b.set_cell(0, BoardState.MARKED)
	b.set_cell(1, BoardState.MARKED)
	b.end_stroke()
	b.begin_stroke()
	b.set_cell(2, BoardState.MARKED)
	b.end_stroke()
	b.undo()
	check(b.cells[2] == BoardState.UNKNOWN and b.cells[1] == BoardState.MARKED, "undo last stroke only")
	b.undo()
	check(b.cells[0] == BoardState.UNKNOWN and b.cells[1] == BoardState.UNKNOWN, "undo grouped stroke")
	check(not b.can_undo(), "stack empty")


# --- Game logic -------------------------------------------------------------------

func _new_run(class_id: String = "apprentice") -> RunState:
	return RunState.create(class_id, "standard", 0, 12345, MetaProfile.new())


func _node(w: int, h: int, mods: Array = [], type: String = "puzzle") -> Dictionary:
	return {"type": type, "w": w, "h": h, "mods": mods, "boss": "", "parts": 1, "seed": 9876 + w * 13 + h, "smoothing": 0.5}


func test_session_solve_and_mistakes() -> void:
	var run := _new_run()
	var s := PuzzleSession.new()
	s.attack_mode = false
	s.start(run, _node(7, 7))
	var done := [false]
	s.completed.connect(func() -> void: done[0] = true)
	# Make tolerance + 1 mistakes: the last should cost a heart.
	var hearts := run.hearts
	var wrong := []
	for i in s.puzzle.cell_count():
		if s.puzzle.solution[i] == 0:
			wrong.append(i)
	for k in s.tolerance + 1:
		check(s.act(wrong[k], "fill") == PuzzleSession.Result.MISTAKE, "wrong fill is a mistake")
	check(run.hearts == hearts - 1, "only mistakes beyond tolerance cost hearts")
	check(not s.is_perfect(), "not perfect after mistakes")
	for i in s.puzzle.cell_count():
		if s.puzzle.solution[i] == 1:
			s.act(i, "fill")
	check(done[0], "completed signal fired")
	check(s.finished and s.success, "session finished successfully")


func test_fog_keeps_puzzle_solvable() -> void:
	for k in 5:
		var run := _new_run()
		var s := PuzzleSession.new()
		var n := _node(10, 10, ["fog"])
		n["seed"] = 555 + k
		s.start(run, n)
		var hidden := s._hidden_count()
		check(hidden > 0, "fog hid some clues")
		var r := NonogramSolver.solve(10, 10, s.puzzle.row_clues, s.puzzle.col_clues, PackedInt32Array(), s.hidden_rows, s.hidden_cols)
		check(int(r["status"]) == NonogramSolver.Status.SOLVED, "still solvable with fog")


func test_locks_unlock() -> void:
	var run := _new_run()
	var s := PuzzleSession.new()
	s.attack_mode = false
	s.start(run, _node(8, 8, ["locked"]))
	var locked := []
	for i in s.board.locked.size():
		if s.board.locked[i] == 1:
			locked.append(i)
	check(not locked.is_empty(), "some cells locked")
	check(s.act(locked[0], "fill") == PuzzleSession.Result.BLOCKED, "locked cells can't be touched")
	# Solve everything reachable; locks must open so the puzzle can finish.
	for pass_i in 3:
		for i in s.puzzle.cell_count():
			if s.finished:
				break
			if s.puzzle.solution[i] == 1:
				s.act(i, "fill")
			else:
				s.act(i, "mark")
	check(s.finished and s.success, "puzzle with locks can be completed")


func test_hint_progress() -> void:
	var run := _new_run()
	run.hints = 999
	var s := PuzzleSession.new()
	s.attack_mode = false
	s.start(run, _node(10, 10))
	var guard := 0
	while not s.finished and guard < 400:
		guard += 1
		check(s.use_hint(), "hint always makes progress")
		if _failures > 0:
			return
	check(s.finished, "hints alone can solve the puzzle")


func test_save_roundtrip() -> void:
	var run := _new_run("scholar")
	RunGenerator.begin_stage(run)
	run.relics.append("golden_pencil")
	run.coins = 77
	var s := PuzzleSession.new()
	run.current_node = run.map[0][0]
	s.start(run, run.current_node)
	for i in 5:
		if s.puzzle.solution[i] == 1:
			s.act(i, "fill")
	run.phase = "puzzle"
	run.puzzle_save = s.to_save()
	var text := JSON.stringify(run.to_dict())
	var back := RunState.from_dict(DB.normalize(JSON.parse_string(text)))
	check(back.coins == 77 and back.relics.has("golden_pencil"), "run fields restored")
	check(back.map.size() == run.map.size(), "map restored")
	check(back.rng().state == run.rng().state, "rng state restored exactly")
	var s2 := PuzzleSession.new()
	s2.resume(back, back.current_node, back.puzzle_save)
	check(s2.puzzle.solution == s.puzzle.solution, "puzzle restored")
	check(s2.board.cells == s.board.cells, "board restored")


## Plays an entire standard run with a perfect "bot" and checks it can be won.
func test_full_run_completes() -> void:
	var run := _new_run()
	RunGenerator.begin_stage(run)
	var guard := 0
	while guard < 200:
		guard += 1
		var opts: Array = run.map[run.step]
		var node: Dictionary = opts[0]
		run.current_node = node
		var type := str(node["type"])
		if type in ["puzzle", "elite", "boss"]:
			var s := PuzzleSession.new()
			s.start(run, node)
			var rounds := _bot_fight(s, 1.0)
			check(s.success, "bot defeated %s in %d attacks" % [type, rounds])
			Rewards.settle(run, s)
			if type == "boss":
				run.add_stat("stages_cleared", 1)
				if run.is_final_stage():
					break
				run.stage += 1
				RunGenerator.begin_stage(run)
				continue
			var offers := RunGenerator.roll_upgrade_choices(run, 3) if type == "puzzle" else RunGenerator.roll_relic_choices(run, 3, "elite")
			if not offers.is_empty():
				if type == "puzzle":
					run.add_upgrade(str(offers[0]))
				else:
					run.add_relic(str(offers[0]))
		elif type == "shop":
			var shop := Shop.build(run)
			Shop.buy(run, shop, "relics", 0)
		else:
			EventLogic.resolve(run, DB.event_def(str(node.get("event", ""))), 0)
		run.step += 1
	check(run.stage == RunState.STANDARD_STAGES - 1, "reached final stage (stage %d)" % run.stage)
	check(int(run.stats["bosses_defeated"]) == RunState.STANDARD_STAGES, "defeated all bosses")
	check(run.hearts > 0, "bot survived")
	check(run.coins >= 0, "coins non-negative")


# --- Attack loop -------------------------------------------------------------

## Perfect bot: each attack fills the solution in `time_factor` x par, submits.
func _bot_fight(s: PuzzleSession, time_factor: float) -> int:
	var rounds := 0
	while not s.finished and rounds < 60:
		rounds += 1
		s.paused = false  # the UI countdown would unpause
		for i in s.puzzle.cell_count():
			if s.puzzle.solution[i] == 1:
				s.act(i, "fill")
		s.attack_elapsed = s.attack_par() * time_factor
		s.submit()
		s.conclude_attack()
	return rounds


func test_attack_damage_and_mistakes() -> void:
	var run := _new_run()
	run.hearts = 5
	var s := PuzzleSession.new()
	s.start(run, _node(7, 7))
	check(s.attack_mode and s.enemy_alive(), "fight starts with a live enemy")
	var wrong := []
	var correct := 0
	for i in s.puzzle.cell_count():
		if s.puzzle.solution[i] == 1:
			check(s.act(i, "fill") == PuzzleSession.Result.CHANGED, "fill accepted")
			correct += 1
		elif wrong.size() < s.tolerance + 2:
			check(s.act(i, "fill") == PuzzleSession.Result.CHANGED, "wrong fill gives no instant feedback")
			wrong.append(i)
	check(s.mistakes == 0, "no mistakes before submit")
	check(s.act(wrong[0], "unfill") == PuzzleSession.Result.CHANGED, "can clear a filled cell")
	check(s.act(wrong[0], "fill") == PuzzleSession.Result.CHANGED, "and refill it")
	s.attack_elapsed = s.attack_par()
	var hp := int(s.enemy["hp"])
	var res := s.submit()
	check(int(res["correct"]) == correct and int(res["wrong"]) == wrong.size(), "counts correct and wrong cells")
	check(is_equal_approx(float(res["speed"]), 1.0), "speed x1 at par (got %s)" % str(res["speed"]))
	check(int(res["damage"]) == correct - wrong.size(), "damage = correct - wrong at par")
	check(int(s.enemy["hp"]) == maxi(0, hp - int(res["damage"])), "enemy took the damage")
	check(s.board.cells[wrong[0]] == BoardState.ERROR, "wrong cells revealed")
	check(s.mistakes == wrong.size(), "each wrong cell is a mistake")
	check(int(res["hearts_lost"]) == 2, "mistakes past the shield cost hearts (lost %d)" % int(res["hearts_lost"]))
	check(run.hearts == 3, "hearts reduced")
	check(s.awaiting_next and s.paused, "waits for the UI after an attack")
	check(s.act(0, "fill") == PuzzleSession.Result.NONE, "board locked while showing result")
	s.conclude_attack()
	if not s.finished:
		check(s.attack_no == 1 and not s.awaiting_next, "next attack loaded")
		check(s.free_mistakes_left() == s.tolerance, "shield refreshes each attack")


func test_attack_speed_multiplier() -> void:
	var run := _new_run()
	var s := PuzzleSession.new()
	s.start(run, _node(10, 10))
	var par := s.attack_par()
	check(is_equal_approx(s.speed_multiplier(par), 1.0), "x1 at par")
	check(is_equal_approx(s.speed_multiplier(par / 2.0), 2.0), "x2 at half par")
	check(is_equal_approx(s.speed_multiplier(par * 100.0), 0.5), "clamped at x0.5")
	check(is_equal_approx(s.speed_multiplier(0.01), 3.0), "clamped at x3")


func test_attack_defeats_enemy() -> void:
	for type in ["puzzle", "elite", "boss"]:
		var run := _new_run()
		var s := PuzzleSession.new()
		var n := _node(7, 7, [], type)
		if type == "boss":
			n["boss"] = DB.bosses.keys()[0]
		s.start(run, n)
		var done := [false]
		s.completed.connect(func() -> void: done[0] = true)
		var rounds := _bot_fight(s, 1.0)
		check(done[0] and s.success, "%s defeated" % type)
		check(rounds >= 1 and rounds <= 6, "%s took a sensible number of attacks (%d)" % [type, rounds])
		check(run.hearts == run.max_hearts(), "perfect play costs no hearts")
		var summary := Rewards.settle(run, s)
		check(int(summary["coins"]) > 0, "rewards paid")
		check(bool(summary["perfect"]), "perfect fight")


func test_attack_resume() -> void:
	var run := _new_run()
	var s := PuzzleSession.new()
	s.start(run, _node(8, 8, [], "elite"))
	for i in 10:
		if s.puzzle.solution[i] == 1:
			s.act(i, "fill")
	s.attack_elapsed = 12.0
	s.submit()
	var save: Variant = JSON.parse_string(JSON.stringify(s.to_save()))
	var s2 := PuzzleSession.new()
	s2.resume(run, s.node, DB.normalize(save))
	check(s2.attack_mode and s2.awaiting_next, "attack state restored")
	check(int(s2.enemy["hp"]) == int(s.enemy["hp"]) and str(s2.enemy["name"]) == str(s.enemy["name"]), "enemy restored")
	check(int(s2.last_attack["damage"]) == int(s.last_attack["damage"]), "last attack restored")
	s2.conclude_attack()
	check(s2.attack_no == 1, "continues with the next attack after resume")
