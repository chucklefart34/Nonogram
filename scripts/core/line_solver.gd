class_name LineSolver
extends RefCounted
## Exact single-line nonogram deduction.
##
## Given the current knowledge of a line (UNKNOWN / EMPTY / FILLED per cell)
## and its clue blocks, returns the line with every cell that is forced in
## *all* valid placements resolved. Uses a forward/backward dynamic program,
## O(n^2 * k) per line, which is fast enough for 25x25 boards.

const UNKNOWN := -1
const EMPTY := 0
const FILLED := 1


## Computes the clue (list of block lengths) for a solved line of 0/1 values.
static func clues_for(line: PackedInt32Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	var run := 0
	for v in line:
		if v == FILLED:
			run += 1
		elif run > 0:
			out.append(run)
			run = 0
	if run > 0:
		out.append(run)
	return out


## Returns the deduced line, or an empty array if the line is contradictory.
static func solve_line(cells: PackedInt32Array, blocks: PackedInt32Array) -> PackedInt32Array:
	var n := cells.size()
	var k := blocks.size()
	var w := k + 1

	# Prefix count of known-empty cells, to test "no EMPTY in [a, b)" in O(1).
	var pe := PackedInt32Array()
	pe.resize(n + 1)
	pe.fill(0)
	for i in n:
		pe[i + 1] = pe[i] + (1 if cells[i] == EMPTY else 0)

	# fwd[i][j]: the first i cells can hold exactly the first j blocks.
	var fwd := PackedByteArray()
	fwd.resize((n + 1) * w)
	fwd.fill(0)
	fwd[0] = 1
	for i in range(1, n + 1):
		for j in range(w):
			var v: bool = fwd[(i - 1) * w + j] == 1 and cells[i - 1] != FILLED
			if not v and j > 0:
				var b: int = blocks[j - 1]
				var s: int = i - b
				if s >= 0 and pe[i] - pe[s] == 0:
					if s == 0:
						v = j == 1
					else:
						v = cells[s - 1] != FILLED and fwd[(s - 1) * w + j - 1] == 1
			if v:
				fwd[i * w + j] = 1
	if fwd[n * w + k] == 0:
		return PackedInt32Array()

	# bwd[i][j]: cells [i, n) can hold exactly blocks j..k-1.
	var bwd := PackedByteArray()
	bwd.resize((n + 2) * w)
	bwd.fill(0)
	bwd[n * w + k] = 1
	for i in range(n - 1, -1, -1):
		for j in range(k, -1, -1):
			var v: bool = bwd[(i + 1) * w + j] == 1 and cells[i] != FILLED
			if not v and j < k:
				var e: int = i + blocks[j]
				if e <= n and pe[e] - pe[i] == 0:
					if e == n:
						v = j + 1 == k
					else:
						v = cells[e] != FILLED and bwd[(e + 1) * w + j + 1] == 1
			if v:
				bwd[i * w + j] = 1

	# Which cells can be empty in some valid arrangement?
	var can_empty := PackedByteArray()
	can_empty.resize(n)
	can_empty.fill(0)
	for c in n:
		if cells[c] == FILLED:
			continue
		for j in range(w):
			if fwd[c * w + j] == 1 and bwd[(c + 1) * w + j] == 1:
				can_empty[c] = 1
				break

	# Which cells can be covered by some block in some valid arrangement?
	var diff := PackedInt32Array()
	diff.resize(n + 1)
	diff.fill(0)
	for j in k:
		var b: int = blocks[j]
		for s in range(0, n - b + 1):
			var e: int = s + b
			if pe[e] - pe[s] != 0:
				continue
			var pre: bool
			if s == 0:
				pre = j == 0
			else:
				pre = cells[s - 1] != FILLED and fwd[(s - 1) * w + j] == 1
			if not pre:
				continue
			var suf: bool
			if e == n:
				suf = j + 1 == k
			else:
				suf = cells[e] != FILLED and bwd[(e + 1) * w + j + 1] == 1
			if suf:
				diff[s] += 1
				diff[e] -= 1

	var out := cells.duplicate()
	var acc := 0
	for c in n:
		acc += diff[c]
		var can_fill := acc > 0
		var ce := can_empty[c] == 1
		if can_fill and not ce:
			out[c] = FILLED
		elif ce and not can_fill:
			out[c] = EMPTY
		elif not can_fill and not ce:
			return PackedInt32Array()
	return out
