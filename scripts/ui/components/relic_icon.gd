class_name RelicIcon
extends Control
## A rarity-ringed medallion with a two-letter glyph. Shows a tooltip with the
## item's description on desktop hover; emits `pressed` on click/tap.

signal pressed

var glyph := "?"
var pict := ""             # Pictogram key; falls back to the glyph when empty
var pict_color := UIKit.GOLD
var ring := Color.WHITE
var fill := UIKit.PANEL_HI
var square := false
var dim := false


static func for_relic(id: String, s: float = 56.0) -> RelicIcon:
	var d: Dictionary = DB.relic(id)
	var r := RelicIcon.new()
	r.glyph = str(d.get("glyph", id.substr(0, 2).to_upper()))
	r.ring = DB.rarity_color(str(d.get("rarity", "common")))
	r.fill = r.ring.lightened(0.78)
	r._set_pict(d, r.ring)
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
		r.fill = Color(str(d["color"])).lightened(0.62)
	r._set_pict(d, Color(str(d["color"])) if d.has("color") else r.ring)
	r.square = true
	r.custom_minimum_size = Vector2(s, s)
	r.tooltip_text = "%s\n%s" % [d.get("name", id), d.get("desc", "")]
	return r


static func for_consumable(id: String, s: float = 56.0) -> RelicIcon:
	var d: Dictionary = DB.consumable(id)
	var r := RelicIcon.new()
	r.glyph = str(d.get("glyph", "?"))
	r.ring = UIKit.BLUE
	r.fill = Color("#e2edf5")
	r._set_pict(d, UIKit.BLUE)
	r.square = true
	r.custom_minimum_size = Vector2(s, s)
	r.tooltip_text = "%s\n%s" % [d.get("name", id), d.get("desc", "")]
	return r


static func for_modifier(id: String, s: float = 44.0) -> RelicIcon:
	var d: Dictionary = DB.modifier(id)
	var r := RelicIcon.new()
	r.glyph = str(d.get("glyph", "?"))
	r.ring = UIKit.RED.lerp(UIKit.GOLD, 0.3)
	r.fill = Color("#f7e4dc")
	r._set_pict(d, r.ring)
	r.square = true
	r.custom_minimum_size = Vector2(s, s)
	r.tooltip_text = "%s\n%s" % [d.get("name", id), d.get("desc", "")]
	return r


## Generic pictogram medallion (classes, unlocks, enemies, map nodes...).
static func for_icon(key: String, accent: Color, s: float = 56.0, p_square := false, tip := "") -> RelicIcon:
	var r := RelicIcon.new()
	r.pict = key
	r.pict_color = accent
	r.ring = accent.darkened(0.1)
	r.fill = accent.lightened(0.78)
	r.square = p_square
	r.custom_minimum_size = Vector2(s, s)
	r.tooltip_text = tip
	return r


func _set_pict(d: Dictionary, fallback: Color) -> void:
	pict = str(d.get("icon", ""))
	pict_color = Color(str(d["tint"])) if d.has("tint") else fallback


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
	if not pict.is_empty():
		var inner := Rect2(c - Vector2(r, r) * 0.62, Vector2(r, r) * 1.24)
		if Pictogram.paint(self, pict, inner, pict_color, a):
			return
	var font := get_theme_default_font()
	var fs := int(s * 0.36)
	var ts := font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_CENTER, -1, fs)
	draw_string(font, Vector2(c.x - ts.x / 2.0, c.y + fs * 0.36), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(UIKit.INK, a))
