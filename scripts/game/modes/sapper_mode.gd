class_name SapperMode
extends ClassMode
## Minesweeper meets picross. Half the clue lines are hidden (always kept
## logically solvable). "Mark" becomes Dig: a dug cell shows how many inked
## cells touch it (8 neighbours) and zeros flood open. Digging an inked cell
## is a mine: an instant mistake. Safe digs add damage at submit.

var counts := {}   # dug cell index -> neighbouring ink count
var dug := 0
var booms := 0

const NUM_COLORS := ["#2f5d8a", "#4c8a37", "#c2412d", "#24476b", "#8a3a2b", "#2a7a7a", "#2b2722", "#6f6553"]


func begin_attack() -> void:
	counts = {}
	dug = 0
	booms = 0
	var p := s.puzzle
	s._setup_fog(int(round(float(p.width + p.height) * num("hide_fraction", 0.5))))
	var openings := int(num("openings", 1)) + int(Effects.stat(s.run, "sapper_openings"))
	for k in openings:
		var best := -1
		var best_c := 99
		var r := RandomNumberGenerator.new()
		r.seed = int(s.node.get("seed", 1)) * 17 + s.attack_no * 7 + k
		var order := range(p.cell_count())
		for i in range(order.size() - 1, 0, -1):
			var j := r.randi_range(0, i)
			var t: int = order[i]
			order[i] = order[j]
			order[j] = t
		for i in order:
			if p.solution[i] == 0 and s.board.cells[i] == BoardState.UNKNOWN and not s.bonus.has(i):
				var c := adjacent(i)
				if c < best_c:
					best_c = c
					best = i
		if best >= 0:
			_dig(best)


func adjacent(i: int) -> int:
	var p := s.puzzle
	var x := i % p.width
	var y := i / p.width
	var n := 0
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			if dx == 0 and dy == 0:
				continue
			var nx: int = x + dx
			var ny: int = y + dy
			if nx >= 0 and ny >= 0 and nx < p.width and ny < p.height and p.solution[p.index(nx, ny)] == 1:
				n += 1
	return n


func act(i: int, action: String) -> int:
	if action == "mark":
		if s.board.cells[i] != BoardState.UNKNOWN:
			return PuzzleSession.Result.NONE
		if s.puzzle.solution[i] == 1:
			booms += 1
			s.board.set_cell(i, BoardState.ERROR, false)
			s.cells_changed.emit([i])
			s.mode_mistake(i, "Mine!")
			return PuzzleSession.Result.MISTAKE
		_dig(i)
		return PuzzleSession.Result.CHANGED
	if action == "unmark" and counts.has(i):
		return PuzzleSession.Result.NONE
	return -1


## Digs a safe cell; zero-count cells flood into their neighbours.
func _dig(start: int) -> void:
	var p := s.puzzle
	var stack := [start]
	var changed := []
	while not stack.is_empty():
		var i: int = stack.pop_back()
		if counts.has(i) or p.solution[i] == 1 or s.board.cells[i] == BoardState.FILLED:
			continue
		var c := adjacent(i)
		s.board.locked[i] = 0
		s.board.set_cell(i, BoardState.MARKED, false)
		counts[i] = c
		dug += 1
		changed.append(i)
		if c == 0:
			var x := i % p.width
			var y := i / p.width
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					var nx: int = x + dx
					var ny: int = y + dy
					if nx >= 0 and ny >= 0 and nx < p.width and ny < p.height:
						stack.append(p.index(nx, ny))
	if not changed.is_empty():
		s.cells_changed.emit(changed)
		s._check_locks()


func extras() -> Array:
	if dug <= 0:
		return []
	var per := num("dig_damage", 0.5) + Effects.stat(s.run, "sapper_dig_damage")
	return [{"label": "Safe digs x%d" % dug, "amount": per * dug}]


func draw_cell(bv: Control, i: int, r: Rect2, st: int) -> bool:
	if st != BoardState.MARKED or not counts.has(i):
		return false
	var c: int = counts[i]
	bv.draw_rect(r.grow(-1.0), Color("#e9dfc4"))
	if c > 0:
		var font: Font = UIKit.FONT_TITLE
		var fs := int(r.size.y * 0.62)
		var txt := str(c)
		var ts := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		bv.draw_string(font, r.get_center() + Vector2(-ts.x / 2.0, fs * 0.33), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(NUM_COLORS[mini(c, 8) - 1]))
	return true


func mark_label() -> String:
	return "Dig"


func to_save() -> Dictionary:
	return {"counts": counts, "dug": dug, "booms": booms}


func load_save(d: Dictionary) -> void:
	counts = {}
	var src: Dictionary = d.get("counts", {})
	for k in src:
		counts[int(k)] = int(src[k])
	dug = int(d.get("dug", 0))
	booms = int(d.get("booms", 0))
