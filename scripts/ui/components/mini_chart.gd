class_name MiniChart
extends Control
## Tiny hand-drawn charts for the stats screen.
## kinds: "bars" (labelled columns), "line" (sparkline with dots, optional
## win/loss colouring), "ring" (fraction donut with a centre label),
## "meter" (horizontal progress bar).

var kind := "bars"
var values: Array = []
var labels: Array = []
var colors: Array = []
var accent := UIKit.PURPLE
var center_text := ""
var fraction := 0.0


static func bars(p_values: Array, p_labels: Array, p_colors: Array = [], h: float = 170.0) -> MiniChart:
	var c := MiniChart.new()
	c.kind = "bars"
	c.values = p_values
	c.labels = p_labels
	c.colors = p_colors
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func line(p_values: Array, p_colors: Array = [], h: float = 120.0) -> MiniChart:
	var c := MiniChart.new()
	c.kind = "line"
	c.values = p_values
	c.colors = p_colors
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func ring(p_fraction: float, text: String, col: Color, d: float = 120.0) -> MiniChart:
	var c := MiniChart.new()
	c.kind = "ring"
	c.fraction = clampf(p_fraction, 0.0, 1.0)
	c.center_text = text
	c.accent = col
	c.custom_minimum_size = Vector2(d, d)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func meter(p_fraction: float, col: Color, h: float = 14.0) -> MiniChart:
	var c := MiniChart.new()
	c.kind = "meter"
	c.fraction = clampf(p_fraction, 0.0, 1.0)
	c.accent = col
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _draw() -> void:
	match kind:
		"bars":
			_draw_bars()
		"line":
			_draw_line()
		"ring":
			_draw_ring()
		"meter":
			var r := Rect2(Vector2.ZERO, size)
			draw_rect(r, Color(UIKit.INK, 0.08))
			if fraction > 0.0:
				draw_rect(Rect2(r.position, Vector2(r.size.x * fraction, r.size.y)), accent)
			draw_rect(r, Color(UIKit.INK, 0.35), false, 1.0)


func _font() -> Font:
	return UIKit.FONT_BODY


func _draw_bars() -> void:
	var n := values.size()
	if n == 0:
		return
	var f := _font()
	var fs := UIKit.FS_SMALL - 4
	var top := float(fs) + 6.0
	var bottom := float(fs) + 10.0
	var h := size.y - top - bottom
	var mx := 0.0
	for v in values:
		mx = maxf(mx, float(v))
	var slot := size.x / float(n)
	var bw := minf(slot * 0.62, 70.0)
	draw_line(Vector2(0, top + h), Vector2(size.x, top + h), Color(UIKit.INK, 0.5), 1.5)
	for i in n:
		var v := float(values[i])
		var bh := 0.0 if mx <= 0.0 else h * v / mx
		var x := slot * (i + 0.5) - bw / 2.0
		var col: Color = colors[i] if i < colors.size() else accent
		var r := Rect2(x, top + h - bh, bw, bh)
		draw_rect(r, Color(col, 0.8))
		draw_rect(Rect2(r.position, Vector2(r.size.x, minf(4.0, r.size.y))), col.darkened(0.25))
		var vt := _short(v)
		var vw := f.get_string_size(vt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(f, Vector2(slot * (i + 0.5) - vw / 2.0, top + h - bh - 4.0), vt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UIKit.TEXT)
		if i < labels.size():
			var lt := str(labels[i])
			var lw := f.get_string_size(lt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(f, Vector2(slot * (i + 0.5) - lw / 2.0, size.y - 4.0), lt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UIKit.TEXT_DIM)


func _draw_line() -> void:
	var n := values.size()
	if n == 0:
		return
	var mx := 0.0
	for v in values:
		mx = maxf(mx, float(v))
	if mx <= 0.0:
		mx = 1.0
	var pad := 10.0
	var w := size.x - pad * 2.0
	var h := size.y - pad * 2.0
	var pts := PackedVector2Array()
	for i in n:
		var x := pad + (w * (float(i) / float(maxi(1, n - 1))) if n > 1 else w / 2.0)
		pts.append(Vector2(x, pad + h - h * float(values[i]) / mx))
	# Soft wash under the line.
	var area := pts.duplicate()
	area.append(Vector2(pts[pts.size() - 1].x, pad + h))
	area.append(Vector2(pts[0].x, pad + h))
	if n > 1:
		draw_colored_polygon(area, Color(accent, 0.12))
		draw_polyline(pts, Color(accent, 0.85), 2.5, true)
	for i in n:
		var col: Color = colors[i] if i < colors.size() else accent
		draw_circle(pts[i], 5.0, col)
		draw_arc(pts[i], 5.0, 0, TAU, 12, Color(UIKit.INK, 0.5), 1.0, true)


func _draw_ring() -> void:
	var c := size / 2.0
	var r := minf(size.x, size.y) / 2.0 - 8.0
	var w := maxf(8.0, r * 0.22)
	draw_arc(c, r, 0, TAU, 64, Color(UIKit.INK, 0.1), w, true)
	if fraction > 0.0:
		draw_arc(c, r, -PI / 2.0, -PI / 2.0 + TAU * fraction, 64, accent, w, true)
	var f: Font = UIKit.FONT_TITLE
	var fs := int(r * 0.62)
	var tw := f.get_string_size(center_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(f, c + Vector2(-tw / 2.0, fs * 0.32), center_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UIKit.TEXT)


static func _short(v: float) -> String:
	if absf(v) >= 1000000.0:
		return "%.1fM" % (v / 1000000.0)
	if absf(v) >= 10000.0:
		return "%dk" % int(v / 1000.0)
	if absf(v) >= 1000.0:
		return "%.1fk" % (v / 1000.0)
	if v == floorf(v):
		return str(int(v))
	return "%.1f" % v
