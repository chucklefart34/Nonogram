class_name BackgroundFX
extends Control
## Animated backdrop in a watercolour "field journal" style: a sky wash over
## grained paper, drifting clouds, layered hills with pigment-pooled edges,
## and a few small creatures or particles. Every visual style (DB.SCENERY)
## has its own sky, hills and critters; switching styles cross-fades.
## `set_tint` gently shifts the sky (bosses, shops, endings).

var tint := UIKit.SKY            # accent the sky leans toward
var _t := 0.0
var _accum := 0.0
var _grain: ImageTexture
var _clouds: Array = []
var _flies: Array = []
var _parts: Array = []
var _stars: Array = []
var _hills: Array = []
var _style := ""
var _from := {}
var _to := {}
var _mix := 1.0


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
	for i in 26:
		_parts.append({"x": rng.randf(), "y": rng.randf(), "v": rng.randf_range(0.02, 0.05), "w": rng.randf_range(0.02, 0.06),
			"f": rng.randf_range(0.2, 0.6), "p": rng.randf() * TAU, "s": rng.randf_range(0.7, 1.3), "r": rng.randf_range(-2.0, 2.0)})
	for i in 60:
		_stars.append(Vector3(rng.randf(), rng.randf_range(0.0, 0.55), rng.randf_range(0.6, 1.8)))
	_hills = [
		{"base": 0.70, "amp": 0.05, "freq": 1.3, "seed": 1.7, "a": 0.55},
		{"base": 0.78, "amp": 0.045, "freq": 2.1, "seed": 4.2, "a": 0.6},
		{"base": 0.86, "amp": 0.04, "freq": 2.9, "seed": 8.9, "a": 0.65},
	]
	_style = Game.current_style()
	_to = DB.scenery(_style)
	_from = _to
	tint = Color(str(_to["sky"]))


func set_tint(c: Color) -> void:
	# Keep tints soft so each style's own sky survives any accent.
	var tw := create_tween()
	tw.tween_property(self, "tint", c, 1.2)


func _process(delta: float) -> void:
	_t += delta
	_accum += delta
	var want := Game.current_style()
	if want != _style:
		_style = want
		_from = _blend_snapshot()
		_to = DB.scenery(want)
		_mix = 0.0
	if _mix < 1.0:
		_mix = minf(1.0, _mix + delta / 0.9)
	if _accum >= 1.0 / 30.0:
		_accum = 0.0
		queue_redraw()


## Current (possibly mid-fade) scenery as a plain dictionary.
func _blend_snapshot() -> Dictionary:
	var hills := []
	for i in 3:
		hills.append(_hill_col(i).to_html())
	return {"sky": _sky_base().to_html(), "night": _night(), "hills": hills, "critter": _critter(),
		"cloud": _cloud_amt(), "stars": _mix > 0.5 and bool(_to.get("stars", false)), "aurora": _mix > 0.5 and bool(_to.get("aurora", false))}


func _sky_base() -> Color:
	return Color(str(_from["sky"])).lerp(Color(str(_to["sky"])), _mix)


func _night() -> float:
	return lerpf(float(_from.get("night", 0.0)), float(_to.get("night", 0.0)), _mix)


func _cloud_amt() -> float:
	return lerpf(float(_from.get("cloud", 1.0)), float(_to.get("cloud", 1.0)), _mix)


func _hill_col(i: int) -> Color:
	return Color(str(_from["hills"][i])).lerp(Color(str(_to["hills"][i])), _mix)


func _critter() -> String:
	return str(_to.get("critter", "dragonfly")) if _mix >= 0.5 else str(_from.get("critter", "dragonfly"))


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
	var sky := _sky_base().lerp(tint, 0.3)
	var night := _night()
	# Paper, a night wash for dark styles, then the sky gradient.
	draw_rect(Rect2(Vector2.ZERO, sz), UIKit.BG)
	if night > 0.0:
		draw_rect(Rect2(Vector2.ZERO, sz), Color(sky.darkened(0.35), night))
	var steps := 14
	for i in steps:
		var f := float(i) / float(steps)
		var a := pow(1.0 - f, 1.6) * 0.75
		draw_rect(Rect2(0, sz.y * 0.55 * f, sz.x, sz.y * 0.55 / float(steps) + 1.0), Color(sky, a))
	draw_texture_rect(_grain, Rect2(Vector2.ZERO, sz), true, Color(0.35, 0.3, 0.22, 0.07))
	# Stars and aurora fade with the style.
	var star_a := (1.0 if bool(_to.get("stars", false)) else 0.0) * _mix + (1.0 if bool(_from.get("stars", false)) else 0.0) * (1.0 - _mix)
	if star_a > 0.01:
		for st in _stars:
			var tw := 0.55 + 0.45 * sin(_t * 1.7 + st.x * 40.0)
			draw_circle(Vector2(st.x * sz.x, st.y * sz.y), st.z, Color(1, 1, 0.92, 0.75 * tw * star_a))
	var aur_a := (1.0 if bool(_to.get("aurora", false)) else 0.0) * _mix + (1.0 if bool(_from.get("aurora", false)) else 0.0) * (1.0 - _mix)
	if aur_a > 0.01:
		_draw_aurora(sz, aur_a)
	# Clouds.
	var ca := _cloud_amt()
	for c in _clouds:
		var cx := fmod(float(c["x"]) + _t * float(c["v"]), 1.4) - 0.2
		var cy := float(c["y"])
		var s: float = c["s"]
		var center := Vector2(cx * sz.x, cy * sz.y)
		for pf in c["puffs"]:
			var p: Vector3 = pf
			draw_circle(center + Vector2(p.x, p.y) * s, p.z * s * 1.08, Color(1, 1, 1, 0.22 * ca))
		for pf in c["puffs"]:
			var p: Vector3 = pf
			draw_circle(center + Vector2(p.x, p.y) * s, p.z * s * 0.82, Color(1, 1, 1, 0.38 * ca))
	# Hills with a darker pigment edge and a second offset wash (bleed).
	for hi in _hills.size():
		var h: Dictionary = _hills[hi]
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
		var col := _hill_col(hi)
		draw_colored_polygon(pts, Color(col, float(h["a"]) + night * 0.3))
		var bleed := PackedVector2Array()
		for p in pts:
			bleed.append(p + Vector2(0, 6))
		draw_colored_polygon(bleed, Color(col.darkened(0.1), 0.18))
		draw_polyline(edge, Color(col.darkened(0.35), 0.35), 2.0, true)
	# Critters / particles.
	match _critter():
		"dragonfly":
			for d in _flies:
				_draw_dragonfly(d, sz)
		"butterfly":
			for d in _flies:
				_draw_butterfly(d, sz)
		"firefly":
			_draw_fireflies(sz)
		_:
			_draw_particles(sz, _critter())


func _fly_pos(d: Dictionary, sz: Vector2) -> Array:
	var t := _t + float(d["p"])
	var x := float(d["cx"]) + float(d["ax"]) * sin(t * float(d["fx"]) * TAU)
	var y := float(d["cy"]) + float(d["ay"]) * sin(t * float(d["fy"]) * TAU + 1.3)
	var dx := float(d["ax"]) * cos(t * float(d["fx"]) * TAU) * float(d["fx"]) * sz.x
	var dy := float(d["ay"]) * cos(t * float(d["fy"]) * TAU + 1.3) * float(d["fy"]) * sz.y
	return [Vector2(x * sz.x, y * sz.y), atan2(dy, dx)]


func _draw_dragonfly(d: Dictionary, sz: Vector2) -> void:
	var pa := _fly_pos(d, sz)
	var s := 16.0 * float(d["s"])
	draw_set_transform(pa[0], pa[1], Vector2.ONE)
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


func _draw_butterfly(d: Dictionary, sz: Vector2) -> void:
	var pa := _fly_pos(d, sz)
	var s := 12.0 * float(d["s"])
	var flap := absf(sin(_t * 9.0 + float(d["p"]) * 3.0))
	var cols := [Color("#e3a92b"), Color("#f2f0e6"), Color("#7fb2e0")]
	var col: Color = cols[int(float(d["p"]) * 10.0) % cols.size()]
	draw_set_transform(pa[0], pa[1] + PI * 0.5, Vector2.ONE)
	for side in [-1.0, 1.0]:
		var wx: float = side * s * (0.25 + 0.75 * flap)
		draw_circle(Vector2(wx * 0.8, -s * 0.25), s * 0.55, Color(col, 0.85))
		draw_circle(Vector2(wx * 0.6, s * 0.35), s * 0.38, Color(col.darkened(0.15), 0.85))
	draw_line(Vector2(0, -s * 0.6), Vector2(0, s * 0.6), Color(UIKit.INK, 0.7), 2.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_fireflies(sz: Vector2) -> void:
	for p in _parts:
		var x := float(p["x"]) + 0.06 * sin(_t * float(p["f"]) + float(p["p"]))
		var y := 0.35 + float(p["y"]) * 0.6 + 0.04 * cos(_t * float(p["f"]) * 1.3 + float(p["p"]))
		var glow := 0.5 + 0.5 * sin(_t * 2.2 + float(p["p"]) * 3.0)
		var pos := Vector2(x * sz.x, y * sz.y)
		draw_circle(pos, 9.0 * float(p["s"]), Color(1.0, 0.92, 0.5, 0.12 * glow))
		draw_circle(pos, 3.0 * float(p["s"]), Color(1.0, 0.95, 0.6, 0.85 * glow))


func _draw_particles(sz: Vector2, kind: String) -> void:
	var rising := kind == "ember"
	for p in _parts:
		var prog := fmod(float(p["y"]) + _t * float(p["v"]), 1.2)
		var y := (1.1 - prog) if rising else (prog - 0.1)
		var x := float(p["x"]) + float(p["w"]) * sin(_t * float(p["f"]) * TAU * 0.3 + float(p["p"]))
		var pos := Vector2(x * sz.x, y * sz.y)
		var rot := _t * float(p["r"]) + float(p["p"])
		var s := float(p["s"])
		match kind:
			"snow":
				draw_circle(pos, 2.6 * s, Color(1, 1, 1, 0.9))
				draw_circle(pos, 5.0 * s, Color(1, 1, 1, 0.18))
			"ember":
				var a := clampf(1.0 - prog, 0.0, 1.0)
				draw_circle(pos, 6.0 * s, Color(1.0, 0.55, 0.2, 0.15 * a))
				draw_circle(pos, 2.2 * s, Color(1.0, 0.78, 0.35, 0.9 * a))
			"petal", "leaf":
				var leaf_cols := [Color("#c0602a"), Color("#d99a2b"), Color("#8a3a1a")]
				var col: Color = Color("#f6b8cb") if kind == "petal" else leaf_cols[int(float(p["p"]) * 7.0) % 3]
				draw_set_transform(pos, rot, Vector2(1.0, 0.55 + 0.45 * absf(sin(rot))))
				var l := 9.0 * s if kind == "petal" else 12.0 * s
				var poly := PackedVector2Array([Vector2(-l, 0), Vector2(0, -l * 0.45), Vector2(l, 0), Vector2(0, l * 0.45)])
				draw_colored_polygon(poly, Color(col, 0.85))
				if kind == "leaf":
					draw_line(Vector2(-l, 0), Vector2(l, 0), Color(col.darkened(0.4), 0.7), 1.2, true)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_aurora(sz: Vector2, a: float) -> void:
	var bands := [[Color("#6fe0b0"), 0.16, 0.0], [Color("#8a6fe0"), 0.24, 1.7], [Color("#4fc4d0"), 0.12, 3.1]]
	for b in bands:
		var col: Color = b[0]
		var pts := PackedVector2Array()
		var n := 40
		for k in n + 1:
			var fx := float(k) / float(n)
			var y: float = float(b[1]) + 0.05 * sin(fx * 5.0 + _t * 0.25 + float(b[2])) + 0.025 * sin(fx * 11.0 - _t * 0.4)
			pts.append(Vector2(fx * sz.x, y * sz.y))
		for k in range(n, -1, -1):
			var p := pts[k]
			pts.append(p + Vector2(0, sz.y * (0.07 + 0.03 * sin(float(k) * 0.7 + _t * 0.5))))
		draw_colored_polygon(pts, Color(col, 0.16 * a))
