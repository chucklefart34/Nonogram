class_name BoardState
extends RefCounted
## The player's marks on a puzzle, with grouped undo.
## Pure data; all rules (mistakes, rewards) live in PuzzleSession.

const UNKNOWN := 0
const FILLED := 1
const MARKED := 2  # player's "X" (not verified)
const ERROR := 3   # a wrong fill, revealed as empty

const MAX_UNDO := 300

var puzzle: NonogramPuzzle
var cells := PackedInt32Array()
var locked := PackedByteArray()
var undo_stack: Array = []
var _stroke: Array = []


func _init(p: NonogramPuzzle = null) -> void:
	if p != null:
		setup(p)


func setup(p: NonogramPuzzle) -> void:
	puzzle = p
	cells.resize(p.cell_count())
	cells.fill(UNKNOWN)
	locked.resize(p.cell_count())
	locked.fill(0)
	undo_stack.clear()
	_stroke.clear()


func get_cell(i: int) -> int:
	return cells[i]


## Sets a cell. When `record` is true the change joins the current stroke.
func set_cell(i: int, v: int, record: bool = true) -> void:
	var old := cells[i]
	if old == v:
		return
	cells[i] = v
	if record:
		_stroke.append([i, old, v])


func begin_stroke() -> void:
	_stroke = []


func end_stroke() -> void:
	if not _stroke.is_empty():
		undo_stack.append(_stroke)
		if undo_stack.size() > MAX_UNDO:
			undo_stack.pop_front()
	_stroke = []


func stroke_size() -> int:
	return _stroke.size()


func can_undo() -> bool:
	return not undo_stack.is_empty() or not _stroke.is_empty()


## Reverts the last stroke. Revealed errors are never undone.
func undo() -> Array:
	if not _stroke.is_empty():
		end_stroke()
	if undo_stack.is_empty():
		return []
	var stroke: Array = undo_stack.pop_back()
	var changed := []
	for k in range(stroke.size() - 1, -1, -1):
		var entry: Array = stroke[k]
		var i: int = entry[0]
		if cells[i] == ERROR:
			continue
		cells[i] = int(entry[1])
		changed.append(i)
	return changed


func is_locked(i: int) -> bool:
	return locked[i] == 1


func row_complete(y: int) -> bool:
	for x in puzzle.width:
		var i := y * puzzle.width + x
		if puzzle.solution[i] == 1 and cells[i] != FILLED:
			return false
	return true


func col_complete(x: int) -> bool:
	for y in puzzle.height:
		var i := y * puzzle.width + x
		if puzzle.solution[i] == 1 and cells[i] != FILLED:
			return false
	return true


func is_solved() -> bool:
	for i in cells.size():
		if puzzle.solution[i] == 1 and cells[i] != FILLED:
			return false
	return true


func remaining_fills() -> int:
	var c := 0
	for i in cells.size():
		if puzzle.solution[i] == 1 and cells[i] != FILLED:
			c += 1
	return c


func is_resolved(i: int) -> bool:
	return cells[i] != UNKNOWN


## Player knowledge expressed for the line solver (wrong X marks excluded).
func knowledge() -> PackedInt32Array:
	var k := PackedInt32Array()
	k.resize(cells.size())
	for i in cells.size():
		match cells[i]:
			FILLED:
				k[i] = LineSolver.FILLED
			ERROR:
				k[i] = LineSolver.EMPTY
			MARKED:
				k[i] = LineSolver.EMPTY if puzzle.solution[i] == 0 else LineSolver.UNKNOWN
			_:
				k[i] = LineSolver.UNKNOWN
	return k


func to_dict() -> Dictionary:
	return {"cells": Array(cells), "locked": Array(locked)}


func load_dict(d: Dictionary) -> void:
	var c: Array = d.get("cells", [])
	if c.size() == cells.size():
		for i in c.size():
			cells[i] = int(c[i])
	var l: Array = d.get("locked", [])
	if l.size() == locked.size():
		for i in l.size():
			locked[i] = int(l[i])
