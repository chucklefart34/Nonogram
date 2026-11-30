extends Control
## Root of the game. Hosts the animated background, the active screen and
## modal overlays, and keeps content inside the device safe area (notch,
## home indicator) on iOS.

var bg: BackgroundFX
var safe: MarginContainer
var screen_root: Control
var overlay_root: Control
var current: Control


func _ready() -> void:
	theme = UIKit.build_theme()
	bg = BackgroundFX.new()
	add_child(bg)
	safe = MarginContainer.new()
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(safe)
	screen_root = Control.new()
	screen_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_child(screen_root)
	overlay_root = Control.new()
	overlay_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_child(overlay_root)
	get_viewport().size_changed.connect(_apply_safe_area)
	_apply_safe_area()
	Game.main = self
	Game.boot()


func _apply_safe_area() -> void:
	var m := Vector4.ZERO  # left, top, right, bottom
	if Game.is_mobile():
		var win := Vector2(DisplayServer.window_get_size())
		var sa := DisplayServer.get_display_safe_area()
		var vp := get_viewport_rect().size
		if win.x > 0.0 and win.y > 0.0:
			var k := vp / win
			m = Vector4(sa.position.x * k.x, sa.position.y * k.y,
				maxf(0.0, (win.x - float(sa.end.x)) * k.x), maxf(0.0, (win.y - float(sa.end.y)) * k.y))
	safe.add_theme_constant_override("margin_left", int(m.x))
	safe.add_theme_constant_override("margin_top", int(m.y))
	safe.add_theme_constant_override("margin_right", int(m.z))
	safe.add_theme_constant_override("margin_bottom", int(m.w))


func show_screen(s: Control) -> void:
	clear_overlays()
	var old := current
	current = s
	s.modulate.a = 0.0
	screen_root.add_child(s)
	s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tw := s.create_tween()
	tw.tween_property(s, "modulate:a", 1.0, 0.18)
	if old != null and is_instance_valid(old):
		old.mouse_filter = Control.MOUSE_FILTER_IGNORE
		old.process_mode = Node.PROCESS_MODE_DISABLED
		# The tween must be owned by this (always-processing) root: a tween
		# bound to `old` would pause with it and never free the screen,
		# leaving stale screens stacked under the new one.
		var t2 := create_tween()
		t2.tween_property(old, "modulate:a", 0.0, 0.12)
		t2.tween_callback(old.queue_free)
	# Safety net: drop any other leftover screens immediately.
	for c in screen_root.get_children():
		if c != s and c != old and not c.is_queued_for_deletion():
			c.queue_free()


func push_overlay(o: Control) -> void:
	overlay_root.add_child(o)


func has_overlay() -> bool:
	for c in overlay_root.get_children():
		if not c.is_queued_for_deletion():
			return true
	return false


func clear_overlays() -> void:
	for c in overlay_root.get_children():
		c.queue_free()


func set_bg_tint(c: Color) -> void:
	bg.set_tint(c)
