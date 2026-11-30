class_name NonogramPuzzle
extends RefCounted
## Immutable puzzle definition: a solution grid (0/1, row-major) and its clues.

var width: int = 0
var height: int = 0
var solution := PackedInt32Array()
var row_clues: Array = []  # Array of PackedInt32Array
var col_clues: Array = []  # Array of PackedInt32Array


static func from_solution(w: int, h: int, sol: PackedInt32Array) -> NonogramPuzzle:
	var p := NonogramPuzzle.new()
	p.width = w
	p.height = h
	p.solution = sol.duplicate()
	p.compute_clues()
	return p


func compute_clues() -> void:
	row_clues.clear()
	col_clues.clear()
	for y in height:
		row_clues.append(LineSolver.clues_for(get_row(solution, y)))
	for x in width:
		col_clues.append(LineSolver.clues_for(get_col(solution, x)))


func get_row(grid: PackedInt32Array, y: int) -> PackedInt32Array:
	return grid.slice(y * width, (y + 1) * width)


func get_col(grid: PackedInt32Array, x: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(height)
	for y in height:
		out[y] = grid[y * width + x]
	return out


func index(x: int, y: int) -> int:
	return y * width + x


func cell_count() -> int:
	return width * height


func is_filled(i: int) -> bool:
	return solution[i] == 1


func filled_count() -> int:
	var c := 0
	for v in solution:
		c += v
	return c


## True when the given 0/1 grid satisfies every clue (used by tests/validation).
func matches_clues(grid: PackedInt32Array) -> bool:
	for y in height:
		if LineSolver.clues_for(get_row(grid, y)) != row_clues[y]:
			return false
	for x in width:
		if LineSolver.clues_for(get_col(grid, x)) != col_clues[x]:
			return false
	return true


func to_dict() -> Dictionary:
	return {"w": width, "h": height, "solution": Array(solution)}


static func from_dict(d: Dictionary) -> NonogramPuzzle:
	var sol := PackedInt32Array()
	for v in d.get("solution", []):
		sol.append(int(v))
	return NonogramPuzzle.from_solution(int(d.get("w", 5)), int(d.get("h", 5)), sol)
