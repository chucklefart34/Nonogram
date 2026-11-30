class_name BackgroundFX
extends Control
## Animated backdrop in a watercolour "field journal" style: a sky wash over
## grained paper, drifting clouds, layered green hills with pigment-pooled
## edges, and a few red dragonflies wandering across.
## `tint` gently shifts the sky (bosses, shops, endings).

var tint := UIKit.SKY
var _t := 0.0
var _accum := 0.0
var _grain: ImageTexture
var _clouds: Array = []
var _flies: Array = []
var _hills: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	_grain = _make_grain()
	for i in 5:
		var puffs := []
		for k in rng.randi_range(5, 8):
			puffs.append(Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.35, 0.25), rng.randf_range(0.35, 0.7)))
		_clouds.append({"x": rng.randf(), "y": rng.randf_range(0.05, 0.3), "s": rng.randf_range(60.0, 120.0),
			"v": rng.randf_range(0.004, 0.009), "puffs": puffs})
	for i in 3:
		_flies.append({"cx": rng.randf_range(0.15, 0.85), "cy": rng.randf_range(0.2, 0.7), "ax": rng.randf_range(0.18, 0.4),
			"ay": rng.randf_range(0.06, 0.16), "fx": rng.randf_range(0.05, 0.11), "fy": rng.randf_range(0.09, 0.2),
			"p": rng.randf() * TAU, "s": rng.randf_range(0.8, 1.2)})
	# Hill layers: far (blue-green) -> near (sap green).
	_hills = [
		{"base": 0.70, "amp": 0.05, "freq": 1.3, "seed": 1.7, "col": Color("#a9c4a0"), "a": 0.55},
		{"base": 0.78, "amp": 0.045, "freq": 2.1, "seed": 4.2, "col": Color("#86ad6a"), "a": 0.6},
		{"base": 0.86, "amp": 0.04, "freq": 2.9, "seed": 8.9, "col": Color("#63924a"), "a": 0.65},
	]


func set_tint(c: Color) -> void:
	# Keep tints soft: blend toward sky so the paper look survives any accent.
	var target := UIKit.SKY.lerp(c, 0.35)
	var tw := create_tween()
	tw.tween_property(self, "tint", target, 1.2)


func _process(delta: float) -> void:
	_t += delta
	_accum += delta
	if _accum >= 1.0 / 30.0:
		_accum = 0.0
		queue_redraw()


func _make_grain() -> ImageTexture:
	var n := FastNoiseLite.new()
	n.seed = 3
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX
	n.frequency = 0.08
	n.fractal_octaves = 3
	var img := n.get_seamless_image(256, 256)
	img.convert(Image.FORMAT_LA8)
	return ImageTexture.create_from_image(img)


func _draw() -> void:
	var sz := size
	# Paper and sky wash.
	draw_rect(Rect2(Vector2.ZERO, sz), UIKit.BG)
	var steps := 14
	for i in steps:
		var f := float(i) / float(steps)
		var a := pow(1.0 - f, 1.6) * 0.75
		draw_rect(Rect2(0, sz.y * 0.55 * f, sz.x, sz.y * 0.55 / float(steps) + 1.0), Color(tint, a))
	# Grain (tiled, very faint).
	draw_texture_rect(_grain, Rect2(Vector2.ZERO, sz), true, Color(0.35, 0.3, 0.22, 0.07))
	# Clouds: soft puffs with a lighter core.
	for c in _clouds:
		var cx := fmod(float(c["x"]) + _t * float(c["v"]), 1.4) - 0.2
		var cy := float(c["y"])
		var s: float = c["s"]
		var center := Vector2(cx * sz.x, cy * sz.y)
		for pf in c["puffs"]:
			var p: Vector3 = pf
			draw_circle(center + Vector2(p.x, p.y) * s, p.z * s * 1.08, Color(1, 1, 1, 0.22))
		for pf in c["puffs"]:
			var p: Vector3 = pf
			draw_circle(center + Vector2(p.x, p.y) * s, p.z * s * 0.82, Color(1, 1, 1, 0.38))
	# Hills with a darker pigment edge and a second offset wash (bleed).
	for h in _hills:
		var pts := PackedVector2Array()
		var edge := PackedVector2Array()
		var n := 48
		for k in n + 1:
			var fx := float(k) / float(n)
			var y := float(h["base"]) + float(h["amp"]) * (sin(fx * TAU * float(h["freq"]) * 0.5 + float(h["seed"])) * 0.7
				+ sin(fx * TAU * float(h["freq"]) * 1.3 + float(h["seed"]) * 2.0) * 0.3)
			var p := Vector2(fx * sz.x, y * sz.y)
			pts.append(p)
			edge.append(p)
		pts.append(Vector2(sz.x, sz.y))
		pts.append(Vector2(0, sz.y))
		var col: Color = h["col"]
		draw_colored_polygon(pts, Color(col, float(h["a"])))
		var bleed := PackedVector2Array()
		for p in pts:
			bleed.append(p + Vector2(0, 6))
		draw_colored_polygon(bleed, Color(col.darkened(0.1), 0.18))
		draw_polyline(edge, Color(col.darkened(0.35), 0.35), 2.0, true)
	# Dragonflies.
	for d in _flies:
		_draw_dragonfly(d, sz)


func _draw_dragonfly(d: Dictionary, sz: Vector2) -> void:
	var t := _t + float(d["p"])
	var x := float(d["cx"]) + float(d["ax"]) * sin(t * float(d["fx"]) * TAU)
	var y := float(d["cy"]) + float(d["ay"]) * sin(t * float(d["fy"]) * TAU + 1.3)
	var pos := Vector2(x * sz.x, y * sz.y)
	# Heading from the path's derivative.
	var dx := float(d["ax"]) * cos(t * float(d["fx"]) * TAU) * float(d["fx"]) * sz.x
	var dy := float(d["ay"]) * cos(t * float(d["fy"]) * TAU + 1.3) * float(d["fy"]) * sz.y
	var ang := atan2(dy, dx)
	var s := 16.0 * float(d["s"])
	draw_set_transform(pos, ang, Vector2.ONE)
	var flap := 0.75 + 0.25 * sin(_t * 38.0 + float(d["p"]) * 5.0)
	var wing := Color(1, 1, 1, 0.55)
	var wl := Color(UIKit.INK, 0.35)
	for side in [-1.0, 1.0]:
		for k in 2:
			var off := Vector2(s * (0.25 - 0.28 * k), 0)
			var tip := off + Vector2(-s * 0.15, side * s * 0.95 * flap)
			var poly := PackedVector2Array([off, off + Vector2(s * 0.16, side * s * 0.45 * flap), tip, off + Vector2(-s * 0.22, side * s * 0.4 * flap)])
			draw_colored_polygon(poly, wing)
			poly.append(off)
			draw_polyline(poly, wl, 1.0, true)
	draw_line(Vector2(-s * 1.0, 0), Vector2(s * 0.35, 0), UIKit.RED, 2.4, true)
	draw_circle(Vector2(s * 0.45, 0), 2.6, UIKit.RED.darkened(0.2))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
