class_name ToastLayer
extends Control
## Floating status messages ("Mistake forgiven", "-1 heart", ...).

const COLORS := {
	"good": Color("#3f7d2e"), "bad": Color("#c2412d"), "info": Color("#2f5d8a"),
	"boss": Color("#7a3d8f"), "gold": Color("#a8701a"),
}

var _stack := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_toast(text: String, kind: String = "info") -> void:
	var col: Color = COLORS.get(kind, Color.WHITE)
	var p := UIKit.panel(UIKit.PANEL_HI, 26, 14, col)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UIKit.label(text, UIKit.FS_BODY, col, HORIZONTAL_ALIGNMENT_CENTER)
	p.add_child(l)
	add_child(p)
	p.reset_size()
	var w := minf(p.get_combined_minimum_size().x, size.x - 40.0)
	p.size.x = w
	var y0 := size.y * 0.22 + float(_stack) * 70.0
	p.position = Vector2((size.x - w) / 2.0, y0 + 20.0)
	p.modulate.a = 0.0
	_stack += 1
	var tw := p.create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.15)
	tw.parallel().tween_property(p, "position:y", y0, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.3)
	tw.tween_property(p, "modulate:a", 0.0, 0.35)
	tw.parallel().tween_property(p, "position:y", y0 - 30.0, 0.35)
	tw.tween_callback(func() -> void:
		_stack = maxi(0, _stack - 1)
		p.queue_free())


## Small "+12" floaters spawned at a point (coins, score...).
func float_text(text: String, at: Vector2, color: Color, font_size: int = UIKit.FS_LARGE) -> void:
	var l := UIKit.label(text, font_size, color, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_font_override("font", UIKit.FONT_TITLE)
	l.add_theme_color_override("font_outline_color", Color(UIKit.CREAM, 0.95))
	l.add_theme_constant_override("outline_size", 8)
	add_child(l)
	l.position = at - Vector2(40, 20)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", l.position.y - 70.0, 0.8).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.8).set_delay(0.3)
	tw.tween_callback(l.queue_free)
