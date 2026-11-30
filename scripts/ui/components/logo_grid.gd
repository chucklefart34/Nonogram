class_name LogoGrid
extends Control
## Title-screen animation: a small picross picture that ink-fills itself,
## pauses, fades and starts over with a new picture.

const PICTURES := [
	["0011100", "0111110", "1101011", "1111111", "1011101", "0100010", "0011100"],
	["0100010", "1110111", "1111111", "1111111", "0111110", "0011100", "0001000"],
	["0001000", "0011100", "0111110", "1111111", "0001000", "0001000", "0011100"],
	["1100011", "1110111", "0111110", "0011100", "0111110", "1110111", "1100011"],
]

var _pic := 0
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_t += delta
	if _t > 5.0:
		_t = 0.0
		_pic = (_pic + 1) % PICTURES.size()
	queue_redraw()


func _draw() -> void:
	var rows: Array = PICTURES[_pic]
	var n := rows.size()
	var s := minf(size.x, size.y)
	var cs := s / float(n)
	var o := (size - Vector2(s, s)) / 2.0
	var paper := UIKit.card(UIKit.CREAM, int(cs * 0.25), 3, UIKit.PANEL_LINE, 0)
	paper.shadow_offset = Vector2(0, 6)
	draw_style_box(paper, Rect2(o - Vector2(10, 10), Vector2(s + 20, s + 20)))
	var fade := 1.0 if _t < 4.2 else maxf(0.0, 1.0 - (_t - 4.2) / 0.6)
	var idx := 0
	for y in n:
		var row: String = rows[y]
		for x in n:
			var r := Rect2(o + Vector2(x, y) * cs, Vector2(cs, cs))
			draw_rect(r, Color("#d6c7a3"), false, 1.0)
			if row[x] == "1":
				var appear := clampf((_t * 9.0 - float(idx)) / 2.0, 0.0, 1.0)
				if appear > 0.0:
					var inset := cs * (0.1 + 0.4 * (1.0 - appear))
					var h := float((idx * 7919 + _pic * 31) % 97) / 97.0
					draw_rect(r.grow(-inset), Color(Color("#2d3a4f").lerp(Color("#4f74a3"), h * 0.35), fade))
					draw_rect(r.grow(-inset - 0.5), Color(Color("#1c2433"), fade * 0.4), false, 1.5)
				idx += 1
			elif _t > 2.6:
				var a := clampf((_t - 2.6) * 3.0 - float((x + y) % 5) * 0.2, 0.0, 1.0) * fade
				var c := r.get_center()
				var d := cs * 0.2
				draw_line(c - Vector2(d, d), c + Vector2(d, d), Color(Color("#8a7d66"), a), 2.0, true)
				draw_line(c + Vector2(d, -d), c + Vector2(-d, d), Color(Color("#8a7d66"), a), 2.0, true)
	# Vermilion seal stamp in the corner: 墨 ("ink").
	var ss := s * 0.26
	var sp := o + Vector2(s - ss * 0.55, s - ss * 0.55)
	var seal := Rect2(sp, Vector2(ss, ss))
	draw_set_transform(seal.get_center(), -0.08, Vector2.ONE)
	var local := Rect2(-seal.size / 2.0, seal.size)
	draw_style_box(UIKit.sb(Color(UIKit.RED, 0.92), int(ss * 0.12), 0, Color.TRANSPARENT, 0), local)
	draw_rect(local.grow(-ss * 0.08), Color(UIKit.CREAM, 0.9), false, maxf(1.5, ss * 0.04))
	var fs := int(ss * 0.62)
	var g := "墨"
	var font := UIKit.FONT_BODY
	var gs := font.get_string_size(g, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	draw_string(font, Vector2(-gs.x / 2.0, fs * 0.36), g, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(UIKit.CREAM, 0.95))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
