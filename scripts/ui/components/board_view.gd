class_name BoardView
extends Control
## Draws a PuzzleSession's board with clues, and turns mouse, touch and
## keyboard input into session actions.
##
## Mouse:  left = fill, right = mark X, drag to paint a straight line,
##         wheel / pinch-trackpad = zoom, middle-drag = pan.
## Touch:  tap = current tool, long-press = the other tool, drag = paint a line,
##         two fingers = pinch-zoom / pan.
## Keys:   arrows/WASD move the cursor, Space/J fill, X/K mark,
##         hold Shift while moving to keep painting.

signal action_result(index: int, result: int)

const CLUE_F := 0.62
const LONG_PRESS := 0.32
const MAX_ZOOM := 3.5

var session: PuzzleSession
var colors := {}
var tool := "fill"
var zoom := 1.0
var pan := Vector2.ZERO
var cursor := Vector2i(-1, -1)
var hover := Vector2i(-1, -1)

var _cs := 32.0
var _grid_origin := Vector2.ZERO
var _board_rect := Rect2()
var _max_r := 1
var _max_c := 1

var _pressing := false
var _press_cell := Vector2i(-1, -1)
var _press_time := 0.0
var _pending := false
var _alt_mode := false
var _stroke_action := ""
var _stroke_axis := -1
var _last_cell := Vector2i(-1, -1)
var _stroke_cells := {}
var _stroke_count := 0
var _panning := false
var _touches := {}
var _pinch_dist := 0.0
var _pinch_zoom := 1.0
var _pinch_mid := Vector2.ZERO
var _kb_action := ""

var _pop := {}
var _err := {}
var _flash := {}
var _hint := {}
var _unlock := {}
var _shake := 0.0
var _complete_t := -1.0
var _font: Font


func _ready() -> void:
	clip_contents = true
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP
	_font = get_theme_default_font()
	colors = DB.board_theme(Game.current_style())
	resized.connect(queue_redraw)
	Game.settings_changed.connect(_on_style_changed)


func _on_style_changed() -> void:
	colors = DB.board_theme(Game.current_style())
	queue_redraw()


func set_session(s: PuzzleSession) -> void:
	if session != null:
		_disconnect_session()
	session = s
	session.cells_changed.connect(_on_cells_changed)
	session.line_completed.connect(_on_line_completed)
	session.mistake_made.connect(_on_mistake)
	session.hint_shown.connect(_on_hint)
	session.cells_unlocked.connect(_on_unlocked)
	session.clues_changed.connect(queue_redraw)
	reset_view()


func _disconnect_session() -> void:
	for pair in [[session.cells_changed, _on_cells_changed], [session.line_completed, _on_line_completed],
			[session.mistake_made, _on_mistake], [session.hint_shown, _on_hint],
			[session.cells_unlocked, _on_unlocked], [session.clues_changed, queue_redraw]]:
		var sig: Signal = pair[0]
		var cb: Callable = pair[1]
		if sig.is_connected(cb):
			sig.disconnect(cb)


func _exit_tree() -> void:
	if session != null:
		_disconnect_session()


func reset_view() -> void:
	zoom = 1.0
	pan = Vector2.ZERO
	_complete_t = -1.0
	_pop.clear()
	_err.clear()
	_flash.clear()
	_hint.clear()
	_unlock.clear()
	cursor = Vector2i(-1, -1)
	queue_redraw()


func celebrate() -> void:
	_complete_t = 0.0


# --- Layout -------------------------------------------------------------------

func _layout() -> void:
	var p := session.puzzle
	_max_r = 1
	_max_c = 1
	for c in p.row_clues:
		var rc: PackedInt32Array = c
		_max_r = maxi(_max_r, rc.size())
	for c in p.col_clues:
		var cc: PackedInt32Array = c
		_max_c = maxi(_max_c, cc.size())
	var units := Vector2(p.width + _max_r * CLUE_F + 0.35, p.height + _max_c * CLUE_F + 0.35)
	var pad := 14.0
	var base := minf((size.x - pad * 2.0) / units.x, (size.y - pad * 2.0) / units.y)
	base = clampf(base, 6.0, 110.0)
	_cs = base * zoom
	var total := units * _cs
	var top_left := (size - total) / 2.0 + pan
	_grid_origin = top_left + Vector2(_max_r * CLUE_F + 0.35, _max_c * CLUE_F + 0.35) * _cs
	_board_rect = Rect2(top_left, total)


func _clamp_pan() -> void:
	if zoom <= 1.001:
		pan = Vector2.ZERO
		return
	var base_total := _board_rect.size / zoom * zoom
	var lim := ((base_total - size) / 2.0).max(Vector2.ZERO) + Vector2(60, 60)
	pan = pan.clamp(-lim, lim)


func cell_at(pos: Vector2, clamp_to_grid: bool = false) -> Vector2i:
	if session == null:
		return Vector2i(-1, -1)
	var p := session.puzzle
	var local := (pos - _grid_origin) / _cs
	var c := Vector2i(floori(local.x), floori(local.y))
	if clamp_to_grid:
		return c.clamp(Vector2i.ZERO, Vector2i(p.width - 1, p.height - 1))
	if c.x < 0 or c.y < 0 or c.x >= p.width or c.y >= p.height:
		return Vector2i(-1, -1)
	return c


func cell_rect(x: int, y: int) -> Rect2:
	return Rect2(_grid_origin + Vector2(x, y) * _cs, Vector2(_cs, _cs))


func cell_size() -> float:
	return _cs


## Board-local position of a point in cell coordinates (cell (x, y) centre = (x, y)).
func grid_to_local(p: Vector2) -> Vector2:
	return _grid_origin + (p + Vector2(0.5, 0.5)) * _cs


func cell_center_global(i: int) -> Vector2:
	var p := session.puzzle
	return get_global_transform() * cell_rect(i % p.width, i / p.width).get_center()


# --- Drawing --------------------------------------------------------------------

func _draw() -> void:
	if session == null or session.puzzle == null:
		return
	_layout()
	var p := session.puzzle
	var b := session.board
	var shake_off := Vector2(sin(_shake * 60.0) * _shake * 18.0, 0) if _shake > 0.0 else Vector2.ZERO
	draw_set_transform(shake_off, 0.0, Vector2.ONE)

	# Paper
	var frame := UIKit.sb(colors["paper"], int(_cs * 0.35), maxi(2, int(_cs * 0.08)), colors["frame"], 0)
	frame.shadow_color = Color(UIKit.INK, 0.22)
	frame.shadow_size = 1
	frame.shadow_offset = Vector2(0, maxf(3.0, _cs * 0.1))
	draw_style_box(frame, _board_rect.grow(_cs * 0.18))

	var grid_size := Vector2(p.width, p.height) * _cs
	var row_strip := Rect2(Vector2(_board_rect.position.x + _cs * 0.1, _grid_origin.y), Vector2(_grid_origin.x - _board_rect.position.x - _cs * 0.15, grid_size.y))
	var col_strip := Rect2(Vector2(_grid_origin.x, _board_rect.position.y + _cs * 0.1), Vector2(grid_size.x, _grid_origin.y - _board_rect.position.y - _cs * 0.15))
	draw_rect(row_strip, colors["clue_bg"])
	draw_rect(col_strip, colors["clue_bg"])

	var focus := cursor if cursor.x >= 0 else hover
	# Row/col highlight in clue strips
	if focus.x >= 0:
		draw_rect(Rect2(row_strip.position.x, _grid_origin.y + focus.y * _cs, row_strip.size.x, _cs), Color(colors["highlight"], 0.8))
		draw_rect(Rect2(_grid_origin.x + focus.x * _cs, col_strip.position.y, _cs, col_strip.size.y), Color(colors["highlight"], 0.8))

	# Cells
	for y in p.height:
		for x in p.width:
			var i := y * p.width + x
			var r := cell_rect(x, y)
			var block_alt := ((x / 5) + (y / 5)) % 2 == 1
			var bg: Color = colors["paper_alt"] if block_alt else colors["paper"]
			if focus.x >= 0 and (focus.x == x or focus.y == y):
				bg = bg.lerp(colors["highlight"], 0.45)
			draw_rect(r, bg)
			var st := b.cells[i]
			if b.locked[i] == 1:
				_draw_locked(r)
			if st == BoardState.FILLED:
				var k := 1.0
				if _pop.has(i):
					var t := 1.0 - float(_pop[i]) / 0.2
					k = lerpf(0.5, 1.0, ease(t, 0.4)) + 0.12 * sin(t * PI)
				var col: Color = colors["fill"]
				var is_bonus := session.bonus.has(i)
				if is_bonus:
					col = Color(str(session.bonus[i]))
				if _complete_t >= 0.0:
					var wave := clampf(_complete_t * 2.2 - float(x + y) / float(p.width + p.height) * 1.4, 0.0, 1.0)
					col = col.lerp(colors["fill_hi"], sin(wave * PI))
				var inset := _cs * 0.06
				var rr := Rect2(r.get_center() - (r.size * 0.5 - Vector2(inset, inset)) * k, (r.size - Vector2(inset, inset) * 2.0) * k)
				draw_rect(rr, col)
				# Watercolour wash: per-cell tone variation and pigment pooling at the edges.
				var h := float((i * 7919 + 13) % 97) / 97.0
				draw_rect(rr, Color(colors["paper"], 0.06 + h * 0.1))
				draw_rect(rr.grow(-0.5), Color(col.darkened(0.35), 0.45), false, maxf(1.0, _cs * 0.045))
				if is_bonus:
					# Upgrade-placed cell: bright border + spark so it reads as a gift.
					draw_rect(rr.grow(-_cs * 0.04), Color(col.lightened(0.45), 0.9), false, maxf(1.5, _cs * 0.06))
					var c := rr.get_center()
					var sp := _cs * 0.12
					draw_colored_polygon(PackedVector2Array([c + Vector2(0, -sp), c + Vector2(sp * 0.35, 0), c + Vector2(0, sp), c + Vector2(-sp * 0.35, 0)]), Color(1, 1, 1, 0.75))
			elif st == BoardState.MARKED and session.mode != null and session.mode.draw_cell(self, i, r, st):
				pass
			elif st == BoardState.MARKED:
				var mcol: Color = Color(str(session.bonus[i])) if session.bonus.has(i) else colors["mark"]
				_draw_x(r, mcol, 0.22, maxf(1.2, _cs * (0.09 if session.bonus.has(i) else 0.07)))
			elif st == BoardState.ERROR:
				draw_rect(r.grow(-1.0), Color(colors["error"], 0.16))
				_draw_x(r, colors["error"], 0.2, maxf(1.5, _cs * 0.1))
			if session.special.has(i):
				_draw_special(r, str(session.special[i]))
			if session.awaiting_next and p.solution[i] == 1 and st != BoardState.FILLED:
				# After an attack: show the cells that were missed.
				draw_rect(r.grow(-_cs * 0.12), Color(UIKit.GOLD, 0.9), false, maxf(1.5, _cs * 0.08))
			if _err.has(i):
				draw_rect(r, Color(colors["error"], float(_err[i]) * 1.2))
			if _unlock.has(i):
				draw_rect(r, Color(UIKit.GOLD, float(_unlock[i])))

	# Line flashes
	for key in _flash:
		var k: Vector2i = key
		var a := float(_flash[key])
		var rect := Rect2(_grid_origin.x, _grid_origin.y + k.y * _cs, grid_size.x, _cs) if k.x == 0 \
			else Rect2(_grid_origin.x + k.y * _cs, _grid_origin.y, _cs, grid_size.y)
		draw_rect(rect, Color(UIKit.GOLD, a * 0.45))
	for key in _hint:
		var k: Vector2i = key
		var a := float(_hint[key])
		var rect := Rect2(_grid_origin.x, _grid_origin.y + k.y * _cs, grid_size.x, _cs) if k.x == 0 \
			else Rect2(_grid_origin.x + k.y * _cs, _grid_origin.y, _cs, grid_size.y)
		draw_rect(rect, Color(UIKit.BLUE, a * 0.35))
		draw_rect(rect, Color(UIKit.BLUE, a), false, maxf(2.0, _cs * 0.08))

	# Grid lines
	var thin: Color = colors["line"]
	var bold: Color = colors["bold"]
	for x in p.width + 1:
		var px := _grid_origin.x + x * _cs
		var is_bold := x % 5 == 0 or x == p.width
		draw_line(Vector2(px, _grid_origin.y), Vector2(px, _grid_origin.y + grid_size.y), bold if is_bold else thin, 2.0 if is_bold else 1.0)
	for y in p.height + 1:
		var py := _grid_origin.y + y * _cs
		var is_bold := y % 5 == 0 or y == p.height
		draw_line(Vector2(_grid_origin.x, py), Vector2(_grid_origin.x + grid_size.x, py), bold if is_bold else thin, 2.0 if is_bold else 1.0)

	_draw_clues()
	if session.mode != null:
		session.mode.draw_overlay(self)

	# Keyboard cursor
	if cursor.x >= 0:
		var cr := cell_rect(cursor.x, cursor.y).grow(1.5)
		var cs := UIKit.sb(Color.TRANSPARENT, int(_cs * 0.18), maxi(2, int(_cs * 0.1)), UIKit.GOLD, 0)
		cs.draw_center = false
		draw_style_box(cs, cr)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_x(r: Rect2, col: Color, inset_f: float, w: float) -> void:
	var a := r.position + r.size * inset_f
	var bb := r.end - r.size * inset_f
	draw_line(a, bb, col, w, true)
	draw_line(Vector2(bb.x, a.y), Vector2(a.x, bb.y), col, w, true)


func _draw_locked(r: Rect2) -> void:
	draw_rect(r.grow(-1.0), Color(colors["bold"], 0.22))
	var step := _cs * 0.25
	var t := 0.0
	while t < _cs * 2.0:
		var a := r.position + Vector2(t, 0)
		var bb := r.position + Vector2(0, t)
		if t > _cs:
			a = r.position + Vector2(_cs, t - _cs)
			bb = r.position + Vector2(t - _cs, _cs)
		draw_line(a, bb, Color(colors["bold"], 0.35), 1.0)
		t += step
	var c := r.get_center()
	var s := _cs * 0.16
	draw_rect(Rect2(c + Vector2(-s, -s * 0.2), Vector2(s * 2.0, s * 1.6)), colors["bold"])
	draw_arc(c + Vector2(0, -s * 0.2), s * 0.7, PI, TAU, 10, colors["bold"], maxf(1.0, _cs * 0.05))


func _clue_numbers(clue: PackedInt32Array) -> Array:
	var out := []
	for v in clue:
		out.append(v)
	if out.is_empty():
		out.append(0)
	return out


func _draw_clues() -> void:
	var p := session.puzzle
	var fs := int(clampf(_cs * 0.48, 9.0, 44.0))
	var step := _cs * CLUE_F
	var txt: Color = colors["clue_text"]
	var done_c: Color = colors["clue_done"]
	var glow := session.attack_mode and not session.awaiting_next and Effects.stat(session.run, "line_glow") > 0.0
	if glow:
		var gc := Color(str(DB.upgrade("proofreader").get("color", "#5ec98a")), 0.35)
		for y in p.height:
			if session.line_exact(true, y):
				draw_rect(Rect2(Vector2(_grid_origin.x - step * maxf(1.0, p.row_clues[y].size()) - _cs * 0.1, _grid_origin.y + y * _cs), Vector2(step * maxf(1.0, p.row_clues[y].size()) + _cs * 0.1, _cs)), gc)
		for x in p.width:
			if session.line_exact(false, x):
				draw_rect(Rect2(Vector2(_grid_origin.x + x * _cs, _grid_origin.y - step * maxf(1.0, p.col_clues[x].size()) - _cs * 0.1), Vector2(_cs, step * maxf(1.0, p.col_clues[x].size()) + _cs * 0.1)), gc)
	for y in p.height:
		var nums := _clue_numbers(p.row_clues[y])
		var hidden := session.hidden_rows[y] == 1 and session.row_done[y] == 0
		var inverted := session.inverted_rows[y] == 1 and not hidden
		var col := done_c if session.row_done[y] == 1 else txt
		var cy := _grid_origin.y + (y + 0.5) * _cs
		if hidden:
			_draw_fog(Vector2(_grid_origin.x - step * 0.75, cy), fs)
			continue
		if inverted:
			nums.reverse()
			_draw_notch(Vector2(_grid_origin.x - nums.size() * step - _cs * 0.2, cy), true)
		for k in nums.size():
			var cx := _grid_origin.x - (nums.size() - k - 0.5) * step - _cs * 0.08
			_draw_num(str(nums[k]), Vector2(cx, cy), fs, UIKit.RED.darkened(0.1) if inverted and session.row_done[y] == 0 else col)
	for x in p.width:
		var nums := _clue_numbers(p.col_clues[x])
		var hidden := session.hidden_cols[x] == 1 and session.col_done[x] == 0
		var inverted := session.inverted_cols[x] == 1 and not hidden
		var col := done_c if session.col_done[x] == 1 else txt
		var cx := _grid_origin.x + (x + 0.5) * _cs
		if hidden:
			_draw_fog(Vector2(cx, _grid_origin.y - step * 0.75), fs)
			continue
		if inverted:
			nums.reverse()
			_draw_notch(Vector2(cx, _grid_origin.y - nums.size() * step - _cs * 0.2), false)
		for k in nums.size():
			var cy := _grid_origin.y - (nums.size() - k - 0.5) * step - _cs * 0.06
			_draw_num(str(nums[k]), Vector2(cx, cy), fs, UIKit.RED.darkened(0.1) if inverted and session.col_done[x] == 0 else col)


func _draw_num(t: String, center: Vector2, fs: int, col: Color) -> void:
	var w := _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(_font, Vector2(center.x - w / 2.0, center.y + fs * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _draw_fog(center: Vector2, fs: int) -> void:
	var r := _cs * 0.36
	draw_circle(center, r, Color(UIKit.PURPLE, 0.25))
	draw_circle(center + Vector2(r * 0.5, -r * 0.2), r * 0.7, Color(UIKit.PURPLE, 0.2))
	_draw_num("?", center, fs, UIKit.PURPLE_DARK)


func _draw_notch(at: Vector2, is_row: bool) -> void:
	var s := _cs * 0.16
	var pts: PackedVector2Array
	if is_row:
		pts = PackedVector2Array([at + Vector2(-s, 0), at + Vector2(s * 0.6, -s), at + Vector2(s * 0.6, s)])
	else:
		pts = PackedVector2Array([at + Vector2(0, -s), at + Vector2(-s, s * 0.6), at + Vector2(s, s * 0.6)])
	draw_colored_polygon(pts, UIKit.RED)


# --- Animation ----------------------------------------------------------------

func _process(delta: float) -> void:
	var dirty := session != null and session.mode != null and session.mode.animating() and not session.paused
	if _pressing and _pending:
		_press_time += delta
		if _press_time >= LONG_PRESS:
			_pending = false
			_alt_mode = true
			_stroke_action = _action_for(_press_cell, tool != "mark")
			Haptics.medium()
			_apply(_press_cell)
	for dv in [_pop, _err, _flash, _hint, _unlock]:
		var d: Dictionary = dv
		if not d.is_empty():
			dirty = true
			var rate := 0.5 if is_same(d, _hint) else 1.0
			for k in d.keys():
				d[k] = float(d[k]) - delta * rate
				if float(d[k]) <= 0.0:
					d.erase(k)
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta)
		dirty = true
	if _complete_t >= 0.0 and _complete_t < 2.0:
		_complete_t += delta
		dirty = true
	if dirty:
		queue_redraw()


func _on_cells_changed(indices: Array) -> void:
	for i in indices:
		if session.board.cells[int(i)] == BoardState.FILLED and not _pop.has(i):
			_pop[i] = 0.2
	queue_redraw()


func _on_line_completed(is_row: bool, idx: int) -> void:
	_flash[Vector2i(0 if is_row else 1, idx)] = 0.6
	queue_redraw()


func _on_mistake(index: int, _penalized: bool, _forgiven: bool) -> void:
	_err[index] = 0.5
	_shake = 0.25
	queue_redraw()


func _on_hint(is_row: bool, idx: int, _indices: Array) -> void:
	_hint[Vector2i(0 if is_row else 1, idx)] = 1.0
	queue_redraw()


func _on_unlocked(indices: Array) -> void:
	for i in indices:
		_unlock[i] = 0.6
	queue_redraw()


# --- Input --------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if session == null:
		return
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_touches[st.index] = st.position
		else:
			_touches.erase(st.index)
		if _touches.size() >= 2:
			_begin_pinch()
		return
	if event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		_touches[sd.index] = sd.position
		if _touches.size() >= 2:
			_update_pinch()
			accept_event()
		return
	if event is InputEventMagnifyGesture:
		zoom_by((event as InputEventMagnifyGesture).factor, (event as InputEventMagnifyGesture).position)
		accept_event()
		return
	if event is InputEventPanGesture:
		if zoom > 1.0:
			pan -= (event as InputEventPanGesture).delta * 12.0
			_clamp_pan()
			queue_redraw()
		accept_event()
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				if mb.pressed:
					zoom_by(1.1, mb.position)
				accept_event()
			MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed:
					zoom_by(1.0 / 1.1, mb.position)
				accept_event()
			MOUSE_BUTTON_MIDDLE:
				_panning = mb.pressed
				accept_event()
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT:
				if _touches.size() >= 2:
					return
				if mb.pressed:
					_on_press(mb.position, mb.button_index, mb.device == InputEvent.DEVICE_ID_EMULATION)
				else:
					_on_release()
				accept_event()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _panning:
			pan += mm.relative
			_clamp_pan()
			queue_redraw()
			return
		var c := cell_at(mm.position)
		if c != hover and mm.device != InputEvent.DEVICE_ID_EMULATION:
			hover = c
			queue_redraw()
		if _pressing and _touches.size() < 2:
			_on_drag(mm.position)


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		hover = Vector2i(-1, -1)
		queue_redraw()


func _action_for(c: Vector2i, mark_mode: bool) -> String:
	if session.paused or session.finished:
		return ""
	var st := session.board.get_cell(session.puzzle.index(c.x, c.y))
	if st == BoardState.MARKED:
		return "unmark"
	if st == BoardState.FILLED and session.attack_mode:
		return "unfill"
	if st != BoardState.UNKNOWN:
		return ""
	return "mark" if mark_mode else "fill"


func _on_press(pos: Vector2, button: int, touch: bool) -> void:
	var c := cell_at(pos)
	if c.x < 0:
		return
	cursor = Vector2i(-1, -1)
	_pressing = true
	_press_cell = c
	_last_cell = c
	_stroke_axis = -1
	_stroke_cells.clear()
	_stroke_count = 0
	_alt_mode = false
	session.begin_stroke()
	if touch:
		_pending = true
		_press_time = 0.0
		_stroke_action = ""
	else:
		_pending = false
		var mark_mode := button == MOUSE_BUTTON_RIGHT or tool == "mark"
		_stroke_action = _action_for(c, mark_mode)
		_apply(c)


func _on_drag(pos: Vector2) -> void:
	var c := cell_at(pos, true)
	if c == _last_cell:
		return
	if _pending:
		_pending = false
		_stroke_action = _action_for(_press_cell, tool == "mark")
		_apply(_press_cell)
	if _stroke_axis == -1:
		var d := c - _press_cell
		_stroke_axis = 0 if absi(d.x) >= absi(d.y) else 1
	if _stroke_axis == 0:
		c.y = _press_cell.y
	else:
		c.x = _press_cell.x
	var from := _last_cell
	var dir := Vector2i(signi(c.x - from.x), signi(c.y - from.y))
	var cur := from
	var guard := 0
	while cur != c and guard < 64:
		cur += dir
		guard += 1
		_apply(cur)
	_last_cell = c


func _on_release() -> void:
	if not _pressing:
		return
	if _pending:
		_pending = false
		_stroke_action = _action_for(_press_cell, tool == "mark")
		_apply(_press_cell)
	session.end_stroke()
	_pressing = false
	_stroke_cells.clear()


func _apply(c: Vector2i) -> void:
	if _stroke_action.is_empty():
		return
	var i := session.puzzle.index(c.x, c.y)
	if _stroke_cells.has(i):
		return
	_stroke_cells[i] = true
	var st := session.board.get_cell(i)
	# A stroke only changes cells that match its starting intent.
	if _stroke_action == "unmark" and st != BoardState.MARKED:
		return
	if _stroke_action == "unfill" and st != BoardState.FILLED:
		return
	if _stroke_action != "unmark" and _stroke_action != "unfill" and st != BoardState.UNKNOWN:
		return
	var res := session.act(i, _stroke_action)
	if res == PuzzleSession.Result.CHANGED:
		_stroke_count += 1
		if _stroke_action == "fill":
			AudioManager.play("fill", 1.0 + minf(_stroke_count, 14) * 0.035, -2.0)
			Haptics.light()
		else:
			AudioManager.play("mark", 1.0 + randf_range(-0.05, 0.05), -4.0)
	elif res == PuzzleSession.Result.MISTAKE:
		_stroke_action = ""
	elif res == PuzzleSession.Result.BLOCKED:
		_unlock[i] = 0.3
		_stroke_action = ""
		AudioManager.play("error", 1.0, -6.0)
	action_result.emit(i, res)


## Ends any in-progress stroke (e.g. before submitting an attack).
func end_stroke_if_any() -> void:
	if _pressing:
		_pending = false
		session.end_stroke()
		_pressing = false
		_stroke_action = ""
		_stroke_cells.clear()


func _begin_pinch() -> void:
	if _pressing:
		# Second finger arrived: cancel the pending tap (nothing applied yet).
		if _pending:
			_pending = false
		session.end_stroke()
		_pressing = false
		_stroke_action = ""
	var pts: Array = _touches.values()
	var a: Vector2 = pts[0]
	var b: Vector2 = pts[1]
	_pinch_dist = maxf(1.0, a.distance_to(b))
	_pinch_zoom = zoom
	_pinch_mid = (a + b) / 2.0


func _update_pinch() -> void:
	var pts: Array = _touches.values()
	if pts.size() < 2:
		return
	var a: Vector2 = pts[0]
	var b: Vector2 = pts[1]
	var d := maxf(1.0, a.distance_to(b))
	var mid := (a + b) / 2.0
	var target := clampf(_pinch_zoom * d / _pinch_dist, 1.0, MAX_ZOOM)
	zoom_to(target, mid)
	pan += mid - _pinch_mid
	_pinch_mid = mid
	_clamp_pan()
	queue_redraw()


func zoom_by(factor: float, at: Vector2) -> void:
	zoom_to(clampf(zoom * factor, 1.0, MAX_ZOOM), at)


func zoom_to(new_zoom: float, at: Vector2) -> void:
	if session == null or is_equal_approx(new_zoom, zoom):
		return
	var center := size / 2.0 + pan
	var d := at - center
	var ratio := new_zoom / zoom
	zoom = new_zoom
	pan = at - size / 2.0 - d * ratio
	_layout()
	_clamp_pan()
	queue_redraw()


# --- Keyboard (driven by the puzzle screen) ------------------------------------

func move_cursor(dx: int, dy: int) -> void:
	if session == null:
		return
	var p := session.puzzle
	if cursor.x < 0:
		cursor = hover if hover.x >= 0 else Vector2i(0, 0)
	else:
		cursor = Vector2i(posmod(cursor.x + dx, p.width), posmod(cursor.y + dy, p.height))
	if Input.is_key_pressed(KEY_SHIFT) and not _kb_action.is_empty():
		_kb_apply(_kb_action, true)
	queue_redraw()


func keyboard_action(mark: bool) -> void:
	if session == null:
		return
	if cursor.x < 0:
		cursor = hover if hover.x >= 0 else Vector2i(0, 0)
	var act := _action_for(cursor, mark)
	_kb_action = act
	_kb_apply(act, false)


func _kb_apply(act: String, continuing: bool) -> void:
	if act.is_empty():
		return
	session.begin_stroke()
	_stroke_action = act
	_stroke_cells.clear()
	if continuing:
		_stroke_count += 1
	else:
		_stroke_count = 0
	_apply(cursor)
	session.end_stroke()
	queue_redraw()


## Special cell marker: Gold Leaf (top-right) or Vermilion Seal (bottom-left).
func _draw_special(r: Rect2, kind: String) -> void:
	var m := _cs * 0.3
	var lw := maxf(1.0, _cs * 0.04)
	if kind == "gold":
		var c := r.position + Vector2(r.size.x - m * 0.62, m * 0.62)
		var d := m * 0.42
		var pts := PackedVector2Array([c + Vector2(0, -d), c + Vector2(d, 0), c + Vector2(0, d), c + Vector2(-d, 0)])
		draw_colored_polygon(pts, Color("#e3a92b"))
		pts.append(pts[0])
		draw_polyline(pts, Color(UIKit.INK, 0.8), lw, true)
		draw_line(c + Vector2(-d * 0.35, -d * 0.1), c + Vector2(d * 0.1, -d * 0.45), Color(1, 1, 1, 0.8), lw, true)
	else:
		var rr := Rect2(r.position + Vector2(m * 0.18, r.size.y - m * 1.05), Vector2(m * 0.85, m * 0.85))
		draw_rect(rr, Color(UIKit.RED, 0.92))
		draw_rect(rr.grow(-m * 0.12), Color(UIKit.CREAM, 0.9), false, lw)
		draw_rect(rr, Color(UIKit.INK, 0.6), false, maxf(1.0, lw * 0.7))
