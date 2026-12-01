class_name BaseScreen
extends Control
## Base for all screens. Screens build their UI in code via build(), and are
## rebuilt automatically when the layout class changes (portrait <-> wide),
## e.g. when a desktop window is resized or an iPad rotates.

var params := {}
var wide := false
var toasts: ToastLayer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wide = _compute_wide(get_parent_area_size_safe())
	_do_build()
	resized.connect(_on_resized)


func get_parent_area_size_safe() -> Vector2:
	var p := get_parent() as Control
	if p != null and p.size.x > 0.0:
		return p.size
	return get_viewport_rect().size


func _compute_wide(s: Vector2) -> bool:
	return s.x >= 1000.0 and s.x >= s.y * 1.15


func _on_resized() -> void:
	var w := _compute_wide(size)
	if w != wide:
		wide = w
		rebuild()


func rebuild() -> void:
	UIKit.clear(self)
	_do_build()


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
