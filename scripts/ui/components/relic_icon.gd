class_name RelicIcon
extends Control
## A rarity-ringed medallion with a two-letter glyph. Shows a tooltip with the
## item's description on desktop hover; emits `pressed` on click/tap.

signal pressed

var glyph := "?"
var ring := Color.WHITE
var fill := UIKit.PANEL_HI
var square := false
var dim := false


static func for_relic(id: String, s: float = 56.0) -> RelicIcon:
	var d: Dictionary = DB.relic(id)
	var r := RelicIcon.new()
	r.glyph = str(d.get("glyph", id.substr(0, 2).to_upper()))
	r.ring = DB.rarity_color(str(d.get("rarity", "common")))
	r.fill = r.ring.lightened(0.72)
	r.custom_minimum_size = Vector2(s, s)
	r.tooltip_text = "%s (%s)\n%s" % [d.get("name", id), str(d.get("rarity", "")).capitalize(), d.get("desc", "")]
	return r


static func for_upgrade(id: String, s: float = 56.0) -> RelicIcon:
	var d: Dictionary = DB.upgrade(id)
	var r := RelicIcon.new()
	r.glyph = str(d.get("name", "?")).substr(0, 2).to_upper()
	r.ring = DB.rarity_color(str(d.get("rarity", "common")))
	r.fill = r.ring.lightened(0.7)
	if d.has("color"):
		# Attack upgrades use their board color so placed cells match the icon.
		r.ring = Color(str(d["color"])).darkened(0.15)
		r.fill = Color(str(d["color"])).lightened(0.45)
	r.square = true
	r.custom_minimum_size = Vector2(s, s)
	r.tooltip_text = "%s\n%s" % [d.get("name", id), d.get("desc", "")]
	return r


static func for_consumable(id: String, s: float = 56.0) -> RelicIcon:
	var d: Dictionary = DB.consumable(id)
	var r := RelicIcon.new()
	r.glyph = str(d.get("glyph", "?"))
	r.ring = UIKit.BLUE
	r.fill = Color("#cfe0ee")
	r.square = true
	r.custom_minimum_size = Vector2(s, s)
	r.tooltip_text = "%s\n%s" % [d.get("name", id), d.get("desc", "")]
	return r


static func for_modifier(id: String, s: float = 44.0) -> RelicIcon:
	var d: Dictionary = DB.modifier(id)
	var r := RelicIcon.new()
	r.glyph = str(d.get("glyph", "?"))
	r.ring = UIKit.RED.lerp(UIKit.GOLD, 0.3)
	r.fill = Color("#f3d6cc")
	r.square = true
	r.custom_minimum_size = Vector2(s, s)
	r.tooltip_text = "%s\n%s" % [d.get("name", id), d.get("desc", "")]
	return r


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_entered.connect(func() -> void: _hover(true))
	mouse_exited.connect(func() -> void: _hover(false))


func _hover(on: bool) -> void:
	pivot_offset = size / 2.0
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(1.08, 1.08) if on else Vector2.ONE, 0.1)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pressed.emit()
		accept_event()


func _draw() -> void:
	var s := minf(size.x, size.y)
	var c := size / 2.0
	var r := s * 0.5
	var a := 0.45 if dim else 1.0
	# Watercolour medallion: pale wash, rarity-coloured rim, fine ink outline.
	var lw := maxf(2.0, s * 0.07)
	if square:
		var rect := Rect2(c - Vector2(r, r) * 0.9, Vector2(r, r) * 1.8)
		var st := UIKit.sb(Color(fill, a), int(r * 0.3), int(lw), Color(ring, a), 0)
		st.shadow_color = Color(UIKit.INK, 0.18 * a)
		st.shadow_size = 1
		st.shadow_offset = Vector2(0, maxf(2.0, s * 0.05))
		draw_style_box(st, rect)
		draw_style_box(UIKit.sb(Color.TRANSPARENT, int(r * 0.3), 1, Color(UIKit.INK, 0.55 * a), 0), rect.grow(1.0))
	else:
		draw_circle(c + Vector2(0, maxf(2.0, s * 0.05)), r * 0.94, Color(UIKit.INK, 0.18 * a))
		draw_circle(c, r * 0.94, Color(ring, a))
		draw_circle(c, r * 0.94 - lw, Color(fill, a))
		draw_arc(c, r * 0.94, 0, TAU, 40, Color(UIKit.INK, 0.55 * a), 1.2, true)
		draw_arc(c, r * 0.6, -PI * 0.9, -PI * 0.4, 16, Color(1, 1, 1, 0.45 * a), maxf(1.5, s * 0.04), true)
	var font := get_theme_default_font()
	var fs := int(s * 0.36)
	var ts := font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_CENTER, -1, fs)
	draw_string(font, Vector2(c.x - ts.x / 2.0, c.y + fs * 0.36), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(UIKit.INK, a))
