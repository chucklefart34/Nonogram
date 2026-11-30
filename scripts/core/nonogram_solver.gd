class_name NonogramSolver
extends RefCounted
## Whole-board solver using iterated line deduction (no guessing).
##
## If it reaches SOLVED, the puzzle has exactly one solution AND that solution
## can be reached by pure logic, which is our definition of a fair puzzle.

enum Status { SOLVED, STUCK, CONTRADICTION }


## rows/cols: Array of PackedInt32Array clues.
## hidden_rows/hidden_cols: optional 0/1 masks; a hidden line's clue is
## treated as unknown (used to check that Fog keeps a puzzle solvable).
static func solve(w: int, h: int, rows: Array, cols: Array,
		initial := PackedInt32Array(),
		hidden_rows := PackedByteArray(), hidden_cols := PackedByteArray()) -> Dictionary:
	var g := PackedInt32Array()
	if initial.size() == w * h:
		g = initial.duplicate()
	else:
		g.resize(w * h)
		g.fill(LineSolver.UNKNOWN)

	var row_dirty := PackedByteArray()
	row_dirty.resize(h)
	row_dirty.fill(1)
	var col_dirty := PackedByteArray()
	col_dirty.resize(w)
	col_dirty.fill(1)
	var has_hr := hidden_rows.size() == h
	var has_hc := hidden_cols.size() == w

	var changed := true
	var passes := 0
	while changed:
		changed = false
		passes += 1
		for y in h:
			if row_dirty[y] == 0:
				continue
			row_dirty[y] = 0
			if has_hr and hidden_rows[y] == 1:
				continue
			var line := g.slice(y * w, (y + 1) * w)
			var res := LineSolver.solve_line(line, rows[y])
			if res.is_empty():
				return {"status": Status.CONTRADICTION, "grid": g, "passes": passes}
			for x in w:
				if res[x] != line[x]:
					g[y * w + x] = res[x]
					col_dirty[x] = 1
					changed = true
		for x in w:
			if col_dirty[x] == 0:
				continue
			col_dirty[x] = 0
			if has_hc and hidden_cols[x] == 1:
				continue
			var line := PackedInt32Array()
			line.resize(h)
			for y in h:
				line[y] = g[y * w + x]
			var res := LineSolver.solve_line(line, cols[x])
			if res.is_empty():
				return {"status": Status.CONTRADICTION, "grid": g, "passes": passes}
			for y in h:
				if res[y] != line[y]:
					g[y * w + x] = res[y]
					row_dirty[y] = 1
					changed = true

	var status: int = Status.STUCK if g.has(LineSolver.UNKNOWN) else Status.SOLVED
	return {"status": status, "grid": g, "passes": passes}


## One round of deduction on a single line given partial knowledge.
## Returns indices (board indices) that become newly known in that line.
static func deduce_line(p: NonogramPuzzle, knowledge: PackedInt32Array, is_row: bool, idx: int) -> Dictionary:
	var line: PackedInt32Array
	var clue: PackedInt32Array
	if is_row:
		line = knowledge.slice(idx * p.width, (idx + 1) * p.width)
		clue = p.row_clues[idx]
	else:
		line = PackedInt32Array()
		line.resize(p.height)
		for y in p.height:
			line[y] = knowledge[y * p.width + idx]
		clue = p.col_clues[idx]
	var res := LineSolver.solve_line(line, clue)
	var fills := []
	var empties := []
	if res.is_empty():
		return {"fills": fills, "empties": empties}
	for i in line.size():
		if line[i] == LineSolver.UNKNOWN and res[i] != LineSolver.UNKNOWN:
			var bi: int = idx * p.width + i if is_row else i * p.width + idx
			if res[i] == LineSolver.FILLED:
				fills.append(bi)
			else:
				empties.append(bi)
	return {"fills": fills, "empties": empties}
