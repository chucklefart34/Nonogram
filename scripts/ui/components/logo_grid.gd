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
	draw_style_box(UIKit.sb(UIKit.CREAM, int(cs * 0.4), 3, UIKit.GOLD, 0), Rect2(o - Vector2(8, 8), Vector2(s + 16, s + 16)))
	var fade := 1.0 if _t < 4.2 else maxf(0.0, 1.0 - (_t - 4.2) / 0.6)
	var idx := 0
	for y in n:
		var row: String = rows[y]
		for x in n:
			var r := Rect2(o + Vector2(x, y) * cs, Vector2(cs, cs))
			draw_rect(r, Color("#cdbd9c"), false, 1.0)
			if row[x] == "1":
				var appear := clampf((_t * 9.0 - float(idx)) / 2.0, 0.0, 1.0)
				if appear > 0.0:
					var inset := cs * (0.1 + 0.4 * (1.0 - appear))
					draw_rect(r.grow(-inset), Color(Color("#3b2a66"), fade))
				idx += 1
			elif _t > 2.6:
				var a := clampf((_t - 2.6) * 3.0 - float((x + y) % 5) * 0.2, 0.0, 1.0) * fade
				var c := r.get_center()
				var d := cs * 0.2
				draw_line(c - Vector2(d, d), c + Vector2(d, d), Color(Color("#9a8a72"), a), 2.0, true)
				draw_line(c + Vector2(d, -d), c + Vector2(-d, d), Color(Color("#9a8a72"), a), 2.0, true)
