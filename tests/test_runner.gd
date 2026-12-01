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
		"test_difficulty_sizes",
		"test_streak_free_cells",
		"test_streak_chain_and_forgive",
		"test_start_upgrades",
		"test_damage_upgrades",
		"test_speed_upgrades",
		"test_bonus_save_roundtrip",
		"test_full_run_each_difficulty",
		"test_patience_lash",
		"test_traits",
		"test_war_drum",
		"test_balance_simulation",
		"test_class_upgrades",
		"test_icons_valid",
		"test_glyph_puzzles",
		"test_blessings",
		"test_intents",
		"test_special_cells",
		"test_purist_random_boards",
		"test_sapper_mode",
		"test_tinkerer_mode",
		"test_survivor_mode",
		"test_mode_classes_full_runs",
		"test_mode_classes_cost_lumens",
		"test_style_sets",
		"test_adaptive_offers",
		"test_signatures_and_masterworks",
		"test_class_levels_and_feats",
		"test_deliberate_and_new_classes",
		"test_run_length",
		"test_achievements",
		"test_run_history_and_stats",
		"test_styles",
		"test_locks_always_openable",
		"test_online_sync",
	]
	for t in tests:
		_current = t
		var before := _failures
		printerr("  RUN   ", t)
		var t0 := Time.get_ticks_msec()
		await call(t)
		printerr("  DONE  %s  %.1fs" % [t, (Time.get_ticks_msec() - t0) / 1000.0])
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
	var s := _quiet_session()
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
		var s := _quiet_session()
		var n := _node(10, 10, ["fog"])
		n["seed"] = 555 + k
		s.start(run, n)
		var hidden := s._hidden_count()
		check(hidden > 0, "fog hid some clues")
		var r := NonogramSolver.solve(10, 10, s.puzzle.row_clues, s.puzzle.col_clues, PackedInt32Array(), s.hidden_rows, s.hidden_cols)
		check(int(r["status"]) == NonogramSolver.Status.SOLVED, "still solvable with fog")


func test_locks_unlock() -> void:
	var run := _new_run()
	var s := _quiet_session()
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
	var s := _quiet_session()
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
	var s := _quiet_session()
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
	var s2 := _quiet_session()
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
			var rounds := _bot_fight(s, 0.5)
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
var _sim_seconds := 0.0


func _bot_fight(s: PuzzleSession, time_factor: float) -> int:
	var rounds := 0
	while not s.finished and rounds < 60:
		rounds += 1
		_sim_seconds += 7.0 + s.attack_par() * time_factor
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
	var s := _quiet_session()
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
	var s := _quiet_session()
	s.start(run, _node(10, 10))
	var par := s.attack_par()
	check(is_equal_approx(s.speed_multiplier(par), 1.0), "x1 at par")
	check(is_equal_approx(s.speed_multiplier(par / 2.0), 2.0), "x2 at half par")
	check(is_equal_approx(s.speed_multiplier(par * 100.0), DB.combat_num("speed_min", 0.75)), "clamped at the speed floor")
	check(is_equal_approx(s.speed_multiplier(0.01), DB.combat_num("speed_max", 2.5)), "clamped at the speed cap")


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
		var rounds := _bot_fight(s, 0.5)
		check(done[0] and s.success, "%s defeated" % type)
		check(rounds >= 1 and rounds <= 8, "%s took a sensible number of attacks (%d)" % [type, rounds])
		if type == "puzzle":
			check(run.hearts == run.max_hearts(), "fast perfect play costs no hearts")
		var summary := Rewards.settle(run, s)
		check(int(summary["coins"]) > 0, "rewards paid")
		check(bool(summary["perfect"]), "perfect fight")


func test_attack_resume() -> void:
	var run := _new_run()
	var s := _quiet_session()
	s.start(run, _node(8, 8, [], "elite"))
	for i in 10:
		if s.puzzle.solution[i] == 1:
			s.act(i, "fill")
	s.attack_elapsed = 12.0
	s.submit()
	var save: Variant = JSON.parse_string(JSON.stringify(s.to_save()))
	var s2 := _quiet_session()
	s2.resume(run, s.node, DB.normalize(save))
	check(s2.attack_mode and s2.awaiting_next, "attack state restored")
	check(int(s2.enemy["hp"]) == int(s.enemy["hp"]) and str(s2.enemy["name"]) == str(s.enemy["name"]), "enemy restored")
	check(int(s2.last_attack["damage"]) == int(s.last_attack["damage"]), "last attack restored")
	s2.conclude_attack()
	check(s2.attack_no == 1, "continues with the next attack after resume")


# --- Difficulty + upgrades -----------------------------------------------------

func _run_with(difficulty: String, ups: Array = []) -> RunState:
	var run := _new_run()
	run.difficulty = difficulty
	for u in ups:
		run.add_upgrade(str(u))
	return run


func test_difficulty_sizes() -> void:
	for d in ["easy", "hard", "hardest"]:
		var run := _run_with(d)
		var want := int(DB.difficulty(d).get("size", 0))
		check(want == {"easy": 4, "hard": 5, "hardest": 6}[d], "%s size %d" % [d, want])
		for stage in 4:
			run.stage = stage
			RunGenerator.begin_stage(run)
			for opts in run.map:
				for node in opts:
					if str(node["type"]) in ["puzzle", "elite", "boss"]:
						check(int(node["w"]) == want and int(node["h"]) == want, "%s %s is %dx%d" % [d, node["type"], node["w"], node["h"]])
	# Small grids still produce unique, line-solvable puzzles.
	for size in [4, 5, 6]:
		for k in 30:
			var p := PuzzleGenerator.generate(size, size, 1000 + k * 31 + size, 0.5)
			var r := NonogramSolver.solve(size, size, p.row_clues, p.col_clues)
			check(int(r["status"]) == NonogramSolver.Status.SOLVED, "%dx%d puzzle %d unique" % [size, size, k])
			check(p.filled_count() > 0, "puzzle not empty")


func _solution_cells(s: PuzzleSession) -> Array:
	var out := []
	for i in s.puzzle.cell_count():
		if s.puzzle.solution[i] == 1 and s.board.cells[i] == BoardState.UNKNOWN:
			out.append(i)
	return out


func test_streak_free_cells() -> void:
	var run := _run_with("hardest", ["ink_momentum"])
	var s := _quiet_session()
	s.start(run, _node(6, 6))
	var placed := []
	s.bonus_placed.connect(func(idx: Array, color: String, _l: String) -> void:
		placed.append_array(idx)
		check(color == str(DB.upgrade("ink_momentum")["color"]), "free cell uses upgrade color"))
	var cells := _solution_cells(s)
	check(cells.size() >= 6, "enough cells for a streak")
	for k in 4:
		s.act(cells[k], "fill")
	check(placed.is_empty(), "no free cell before 5 in a row")
	s.act(cells[4], "fill")
	check(placed.size() == 1, "5 correct in a row -> 1 free cell (got %d)" % placed.size())
	check(s.puzzle.solution[placed[0]] == 1 and s.board.cells[placed[0]] == BoardState.FILLED, "free cell is correct and filled")
	check(s.bonus.has(placed[0]), "free cell tracked as upgrade cell")
	check(s.act(placed[0], "unfill") == PuzzleSession.Result.NONE, "free cells can't be removed")
	# A wrong fill breaks the streak.
	var wrong := -1
	for i in s.puzzle.cell_count():
		if s.puzzle.solution[i] == 0 and s.board.cells[i] == BoardState.UNKNOWN:
			wrong = i
			break
	s.act(wrong, "fill")
	check(s.fill_streak == 0, "wrong fill resets streak")


func test_streak_chain_and_forgive() -> void:
	var run := _run_with("hardest", ["hot_streak", "chain_ink", "sure_footing"])
	var s := _quiet_session()
	s.start(run, _node(6, 6))
	var cells := _solution_cells(s)
	var wrong := -1
	for i in s.puzzle.cell_count():
		if s.puzzle.solution[i] == 0:
			wrong = i
			break
	s.act(cells[0], "fill")
	s.act(wrong, "fill")
	check(s.fill_streak == 1, "first wrong fill forgiven by Sure Footing")
	var before := s.bonus.size()
	s.act(cells[1], "fill")
	s.act(cells[2], "fill")
	# Streak hit 3 -> free cell; with Chain Ink that cell counts too.
	check(s.bonus.size() > before, "hot streak placed a free cell")
	check(s.fill_streak >= 4, "chain ink counts free cells toward the streak (%d)" % s.fill_streak)
	check(s.streak_triggers >= 1, "trigger counted")


func test_start_upgrades() -> void:
	var run := _run_with("hardest", ["line_reader", "overlap_sense", "empty_eye", "cornerstone", "head_start", "big_brush"])
	var s := _quiet_session()
	s.start(run, _node(6, 6))
	check(not s.bonus.is_empty(), "start upgrades placed cells")
	for k in s.bonus:
		var i := int(k)
		if s.board.cells[i] == BoardState.FILLED:
			check(s.puzzle.solution[i] == 1, "upgrade fills are always correct")
		elif s.board.cells[i] == BoardState.MARKED:
			check(s.puzzle.solution[i] == 0, "upgrade X marks are always correct")
	# Line Reader: the row with the biggest clue is complete.
	var best := -1
	var best_y := 0
	for y in s.puzzle.height:
		var sum := 0
		for v in s.puzzle.row_clues[y]:
			sum += v
		if sum > best:
			best = sum
			best_y = y
	for x in s.puzzle.width:
		var i := s.puzzle.index(x, best_y)
		if s.puzzle.solution[i] == 1:
			check(s.board.cells[i] == BoardState.FILLED, "line reader filled the biggest row")
	# Every new attack re-applies them.
	s.attack_elapsed = s.attack_par()
	s.submit()
	s.conclude_attack()
	if not s.finished:
		check(not s.bonus.is_empty(), "start upgrades apply on the next attack too")


func test_damage_upgrades() -> void:
	var plain := _bot_damage([])
	check(_bot_damage(["sharp_nib"]) > plain, "Sharp Nib adds damage")
	check(_bot_damage(["heavy_ink"]) > plain, "Heavy Ink adds damage")
	check(_bot_damage(["line_breaker"]) > plain, "Line Breaker adds damage")
	check(_bot_damage(["perfect_strike"]) >= plain * 2 - 1, "Perfect Strike doubles perfect attacks")
	check(_bot_damage(["head_start", "gilded_cells"]) > _bot_damage(["head_start"]), "Gilded Cells boosts free cells")


## Damage of one perfect attack at par time with the given upgrades.
func _bot_damage(ups: Array) -> int:
	var run := _run_with("hardest", ups)
	var s := _quiet_session()
	s.start(run, _node(6, 6))
	for i in s.puzzle.cell_count():
		if s.puzzle.solution[i] == 1:
			s.act(i, "fill")
	s.attack_elapsed = s.attack_par()
	return int(s.submit()["damage"])


func test_speed_upgrades() -> void:
	var run := _run_with("hard", ["steady_pace", "adrenaline", "patience"])
	var s := _quiet_session()
	s.start(run, _node(5, 5))
	check(s.speed_multiplier(9999.0) >= 1.0, "Steady Pace floors speed at x1")
	check(is_equal_approx(s.speed_multiplier(0.01), DB.combat_num("speed_max", 2.5) + 1.0), "Adrenaline raises the cap by 1")
	var run2 := _run_with("hard")
	var s2 := _quiet_session()
	s2.start(run2, _node(5, 5))
	check(s.attack_par() > s2.attack_par(), "Patience lengthens par")


func test_bonus_save_roundtrip() -> void:
	var run := _run_with("hard", ["head_start"])
	var s := _quiet_session()
	s.start(run, _node(5, 5))
	check(not s.bonus.is_empty(), "head start placed a cell")
	var save: Variant = JSON.parse_string(JSON.stringify(s.to_save()))
	var s2 := _quiet_session()
	s2.resume(run, s.node, DB.normalize(save))
	check(s2.bonus.size() == s.bonus.size(), "upgrade cells restored")
	for k in s.bonus:
		check(s2.bonus.has(int(k)) and str(s2.bonus[int(k)]) == str(s.bonus[k]), "upgrade cell color restored")


func test_full_run_each_difficulty() -> void:
	for d in ["easy", "hard", "hardest"]:
		var run := _run_with(d)
		RunGenerator.begin_stage(run)
		var guard := 0
		while guard < 200:
			guard += 1
			var node: Dictionary = run.map[run.step][0]
			run.current_node = node
			var type := str(node["type"])
			if type in ["puzzle", "elite", "boss"]:
				var s := PuzzleSession.new()
				s.start(run, node)
				var rounds := _bot_fight(s, 0.5)
				check(s.success, "%s: bot beat %s" % [d, type])
				check(rounds <= 20, "%s: %s took %d attacks" % [d, type, rounds])
				Rewards.settle(run, s)
				if type == "boss":
					if run.is_final_stage():
						break
					run.stage += 1
					RunGenerator.begin_stage(run)
					continue
				var offers := RunGenerator.roll_upgrade_choices(run, 3)
				if not offers.is_empty():
					run.add_upgrade(str(offers[0]))
			elif type == "shop":
				Shop.buy(run, Shop.build(run), "relics", 0)
			else:
				EventLogic.resolve(run, DB.event_def(str(node.get("event", ""))), 0)
			run.step += 1
		check(run.stage == run.stage_count() - 1 and run.hearts > 0, "%s run completed" % d)


# --- Patience, traits, balance -------------------------------------------------

func _fight_with_traits(traits: Array, ups: Array = [], type: String = "puzzle") -> PuzzleSession:
	var run := _run_with("hard", ups)
	run.hearts = 99
	var s := _quiet_session()
	s.start(run, _node(5, 5, [], type))
	s.enemy["traits"] = traits
	return s


func _perfect_attack(s: PuzzleSession, time_factor: float = 1.0) -> Dictionary:
	s.paused = false
	for i in s.puzzle.cell_count():
		if s.puzzle.solution[i] == 1:
			s.act(i, "fill")
	s.attack_elapsed = s.attack_par() * time_factor
	return s.submit()


func test_patience_lash() -> void:
	var s := _fight_with_traits([])
	s.enemy["hp"] = 99999
	s.enemy["max_hp"] = 99999
	var p := int(s.enemy["patience"])
	check(p == int(DB.combat_for("patience", "puzzle", 3)), "base patience %d" % p)
	for k in p - 1:
		var r := _perfect_attack(s)
		check(int(r["lash"]) == 0, "no lash while patient (attack %d)" % (k + 1))
		s.conclude_attack()
	var r2 := _perfect_attack(s)
	check(int(r2["lash"]) == 1, "lashes out once patience is spent")
	s.conclude_attack()
	check(s.patience_left() == 0, "enraged")
	var r3 := _perfect_attack(s)
	check(int(r3["lash"]) == 1, "keeps lashing out every attack")
	var s2 := _fight_with_traits([], ["calm_presence"])
	check(int(s2.enemy["patience"]) == p + 1, "Calm Presence adds patience")


func test_traits() -> void:
	var plain := int(_perfect_attack(_fight_with_traits([]))["damage"])
	var arm := _fight_with_traits(["armored"])
	var ra := _perfect_attack(arm)
	check(int(ra["damage"]) == plain - arm.enemy_armor() and arm.enemy_armor() > 0, "armor blocks damage")
	var pierce := _fight_with_traits(["armored"], ["piercing_nib"])
	check(pierce.enemy_armor() == maxi(0, arm.enemy_armor() - 3), "Piercing Nib ignores armor")
	var ward := _perfect_attack(_fight_with_traits(["warded"]))
	check(abs(int(ward["damage"]) - int(round(plain * 0.5))) <= 1, "warded halves the first hit")
	var slip := _fight_with_traits(["slippery"])
	check(is_equal_approx(slip.speed_multiplier(0.01), 1.5), "slippery caps speed")
	var reg := _fight_with_traits(["regenerating"])
	reg.enemy["hp"] = 1000
	reg.enemy["max_hp"] = 1000
	var rr := _perfect_attack(reg)
	check(int(rr["regen"]) > 0 and int(rr["hp_after"]) == 1000 - int(rr["damage"]) + int(rr["regen"]), "regenerates after surviving")
	# Thorny: wrong cells count double.
	var th := _fight_with_traits(["thorny"])
	th.run.hearts = 10
	var wrong := 0
	for i in th.puzzle.cell_count():
		if th.puzzle.solution[i] == 0 and wrong < 2:
			th.act(i, "fill")
			wrong += 1
	var rt := th.submit()
	check(int(rt["mistake_weight"]) == 2, "thorny doubles mistakes")
	check(int(rt["mistake_hearts"]) == maxi(0, 4 - th.tolerance), "thorny mistakes cost more hearts")
	var nerves := _fight_with_traits(["thorny"], ["steady_nerves"])
	var w2 := 0
	for i in nerves.puzzle.cell_count():
		if nerves.puzzle.solution[i] == 0 and w2 < 2:
			nerves.act(i, "fill")
			w2 += 1
	check(int(nerves.submit()["mistake_weight"]) == 1, "Steady Nerves ignores thorns")
	# Hasty reduces patience (set at enemy creation).
	var run := _run_with("hard")
	var base_p := int(DB.combat_for("patience", "elite", 4))
	var found := false
	for seed in 400:
		var s := _quiet_session()
		var n := _node(5, 5, [], "elite")
		n["seed"] = seed
		s.start(run, n)
		if s.has_trait("hasty"):
			check(int(s.enemy["patience"]) == base_p - 1, "hasty: -1 patience")
			found = true
			break
	check(found, "some elite rolls hasty")
	# Trait rolls are deterministic per node.
	var a := _quiet_session()
	var b := _quiet_session()
	var nn := _node(5, 5, [], "elite")
	a.start(run, nn)
	b.start(run, nn)
	check(str(a.enemy["traits"]) == str(b.enemy["traits"]), "traits reproducible")


func test_war_drum() -> void:
	var s := _fight_with_traits([], ["drumbeat"])
	s.enemy["hp"] = 99999
	var m1 := float(_perfect_attack(s)["bonus"])
	s.conclude_attack()
	var m2 := float(_perfect_attack(s)["bonus"])
	check(is_equal_approx(m2, m1 * 1.1), "Drumbeat: +10%% damage on the 2nd attack (%.2f -> %.2f)" % [m1, m2])


## Plays full runs at several skill levels and prints hearts lost. Asserts a
## strong player (2x par speed, perfect) wins every difficulty.
func test_balance_simulation() -> void:
	for d in ["easy", "hard", "hardest"]:
		for tf in [0.5, 0.8, 1.2]:
			var wins := 0
			var lost_total := 0
			var attacks := 0
			_sim_seconds = 0.0
			for trial in 4:
				var run := _run_with(d)
				run.seed_value = 1000 + trial * 77
				RunGenerator.begin_stage(run)
				var dead := false
				var guard := 0
				while guard < 200 and not dead:
					guard += 1
					var node: Dictionary = run.map[run.step][0]
					run.current_node = node
					var type := str(node["type"])
					if type in ["puzzle", "elite", "boss"]:
						var h0 := run.hearts
						var s := PuzzleSession.new()
						s.start(run, node)
						attacks += _bot_fight(s, tf)
						lost_total += maxi(0, h0 - run.hearts)
						if not s.success:
							dead = true
							break
						Rewards.settle(run, s)
						if type == "boss":
							if run.is_final_stage():
								break
							run.stage += 1
							RunGenerator.begin_stage(run)
							continue
						var offers := RunGenerator.roll_upgrade_choices(run, 3)
						if not offers.is_empty():
							run.add_upgrade(str(offers[0]))
					elif type == "shop":
						Shop.buy(run, Shop.build(run), "relics", 0)
					else:
						EventLogic.resolve(run, DB.event_def(str(node.get("event", ""))), 0)
					run.step += 1
				if not dead:
					wins += 1
			print("  balance %-8s speed x%.1f: %d/4 wins, %.1f hearts lost/run, %.1f attacks/run, ~%.1f min/run" % [d, 1.0 / tf, wins, lost_total / 4.0, attacks / 4.0, _sim_seconds / 4.0 / 60.0])
			if tf <= 0.5:
				check(wins == 4, "%s: a strong player wins (%d/4)" % [d, wins])


# --- Class upgrades + icons ------------------------------------------------------

func test_class_upgrades() -> void:
	var p := MetaProfile.new()
	p.lumens = 100000
	var t: Dictionary = DB.track("appr_coins")
	check(not t.is_empty(), "track exists")
	var last := 0
	for lvl in int(t["max"]):
		var cost := p.track_cost("appr_coins")
		check(cost == int(round(float(t["base_cost"]) * pow(float(t["growth"]), lvl))), "exponential cost at level %d (%d)" % [lvl, cost])
		check(cost > last, "each level costs more")
		last = cost
		check(p.buy_track("appr_coins"), "buy level %d" % (lvl + 1))
	check(p.track_cost("appr_coins") == -1 and not p.buy_track("appr_coins"), "maxed")
	p.buy_track("appr_heart")
	p.buy_track("sch_headstart")
	var base: Dictionary = DB.class_def("apprentice").get("base", {})
	var r := RunState.create("apprentice", "standard", 0, 7, p)
	check(r.coins == int(base.get("coins", 10)) + 5 * int(t["max"]), "coin track applied (%d)" % r.coins)
	check(r.max_hearts() == int(base.get("hearts", 5)) + 1 and r.hearts == r.max_hearts(), "heart track applied")
	check(r.upgrade_count("head_start") == 0, "other classes' tracks don't apply")
	var r2 := RunState.create("scholar", "standard", 0, 7, p)
	check(r2.upgrade_count("head_start") == 1, "start_upgrades granted for the right class")
	var poor := MetaProfile.new()
	poor.lumens = 1
	check(not poor.buy_track("appr_coins") and poor.lumens == 1, "can't buy without Lumens")
	var round_trip := MetaProfile.from_dict(JSON.parse_string(JSON.stringify(p.to_dict())))
	check(round_trip.track_level("appr_coins") == int(t["max"]) and round_trip.track_level("appr_heart") == 1, "levels saved")
	for cid in DB.class_order:
		check(DB.tracks_for(str(cid)).size() >= 4, "%s has upgrade tracks" % cid)


func test_icons_valid() -> void:
	var probe := Pictogram.new()
	for k in Pictogram.KEYS:
		check(probe.has_method("_" + str(k)), "pictogram %s implemented" % k)
	for id in DB.relic_order:
		check(Pictogram.KEYS.has(str(DB.relic(id).get("icon", ""))), "relic %s has an icon" % id)
	for id in DB.upgrade_order:
		check(Pictogram.KEYS.has(str(DB.upgrade(id).get("icon", ""))), "upgrade %s has an icon" % id)
	for id in DB.class_order:
		check(Pictogram.KEYS.has(str(DB.class_def(id).get("icon", ""))), "class %s has an icon" % id)
	for id in DB.unlock_order:
		check(Pictogram.KEYS.has(str(DB.unlock(id).get("icon", ""))), "unlock %s has an icon" % id)
	for cid in DB.class_tracks:
		for t in DB.class_tracks[cid]:
			check(Pictogram.KEYS.has(str(t.get("icon", ""))), "track %s has an icon" % t.get("id", ""))
	for tid in DB.combat.get("enemy_traits", {}):
		check(Pictogram.KEYS.has(str(DB.combat["enemy_traits"][tid].get("icon", ""))), "trait %s has an icon" % tid)
	for n in DB.combat.get("enemy_icons", {}):
		check(Pictogram.KEYS.has(str(DB.combat["enemy_icons"][n])), "enemy %s icon" % n)


# --- Pictures, intents, special cells --------------------------------------------

## A session without intents, special cells or blessings, for exact-number tests.
func _quiet_session() -> PuzzleSession:
	var s := PuzzleSession.new()
	s.extras_enabled = false
	return s


func test_glyph_puzzles() -> void:
	for size in DB.glyphs:
		var n := int(size)
		check(DB.glyphs[size].size() >= 10, "%sx%s has plenty of pictures" % [size, size])
		for g in DB.glyphs[size]:
			var sol := PackedInt32Array()
			for row in g["rows"]:
				for ch in str(row):
					sol.append(1 if ch == "#" else 0)
			var p := NonogramPuzzle.from_solution(n, n, sol)
			var r := NonogramSolver.solve(n, n, p.row_clues, p.col_clues)
			check(int(r["status"]) == NonogramSolver.Status.SOLVED, "picture %s (%sx%s) is uniquely line-solvable" % [g["id"], size, size])
			check(DB.blessings.has(str(g["id"])), "picture %s has a blessing" % g["id"])
	var run := _run_with("hard")
	var s := PuzzleSession.new()
	s.start(run, _node(5, 5))
	check(not s.glyph_id.is_empty(), "5x5 fights use pictures")
	var seen := {}
	for k in 8:
		seen[s.glyph_id] = true
		s.enemy["hp"] = 99999
		s.paused = false
		s.attack_elapsed = 999.0
		s.submit()
		var prev := s.glyph_id
		s.run.hearts = 99
		s.conclude_attack()
		check(s.glyph_id != prev, "no picture twice in a row")
	check(seen.size() >= 4, "pictures vary across attacks (%d)" % seen.size())


func test_blessings() -> void:
	var run := _run_with("hard")
	run.hearts = 2
	var s := _quiet_session()
	s.start(run, _node(5, 5))
	s.extras_enabled = true
	# Force the Heart picture.
	s.glyph_id = "heart"
	for i in s.puzzle.cell_count():
		if s.puzzle.solution[i] == 1:
			s.act(i, "fill")
	s.attack_elapsed = s.attack_par()
	var res := s.submit()
	check(not (res["blessing"] as Dictionary).is_empty(), "perfect attack claims the blessing")
	check(run.hearts == 3, "Heart blessing heals")
	# Sword: next attack +40% damage.
	var s2 := _fight_quiet_bless("sword")
	check(is_equal_approx(s2.next_damage, 0.4), "Sword queues bonus damage")
	s2.enemy["hp"] = 99999
	s2.conclude_attack()
	check(is_equal_approx(s2.attack_damage_bonus, 0.4), "and applies it on the next attack")
	var s3 := _fight_quiet_bless("bolt")
	check(int(s3.enemy["patience"]) == int(DB.combat_for("patience", "puzzle", 3)) + 1, "Bolt stuns (+1 patience)")
	# Imperfect attack: no blessing.
	var run4 := _run_with("hard")
	var s4 := _quiet_session()
	s4.start(run4, _node(5, 5))
	s4.extras_enabled = true
	s4.glyph_id = "coin"
	var c0 := run4.coins
	s4.attack_elapsed = 10.0
	var r4 := s4.submit()
	check((r4["blessing"] as Dictionary).is_empty() and run4.coins == c0 + int(r4["gold"]), "no blessing without a perfect solve")


func _fight_quiet_bless(gid: String) -> PuzzleSession:
	var run := _run_with("hard")
	run.hearts = 99
	var s := _quiet_session()
	s.start(run, _node(5, 5))
	s.extras_enabled = true
	s.glyph_id = gid
	s.enemy["hp"] = 99999
	s.enemy["max_hp"] = 99999
	for i in s.puzzle.cell_count():
		if s.puzzle.solution[i] == 1:
			s.act(i, "fill")
	s.attack_elapsed = s.attack_par()
	s.submit()
	return s


func test_intents() -> void:
	var run := _run_with("hard")
	var counts := {}
	for seed in 60:
		var s := PuzzleSession.new()
		var n := _node(5, 5, [], "elite")
		n["seed"] = seed
		s.start(run, n)
		counts[s.intent] = int(counts.get(s.intent, 0)) + 1
		check(DB.combat["intents"].has(s.intent), "valid intent %s" % s.intent)
	check(counts.size() >= 5, "intents vary (%s)" % str(counts))
	# Deterministic per node + attack.
	var a := PuzzleSession.new()
	var b := PuzzleSession.new()
	var nn := _node(5, 5, [], "elite")
	a.start(run, nn)
	b.start(run, nn)
	check(a.intent == b.intent, "intent reproducible")
	# Harden adds armor; rush shortens par; brace halves imperfect attacks; mend heals.
	var h := _quiet_with_intent("harden")
	check(h.attack_armor() == h.enemy_armor() + 3 + run.stage, "Harden adds armor")
	var plain_par := _quiet_with_intent("watch").attack_par()
	check(is_equal_approx(_quiet_with_intent("rush").attack_par(), plain_par * 0.7), "Rush shortens par")
	var br := _quiet_with_intent("brace")
	var bw := _quiet_with_intent("watch")
	for ss in [br, bw]:
		var filled := 0
		for i in ss.puzzle.cell_count():
			if ss.puzzle.solution[i] == 1 and filled < 4:
				ss.act(i, "fill")
				filled += 1
		ss.attack_elapsed = ss.attack_par()
	var dbr := int(br.submit()["damage"])
	var dbw := int(bw.submit()["damage"])
	check(abs(dbr - int(round(dbw * 0.5))) <= 1, "Brace halves imperfect attacks (%d vs %d)" % [dbr, dbw])
	var md := _quiet_with_intent("mend")
	md.enemy["hp"] = 1000
	md.enemy["max_hp"] = 1000
	md.attack_elapsed = 10.0
	check(int(md.submit()["mend"]) == 0, "nothing to mend at full HP")


func _quiet_with_intent(id: String) -> PuzzleSession:
	var run := _run_with("hard")
	run.hearts = 99
	var s := _quiet_session()
	s.start(run, _node(5, 5))
	s.intent = id
	return s


func test_special_cells() -> void:
	var run := _run_with("hard")
	var s := _quiet_session()
	s.start(run, _node(5, 5))
	s.enemy["hp"] = 99999
	var sol := -1
	var sol2 := -1
	for i in s.puzzle.cell_count():
		if s.puzzle.solution[i] == 1:
			if sol < 0:
				sol = i
			elif sol2 < 0:
				sol2 = i
	s.special = {sol: "gold", sol2: "seal"}
	var plain := _quiet_session()
	plain.start(_run_with("hard"), _node(5, 5))
	plain.enemy["hp"] = 99999
	for ss in [s, plain]:
		for i in ss.puzzle.cell_count():
			if ss.puzzle.solution[i] == 1:
				ss.act(i, "fill")
		ss.attack_elapsed = ss.attack_par()
	var c0 := run.coins
	var r := s.submit()
	var rp := plain.submit()
	check(int(r["gold"]) == 3 + run.stage and run.coins == c0 + int(r["gold"]), "Gold Leaf pays coins")
	check(is_equal_approx(float(r["crit"]), 1.5) and int(r["damage"]) == int(round(float(rp["damage"]) * 1.5)), "Vermilion Seal crits")
	var rs := PuzzleSession.new()
	rs.start(_run_with("hard"), _node(6, 6))
	var kinds := {}
	for k in rs.special:
		kinds[rs.special[k]] = true
		check(rs.board.cells[int(k)] == BoardState.UNKNOWN, "special cells start empty")
	check(kinds.has("gold") and kinds.has("seal"), "each attack has gold leaf and a seal")


func test_purist_random_boards() -> void:
	var p := MetaProfile.new()
	check(p.class_available("purist"), "Purist is available from the start")
	for d in ["easy", "hard", "hardest"]:
		var run := RunState.create("purist", "standard", 0, 99, p)
		run.difficulty = d
		var n := run.grid_size()
		var s := PuzzleSession.new()
		s.start(run, _node(n, n))
		for k in 4:
			check(s.glyph_id.is_empty(), "%s: Purist gets random boards" % d)
			var r := NonogramSolver.solve(n, n, s.puzzle.row_clues, s.puzzle.col_clues)
			check(int(r["status"]) == NonogramSolver.Status.SOLVED, "%s: random board is fair" % d)
			s.enemy["hp"] = 99999
			s.paused = false
			for i in s.puzzle.cell_count():
				if s.puzzle.solution[i] == 1:
					s.act(i, "fill")
			s.attack_elapsed = s.attack_par()
			check((s.submit()["blessing"] as Dictionary).is_empty(), "%s: no blessings" % d)
			s.run.hearts = 99
			s.conclude_attack()
	var ap := RunState.create("apprentice", "standard", 0, 99, p)
	ap.difficulty = "hard"
	var s2 := PuzzleSession.new()
	s2.start(ap, _node(5, 5))
	check(not s2.glyph_id.is_empty(), "other classes still get pictures")


# --- Class modes -------------------------------------------------------------------

func _mode_session(class_id: String, size: int = 5, type: String = "puzzle") -> PuzzleSession:
	var p := MetaProfile.new()
	var run := RunState.create(class_id, "standard", 0, 4242, p)
	run.difficulty = "hard"
	run.hearts = 99
	var s := _quiet_session()
	s.start(run, _node(size, size, [], type))
	return s


func test_sapper_mode() -> void:
	var s := _mode_session("sapper", 6)
	check(s.mode is SapperMode, "Sapper mode active")
	var sm := s.mode as SapperMode
	check(s._hidden_count() > 0, "Sapper hides clues (%d)" % s._hidden_count())
	check(sm.dug > 0 and not sm.counts.is_empty(), "an opening is dug for you")
	for k in sm.counts:
		check(s.puzzle.solution[int(k)] == 0, "dug cells are always safe")
		check(int(sm.counts[k]) == sm.adjacent(int(k)), "dug cell shows its neighbour count")
	var safe := -1
	var mine := -1
	for i in s.puzzle.cell_count():
		if s.board.cells[i] != BoardState.UNKNOWN or s.board.is_locked(i):
			continue
		if s.puzzle.solution[i] == 0 and safe < 0:
			safe = i
		elif s.puzzle.solution[i] == 1 and mine < 0:
			mine = i
	if safe >= 0:
		check(s.act(safe, "mark") == PuzzleSession.Result.CHANGED and sm.counts.has(safe), "digging a safe cell reveals a number")
		check(s.act(safe, "unmark") == PuzzleSession.Result.NONE, "dug cells stay dug")
	var m0 := s.mistakes
	if mine >= 0:
		check(s.act(mine, "mark") == PuzzleSession.Result.MISTAKE and s.mistakes == m0 + 1, "digging ink is a mine")
		check(s.board.cells[mine] == BoardState.ERROR, "mine is shown")
	var ex := sm.extras()
	check(ex.size() == 1 and float(ex[0]["amount"]) > 0.0, "safe digs add damage")


func test_tinkerer_mode() -> void:
	var s := _mode_session("tinkerer", 5)
	check(s.mode is TinkererMode, "Tinkerer mode active")
	var tm := s.mode as TinkererMode
	var ink0 := tm.ink()
	s.enemy["hp"] = 99999
	s.enemy["max_hp"] = 99999
	var correct := 0
	for i in s.puzzle.cell_count():
		if s.puzzle.solution[i] == 1:
			s.act(i, "fill")
			correct += 1
	s.attack_elapsed = s.attack_par()
	var res := s.submit()
	check(is_equal_approx(tm.ink(), ink0 + correct), "correct cells earn Ink (%s)" % str(tm.ink()))
	check(int(res["ink"]) == correct, "result reports Ink")
	tm.state()["ink"] = 100000.0
	var c0 := tm.cost("well")
	check(tm.buy("well") and tm.level("well") == 1, "buy a generator")
	check(tm.cost("well") > c0, "generator costs grow")
	check(is_equal_approx(tm.ink_per_cell(), 2.0), "Inkwell raises Ink per cell")
	for k in 3:
		tm.buy("ledger")
		tm.buy("quill")
		tm.buy("engine")
	check(is_equal_approx(tm.damage_mult(), pow(1.2, 3)), "Engines multiply damage")
	s.run.hearts = 99
	s.conclude_attack()
	s.paused = false
	s.enemy["hp"] = 50
	var filled0 := 0
	for i in s.board.cells.size():
		if s.board.cells[i] == BoardState.FILLED:
			filled0 += 1
	for k in 100:
		s.tick(0.1)
	check(int(s.enemy["hp"]) < 50 and int(s.enemy["hp"]) >= 1, "Ledgers drain HP but never finish the enemy (%d)" % int(s.enemy["hp"]))
	var filled1 := 0
	for i in s.board.cells.size():
		if s.board.cells[i] == BoardState.FILLED:
			filled1 += 1
	check(filled1 > filled0, "Auto-Scribes fill cells")
	var w0 := int(tm.state().get("wins", 0))
	var hpm := tm.hp_mult()
	tm.state()["wins"] = w0 + 1
	check(tm.hp_mult() > hpm, "enemies grow tougher after wins")
	check(TinkererMode.fmt(1234.0) == "1.2K" and TinkererMode.fmt(5.0) == "5", "big number formatting")


func test_survivor_mode() -> void:
	var s := _mode_session("survivor", 6)
	check(s.mode is SurvivorMode, "Survivor mode active")
	var sv := s.mode as SurvivorMode
	s.enemy["hp"] = 99999
	s.enemy["max_hp"] = 99999
	s.paused = false
	var m0 := s.mistakes
	for k in 120:
		s.tick(0.1)
	check(sv.bites > 0 and s.mistakes > m0, "undefended mites bite (%d)" % sv.bites)
	# Defend: fill every solution cell, then let the turrets work.
	var s2 := _mode_session("survivor", 6)
	var sv2 := s2.mode as SurvivorMode
	s2.enemy["hp"] = 99999
	s2.enemy["max_hp"] = 99999
	s2.paused = false
	for i in s2.puzzle.cell_count():
		if s2.puzzle.solution[i] == 1:
			s2.act(i, "fill")
	var events := []
	s2.mode_event.connect(func(kind: String, _d: Dictionary) -> void: events.append(kind))
	for k in 300:
		s2.tick(0.1)
	check(sv2.kills > 0, "turrets kill mites (%d kills, %d bites)" % [sv2.kills, sv2.bites])
	check(sv2.kills > sv2.bites, "a full board defends well")
	check(int(s2.enemy["hp"]) < 99999, "kills hurt the enemy")
	check(events.has("level_up") and sv2.pending_levels > 0, "kills level you up")
	var choices := sv2.perk_choices()
	check(choices.size() == 3, "three perk choices")
	sv2.take_perk(str(choices[0]["id"]))
	check(sv2.perk(str(choices[0]["id"])) == 1, "perk taken")
	# Scrap buys Survivor tracks; Lumens don't.
	var p := MetaProfile.new()
	p.lumens = 9999
	check(not p.buy_track("surv_damage"), "Lumens can't buy Survivor tracks")
	p.scrap = 100
	check(p.buy_track("surv_damage") and p.scrap == 100 - 4, "Scrap buys Survivor tracks")
	var rt := MetaProfile.from_dict(JSON.parse_string(JSON.stringify(p.to_dict())))
	check(rt.scrap == p.scrap, "Scrap saved")


func test_mode_classes_full_runs() -> void:
	for cid in ["sapper", "tinkerer", "survivor"]:
		var p := MetaProfile.new()
		var run := RunState.create(cid, "standard", 0, 777, p)
		run.difficulty = "hard"
		RunGenerator.begin_stage(run)
		var guard := 0
		var dead := false
		var attacks := 0
		while guard < 200 and not dead:
			guard += 1
			var node: Dictionary = run.map[run.step][0]
			run.current_node = node
			var type := str(node["type"])
			if type in ["puzzle", "elite", "boss"]:
				var s := PuzzleSession.new()
				s.start(run, node)
				attacks += _bot_fight(s, 0.5)
				if not s.success:
					dead = true
					break
				Rewards.settle(run, s)
				if s.mode is TinkererMode:
					var tm := s.mode as TinkererMode
					var bought := true
					while bought:
						bought = false
						for gid in ["engine", "press", "well", "ledger", "quill", "loom"]:
							if tm.buy(gid):
								bought = true
								break
				if type == "boss":
					if run.is_final_stage():
						break
					run.stage += 1
					RunGenerator.begin_stage(run)
					continue
				var offers := RunGenerator.roll_upgrade_choices(run, 3)
				if not offers.is_empty():
					run.add_upgrade(str(offers[0]))
			elif type == "shop":
				Shop.buy(run, Shop.build(run), "relics", 0)
			else:
				EventLogic.resolve(run, DB.event_def(str(node.get("event", ""))), 0)
			run.step += 1
		print("  mode %-9s: %s, %d attacks, %d hearts left" % [cid, "won" if not dead else "lost at stage %d" % run.stage, attacks, run.hearts])
		check(not dead, "%s: a strong bot finishes a run" % cid)


func test_mode_classes_cost_lumens() -> void:
	var p := MetaProfile.new()
	for cid: String in ["sapper", "tinkerer", "survivor"]:
		var uid := "class_" + cid
		check(not p.class_available(cid), "%s starts locked" % cid)
		check(int(DB.unlock(uid).get("cost", 0)) >= 100, "%s costs Lumens" % cid)
		p.lumens = int(DB.unlock(uid)["cost"])
		check(p.buy(uid) and p.class_available(cid) and p.lumens == 0, "%s unlocks with Lumens" % cid)


# --- Playstyle systems ----------------------------------------------------------

func test_style_sets() -> void:
	var run := _run_with("hard")
	check(run.tag_counts().is_empty() and run.synergy_stat("speed_cap_bonus") == 0.0, "no sets at start")
	run.add_upgrade("swiftness")
	check(run.set_tier("swift") == 0, "1 piece: no tier")
	run.add_upgrade("rapid_fire")
	check(run.set_tier("swift") == 2, "2 pieces: tier 2")
	var cap2 := Effects.stat(run, "speed_cap_bonus")
	check(cap2 >= 0.25 + 0.25, "tier 2 bonus adds to stats (%s)" % str(cap2))
	run.add_upgrade("rapid_fire")
	run.add_upgrade("adrenaline")
	check(run.set_tier("swift") == 4 and Effects.stat(run, "swift_burst") >= 0.15, "tier 4 bonus")
	# Every upgrade has a known style tag (or is untagged masterwork/signature).
	for id in DB.upgrade_order:
		var u: Dictionary = DB.upgrade(id)
		for t in u.get("tags", []):
			check(not DB.synergy(str(t)).is_empty(), "upgrade %s tag %s exists" % [id, t])
		if not u.has("feat") and not u.has("class"):
			check((u.get("tags", []) as Array).size() >= 1, "upgrade %s has a style" % id)
	for t in DB.synergy_order():
		var n := 0
		for id in DB.upgrade_order:
			if (DB.upgrade(id).get("tags", []) as Array).has(t) and not DB.upgrade(id).has("feat") and not DB.upgrade(id).has("class"):
				n += 1
		check(n >= 4, "style %s has enough upgrades to build around (%d)" % [t, n])
	# Crown of Ink: +1 piece to every owned set.
	var r2 := _run_with("hard", ["swiftness"])
	r2.add_upgrade("crown_of_ink")
	check(int(r2.tag_counts().get("swift", 0)) == 2, "set_bonus_all adds a piece")


func test_adaptive_offers() -> void:
	var run := _run_with("hard")
	var base := RunGenerator.upgrade_weight(run, "deep_focus")
	run.stats["style_attacks"] = 10
	run.stats["style_slow"] = 9
	run.stats["style_speed_sum"] = 8.0
	check(run.top_style() == "deliberate", "slow play reads as Deliberate (%s)" % run.top_style())
	check(RunGenerator.upgrade_weight(run, "deep_focus") > base * 1.8, "Deliberate upgrades get offered more")
	check(RunGenerator.fits_style(run, "deep_focus") and not RunGenerator.fits_style(run, "rapid_fire"), "fits-style badge")
	var fast := _run_with("hard")
	fast.stats["style_attacks"] = 10
	fast.stats["style_speed_sum"] = 19.0
	check(fast.top_style() == "swift", "fast play reads as Swift")
	# Over many rolls, a Deliberate player sees more Deliberate offers than a Swift one.
	var dl := 0
	var sw := 0
	for k in 60:
		for id in RunGenerator.roll_upgrade_choices(run, 3):
			if (DB.upgrade(id).get("tags", []) as Array).has("deliberate"):
				dl += 1
		for id in RunGenerator.roll_upgrade_choices(fast, 3):
			if (DB.upgrade(id).get("tags", []) as Array).has("deliberate"):
				sw += 1
	check(dl > sw * 1.4, "offers lean into the player's style (%d vs %d)" % [dl, sw])


func test_signatures_and_masterworks() -> void:
	var saved_xp: Dictionary = Game.profile.class_xp.duplicate()
	var saved_feats: Dictionary = Game.profile.feats_done.duplicate()
	Game.profile.class_xp = {}
	Game.profile.feats_done = {}
	var run := _run_with("hard")
	check(not RunGenerator.upgrade_allowed(run, "well_rounded"), "signature locked below its level")
	check(not RunGenerator.upgrade_allowed(run, "golden_brush"), "masterwork locked without its feat")
	check(not RunGenerator.upgrade_allowed(run, "sprint"), "other classes' signatures never appear")
	Game.profile.class_xp["apprentice"] = 99999
	Game.profile.feats_done["first_victory"] = true
	check(RunGenerator.upgrade_allowed(run, "well_rounded"), "signature unlocks at its level")
	check(RunGenerator.upgrade_allowed(run, "golden_brush"), "masterwork unlocks with its feat")
	check(not RunGenerator.upgrade_allowed(run, "sprint"), "still not another class's signature")
	Game.profile.class_xp = saved_xp
	Game.profile.feats_done = saved_feats
	for f in DB.feats:
		var found := false
		for id in DB.upgrade_order:
			if str(DB.upgrade(id).get("feat", "")) == str(f["id"]):
				found = true
		check(found, "feat %s rewards a masterwork" % f["id"])
	for cid in DB.class_order:
		var found2 := false
		for id in DB.upgrade_order:
			if str(DB.upgrade(id).get("class", "")) == str(cid):
				found2 = true
		check(found2, "class %s has a signature upgrade" % cid)


func test_class_levels_and_feats() -> void:
	var p := MetaProfile.new()
	check(p.class_level("scholar") == 1, "start at level 1")
	var gained := p.add_class_xp("scholar", MetaProfile.xp_for_level(1) + MetaProfile.xp_for_level(2))
	check(gained == 2 and p.class_level("scholar") == 3, "XP levels up (%d)" % p.class_level("scholar"))
	check(MetaProfile.xp_for_level(5) > MetaProfile.xp_for_level(2), "levels cost more XP over time")
	p.add_class_xp("scholar", 9999999)
	check(p.class_level("scholar") == int(DB.class_levels.get("max", 10)), "level cap")
	var rt := MetaProfile.from_dict(JSON.parse_string(JSON.stringify(p.to_dict())))
	check(rt.class_level("scholar") == p.class_level("scholar"), "class XP saved")
	var r := RunState.create("scholar", "standard", 0, 3, p)
	check(float(r.meta_stats.get("damage_mult", 0.0)) > 0.2, "character level adds damage")
	# Feats from run stats.
	var saved: Dictionary = Game.profile.feats_done.duplicate()
	Game.profile.feats_done = {}
	var run := _run_with("hard")
	run.stats["perfect_attacks"] = 20
	run.stats["blessings"] = 3
	var got := Game.check_feats(run, true)
	check(got.has("flawless") and got.has("first_victory") and got.has("win_hard"), "feats complete (%s)" % str(got))
	check(not got.has("collector"), "unmet feats stay locked")
	check(Game.check_feats(run, true).is_empty(), "feats only complete once")
	Game.profile.feats_done = saved


func test_deliberate_and_new_classes() -> void:
	# Deliberate: damage grows with time spent.
	var quick := _quiet_with_upgrades(["deep_focus", "deep_focus"], 5.0)
	var slow := _quiet_with_upgrades(["deep_focus", "deep_focus"], 60.0)
	check(float(slow["calm"]) > float(quick["calm"]) and float(slow["calm"]) <= 0.6 + 0.001, "time bonus grows and caps (%s)" % str(slow["calm"]))
	# Calligrapher: no speed multiplier, big time bonus.
	var p := MetaProfile.new()
	var cr := RunState.create("calligrapher", "standard", 0, 5, p)
	cr.difficulty = "hard"
	var cs := _quiet_session()
	cs.start(cr, _node(5, 5))
	check(is_equal_approx(cs.speed_multiplier(0.5), 1.0) and is_equal_approx(cs.speed_multiplier(999.0), 1.0), "Calligrapher has no speed multiplier")
	# Alchemist: blessings with a missed cell, and each one adds damage.
	var ar := RunState.create("alchemist", "standard", 0, 5, p)
	ar.difficulty = "hard"
	check(ar.upgrade_count("curator") == 1, "Alchemist starts with Curator")
	var asx := _quiet_session()
	asx.start(ar, _node(5, 5))
	asx.extras_enabled = true
	asx.glyph_id = "coin"
	var skipped := false
	for i in asx.puzzle.cell_count():
		if asx.puzzle.solution[i] == 1:
			if not skipped:
				skipped = true
				continue
			asx.act(i, "fill")
	asx.attack_elapsed = 10.0
	var res := asx.submit()
	check(not (res["blessing"] as Dictionary).is_empty(), "Alchemist claims a blessing with 1 missed cell")
	check(int(ar.stats.get("blessings", 0)) == 1, "blessings are counted")


func _quiet_with_upgrades(ups: Array, seconds: float) -> Dictionary:
	var run := _run_with("hard", ups)
	run.hearts = 99
	var s := _quiet_session()
	s.start(run, _node(5, 5))
	s.enemy["hp"] = 99999
	for i in s.puzzle.cell_count():
		if s.puzzle.solution[i] == 1:
			s.act(i, "fill")
	s.attack_elapsed = seconds
	return s.submit()


func test_run_length() -> void:
	for d in ["easy", "hard", "hardest"]:
		var run := _run_with(d)
		var want := int(DB.difficulty(d).get("stages", 4))
		check(run.stage_count() == want, "%s has %d stages" % [d, want])
		RunGenerator.begin_stage(run)
		check(str(run.map[-1][0]["type"]) == "boss", "%s stages end in a boss" % d)
	var e := _run_with("easy")
	e.stage = e.stage_count() - 1
	check(RunGenerator.pick_boss(e) == "grand_weaver", "the last stage always has the final boss")


func test_achievements() -> void:
	var ids := {}
	for a in Achievements.all():
		var id := str(a.get("id", ""))
		check(not ids.has(id), "unique achievement id %s" % id)
		ids[id] = true
		check(Pictogram.KEYS.has(str(a.get("icon", ""))), "%s has a valid icon" % id)
		check(DB.achievement_tiers.has(str(a.get("tier", ""))), "%s has a valid tier" % id)
		if a.has("style"):
			check(DB.BOARD_THEMES.has(str(a["style"])) and DB.SCENERY.has(str(a["style"])), "%s rewards a real style" % id)
	check(Achievements.all().size() >= 50, "plenty of achievements (%d)" % Achievements.all().size())
	var p := MetaProfile.new()
	check(Achievements.check(p).is_empty(), "nothing earned on a fresh profile")
	p.stats["runs_started"] = 1
	p.stats["runs_won"] = 1
	var got := Achievements.check(p)
	check(got.has("first_steps") and got.has("first_ink"), "lifetime achievements (%s)" % str(got))
	check(p.lumens == 35, "achievements pay Lumens (%d)" % p.lumens)
	check(Achievements.check(p).is_empty(), "achievements only pay once")
	# Run-based rules.
	var run := _run_with("hardest")
	run.stats["best_hit"] = 70
	run.stats["hearts_lost"] = 0
	run.stats["time"] = 1000.0
	run.stats["fastest_perfect_ms"] = 2400
	run.stats["max_set"] = 4
	run.stats["hints_used"] = 0
	got = Achievements.check(p, run, true)
	for want in ["win_hardest", "hit_25", "hit_60", "untouched", "untouched_hardest", "quick_hardest", "lightning", "set_4", "no_hints"]:
		check(got.has(want), "earned %s (%s)" % [want, str(got)])
	check(not got.has("hit_150") and not got.has("set_6"), "unmet run achievements stay locked")
	check(p.theme_available("frost") and p.theme_available("aurora"), "achievement styles unlock")
	check(not p.theme_available("autumn"), "other achievement styles stay locked")
	var lost := _run_with("hard")
	lost.stats["hearts_lost"] = 0
	check(not Achievements.check(MetaProfile.new(), lost, false).has("untouched"), "losing doesn't count as untouched")
	# Progress for lifetime goals.
	var q := MetaProfile.new()
	q.stats["enemies_defeated"] = 10
	var pr := Achievements.progress(q, Achievements.get_def("slayer_25"))
	check(pr == Vector2i(10, 25), "progress %s" % str(pr))
	check(Achievements.progress(q, Achievements.get_def("versatile_all")).y == DB.class_order.size(), "'every character' targets all classes")
	var rt := MetaProfile.from_dict(JSON.parse_string(JSON.stringify(p.to_dict())))
	check(rt.achievements.size() == p.achievements.size(), "achievements saved")


func test_run_history_and_stats() -> void:
	var p := MetaProfile.new()
	var run := RunState.create("scholar", "standard", 0, 11, p)
	run.difficulty = "easy"
	run.style = "sakura"
	run.score = 1234
	run.stats["time"] = 250.0
	run.stats["damage_dealt"] = 300
	run.stats["best_hit"] = 33
	run.stats["style_attacks"] = 20
	p.record_run(run, true, 77)
	p.record_run(run, false, 10)
	check(p.history.size() == 2 and not bool(p.history[0]["won"]) and bool(p.history[1]["won"]), "history newest first")
	check(str(p.history[1]["style"]) == "sakura" and int(p.history[1]["lumens"]) == 77, "history details")
	var cs: Dictionary = p.class_stats["scholar"]
	check(int(cs["runs"]) == 2 and int(cs["wins"]) == 1 and int(cs["damage"]) == 600 and int(cs["best_hit"]) == 33, "class stats %s" % str(cs))
	var ds: Dictionary = p.diff_stats["easy"]
	check(int(ds["runs"]) == 2 and int(ds["wins"]) == 1 and int(ds["fastest_win"]) == 250, "difficulty stats %s" % str(ds))
	check(int(p.stats["win_streak"]) == 0 and int(p.stats["best_win_streak"]) == 1 and int(p.stats["runs_lost"]) == 1, "win streaks")
	for i in MetaProfile.HISTORY_MAX + 5:
		p.record_run(run, true, 1)
	check(p.history.size() == MetaProfile.HISTORY_MAX, "history is capped")
	check(int(p.stats["best_win_streak"]) == MetaProfile.HISTORY_MAX + 5, "long win streak")
	var rt := MetaProfile.from_dict(JSON.parse_string(JSON.stringify(p.to_dict())))
	check(rt.history.size() == p.history.size() and int(rt.class_stats["scholar"]["runs"]) == int(p.class_stats["scholar"]["runs"]), "stats saved")
	# Attacks record damage, kills and best hit.
	var arun := _new_run()
	var s := _quiet_session()
	s.start(arun, _node(7, 7))
	for i in s.puzzle.cell_count():
		if s.puzzle.solution[i] == 1:
			s.act(i, "fill")
	s.attack_elapsed = 4.0
	var res := s.submit()
	check(int(arun.stats.get("damage_dealt", 0)) == maxi(0, int(res["damage"])), "damage tracked")
	check(int(arun.stats.get("best_hit", 0)) == int(res["damage"]), "best hit tracked")
	check(bool(res["perfect"]) and int(arun.stats.get("fastest_perfect_ms", 0)) == 4000, "fastest perfect tracked (%s)" % str(arun.stats.get("fastest_perfect_ms", 0)))


func test_styles() -> void:
	for id in DB.STYLE_ORDER:
		check(DB.BOARD_THEMES.has(id), "%s has board colours" % id)
		var sc := DB.scenery(str(id))
		check(sc.has("sky") and (sc["hills"] as Array).size() == 3, "%s has scenery" % id)
	var saved: Dictionary = Game.settings.duplicate()
	var p := MetaProfile.new()
	var real := Game.profile
	Game.profile = p
	Game.settings["style_random"] = false
	Game.settings["theme"] = "midnight"
	check(Game.pick_run_style() == "classic", "locked style falls back to classic")
	p.unlocked["theme_midnight"] = true
	p.unlocked["theme_sakura"] = true
	check(Game.pick_run_style() == "midnight", "chosen style is used")
	Game.settings["style_random"] = true
	var seen := {}
	for i in 20:
		var st := Game.pick_run_style()
		check(p.available_styles().has(st), "random style is unlocked (%s)" % st)
		seen[st] = true
	check(seen.size() >= 2, "surprise me varies the style")
	Game.profile = real
	Game.settings = saved


func test_locks_always_openable() -> void:
	for seed_i in 40:
		var r := _new_run()
		var s := _quiet_session()
		s.start(r, _node(4 + seed_i % 3, 4 + seed_i % 3))
		s.rng.seed = 900 + seed_i
		# Several Bind intents in a row, like a long fight.
		for k in 3:
			s.call("_setup_locks", 0.5)
		var rows := {}
		var cols := {}
		var ok_spread := true
		for i in s.board.locked.size():
			if s.board.locked[i] == 1:
				var y := int(i / s.puzzle.width)
				var x := i % s.puzzle.width
				if rows.has(y) or cols.has(x):
					ok_spread = false
				rows[y] = true
				cols[x] = true
		check(ok_spread, "at most one lock per row/column (seed %d)" % seed_i)
		# Only ever fill picture cells (never cross anything out): the whole
		# picture must still be reachable.
		var progress := true
		var guard := 0
		while progress and guard < 50:
			progress = false
			guard += 1
			for i in s.puzzle.cell_count():
				if s.puzzle.solution[i] == 1 and s.board.cells[i] != BoardState.FILLED and not s.board.is_locked(i):
					s.act(i, "fill")
					if s.board.cells[i] == BoardState.FILLED:
						progress = true
		var missing := 0
		for i in s.puzzle.cell_count():
			if s.puzzle.solution[i] == 1 and s.board.cells[i] != BoardState.FILLED:
				missing += 1
		check(missing == 0, "every picture cell reachable through locks (seed %d, %d stuck)" % [seed_i, missing])


# --- Fake account server for the sync tests ---
var _fs_users := {}
var _fs_tokens := {}
var _fs_saves := {}
var _fs_n := 0


func _fake_server(method: String, path: String, body: Dictionary, tok: String) -> Dictionary:
	if path == "/v1/register" or path == "/v1/login":
		var u := str(body.get("username", "")).to_lower()
		if path == "/v1/register":
			if _fs_users.has(u):
				return {"ok": false, "status": 409, "error": "taken"}
			_fs_users[u] = str(body.get("password", ""))
		elif str(_fs_users.get(u, "\u0000")) != str(body.get("password", "")):
			return {"ok": false, "status": 401, "error": "Wrong username or password."}
		_fs_n += 1
		var t := "tok%d" % _fs_n
		_fs_tokens[t] = u
		var sv: Dictionary = _fs_saves.get(u, {"rev": 0})
		return {"ok": true, "status": 200, "username": u, "token": t, "rev": int(sv.get("rev", 0))}
	if not _fs_tokens.has(tok):
		return {"ok": false, "status": 401, "error": "Please log in again."}
	var who := str(_fs_tokens[tok])
	var cur: Dictionary = _fs_saves.get(who, {"rev": 0, "updated": 0, "device": "", "data": null})
	match [method, path]:
		["POST", "/v1/logout"]:
			_fs_tokens.erase(tok)
			return {"ok": true, "status": 200}
		["GET", "/v1/save/meta"]:
			return {"ok": true, "status": 200, "rev": int(cur["rev"])}
		["GET", "/v1/save"]:
			var out := cur.duplicate(true)
			out["ok"] = true
			out["status"] = 200
			return out
		["PUT", "/v1/save"]:
			if not bool(body.get("force", false)) and int(body.get("base_rev", -1)) != int(cur["rev"]):
				return {"ok": false, "status": 409, "rev": int(cur["rev"])}
			_fs_saves[who] = {"rev": int(cur["rev"]) + 1, "updated": 1, "device": str(body.get("device", "")),
				"data": JSON.parse_string(JSON.stringify(body["data"]))}
			return {"ok": true, "status": 200, "rev": int(cur["rev"]) + 1}
	return {"ok": false, "status": 404, "error": "nf"}


func _online_reset() -> void:
	Online.username = ""
	Online.token = ""
	Online.sync_rev = 0
	Online.dirty = false
	Online.conflict = {}
	Online.busy = false


func test_online_sync() -> void:
	check(Online.decide_sync(false, 3, 3) == "none", "in sync")
	check(Online.decide_sync(true, 3, 3) == "upload", "local changes upload")
	check(Online.decide_sync(false, 3, 5) == "download", "cloud changes download")
	check(Online.decide_sync(true, 3, 5) == "conflict", "both changed -> ask")
	check(Online.decide_sync(true, 5, 0) == "force_upload", "cloud reset -> upload")
	var real_profile := Game.profile
	var real_path := Online.account_path
	Online.account_path = "user://test_account.cfg"
	Online.transport = Callable(self, "_fake_server")
	_online_reset()
	# Device A creates an account: its progress becomes the account's.
	var a := MetaProfile.new()
	a.stats["runs_started"] = 7
	a.lumens = 300
	Game.profile = a
	var r: Dictionary = await Online.register("Tester_1", "secret1")
	check(bool(r.get("ok", false)) and Online.logged_in(), "registered")
	check(Online.sync_rev == 1 and not Online.dirty, "first upload (rev %d)" % Online.sync_rev)
	check(int(_fs_saves["tester_1"]["data"]["lumens"]) == 300, "cloud holds device A's progress")
	r = await Online.register("tester_1", "whatever1")
	# (busy/taken) - should not log in a second time
	check(not bool(r.get("ok", true)), "duplicate username refused")
	# A plays more; the change uploads.
	Online.token = "tok1"
	Online.username = "tester_1"
	Game.profile.lumens = 450
	Game.save_profile()
	check(Online.dirty, "profile change marks dirty")
	await Online.sync()
	check(Online.sync_rev == 2 and int(_fs_saves["tester_1"]["data"]["lumens"]) == 450, "change uploaded")
	# Device B (fresh) logs in and simply receives the save.
	_online_reset()
	Game.profile = MetaProfile.new()
	r = await Online.login("tester_1", "wrong!!")
	check(not bool(r.get("ok", true)) and not Online.logged_in(), "wrong password refused")
	r = await Online.login("TESTER_1", "secret1")
	check(Online.logged_in() and Game.profile.lumens == 450 and int(Game.profile.stats.get("runs_started", 0)) == 7, "fresh device downloads the account save")
	# Both devices change: the player is asked, nothing is overwritten.
	_fs_saves["tester_1"]["rev"] = 3
	_fs_saves["tester_1"]["data"]["lumens"] = 999
	Game.profile.lumens = 5
	Game.save_profile()
	await Online.sync()
	check(not Online.conflict.is_empty(), "conflict detected")
	check(int(_fs_saves["tester_1"]["data"]["lumens"]) == 999, "cloud untouched while asking")
	await Online.resolve_conflict(true)
	check(Game.profile.lumens == 999 and Online.conflict.is_empty() and not Online.dirty, "kept the cloud copy")
	# Keeping this device's copy instead overwrites the cloud.
	_fs_saves["tester_1"]["rev"] = 4
	Game.profile.lumens = 1234
	Game.save_profile()
	await Online.sync()
	await Online.resolve_conflict(false)
	check(int(_fs_saves["tester_1"]["data"]["lumens"]) == 1234 and not Online.dirty, "kept this device's copy")
	# A device with progress logging in gets asked too.
	_online_reset()
	var c := MetaProfile.new()
	c.stats["runs_started"] = 2
	Game.profile = c
	await Online.login("tester_1", "secret1")
	check(not Online.conflict.is_empty(), "existing progress on login -> asked first")
	await Online.logout()
	check(not Online.logged_in(), "logged out")
	Online.transport = Callable()
	Online.account_path = real_path
	_online_reset()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_account.cfg"))
	Game.profile = real_profile
	Game.save_profile()
