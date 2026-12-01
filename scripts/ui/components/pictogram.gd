class_name Pictogram
extends RefCounted
## Small hand-inked watercolour pictograms used as icons for relics, upgrades,
## consumables, classes, enemies, traits, map nodes and unlocks.
##
## Usage: Pictogram.paint(canvas_item, "pencil", rect, accent_color)
## Every drawing lives in a [-1, 1] box; `accent` tints the main body so items
## that share a shape still look distinct. Data files name a pictogram with an
## "icon" field. See KEYS for the full list.

const KEYS := [
	"pencil", "eraser", "magnifier", "hourglass", "watch", "compass", "cookie", "glasses", "gear",
	"flame", "star", "leaf", "brush", "drop", "shield", "bell", "scroll", "key", "lock", "eye",
	"coin", "gem", "heart", "bolt", "book", "dice", "target", "feather", "crown", "moon", "sun",
	"cloud", "dragonfly", "wave", "mountain", "sword", "arrows", "chain", "seal", "lantern", "mask",
	"sprout", "bottle", "grid", "pouch", "campfire", "moth", "page", "ofuda", "thorn", "bulb",
	"umbrella", "fan", "flower", "clover", "teacup", "drum", "frame", "inkwell", "piggy", "quill",
	"ruler", "stone", "metronome", "web", "spiral",
]

const INK := Color("#2b2722")
const WOOD := Color("#d9a56b")
const METAL := Color("#c9c3b5")
const PAPER := Color("#fbf6e6")
const GOLD := Color("#e3a92b")
const GLASS := Color("#dcebf4")
const RED := Color("#c2412d")
const GREEN := Color("#6aa04a")
const PINK := Color("#e8a3a0")

var ci: CanvasItem
var c: Vector2
var h: float
var accent: Color
var alpha := 1.0
var lw := 1.5


static func paint(canvas: CanvasItem, key: String, rect: Rect2, accent_color: Color, a: float = 1.0) -> bool:
	if not KEYS.has(key):
		return false
	var p := Pictogram.new()
	p.ci = canvas
	p.c = rect.get_center()
	p.h = minf(rect.size.x, rect.size.y) * 0.5
	p.accent = accent_color
	p.alpha = a
	p.lw = maxf(1.1, p.h * 0.075)
	p.call("_" + key)
	return true


# --- Helpers -----------------------------------------------------------------

func P(x: float, y: float) -> Vector2:
	return c + Vector2(x, y) * h


func _col(col: Color) -> Color:
	return Color(col, col.a * alpha)


func pts(arr: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q in arr:
		out.append(P(q[0], q[1]))
	return out


## Filled shape with an ink outline. Points are [x, y] in the unit box.
func shape(arr: Array, fill: Color, outline := true) -> void:
	var poly := pts(arr)
	_poly(poly, fill, outline)


func _poly(poly: PackedVector2Array, fill: Color, outline := true) -> void:
	if fill.a > 0.0:
		ci.draw_colored_polygon(poly, _col(fill))
	if outline:
		var closed := poly.duplicate()
		closed.append(poly[0])
		ci.draw_polyline(closed, _col(INK), lw, true)


func circle(x: float, y: float, r: float, fill: Color, outline := true) -> void:
	ci.draw_circle(P(x, y), r * h, _col(fill))
	if outline:
		ci.draw_arc(P(x, y), r * h, 0, TAU, 40, _col(INK), lw, true)


func ring(x: float, y: float, r: float, col: Color, width := 1.0) -> void:
	ci.draw_arc(P(x, y), r * h, 0, TAU, 40, _col(col), lw * width, true)


func arc(x: float, y: float, r: float, a0: float, a1: float, col: Color, width := 1.0) -> void:
	ci.draw_arc(P(x, y), r * h, a0, a1, 24, _col(col), lw * width, true)


func seg(x1: float, y1: float, x2: float, y2: float, col: Color = INK, width := 1.0) -> void:
	ci.draw_line(P(x1, y1), P(x2, y2), _col(col), lw * width, true)


## A thick bar between two points, filled and outlined (handles, shafts).
func bar(x1: float, y1: float, x2: float, y2: float, thick: float, fill: Color) -> void:
	var a := Vector2(x1, y1)
	var b := Vector2(x2, y2)
	var n := (b - a).normalized().orthogonal() * thick * 0.5
	shape([[a.x + n.x, a.y + n.y], [b.x + n.x, b.y + n.y], [b.x - n.x, b.y - n.y], [a.x - n.x, a.y - n.y]], fill)


func ellipse(cx: float, cy: float, rx: float, ry: float, fill: Color, rot := 0.0, outline := true, n := 28) -> void:
	var arr := []
	for k in n:
		var t := TAU * k / n
		var v := Vector2(cos(t) * rx, sin(t) * ry).rotated(rot)
		arr.append([cx + v.x, cy + v.y])
	shape(arr, fill, outline)


func rrect(x: float, y: float, w: float, hh: float, rad: float, fill: Color, outline := true) -> void:
	var st := StyleBoxFlat.new()
	st.bg_color = _col(fill)
	st.set_corner_radius_all(int(rad * h))
	if outline:
		st.set_border_width_all(int(maxf(1.0, round(lw))))
		st.border_color = _col(INK)
	st.anti_aliasing = true
	ci.draw_style_box(st, Rect2(P(x, y), Vector2(w, hh) * h))


func shine(x: float, y: float, r: float) -> void:
	ci.draw_arc(P(x, y), r * h, -PI * 0.95, -PI * 0.55, 10, _col(Color(1, 1, 1, 0.7)), lw * 1.1, true)


func rotated(arr: Array, ang: float, ox := 0.0, oy := 0.0) -> Array:
	var out := []
	for q in arr:
		var v := Vector2(q[0] - ox, q[1] - oy).rotated(ang)
		out.append([v.x + ox, v.y + oy])
	return out


func star_pts(cx: float, cy: float, ro: float, ri: float, n := 5, rot := -PI / 2.0) -> Array:
	var arr := []
	for k in n * 2:
		var r := ro if k % 2 == 0 else ri
		var t := rot + PI * k / n
		arr.append([cx + cos(t) * r, cy + sin(t) * r])
	return arr


# --- Pictograms --------------------------------------------------------------

func _pencil() -> void:
	var ang := -PI / 4.0
	shape(rotated([[-0.55, -0.2], [0.42, -0.2], [0.42, 0.2], [-0.55, 0.2]], ang), accent)
	shape(rotated([[-0.55, -0.2], [-0.95, 0.0], [-0.55, 0.2]], ang), WOOD)
	shape(rotated([[-0.82, -0.065], [-0.95, 0.0], [-0.82, 0.065]], ang), INK, false)
	shape(rotated([[0.42, -0.2], [0.58, -0.2], [0.58, 0.2], [0.42, 0.2]], ang), METAL)
	shape(rotated([[0.58, -0.2], [0.82, -0.2], [0.86, 0.0], [0.82, 0.2], [0.58, 0.2]], ang), PINK)
	var l1 := rotated([[-0.5, -0.07], [0.4, -0.07]], ang)
	seg(l1[0][0], l1[0][1], l1[1][0], l1[1][1], accent.darkened(0.35), 0.8)


func _eraser() -> void:
	shape([[-0.8, 0.1], [0.2, -0.55], [0.85, -0.05], [-0.15, 0.6]], accent.lightened(0.15))
	shape([[-0.8, 0.1], [-0.15, 0.6], [-0.15, 0.78], [-0.8, 0.3]], accent.darkened(0.15))
	shape([[-0.15, 0.6], [0.85, -0.05], [0.85, 0.13], [-0.15, 0.78]], accent.darkened(0.25))
	shape([[-0.32, -0.2], [0.02, -0.42], [0.66, 0.08], [0.32, 0.3]], Color("#4f74a3"))
	seg(-0.55, 0.92, 0.35, 0.92, Color(INK, 0.35), 0.8)


func _magnifier() -> void:
	bar(0.22, 0.22, 0.85, 0.85, 0.24, WOOD.darkened(0.15))
	circle(-0.18, -0.18, 0.62, accent)
	circle(-0.18, -0.18, 0.46, GLASS)
	shine(-0.18, -0.18, 0.32)


func _hourglass() -> void:
	rrect(-0.7, -0.92, 1.4, 0.2, 0.06, WOOD)
	rrect(-0.7, 0.72, 1.4, 0.2, 0.06, WOOD)
	shape([[-0.5, -0.72], [0.5, -0.72], [0.08, 0.0], [0.5, 0.72], [-0.5, 0.72], [-0.08, 0.0]], GLASS)
	shape([[-0.18, -0.2], [0.18, -0.2], [0.05, -0.02], [-0.05, -0.02]], accent, false)
	shape([[-0.42, 0.7], [0.42, 0.7], [0.0, 0.32]], accent, false)
	seg(0.0, 0.0, 0.0, 0.5, accent, 0.6)


func _watch() -> void:
	ring(0.0, -0.78, 0.14, INK, 1.0)
	rrect(-0.12, -0.72, 0.24, 0.16, 0.04, accent)
	circle(0.0, 0.12, 0.74, accent)
	circle(0.0, 0.12, 0.6, PAPER)
	for k in 12:
		var t := TAU * k / 12.0
		var v := Vector2(cos(t), sin(t))
		seg(v.x * 0.5, 0.12 + v.y * 0.5, v.x * 0.58, 0.12 + v.y * 0.58, INK, 0.7)
	seg(0.0, 0.12, 0.0, -0.3, INK, 1.1)
	seg(0.0, 0.12, 0.3, 0.26, INK, 1.1)
	circle(0.0, 0.12, 0.06, INK, false)


func _compass() -> void:
	circle(0.0, 0.0, 0.88, accent)
	circle(0.0, 0.0, 0.72, PAPER)
	for k in 4:
		var t := PI / 2.0 * k
		seg(cos(t) * 0.58, sin(t) * 0.58, cos(t) * 0.7, sin(t) * 0.7, INK, 0.8)
	shape([[0.0, -0.6], [0.14, 0.0], [-0.14, 0.0]], RED)
	shape([[0.0, 0.6], [0.14, 0.0], [-0.14, 0.0]], METAL)
	circle(0.0, 0.0, 0.07, GOLD)


func _cookie() -> void:
	shape([[-0.85, 0.15], [-0.5, -0.45], [0.0, -0.6], [0.5, -0.45], [0.85, 0.15], [0.45, 0.05], [0.0, 0.45], [-0.45, 0.05]], accent)
	seg(-0.45, 0.05, 0.0, -0.25, accent.darkened(0.3), 0.8)
	seg(0.45, 0.05, 0.0, -0.25, accent.darkened(0.3), 0.8)
	shape([[-0.05, 0.25], [0.75, 0.55], [0.68, 0.72], [-0.12, 0.42]], PAPER)
	seg(0.15, 0.42, 0.55, 0.58, RED, 0.6)


func _glasses() -> void:
	seg(-0.95, -0.1, -0.7, -0.05, INK, 1.2)
	seg(0.95, -0.1, 0.7, -0.05, INK, 1.2)
	circle(-0.42, 0.08, 0.36, GLASS)
	circle(0.42, 0.08, 0.36, GLASS)
	ring(-0.42, 0.08, 0.36, accent.darkened(0.2), 2.0)
	ring(0.42, 0.08, 0.36, accent.darkened(0.2), 2.0)
	arc(0.0, 0.08, 0.12, PI, TAU, INK, 1.4)
	shine(-0.42, 0.08, 0.22)
	shine(0.42, 0.08, 0.22)


func _gear() -> void:
	var arr := []
	var n := 10
	for k in n * 4:
		var t := TAU * k / (n * 4)
		var r := 0.88 if (k % 4) in [1, 2] else 0.68
		arr.append([cos(t) * r, sin(t) * r])
	shape(arr, accent)
	circle(0.0, 0.0, 0.42, accent.lightened(0.25))
	circle(0.0, 0.0, 0.18, PAPER)


func _flame() -> void:
	shape([[0.0, -0.95], [0.32, -0.45], [0.62, -0.05], [0.6, 0.4], [0.3, 0.78], [-0.3, 0.78], [-0.6, 0.4], [-0.55, -0.1], [-0.3, -0.35], [-0.18, -0.1]], accent)
	shape([[0.05, -0.3], [0.3, 0.1], [0.3, 0.45], [0.0, 0.7], [-0.3, 0.45], [-0.25, 0.15]], GOLD.lightened(0.3))


func _star() -> void:
	shape(star_pts(0.0, 0.05, 0.95, 0.42), accent)
	shape(star_pts(0.0, 0.05, 0.45, 0.2), accent.lightened(0.4), false)


func _leaf() -> void:
	shape([[-0.8, 0.8], [-0.7, 0.0], [-0.3, -0.55], [0.3, -0.85], [0.85, -0.85], [0.7, -0.2], [0.3, 0.35], [-0.2, 0.7]], accent)
	seg(-0.8, 0.8, 0.6, -0.6, accent.darkened(0.4), 1.0)
	for k in 4:
		var t := 0.15 + k * 0.2
		var x := -0.8 + 1.4 * t
		var y := 0.8 - 1.4 * t
		seg(x, y, x - 0.25, y - 0.3, accent.darkened(0.35), 0.7)
		seg(x, y, x + 0.3, y + 0.22, accent.darkened(0.35), 0.7)


func _brush() -> void:
	bar(0.85, -0.85, -0.25, 0.25, 0.22, WOOD)
	for k in 3:
		var t := 0.25 + k * 0.25
		var x := 0.85 - 1.1 * t
		var y := -0.85 + 1.1 * t
		seg(x - 0.08, y - 0.08, x + 0.08, y + 0.08, WOOD.darkened(0.4), 0.9)
	bar(-0.25, 0.25, -0.35, 0.35, 0.26, METAL)
	shape([[-0.3, 0.42], [-0.45, 0.27], [-0.8, 0.55], [-0.93, 0.93], [-0.55, 0.8]], accent.darkened(0.2))


func _drop() -> void:
	shape([[0.0, -0.95], [0.3, -0.45], [0.6, 0.05], [0.62, 0.4], [0.4, 0.75], [0.0, 0.88], [-0.4, 0.75], [-0.62, 0.4], [-0.6, 0.05], [-0.3, -0.45]], accent)
	arc(-0.12, 0.35, 0.3, PI * 0.6, PI * 1.05, Color(1, 1, 1, 0.75), 1.4)


func _shield() -> void:
	shape([[-0.75, -0.75], [0.0, -0.92], [0.75, -0.75], [0.7, 0.05], [0.4, 0.55], [0.0, 0.9], [-0.4, 0.55], [-0.7, 0.05]], accent)
	shape([[-0.12, -0.86], [0.12, -0.86], [0.12, 0.84], [-0.12, 0.84]], accent.lightened(0.35), false)
	shape([[-0.7, -0.22], [0.71, -0.22], [0.69, 0.02], [-0.69, 0.02]], accent.lightened(0.35), false)
	shape([[-0.75, -0.75], [0.0, -0.92], [0.75, -0.75], [0.7, 0.05], [0.4, 0.55], [0.0, 0.9], [-0.4, 0.55], [-0.7, 0.05]], Color.TRANSPARENT)


func _bell() -> void:
	seg(0.0, -0.95, 0.0, -0.7, INK, 1.0)
	shape([[-0.55, 0.15], [-0.5, -0.4], [-0.25, -0.7], [0.25, -0.7], [0.5, -0.4], [0.55, 0.15]], GLASS)
	seg(-0.55, 0.15, 0.55, 0.15, INK, 1.0)
	seg(-0.4, -0.25, 0.4, -0.25, accent, 1.6)
	seg(0.0, 0.15, 0.0, 0.42, INK, 0.9)
	shape([[-0.16, 0.42], [0.16, 0.42], [0.2, 0.92], [-0.12, 0.92]], accent)


func _scroll() -> void:
	shape([[-0.62, -0.5], [0.62, -0.5], [0.62, 0.5], [-0.62, 0.5]], PAPER)
	for k in 4:
		seg(-0.45, -0.28 + k * 0.18, 0.45, -0.28 + k * 0.18, Color(INK, 0.45), 0.7)
	rrect(-0.85, -0.62, 0.26, 1.24, 0.12, accent)
	rrect(0.59, -0.62, 0.26, 1.24, 0.12, accent)


func _key() -> void:
	ring(-0.45, -0.3, 0.32, accent.darkened(0.25), 2.6)
	ring(-0.45, -0.3, 0.32, INK, 0.7)
	bar(-0.22, -0.08, 0.75, 0.75, 0.16, accent)
	bar(0.48, 0.48, 0.3, 0.66, 0.12, accent)
	bar(0.66, 0.66, 0.5, 0.82, 0.12, accent)


func _lock() -> void:
	arc(0.0, -0.2, 0.42, PI, TAU, METAL.darkened(0.2), 3.2)
	arc(0.0, -0.2, 0.42, PI, TAU, INK, 0.8)
	seg(-0.42, -0.2, -0.42, 0.0, METAL.darkened(0.2), 3.2)
	seg(0.42, -0.2, 0.42, 0.0, METAL.darkened(0.2), 3.2)
	rrect(-0.68, -0.05, 1.36, 0.95, 0.14, accent)
	circle(0.0, 0.32, 0.12, INK, false)
	shape([[-0.06, 0.36], [0.06, 0.36], [0.1, 0.65], [-0.1, 0.65]], INK, false)


func _eye() -> void:
	shape([[-0.92, 0.0], [-0.5, -0.45], [0.0, -0.58], [0.5, -0.45], [0.92, 0.0], [0.5, 0.45], [0.0, 0.58], [-0.5, 0.45]], PAPER)
	circle(0.0, 0.0, 0.38, accent)
	circle(0.0, 0.0, 0.17, INK, false)
	ci.draw_circle(P(-0.1, -0.12), 0.08 * h, _col(Color(1, 1, 1, 0.85)))
	for k in 3:
		var x := -0.4 + k * 0.4
		seg(x, -0.52 + absf(x) * 0.15, x * 1.15, -0.8 + absf(x) * 0.2, INK, 0.8)


func _coin() -> void:
	circle(0.0, 0.0, 0.85, accent)
	ring(0.0, 0.0, 0.68, accent.darkened(0.3), 0.8)
	rrect(-0.2, -0.2, 0.4, 0.4, 0.04, PAPER)
	shine(0.0, 0.0, 0.55)


func _gem() -> void:
	shape([[-0.8, -0.25], [-0.45, -0.7], [0.45, -0.7], [0.8, -0.25], [0.0, 0.88]], accent)
	seg(-0.8, -0.25, 0.8, -0.25, INK, 0.8)
	seg(-0.25, -0.7, -0.35, -0.25, INK, 0.7)
	seg(0.25, -0.7, 0.35, -0.25, INK, 0.7)
	seg(-0.35, -0.25, 0.0, 0.88, INK, 0.7)
	seg(0.35, -0.25, 0.0, 0.88, INK, 0.7)
	shape([[-0.45, -0.68], [-0.25, -0.68], [-0.35, -0.27], [-0.75, -0.27]], Color(1, 1, 1, 0.45), false)


func _heart() -> void:
	var arr := []
	for k in 32:
		var t := TAU * k / 32.0
		var x := 16.0 * pow(sin(t), 3)
		var y := -(13.0 * cos(t) - 5.0 * cos(2 * t) - 2.0 * cos(3 * t) - cos(4 * t))
		arr.append([x / 18.0, y / 18.0 + 0.05])
	shape(arr, accent)
	ci.draw_circle(P(-0.42, -0.32), 0.13 * h, _col(Color(1, 1, 1, 0.55)))


func _bolt() -> void:
	shape([[0.2, -0.95], [-0.55, 0.1], [-0.05, 0.1], [-0.25, 0.95], [0.6, -0.15], [0.08, -0.15], [0.35, -0.95]], accent)


func _book() -> void:
	shape([[-0.9, -0.55], [0.0, -0.4], [0.0, 0.75], [-0.9, 0.6]], PAPER)
	shape([[0.9, -0.55], [0.0, -0.4], [0.0, 0.75], [0.9, 0.6]], PAPER)
	shape([[-0.95, 0.6], [0.0, 0.75], [0.95, 0.6], [0.95, 0.75], [0.0, 0.9], [-0.95, 0.75]], accent)
	for k in 3:
		var y := -0.25 + k * 0.25
		seg(-0.75, y - 0.05, -0.15, y + 0.06, Color(INK, 0.45), 0.7)
		seg(0.15, y + 0.06, 0.75, y - 0.05, Color(INK, 0.45), 0.7)


func _dice() -> void:
	shape([[0.0, -0.9], [0.8, -0.5], [0.0, -0.1], [-0.8, -0.5]], accent.lightened(0.45))
	shape([[-0.8, -0.5], [0.0, -0.1], [0.0, 0.9], [-0.8, 0.45]], PAPER)
	shape([[0.8, -0.5], [0.0, -0.1], [0.0, 0.9], [0.8, 0.45]], PAPER.darkened(0.08))
	ci.draw_circle(P(0.0, -0.5), 0.1 * h, _col(RED))
	for q in [[-0.55, -0.05], [-0.25, 0.4], [-0.55, 0.45], [-0.25, 0.0]]:
		ci.draw_circle(P(q[0], q[1]), 0.08 * h, _col(INK))
	for q in [[0.3, 0.0], [0.55, 0.45]]:
		ci.draw_circle(P(q[0], q[1]), 0.08 * h, _col(INK))


func _target() -> void:
	circle(0.0, 0.05, 0.85, PAPER)
	circle(0.0, 0.05, 0.62, accent)
	circle(0.0, 0.05, 0.4, PAPER)
	circle(0.0, 0.05, 0.18, accent)
	seg(0.0, 0.05, 0.75, -0.7, WOOD.darkened(0.3), 1.4)
	shape([[0.75, -0.7], [0.95, -0.6], [0.85, -0.95]], RED)


func _feather() -> void:
	shape([[0.8, -0.9], [0.6, -0.3], [0.2, 0.25], [-0.35, 0.55], [-0.2, 0.15], [0.15, -0.35], [0.5, -0.75]], accent)
	shape([[0.8, -0.9], [0.2, -0.75], [-0.25, -0.35], [-0.5, 0.2], [-0.35, 0.55], [0.0, 0.0], [0.45, -0.55]], accent.lightened(0.25))
	seg(0.8, -0.9, -0.85, 0.92, INK, 1.0)
	for k in 5:
		var t := 0.15 + k * 0.13
		var x := 0.8 - 1.65 * t
		var y := -0.9 + 1.82 * t
		seg(x, y, x - 0.22, y - 0.12, Color(INK, 0.5), 0.6)


func _crown() -> void:
	shape([[-0.85, 0.55], [-0.85, -0.45], [-0.45, 0.0], [0.0, -0.75], [0.45, 0.0], [0.85, -0.45], [0.85, 0.55]], accent)
	rrect(-0.88, 0.45, 1.76, 0.3, 0.06, accent.darkened(0.15))
	for q in [[-0.85, -0.5], [0.0, -0.8], [0.85, -0.5]]:
		circle(q[0], q[1], 0.11, RED)
	circle(0.0, 0.6, 0.09, Color("#4f74a3"))


func _moon() -> void:
	var arr := []
	for k in 21:
		var t := -PI / 2.0 + PI * k / 20.0
		arr.append([cos(t) * 0.85, sin(t) * 0.85])
	for k in range(1, 20):
		var t := PI / 2.0 - PI * k / 20.0
		arr.append([cos(t) * 0.4, sin(t) * 0.85])
	shape(rotated(arr, 0.35), accent)


func _sun() -> void:
	for k in 8:
		var t := TAU * k / 8.0
		seg(cos(t) * 0.62, sin(t) * 0.62, cos(t) * 0.92, sin(t) * 0.92, accent.darkened(0.2), 1.6)
	circle(0.0, 0.0, 0.5, accent)
	shine(0.0, 0.0, 0.32)


func _cloud() -> void:
	var col := accent.lightened(0.55)
	for q in [[-0.45, 0.15, 0.35], [0.0, -0.1, 0.45], [0.45, 0.15, 0.35]]:
		circle(q[0], q[1], q[2], col)
	rrect(-0.75, 0.05, 1.5, 0.48, 0.24, col)
	for q in [[-0.45, 0.15, 0.33], [0.0, -0.1, 0.43], [0.45, 0.15, 0.33]]:
		ci.draw_circle(P(q[0], q[1]), q[2] * h, _col(col))
	ci.draw_rect(Rect2(P(-0.7, 0.1), Vector2(1.4, 0.4) * h), _col(col))


func _dragonfly() -> void:
	for side in [-1.0, 1.0]:
		ellipse(0.32 * side, -0.25, 0.42, 0.14, Color(GLASS, 0.9), side * 0.25)
		ellipse(0.3 * side, 0.02, 0.38, 0.12, Color(GLASS, 0.9), side * -0.2)
	bar(0.0, -0.35, 0.0, 0.9, 0.12, accent)
	circle(0.0, -0.45, 0.14, accent.darkened(0.15))


func _wave() -> void:
	shape([[-0.95, 0.85], [-0.95, 0.2], [-0.6, -0.35], [-0.1, -0.7], [0.45, -0.75], [0.8, -0.5], [0.85, -0.15], [0.6, 0.05], [0.4, -0.2], [0.15, -0.3], [-0.15, -0.05], [0.1, 0.3], [0.6, 0.4], [0.95, 0.35], [0.95, 0.85]], accent)
	shape([[0.15, -0.3], [0.4, -0.2], [0.6, 0.05], [0.45, 0.15], [0.2, 0.0]], PAPER, false)
	arc(0.35, -0.3, 0.3, -PI, 0.0, PAPER, 1.2)


func _mountain() -> void:
	shape([[-0.95, 0.75], [-0.3, -0.75], [0.15, 0.0], [0.4, -0.35], [0.95, 0.75]], accent)
	shape([[-0.3, -0.75], [-0.12, -0.35], [-0.22, -0.4], [-0.32, -0.3], [-0.45, -0.42]], PAPER, false)
	seg(-0.95, 0.75, 0.95, 0.75, INK, 1.0)


func _sword() -> void:
	shape([[0.9, -0.9], [0.75, -0.6], [-0.2, 0.35], [-0.35, 0.2], [0.6, -0.75]], METAL.lightened(0.2))
	bar(-0.45, 0.1, -0.1, 0.45, 0.12, GOLD)
	bar(-0.27, 0.27, -0.78, 0.78, 0.18, accent)


func _arrows() -> void:
	shape([[-0.6, 0.05], [0.0, -0.55], [0.6, 0.05], [0.4, 0.05], [0.0, -0.3], [-0.4, 0.05]], accent)
	shape([[-0.6, 0.6], [0.0, 0.0], [0.6, 0.6], [0.4, 0.6], [0.0, 0.25], [-0.4, 0.6]], accent.lightened(0.25))


func _chain() -> void:
	ellipse(-0.42, 0.25, 0.42, 0.24, Color.TRANSPARENT, -0.6)
	ellipse(0.42, -0.25, 0.42, 0.24, Color.TRANSPARENT, -0.6)
	for q in [[-0.42, 0.25], [0.42, -0.25]]:
		var arr := []
		for k in 28:
			var t := TAU * k / 28.0
			var v := Vector2(cos(t) * 0.42, sin(t) * 0.24).rotated(-0.6)
			arr.append(P(q[0] + v.x, q[1] + v.y))
		arr.append(arr[0])
		ci.draw_polyline(PackedVector2Array(arr), _col(accent), lw * 2.4, true)
	ellipse(0.0, 0.0, 0.36, 0.2, Color.TRANSPARENT, 0.6)
	var arr2 := []
	for k in 29:
		var t := TAU * k / 28.0
		var v := Vector2(cos(t) * 0.36, sin(t) * 0.2).rotated(0.6)
		arr2.append(P(v.x, v.y))
	ci.draw_polyline(PackedVector2Array(arr2), _col(accent.darkened(0.2)), lw * 2.4, true)


func _seal() -> void:
	rrect(-0.22, -0.95, 0.44, 0.75, 0.2, WOOD)
	rrect(-0.6, -0.25, 1.2, 1.1, 0.12, accent)
	ci.draw_rect(Rect2(P(-0.4, -0.05), Vector2(0.8, 0.7) * h), _col(PAPER), false, lw)
	seg(-0.2, 0.1, 0.2, 0.1, PAPER, 1.2)
	seg(0.0, 0.1, 0.0, 0.5, PAPER, 1.2)
	seg(-0.22, 0.3, 0.22, 0.3, PAPER, 1.2)


func _lantern() -> void:
	seg(0.0, -0.98, 0.0, -0.8, INK, 1.0)
	rrect(-0.38, -0.82, 0.76, 0.14, 0.04, INK.lightened(0.15))
	ellipse(0.0, 0.0, 0.62, 0.72, accent)
	for k in 4:
		var y := -0.48 + k * 0.32
		var w := sqrt(maxf(0.0, 1.0 - pow(y / 0.72, 2))) * 0.62
		seg(-w, y, w, y, accent.darkened(0.35), 0.7)
	rrect(-0.38, 0.68, 0.76, 0.14, 0.04, INK.lightened(0.15))
	seg(0.0, 0.82, 0.0, 0.98, GOLD, 1.4)
	ellipse(0.0, 0.0, 0.25, 0.5, Color(1, 0.95, 0.7, 0.35), 0.0, false)


func _mask() -> void:
	shape([[-0.7, -0.95], [-0.35, -0.45], [0.35, -0.45], [0.7, -0.95], [0.75, -0.2], [0.6, 0.4], [0.0, 0.92], [-0.6, 0.4], [-0.75, -0.2]], PAPER)
	shape([[-0.62, -0.8], [-0.4, -0.5], [-0.62, -0.42]], accent, false)
	shape([[0.62, -0.8], [0.4, -0.5], [0.62, -0.42]], accent, false)
	shape([[-0.5, -0.05], [-0.15, -0.15], [-0.25, 0.05]], INK, false)
	shape([[0.5, -0.05], [0.15, -0.15], [0.25, 0.05]], INK, false)
	seg(-0.2, -0.3, -0.45, -0.38, accent, 1.4)
	seg(0.2, -0.3, 0.45, -0.38, accent, 1.4)
	circle(0.0, 0.65, 0.08, INK, false)
	arc(0.0, 0.45, 0.2, 0.3, PI - 0.3, accent, 1.2)


func _sprout() -> void:
	shape([[-0.8, 0.95], [-0.7, 0.6], [0.7, 0.6], [0.8, 0.95]], WOOD.darkened(0.25))
	seg(0.0, 0.6, 0.0, -0.2, GREEN.darkened(0.3), 1.6)
	shape([[0.0, -0.1], [-0.35, -0.55], [-0.85, -0.55], [-0.65, -0.2], [-0.3, -0.05]], accent)
	shape([[0.0, -0.25], [0.3, -0.75], [0.85, -0.85], [0.7, -0.4], [0.3, -0.2]], accent.lightened(0.15))


func _bottle() -> void:
	rrect(-0.15, -0.95, 0.3, 0.2, 0.05, WOOD)
	shape([[-0.17, -0.75], [0.17, -0.75], [0.17, -0.35], [0.6, 0.0], [0.65, 0.55], [0.4, 0.88], [-0.4, 0.88], [-0.65, 0.55], [-0.6, 0.0], [-0.17, -0.35]], GLASS)
	shape([[-0.62, 0.2], [0.62, 0.2], [0.64, 0.55], [0.4, 0.85], [-0.4, 0.85], [-0.64, 0.55]], accent, false)
	seg(-0.62, 0.2, 0.62, 0.2, accent.darkened(0.3), 0.8)
	shine(0.0, 0.3, 0.45)


func _grid() -> void:
	rrect(-0.85, -0.85, 1.7, 1.7, 0.12, PAPER)
	var pat := [[1, 0, 1], [1, 1, 1], [0, 1, 0]]
	for y in 3:
		for x in 3:
			var x0 := -0.7 + x * 0.47
			var y0 := -0.7 + y * 0.47
			if pat[y][x] == 1:
				rrect(x0 + 0.03, y0 + 0.03, 0.4, 0.4, 0.04, accent, false)
			else:
				seg(x0 + 0.12, y0 + 0.12, x0 + 0.34, y0 + 0.34, Color(INK, 0.5), 0.7)
				seg(x0 + 0.34, y0 + 0.12, x0 + 0.12, y0 + 0.34, Color(INK, 0.5), 0.7)


func _pouch() -> void:
	shape([[-0.3, -0.45], [0.3, -0.45], [0.7, 0.05], [0.72, 0.55], [0.45, 0.85], [-0.45, 0.85], [-0.72, 0.55], [-0.7, 0.05]], accent)
	shape([[-0.3, -0.45], [-0.5, -0.8], [0.0, -0.62], [0.5, -0.8], [0.3, -0.45]], accent.lightened(0.2))
	seg(-0.38, -0.42, 0.38, -0.42, GOLD.darkened(0.3), 1.6)
	circle(0.0, 0.25, 0.22, GOLD)
	rrect(-0.06, 0.19, 0.12, 0.12, 0.02, PAPER, false)


func _campfire() -> void:
	bar(-0.75, 0.75, 0.6, 0.45, 0.2, WOOD.darkened(0.2))
	bar(0.75, 0.75, -0.6, 0.45, 0.2, WOOD)
	shape([[0.0, -0.9], [0.35, -0.35], [0.45, 0.1], [0.2, 0.5], [-0.2, 0.5], [-0.45, 0.1], [-0.25, -0.3], [-0.1, -0.05]], accent)
	shape([[0.05, -0.25], [0.22, 0.1], [0.12, 0.42], [-0.12, 0.42], [-0.2, 0.15]], GOLD.lightened(0.3))


func _moth() -> void:
	shape([[0.0, -0.3], [-0.45, -0.75], [-0.92, -0.55], [-0.75, 0.05], [-0.15, 0.1]], accent.lightened(0.15))
	shape([[0.0, -0.3], [0.45, -0.75], [0.92, -0.55], [0.75, 0.05], [0.15, 0.1]], accent.lightened(0.15))
	shape([[-0.12, 0.05], [-0.6, 0.15], [-0.55, 0.7], [-0.1, 0.4]], accent)
	shape([[0.12, 0.05], [0.6, 0.15], [0.55, 0.7], [0.1, 0.4]], accent)
	ellipse(0.0, 0.05, 0.1, 0.5, INK.lightened(0.25))
	seg(-0.05, -0.42, -0.3, -0.85, INK, 0.8)
	seg(0.05, -0.42, 0.3, -0.85, INK, 0.8)
	circle(-0.45, -0.4, 0.1, PAPER)
	circle(0.45, -0.4, 0.1, PAPER)


func _page() -> void:
	shape([[-0.65, -0.9], [0.3, -0.9], [0.65, -0.55], [0.65, 0.9], [-0.65, 0.9]], PAPER)
	shape([[0.3, -0.9], [0.3, -0.55], [0.65, -0.55]], accent)
	for k in 5:
		seg(-0.45, -0.45 + k * 0.28, 0.45, -0.45 + k * 0.28, Color(INK, 0.4), 0.7)


func _ofuda() -> void:
	shape([[-0.38, -0.95], [0.38, -0.95], [0.38, 0.95], [-0.38, 0.95]], PAPER)
	circle(0.0, -0.55, 0.2, accent)
	seg(0.0, -0.25, 0.0, 0.6, INK, 1.4)
	seg(-0.2, -0.05, 0.2, -0.05, INK, 1.1)
	seg(-0.2, 0.25, 0.2, 0.25, INK, 1.1)
	rrect(-0.2, 0.62, 0.4, 0.22, 0.03, accent, false)


func _thorn() -> void:
	var stem := [[-0.75, 0.9], [-0.35, 0.3], [0.05, -0.15], [0.55, -0.85]]
	for k in stem.size() - 1:
		seg(stem[k][0], stem[k][1], stem[k + 1][0], stem[k + 1][1], GREEN.darkened(0.35), 2.4)
	for q in [[-0.55, 0.6, 1], [-0.15, 0.08, -1], [0.3, -0.5, 1]]:
		var s: float = q[2]
		shape([[q[0] - 0.05, q[1]], [q[0] + 0.05, q[1] - 0.08], [q[0] + 0.3 * s, q[1] + 0.12 * s]], accent)
	shape([[0.55, -0.85], [0.85, -0.95], [0.7, -0.6]], accent.lightened(0.2))


func _bulb() -> void:
	circle(0.0, -0.2, 0.6, accent)
	shape([[-0.3, 0.3], [0.3, 0.3], [0.25, 0.55], [-0.25, 0.55]], accent)
	rrect(-0.27, 0.52, 0.54, 0.34, 0.06, METAL)
	seg(-0.27, 0.65, 0.27, 0.65, INK, 0.7)
	seg(-0.12, 0.0, 0.0, -0.25, accent.darkened(0.4), 0.8)
	seg(0.12, 0.0, 0.0, -0.25, accent.darkened(0.4), 0.8)
	shine(0.0, -0.2, 0.42)


func _umbrella() -> void:
	var arr := []
	for k in 21:
		var t := PI + PI * k / 20.0
		arr.append([cos(t) * 0.92, 0.05 + sin(t) * 0.8])
	shape(arr, accent)
	for k in 5:
		var t := PI + PI * (k + 0.5) / 5.0
		seg(0.0, -0.75, cos(t) * 0.92 * 0.95, 0.05 + sin(t) * 0.1, accent.darkened(0.3), 0.6)
	seg(0.0, 0.05, 0.0, 0.8, WOOD.darkened(0.3), 1.6)
	arc(-0.15, 0.8, 0.15, 0.0, PI, WOOD.darkened(0.3), 1.6)


func _fan() -> void:
	var arr := [[0.0, 0.75]]
	for k in 21:
		var t := -PI * 0.85 + PI * 0.7 * k / 20.0
		arr.append([cos(t) * 0.95, 0.75 + sin(t) * 0.95 * 1.45])
	shape(arr, accent)
	for k in 7:
		var t := -PI * 0.85 + PI * 0.7 * k / 6.0
		seg(0.0, 0.75, cos(t) * 0.9, 0.75 + sin(t) * 0.9 * 1.45, accent.darkened(0.3), 0.6)
	circle(0.0, 0.75, 0.08, WOOD)


func _flower() -> void:
	for k in 5:
		var t := -PI / 2.0 + TAU * k / 5.0
		ellipse(cos(t) * 0.45, sin(t) * 0.45, 0.4, 0.28, accent.lightened(0.2), t)
	circle(0.0, 0.0, 0.2, GOLD)


func _clover() -> void:
	seg(0.0, 0.2, 0.25, 0.95, GREEN.darkened(0.35), 1.6)
	for k in 4:
		var t := TAU * k / 4.0 + PI / 4.0
		circle(cos(t) * 0.36, sin(t) * 0.36 - 0.1, 0.33, accent)
	circle(0.0, -0.1, 0.12, accent.lightened(0.3), false)


func _teacup() -> void:
	ring(0.62, 0.15, 0.2, INK, 1.6)
	shape([[-0.7, -0.2], [0.7, -0.2], [0.55, 0.45], [0.3, 0.65], [-0.3, 0.65], [-0.55, 0.45]], accent)
	ellipse(0.0, -0.2, 0.7, 0.12, accent.lightened(0.45))
	ellipse(0.0, 0.8, 0.55, 0.12, PAPER)
	arc(-0.2, -0.6, 0.15, PI * 0.5, PI * 1.5, Color(INK, 0.4), 0.8)
	arc(0.15, -0.65, 0.15, -PI * 0.5, PI * 0.5, Color(INK, 0.4), 0.8)


func _drum() -> void:
	shape([[-0.75, -0.45], [0.75, -0.45], [0.8, 0.0], [0.75, 0.55], [-0.75, 0.55], [-0.8, 0.0]], accent)
	ellipse(0.0, -0.45, 0.75, 0.2, PAPER)
	for k in 6:
		var x := -0.6 + k * 0.24
		ci.draw_circle(P(x, 0.0), 0.05 * h, _col(GOLD))
	bar(0.2, -0.9, 0.5, -0.5, 0.1, WOOD)
	bar(-0.2, -0.95, -0.55, -0.55, 0.1, WOOD)


func _frame() -> void:
	rrect(-0.85, -0.8, 1.7, 1.6, 0.06, accent)
	rrect(-0.6, -0.55, 1.2, 1.1, 0.03, PAPER)
	shape([[-0.6, 0.55], [-0.2, 0.0], [0.05, 0.3], [0.25, 0.1], [0.6, 0.55]], GREEN.lightened(0.2), false)
	ci.draw_circle(P(0.3, -0.25), 0.12 * h, _col(GOLD))


func _inkwell() -> void:
	shape([[-0.7, 0.1], [-0.5, -0.25], [0.5, -0.25], [0.7, 0.1], [0.7, 0.85], [-0.7, 0.85]], accent.darkened(0.1))
	rrect(-0.28, -0.45, 0.56, 0.22, 0.05, METAL)
	shape([[-0.5, 0.25], [0.5, 0.25], [0.5, 0.35], [-0.5, 0.35]], Color(1, 1, 1, 0.3), false)
	seg(0.2, -0.45, 0.65, -0.95, INK, 1.2)
	shape([[0.65, -0.95], [0.85, -0.95], [0.75, -0.75]], PAPER)


func _piggy() -> void:
	ellipse(0.0, 0.1, 0.75, 0.55, accent)
	ellipse(0.72, 0.1, 0.15, 0.2, accent.darkened(0.1))
	shape([[-0.35, -0.35], [-0.2, -0.7], [-0.05, -0.4]], accent)
	for x in [-0.45, -0.15, 0.25, 0.5]:
		rrect(x - 0.08, 0.55, 0.16, 0.3, 0.04, accent.darkened(0.15))
	ci.draw_circle(P(0.35, -0.05), 0.06 * h, _col(INK))
	seg(-0.2, -0.45, 0.15, -0.45, INK, 1.4)
	circle(0.0, -0.9, 0.14, GOLD)


func _quill() -> void:
	shape([[0.85, -0.95], [0.55, -0.25], [0.0, 0.35], [-0.35, 0.55], [-0.1, 0.0], [0.4, -0.6]], accent)
	seg(0.85, -0.95, -0.55, 0.65, INK, 1.0)
	shape([[-0.55, 0.65], [-0.45, 0.58], [-0.8, 0.95]], INK, false)
	for k in 4:
		var t := 0.15 + k * 0.17
		var x := 0.85 - 1.4 * t
		var y := -0.95 + 1.6 * t
		seg(x, y, x + 0.18, y + 0.05, Color(INK, 0.5), 0.6)


func _ruler() -> void:
	shape(rotated([[-0.95, -0.22], [0.95, -0.22], [0.95, 0.22], [-0.95, 0.22]], -PI / 5.0), accent)
	for k in 9:
		var x := -0.8 + k * 0.2
		var a := rotated([[x, -0.22], [x, -0.22 + (0.2 if k % 2 == 0 else 0.12)]], -PI / 5.0)
		seg(a[0][0], a[0][1], a[1][0], a[1][1], INK, 0.7)


func _stone() -> void:
	shape([[-0.75, 0.1], [-0.45, -0.55], [0.2, -0.75], [0.75, -0.3], [0.8, 0.35], [0.3, 0.8], [-0.4, 0.75]], accent)
	shape([[-0.45, -0.55], [0.2, -0.75], [0.05, -0.2], [-0.35, -0.1]], accent.lightened(0.35), false)
	seg(0.05, -0.2, 0.35, 0.25, accent.darkened(0.35), 0.7)
	shine(0.0, 0.0, 0.5)


func _metronome() -> void:
	shape([[-0.25, -0.9], [0.25, -0.9], [0.65, 0.85], [-0.65, 0.85]], accent)
	shape([[-0.15, -0.5], [0.15, -0.5], [0.35, 0.55], [-0.35, 0.55]], PAPER)
	seg(0.0, 0.5, 0.45, -0.75, INK, 1.4)
	rrect(0.12, -0.3, 0.2, 0.14, 0.03, GOLD)


func _web() -> void:
	for k in 8:
		var t := TAU * k / 8.0
		seg(0.0, 0.0, cos(t) * 0.9, sin(t) * 0.9, accent.darkened(0.2), 0.8)
	for r in [0.3, 0.55, 0.82]:
		var arr := []
		for k in 9:
			var t := TAU * k / 8.0
			arr.append(P(cos(t) * r, sin(t) * r))
		ci.draw_polyline(PackedVector2Array(arr), _col(accent.darkened(0.2)), lw * 0.8, true)


func _spiral() -> void:
	var arr := []
	for k in 60:
		var t := k * 0.22
		var r := 0.06 + t * 0.07
		arr.append(P(cos(t) * r, sin(t) * r))
	ci.draw_polyline(PackedVector2Array(arr), _col(accent), lw * 2.0, true)
	ci.draw_polyline(PackedVector2Array(arr), _col(INK), lw * 0.6, true)
