class_name BackgroundFX
extends Control
## Animated backdrop: deep gradient, a faint drifting grid and floating ink squares.

var tint := UIKit.PURPLE
var _t := 0.0
var _squares: Array = []
var _accum := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in 18:
		_squares.append({
			"x": rng.randf(), "y": rng.randf(), "s": rng.randf_range(10.0, 34.0),
			"v": rng.randf_range(0.004, 0.015), "p": rng.randf() * TAU,
			"c": UIKit.PURPLE if rng.randf() < 0.6 else UIKit.BLUE,
		})


func set_tint(c: Color) -> void:
	var tw := create_tween()
	tw.tween_property(self, "tint", c, 1.0)


func _process(delta: float) -> void:
	_t += delta
	_accum += delta
	if _accum >= 1.0 / 30.0:
		_accum = 0.0
		queue_redraw()


func _draw() -> void:
	var sz := size
	var steps := 12
	for i in steps:
		var f := float(i) / float(steps)
		var col := UIKit.BG.lerp(UIKit.BG2.lerp(tint, 0.06), f)
		draw_rect(Rect2(0, sz.y * f, sz.x, sz.y / float(steps) + 1.0), col)
	var cell := 64.0
	var off := fmod(_t * 6.0, cell)
	var lc := Color(1, 1, 1, 0.025)
	var x := -cell + off
	while x < sz.x + cell:
		draw_line(Vector2(x, 0), Vector2(x, sz.y), lc, 1.0)
		x += cell
	var y := -cell + off
	while y < sz.y + cell:
		draw_line(Vector2(0, y), Vector2(sz.x, y), lc, 1.0)
		y += cell
	for sq in _squares:
		var py := fmod(float(sq["y"]) - _t * float(sq["v"]) + 10.0, 1.0)
		var px := float(sq["x"]) + sin(_t * 0.3 + float(sq["p"])) * 0.02
		var s: float = sq["s"]
		var a := 0.05 + 0.04 * sin(_t + float(sq["p"]))
		var c: Color = sq["c"]
		draw_rect(Rect2(px * sz.x, py * sz.y, s, s), Color(c, a))
