class_name Overlay
extends Control
## Modal dialog: dims the screen and shows a centered panel.
## Usage: var ov := Overlay.create("Title"); ov.body.add_child(...); Game.main.push_overlay(ov)

signal closed

var body: VBoxContainer
var closable := true
var _panel: PanelContainer
var _title := ""
var _max_w := 760.0
var _scrollable := true


static func create(title_text: String, p_closable: bool = true, max_w: float = 760.0, scrollable: bool = true) -> Overlay:
	var o := Overlay.new()
	o._title = title_text
	o.closable = p_closable
	o._max_w = max_w
	o._scrollable = scrollable
	o.body = UIKit.vbox(14)
	return o


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.01, 0.05, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(_on_dim_input)
	add_child(dim)

	var m := UIKit.margin(24, 40, 24, 40)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(m)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(center)
	_panel = UIKit.panel(UIKit.BG2, 28, 26, UIKit.GOLD_DIM)
	_panel.custom_minimum_size.x = minf(_max_w, get_viewport_rect().size.x - 48.0)
	center.add_child(_panel)

	var v := UIKit.vbox(18)
	_panel.add_child(v)
	var head := UIKit.hbox(12)
	if not _title.is_empty():
		var t := UIKit.label(_title, UIKit.FS_TITLE - 6, UIKit.GOLD)
		UIKit.expand(t)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		head.add_child(t)
	if closable:
		var x := UIKit.button("Close", close, "GhostButton", 64)
		head.add_child(x)
	v.add_child(head)
	if _scrollable:
		var sc := UIKit.scroll(body)
		sc.custom_minimum_size.y = minf(get_viewport_rect().size.y * 0.62, maxf(200.0, body.get_combined_minimum_size().y + 10.0))
		v.add_child(sc)
	else:
		v.add_child(body)

	modulate.a = 0.0
	_panel.scale = Vector2(0.94, 0.94)
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.16)
	tw.parallel().tween_property(_panel, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_panel.resized.connect(func() -> void: _panel.pivot_offset = _panel.size / 2.0)
	_grab_first_focus.call_deferred()


func _grab_first_focus() -> void:
	if Game.is_touch():
		return
	for c in body.find_children("*", "BaseButton", true, false):
		var b := c as BaseButton
		if b.visible and not b.disabled:
			b.grab_focus()
			return


func _on_dim_input(event: InputEvent) -> void:
	if closable and event is InputEventMouseButton and event.pressed:
		close()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if closable:
			close()


func close() -> void:
	if is_queued_for_deletion():
		return
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.12)
	tw.tween_callback(func() -> void:
		closed.emit()
		queue_free())
