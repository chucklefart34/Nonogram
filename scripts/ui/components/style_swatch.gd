class_name StyleSwatch
extends Control
## Small preview of a visual style: its sky, hills and a mini inked board.

var style_id := "classic"
var locked := false
var random := false


static func make(id: String, p_locked: bool = false) -> StyleSwatch:
	var s := StyleSwatch.new()
	s.style_id = id
	s.locked = p_locked
	s.random = id == "random"
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.custom_minimum_size = Vector2(96, 64)
	return s


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if random:
		# Four quadrants of different styles with a question mark.
		var ids := ["sakura", "midnight", "autumn", "verdant"]
		for i in 4:
			var q := Rect2(r.position + Vector2((i % 2) * r.size.x / 2.0, int(i / 2.0) * r.size.y / 2.0), r.size / 2.0)
			draw_rect(q, Color(str(DB.scenery(ids[i])["sky"])))
		var f := get_theme_default_font()
		var fs := int(r.size.y * 0.6)
		draw_string(f, Vector2(r.size.x / 2.0 - fs * 0.25, r.size.y / 2.0 + fs * 0.35), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UIKit.INK)
		draw_rect(r, Color(UIKit.INK, 0.5), false, 1.5)
		return
	var sc := DB.scenery(style_id)
	var th := DB.board_theme(style_id)
	var sky := Color(str(sc["sky"]))
	var night := float(sc.get("night", 0.0))
	draw_rect(r, UIKit.BG.lerp(sky.darkened(0.35), night))
	draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y * 0.6)), Color(sky, 0.85))
	if bool(sc.get("stars", false)):
		for i in 7:
			draw_circle(Vector2(r.size.x * fmod(i * 0.37 + 0.1, 1.0), r.size.y * (0.08 + 0.05 * (i % 3))), 1.2, Color(1, 1, 0.9, 0.9))
	var hills: Array = sc["hills"]
	for i in 3:
		var base := r.size.y * (0.55 + 0.13 * i)
		var pts := PackedVector2Array()
		for k in 13:
			var fx := float(k) / 12.0
			pts.append(Vector2(fx * r.size.x, base + sin(fx * 6.0 + i * 1.7) * r.size.y * 0.05))
		pts.append(r.size)
		pts.append(Vector2(0, r.size.y))
		draw_colored_polygon(pts, Color(str(hills[i])))
	# Mini board in the style's paper/ink.
	var bs := r.size.y * 0.5
	var bo := Vector2(r.size.x - bs - 6.0, 6.0)
	draw_rect(Rect2(bo, Vector2(bs, bs)), th["paper"])
	var cell := bs / 3.0
	var pattern := [1, 0, 1, 1, 1, 0, 0, 1, 1]
	for i in 9:
		if pattern[i] == 1:
			draw_rect(Rect2(bo + Vector2((i % 3) * cell, int(i / 3.0) * cell), Vector2(cell, cell)).grow(-1.0), th["fill"])
	draw_rect(Rect2(bo, Vector2(bs, bs)), th["frame"], false, 1.5)
	draw_rect(r, Color(UIKit.INK, 0.5), false, 1.5)
	if locked:
		draw_rect(r, Color(UIKit.BG, 0.6))
		Pictogram.paint(self, "lock", Rect2(r.get_center() - Vector2(14, 14), Vector2(28, 28)), UIKit.TEXT_DIM, 1.0)
