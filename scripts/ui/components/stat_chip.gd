class_name StatChip
extends PanelContainer
## Icon + value pill used in HUDs. Pulses when its value changes.

var icon: GameIcon
var value_label: Label
var _last := ""


static func make(kind: String, text: String = "", font_size: int = UIKit.FS_BODY, tooltip: String = "") -> StatChip:
	var c := StatChip.new()
	c.add_theme_stylebox_override("panel", UIKit.sb(Color(0, 0, 0, 0.28), 30, 1, Color(1, 1, 1, 0.06), 10))
	var h := UIKit.hbox(8)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	c.icon = GameIcon.make(kind, font_size * 1.15)
	h.add_child(c.icon)
	c.value_label = UIKit.label(text, font_size)
	c.value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(c.value_label)
	c.add_child(h)
	c._last = text
	c.tooltip_text = tooltip
	c.mouse_filter = Control.MOUSE_FILTER_PASS if not tooltip.is_empty() else Control.MOUSE_FILTER_IGNORE
	return c


func set_value(text: String, color: Color = UIKit.TEXT) -> void:
	value_label.add_theme_color_override("font_color", color)
	if text == _last:
		return
	_last = text
	value_label.text = text
	pivot_offset = size / 2.0
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(1.12, 1.12), 0.07)
	tw.tween_property(self, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK)
