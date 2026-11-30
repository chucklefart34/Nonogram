class_name ChoiceCard
extends PanelContainer
## A large tappable card used for map nodes, rewards, classes and shop items.
## Auto-sizes to its content, supports hover, keyboard focus and disabled state.

signal pressed

var accent := UIKit.PURPLE
var disabled := false:
	set(v):
		disabled = v
		_refresh()
var content: VBoxContainer
var _hover := false
var _press_pos := Vector2.INF


static func make(title_text: String, body_text: String, accent_color: Color, icon: Control = null, footer_text: String = "") -> ChoiceCard:
	var c := ChoiceCard.new()
	c.accent = accent_color
	var row := UIKit.hbox(18)
	if icon != null:
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(icon)
	c.content = UIKit.vbox(6)
	c.content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var t := UIKit.label(title_text, UIKit.FS_LARGE, accent_color.darkened(0.25))
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.content.add_child(t)
	if not body_text.is_empty():
		c.content.add_child(UIKit.label(body_text, UIKit.FS_SMALL + 1, UIKit.TEXT, HORIZONTAL_ALIGNMENT_LEFT, true))
	if not footer_text.is_empty():
		c.content.add_child(UIKit.label(footer_text, UIKit.FS_SMALL, UIKit.GOLD, HORIZONTAL_ALIGNMENT_LEFT, true))
	row.add_child(c.content)
	c.add_child(row)
	return c


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_PASS
	custom_minimum_size.y = maxf(custom_minimum_size.y, UIKit.TOUCH_MIN + 20)
	for c in find_children("*", "Control", true, false):
		if c is Label or c is GameIcon or c is RelicIcon or c is BoxContainer:
			(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	mouse_entered.connect(func() -> void:
		_hover = true
		_refresh())
	mouse_exited.connect(func() -> void:
		_hover = false
		_refresh())
	focus_entered.connect(_refresh)
	focus_exited.connect(_refresh)
	_refresh()


func _refresh() -> void:
	var hot := (_hover or has_focus()) and not disabled
	var bg := UIKit.PANEL_HI if hot else UIKit.PANEL
	var border := accent if hot else Color(accent, 0.45)
	if disabled:
		bg = Color(UIKit.PANEL, 0.6)
		border = Color(UIKit.PANEL_LINE, 0.5)
	var s := UIKit.card(bg, 16, 3 if hot else 2, border if hot else UIKit.PANEL_LINE, 20)
	s.shadow_color = Color(accent, 0.35) if hot else Color(UIKit.INK, 0.18)
	s.shadow_offset = Vector2(0, 6 if hot else 4)
	add_theme_stylebox_override("panel", s)
	modulate = Color(1, 1, 1, 0.55) if disabled else Color.WHITE


func _gui_input(event: InputEvent) -> void:
	if disabled:
		return
	var activate := false
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press_pos = event.global_position
		else:
			activate = get_global_rect().has_point(event.global_position) \
				and _press_pos != Vector2.INF and _press_pos.distance_to(event.global_position) < 28.0
			_press_pos = Vector2.INF
	elif event.is_action_pressed("ui_accept"):
		activate = true
	if activate:
		accept_event()
		_press_anim()
		AudioManager.play("click", 1.0, -3.0)
		Haptics.light()
		pressed.emit()


func _press_anim() -> void:
	pivot_offset = size / 2.0
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(0.97, 0.97), 0.05)
	tw.tween_property(self, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK)
