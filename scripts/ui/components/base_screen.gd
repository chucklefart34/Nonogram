class_name BaseScreen
extends Control
## Base for all screens. Screens build their UI in code via build(), and are
## rebuilt automatically when the layout class changes (portrait <-> wide),
## e.g. when a desktop window is resized or an iPad rotates.

var params := {}
var wide := false
var toasts: ToastLayer

## Fit-to-window: if a screen's content needs more room than the window has,
## the whole screen is scaled down uniformly so nothing ever falls off-page.
const MIN_FIT_SCALE := 0.5
var fit_scale := 1.0
var _fit_avail := Vector2.ZERO
var _fit_shrunk_need := Vector2.ZERO


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wide = _compute_wide(get_parent_area_size_safe())
	_do_build()
	resized.connect(_on_resized)
	get_tree().process_frame.connect(_fit_check)


## Minimum size the screen's content needs, in unscaled units.
func content_min_size() -> Vector2:
	var need := Vector2.ZERO
	for c in get_children():
		if c is Control and not (c is ToastLayer) and (c as Control).visible:
			need = need.max((c as Control).get_combined_minimum_size())
	return need


func _apply_fit(s: float, avail: Vector2) -> void:
	fit_scale = s
	pivot_offset = Vector2.ZERO
	scale = Vector2(s, s)
	offset_left = 0.0
	offset_top = 0.0
	offset_right = avail.x / s - avail.x
	offset_bottom = avail.y / s - avail.y


func _fit_check() -> void:
	if not is_inside_tree() or not is_visible_in_tree():
		return
	var avail := get_parent_area_size_safe()
	if avail.x <= 1.0 or avail.y <= 1.0:
		return
	if not avail.is_equal_approx(_fit_avail):
		# Window changed: start again from full size.
		_fit_avail = avail
		_fit_shrunk_need = Vector2.ZERO
		if fit_scale != 1.0:
			_apply_fit(1.0, avail)
			return
	var need := content_min_size()
	if need.x <= 0.0 or need.y <= 0.0:
		return
	var logical := avail / fit_scale
	var room := minf(logical.x / need.x, logical.y / need.y)
	if room < 0.995:
		var s := maxf(MIN_FIT_SCALE, fit_scale * room * 0.995)
		if s < fit_scale - 0.001:
			_fit_shrunk_need = need
			_apply_fit(s, avail)
	elif fit_scale < 1.0 and (need.x < _fit_shrunk_need.x * 0.97 or need.y < _fit_shrunk_need.y * 0.97):
		# Content got smaller (e.g. a result panel closed): grow back toward 1.
		var g := minf(1.0, fit_scale * room * 0.99)
		if g > fit_scale + 0.01:
			_fit_shrunk_need = need
			_apply_fit(g, avail)


func get_parent_area_size_safe() -> Vector2:
	var p := get_parent() as Control
	if p != null and p.size.x > 0.0:
		return p.size
	return get_viewport_rect().size


func _compute_wide(s: Vector2) -> bool:
	return s.x >= 1000.0 and s.x >= s.y * 1.15


func _on_resized() -> void:
	var w := _compute_wide(get_parent_area_size_safe())
	if w != wide:
		wide = w
		rebuild(false)


## Rebuilds the screen. By default every scroll area keeps its position
## (buying an upgrade shouldn't jump you to the top); pass false for a fresh
## page, e.g. when switching tabs.
func rebuild(keep_scroll: bool = true) -> void:
	var saved := _scroll_positions() if keep_scroll else []
	UIKit.clear(self)
	if fit_scale != 1.0:
		_apply_fit(1.0, get_parent_area_size_safe())
	_fit_shrunk_need = Vector2.ZERO
	_do_build()
	if not saved.is_empty():
		_restore_scroll.call_deferred(saved)
		_restore_scroll_later(saved)


func _scroll_positions() -> Array:
	var out := []
	for sc in find_children("*", "ScrollContainer", true, false):
		var c := sc as ScrollContainer
		if c != null and not c.is_queued_for_deletion():
			out.append(Vector2i(c.scroll_horizontal, c.scroll_vertical))
	return out


func _restore_scroll(saved: Array) -> void:
	if not is_inside_tree():
		return
	var scs := find_children("*", "ScrollContainer", true, false)
	var k := 0
	for sc in scs:
		var c := sc as ScrollContainer
		if c == null or c.is_queued_for_deletion():
			continue
		if k >= saved.size():
			break
		var v: Vector2i = saved[k]
		c.scroll_horizontal = v.x
		c.scroll_vertical = v.y
		k += 1


func _restore_scroll_later(saved: Array) -> void:
	await get_tree().process_frame
	_restore_scroll(saved)


func _do_build() -> void:
	build()
	toasts = ToastLayer.new()
	add_child(toasts)
	_focus_default.call_deferred()


## Override in subclasses.
func build() -> void:
	pass


## Override to return the control that should receive keyboard focus.
func default_focus() -> Control:
	return null


func _focus_default() -> void:
	if Game.is_touch():
		return
	var c := default_focus()
	if c != null and is_instance_valid(c) and c.is_visible_in_tree():
		c.grab_focus()


func toast(text: String, kind: String = "info") -> void:
	if toasts != null:
		toasts.show_toast(text, kind)


## Override to handle Escape / back.
func on_back() -> void:
	pass


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		on_back()


## Standard page scaffold: margins + vertical box. Returns the vbox.
func page(max_w: float = 900.0, sep: int = 18) -> VBoxContainer:
	var m := UIKit.margin(28, 24, 28, 24)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(m)
	var v := UIKit.vbox(sep)
	if max_w > 0.0:
		var mw := UIKit.max_width(v, max_w)
		m.add_child(mw)
	else:
		m.add_child(v)
	return v


func header(title_text: String, back_cb: Callable = Callable()) -> HBoxContainer:
	var h := UIKit.hbox(14)
	if back_cb.is_valid():
		var b := UIKit.button("", back_cb, "GhostButton", 72)
		b.custom_minimum_size.x = 72
		# Centre the arrow with a container so it follows the button's real size.
		var cc := CenterContainer.new()
		cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cc.add_child(GameIcon.make("back", 34, UIKit.TEXT))
		b.add_child(cc)
		b.tooltip_text = "Back (Esc)"
		h.add_child(b)
	var t := UIKit.label(title_text, UIKit.FS_TITLE, UIKit.GOLD)
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UIKit.expand(t)
	h.add_child(t)
	return h
