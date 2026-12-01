class_name DragScroll
extends ScrollContainer
## ScrollContainer with reliable touch / mouse drag-to-scroll and momentum.
## Works wherever the finger lands (panels, labels, icons, buttons). Once a
## drag passes a small dead zone it claims the gesture and cancels the press,
## so a scroll never triggers the button it started on. Mouse wheel and
## scrollbars keep working as normal.

const DEADZONE := 14.0
static var _claimed: DragScroll = null
static var _synthesizing := false

var _down := false
var _dragging := false
var _start := Vector2.ZERO
var _start_scroll := 0.0
var _last := Vector2.ZERO
var _last_ms := 0
var _vel := 0.0


func _ready() -> void:
	# Turn off the built-in touch drag so the two never fight.
	scroll_deadzone = 1000000


func _vertical() -> bool:
	return vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED


func _range() -> float:
	var bar: ScrollBar = get_v_scroll_bar() if _vertical() else get_h_scroll_bar()
	return maxf(0.0, bar.max_value - bar.page)


func _scroll_pos() -> float:
	return float(scroll_vertical if _vertical() else scroll_horizontal)


func _set_scroll(v: float) -> void:
	var c := clampf(v, 0.0, _range())
	if _vertical():
		scroll_vertical = int(c)
	else:
		scroll_horizontal = int(c)


func _blocked_by_overlay() -> bool:
	var m: Node = Game.main
	if m == null or not m.has_method("has_overlay") or not bool(m.call("has_overlay")):
		return false
	var root: Node = m.get("overlay_root")
	return root == null or not root.is_ancestor_of(self)


func _input(event: InputEvent) -> void:
	if _synthesizing or not is_visible_in_tree():
		return
	var emulated := (event is InputEventMouse) and event.device == InputEvent.DEVICE_ID_EMULATION
	if emulated:
		# Touch already handled via ScreenTouch/ScreenDrag; just hide the
		# mouse copies from the GUI while we own the gesture.
		if _dragging:
			get_viewport().set_input_as_handled()
		return
	var is_press := false
	var is_release := false
	var is_move := false
	if event is InputEventScreenTouch:
		if (event as InputEventScreenTouch).index != 0:
			return
		is_press = (event as InputEventScreenTouch).pressed
		is_release = not is_press
	elif event is InputEventScreenDrag:
		if (event as InputEventScreenDrag).index != 0:
			return
		is_move = true
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		is_press = mb.pressed
		is_release = not mb.pressed
	elif event is InputEventMouseMotion:
		is_move = true
	else:
		return
	var local: Vector2 = make_input_local(event).get("position")
	if is_press:
		if Rect2(Vector2.ZERO, size).has_point(local) and not _blocked_by_overlay():
			_down = true
			_dragging = false
			_start = local
			_last = local
			_last_ms = Time.get_ticks_msec()
			_start_scroll = _scroll_pos()
			_vel = 0.0
		return
	if is_move and _down:
		var d := local - _start
		if not _dragging:
			if d.length() < DEADZONE or _claimed != null or _range() <= 0.0:
				return
			var along := absf(d.y) if _vertical() else absf(d.x)
			var across := absf(d.x) if _vertical() else absf(d.y)
			if along < across:
				_down = false
				return
			_dragging = true
			_claimed = self
			_cancel_press()
		var now := Time.get_ticks_msec()
		var step := (local - _last)
		var dt := maxf(1.0, float(now - _last_ms)) / 1000.0
		var inst := -(step.y if _vertical() else step.x) / dt
		_vel = lerpf(_vel, inst, 0.4)
		_last = local
		_last_ms = now
		_set_scroll(_start_scroll - (d.y if _vertical() else d.x))
		get_viewport().set_input_as_handled()
		return
	if is_release and _down:
		_down = false
		if _dragging:
			_dragging = false
			if _claimed == self:
				_claimed = null
			if Time.get_ticks_msec() - _last_ms > 80:
				_vel = 0.0
			get_viewport().set_input_as_handled()


## Release the GUI's pressed control off-screen so it doesn't activate.
func _cancel_press() -> void:
	var off := Vector2(-100000, -100000)
	var mv := InputEventMouseMotion.new()
	mv.button_mask = MOUSE_BUTTON_MASK_LEFT
	mv.position = off
	mv.global_position = off
	_synthesizing = true
	get_viewport().push_input(mv, true)
	_synthesizing = false
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = Vector2(-100000, -100000)
	up.global_position = up.position
	_synthesizing = true
	get_viewport().push_input(up, true)
	_synthesizing = false


func _process(delta: float) -> void:
	if _dragging or absf(_vel) < 20.0:
		return
	_set_scroll(_scroll_pos() + _vel * delta)
	_vel *= pow(0.05, delta)
	var p := _scroll_pos()
	if p <= 0.0 or p >= _range():
		_vel = 0.0
