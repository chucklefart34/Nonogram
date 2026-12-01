class_name GameIcon
extends Control
## Vector icons drawn with primitives (no font glyphs or image assets needed).
## kinds: heart, heart_empty, coin, hint, shield, star, clock, lumen, streak,
## fill, mark, undo, lock, gear, bag, map, back, zoom_in, zoom_out

var kind := "heart"
var color := Color.WHITE

## HUD kinds drawn with the detailed pictograms instead of plain shapes.
const PICT := {"heart": "heart", "coin": "coin", "hint": "bulb", "shield": "shield", "star": "star",
	"streak": "bolt", "lumen": "gem", "lock": "lock", "clock": "watch", "gear": "gear", "bag": "pouch", "map": "scroll"}


static func make(p_kind: String, p_size: float = 32.0, p_color: Color = Color(0, 0, 0, 0)) -> GameIcon:
	var g := GameIcon.new()
	g.kind = p_kind
	g.custom_minimum_size = Vector2(p_size, p_size)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.color = p_color if p_color.a > 0.0 else GameIcon.default_color(p_kind)
	return g


static func default_color(k: String) -> Color:
	match k:
		"heart", "heart_empty":
			return UIKit.RED
		"coin":
			return Color("#e3a92b")
		"hint":
			return Color("#f0c64a")
		"shield":
			return UIKit.BLUE
		"star", "streak":
			return Color("#e3a92b")
		"lumen":
			return UIKit.BLUE
		"lock":
			return UIKit.TEXT_DIM
	return UIKit.TEXT


func set_kind(k: String, c: Color = Color(0, 0, 0, 0)) -> void:
	kind = k
	color = c if c.a > 0.0 else GameIcon.default_color(k)
	queue_redraw()


func _draw() -> void:
	var s := minf(size.x, size.y)
	var o := (size - Vector2(s, s)) * 0.5
	var c := o + Vector2(s, s) * 0.5
	var r := s * 0.5
	if PICT.has(kind):
		Pictogram.paint(self, PICT[kind], Rect2(o + Vector2(s, s) * 0.04, Vector2(s, s) * 0.92), color, color.a)
		return
	match kind:
		"heart", "heart_empty":
			var pts := PackedVector2Array()
			for i in 33:
				var t := float(i) / 32.0 * TAU
				var x := 16.0 * pow(sin(t), 3)
				var y := -(13.0 * cos(t) - 5.0 * cos(2 * t) - 2.0 * cos(3 * t) - cos(4 * t))
				pts.append(c + Vector2(x, y + 1.5) * (r / 17.5))
			if kind == "heart":
				draw_colored_polygon(pts, color)
				draw_circle(c + Vector2(-r * 0.38, -r * 0.3), r * 0.14, Color(1, 1, 1, 0.35))
				_ink(pts, s)
			else:
				pts.append(pts[0])
				draw_polyline(pts, Color(color, 0.55), maxf(1.5, s * 0.07), true)
		"coin":
			draw_circle(c, r * 0.92, color.darkened(0.25))
			draw_circle(c, r * 0.78, color)
			draw_arc(c, r * 0.55, 0, TAU, 24, color.darkened(0.3), maxf(1.0, s * 0.06), true)
			draw_circle(c + Vector2(-r * 0.3, -r * 0.3), r * 0.15, Color(1, 1, 1, 0.5))
			draw_arc(c, r * 0.92, 0, TAU, 32, _ink_col(), _ink_w(s), true)
		"hint":
			draw_circle(c + Vector2(0, -r * 0.15), r * 0.6, color)
			draw_rect(Rect2(c + Vector2(-r * 0.28, r * 0.35), Vector2(r * 0.56, r * 0.42)), color.darkened(0.4))
			draw_circle(c + Vector2(-r * 0.2, -r * 0.35), r * 0.15, Color(1, 1, 1, 0.6))
			draw_arc(c + Vector2(0, -r * 0.15), r * 0.6, 0, TAU, 28, _ink_col(), _ink_w(s), true)
		"shield":
			var pts := PackedVector2Array([c + Vector2(0, -r * 0.92), c + Vector2(r * 0.8, -r * 0.6), c + Vector2(r * 0.7, r * 0.25),
				c + Vector2(0, r * 0.95), c + Vector2(-r * 0.7, r * 0.25), c + Vector2(-r * 0.8, -r * 0.6)])
			draw_colored_polygon(pts, color)
			draw_line(c + Vector2(0, -r * 0.6), c + Vector2(0, r * 0.6), Color(1, 1, 1, 0.35), maxf(1.0, s * 0.08))
			_ink(pts, s)
		"star":
			draw_colored_polygon(_star(c, r * 0.95, r * 0.42, 5), color)
			_ink(_star(c, r * 0.95, r * 0.42, 5), s)
		"streak":
			var pts := PackedVector2Array([c + Vector2(r * 0.15, -r), c + Vector2(-r * 0.55, r * 0.1), c + Vector2(-r * 0.05, r * 0.1),
				c + Vector2(-r * 0.2, r), c + Vector2(r * 0.6, -r * 0.15), c + Vector2(r * 0.05, -r * 0.15)])
			draw_colored_polygon(pts, color)
			_ink(pts, s)
		"clock":
			draw_arc(c, r * 0.82, 0, TAU, 32, color, maxf(1.5, s * 0.09), true)
			draw_line(c, c + Vector2(0, -r * 0.5), color, maxf(1.5, s * 0.08), true)
			draw_line(c, c + Vector2(r * 0.38, 0), color, maxf(1.5, s * 0.08), true)
		"lumen":
			var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.6, 0), c + Vector2(0, r), c + Vector2(-r * 0.6, 0)])
			draw_colored_polygon(pts, color)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.6, 0), c]), Color(1, 1, 1, 0.35))
			_ink(pts, s)
		"fill":
			draw_rect(Rect2(c - Vector2(r, r) * 0.72, Vector2(r, r) * 1.44), color)
		"mark":
			var w := maxf(2.0, s * 0.12)
			draw_line(c + Vector2(-r, -r) * 0.62, c + Vector2(r, r) * 0.62, color, w, true)
			draw_line(c + Vector2(r, -r) * 0.62, c + Vector2(-r, r) * 0.62, color, w, true)
		"undo":
			draw_arc(c + Vector2(r * 0.1, r * 0.1), r * 0.6, PI * 1.05, PI * 2.6, 24, color, maxf(2.0, s * 0.1), true)
			var tip := c + Vector2(-r * 0.5, -r * 0.05)
			draw_colored_polygon(PackedVector2Array([tip + Vector2(-r * 0.3, 0), tip + Vector2(r * 0.3, 0), tip + Vector2(0, r * 0.4)]), color)
		"lock":
			draw_arc(c + Vector2(0, -r * 0.2), r * 0.38, PI, TAU, 16, color, maxf(1.5, s * 0.1), true)
			draw_rect(Rect2(c + Vector2(-r * 0.55, -r * 0.2), Vector2(r * 1.1, r * 0.95)), color)
		"gear":
			draw_colored_polygon(_star(c, r * 0.95, r * 0.7, 8), color)
			draw_circle(c, r * 0.32, UIKit.PANEL)
		"bag":
			draw_rect(Rect2(c + Vector2(-r * 0.7, -r * 0.35), Vector2(r * 1.4, r * 1.2)), color)
			draw_arc(c + Vector2(0, -r * 0.35), r * 0.38, PI, TAU, 16, color, maxf(1.5, s * 0.09), true)
		"map":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.85, -r * 0.6), c + Vector2(-r * 0.3, -r * 0.8),
				c + Vector2(r * 0.3, -r * 0.6), c + Vector2(r * 0.85, -r * 0.8), c + Vector2(r * 0.85, r * 0.6),
				c + Vector2(r * 0.3, r * 0.8), c + Vector2(-r * 0.3, r * 0.6), c + Vector2(-r * 0.85, r * 0.8)]), color)
		"back":
			var w := maxf(2.5, s * 0.12)
			draw_line(c + Vector2(r * 0.25, -r * 0.6), c + Vector2(-r * 0.35, 0), color, w, true)
			draw_line(c + Vector2(-r * 0.35, 0), c + Vector2(r * 0.25, r * 0.6), color, w, true)
		"zoom_in", "zoom_out":
			draw_arc(c + Vector2(-r * 0.15, -r * 0.15), r * 0.55, 0, TAU, 24, color, maxf(2.0, s * 0.09), true)
			draw_line(c + Vector2(r * 0.25, r * 0.25), c + Vector2(r * 0.8, r * 0.8), color, maxf(2.5, s * 0.12), true)
			draw_line(c + Vector2(-r * 0.42, -r * 0.15), c + Vector2(r * 0.12, -r * 0.15), color, maxf(2.0, s * 0.08))
			if kind == "zoom_in":
				draw_line(c + Vector2(-r * 0.15, -r * 0.42), c + Vector2(-r * 0.15, r * 0.12), color, maxf(2.0, s * 0.08))


func _ink_col() -> Color:
	return Color(UIKit.INK, 0.8 * color.a)


static func _ink_w(s: float) -> float:
	return maxf(1.2, s * 0.05)


## Fine ink outline around a filled shape (field-journal linework).
func _ink(pts: PackedVector2Array, s: float) -> void:
	var closed := pts.duplicate()
	closed.append(pts[0])
	draw_polyline(closed, _ink_col(), _ink_w(s), true)


static func _star(c: Vector2, outer: float, inner: float, points: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in points * 2:
		var a := -PI / 2.0 + float(i) * PI / float(points)
		var rr := outer if i % 2 == 0 else inner
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	return pts
