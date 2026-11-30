class_name EnemyBar
extends Control
## Enemy health bar with an animated drain and a trailing "recent damage" band.

var max_hp := 1
var hp := 1
var color := UIKit.RED
var _shown := 1.0     # displayed hp (animated)
var _trail := 1.0     # trailing hp (slower)
var _flash := 0.0


func _init() -> void:
	custom_minimum_size = Vector2(0, 34)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(p_hp: int, p_max: int, p_color: Color = UIKit.RED) -> void:
	max_hp = maxi(1, p_max)
	hp = clampi(p_hp, 0, max_hp)
	color = p_color
	_shown = float(hp)
	_trail = float(hp)
	queue_redraw()


func set_hp(v: int) -> void:
	hp = clampi(v, 0, max_hp)
	_flash = 0.35
	queue_redraw()


func _process(delta: float) -> void:
	var moving := false
	if not is_equal_approx(_shown, float(hp)):
		_shown = move_toward(_shown, float(hp), maxf(1.0, float(max_hp)) * delta * 2.5)
		moving = true
	if _trail > _shown:
		_trail = move_toward(_trail, _shown, maxf(1.0, float(max_hp)) * delta * 0.9)
		moving = true
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta)
		moving = true
	if moving:
		queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var rad := size.y * 0.5
	draw_style_box(UIKit.sb(Color(UIKit.INK, 0.08), int(rad), 2, UIKit.PANEL_LINE, 0), r)
	var inner := r.grow(-3.0)
	var f := clampf(_shown / float(max_hp), 0.0, 1.0)
	var t := clampf(_trail / float(max_hp), 0.0, 1.0)
	if t > 0.0:
		var tr := Rect2(inner.position, Vector2(inner.size.x * t, inner.size.y))
		draw_style_box(UIKit.sb(Color(UIKit.OCHRE_WASH, 0.85), int(rad), 0, Color.TRANSPARENT, 0), tr)
	if f > 0.0:
		var fr := Rect2(inner.position, Vector2(maxf(inner.size.y, inner.size.x * f), inner.size.y))
		var c := color.lerp(Color.WHITE, _flash * 1.6)
		draw_style_box(UIKit.sb(c, int(rad), 0, Color.TRANSPARENT, 0), fr)
	var font := get_theme_default_font()
	var fs := int(size.y * 0.62)
	var txt := "%d / %d" % [int(ceil(_shown)), max_hp]
	var ts := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var pos := Vector2((size.x - ts.x) * 0.5, size.y * 0.5 + fs * 0.36)
	draw_string_outline(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(UIKit.CREAM, 0.95))
	draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UIKit.INK)
