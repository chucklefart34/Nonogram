class_name PuzzleGenerator
extends RefCounted
## Procedural nonogram generator.
##
## 1. Draw random noise at the requested density.
## 2. Optionally smooth it so it reads as a "picture" (blobs, easier logic).
## 3. Run the logic solver. While it gets stuck, take an undetermined cell and
##    toggle it in the solution (empty -> filled first). Each repair adds
##    information; a fully filled grid is trivially solvable, so the loop is
##    guaranteed to terminate with a unique, logic-solvable puzzle.
##
## Generation is fully deterministic for a given seed and parameters, so a
## saved run regenerates identical puzzles on every platform.


static func generate(w: int, h: int, seed_value: int, smoothing: float = 0.5, density: float = 0.56) -> NonogramPuzzle:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var n := w * h
	var grid := PackedInt32Array()
	grid.resize(n)
	for i in n:
		grid[i] = 1 if rng.randf() < density else 0
	if smoothing > 0.0:
		grid = _smooth(grid, w, h, rng, clampf(smoothing, 0.0, 1.0))
	grid = _ensure_not_empty(grid, w, h, rng)

	var guard := 0
	while guard <= n * 2:
		guard += 1
		var p := NonogramPuzzle.from_solution(w, h, grid)
		var r := NonogramSolver.solve(w, h, p.row_clues, p.col_clues)
		var status: int = r["status"]
		if status == NonogramSolver.Status.SOLVED:
			return p
		var known: PackedInt32Array = r["grid"]
		var unknown_empty := []
		var unknown_any := []
		for i in n:
			if known[i] == LineSolver.UNKNOWN:
				unknown_any.append(i)
				if grid[i] == 0:
					unknown_empty.append(i)
		if not unknown_empty.is_empty():
			grid[unknown_empty[rng.randi_range(0, unknown_empty.size() - 1)]] = 1
		elif not unknown_any.is_empty():
			grid[unknown_any[rng.randi_range(0, unknown_any.size() - 1)]] = 0
		else:
			break
	# Unreachable in practice; a full grid is always uniquely solvable.
	grid.fill(1)
	return NonogramPuzzle.from_solution(w, h, grid)


static func _smooth(grid: PackedInt32Array, w: int, h: int, rng: RandomNumberGenerator, s: float) -> PackedInt32Array:
	var out := grid.duplicate()
	for y in h:
		for x in w:
			var sum := 0
			var cnt := 0
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var xx := x + dx
					var yy := y + dy
					if xx >= 0 and xx < w and yy >= 0 and yy < h:
						sum += grid[yy * w + xx]
						cnt += 1
			var avg := float(sum) / float(cnt)
			var v := lerpf(float(grid[y * w + x]), avg, s) + (rng.randf() - 0.5) * 0.35
			out[y * w + x] = 1 if v > 0.5 else 0
	return out


static func _ensure_not_empty(source: PackedInt32Array, w: int, h: int, rng: RandomNumberGenerator) -> PackedInt32Array:
	var grid := source.duplicate()
	var filled := 0
	for v in grid:
		filled += v
	var minimum := int(w * h * 0.3)
	while filled < minimum:
		var i := rng.randi_range(0, w * h - 1)
		if grid[i] == 0:
			grid[i] = 1
			filled += 1
	return grid
