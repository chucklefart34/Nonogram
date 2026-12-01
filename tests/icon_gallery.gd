extends Control
## Screenshot helper: every pictogram in a labelled grid.

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UIKit.BG)
	var cols := 7
	var cell := size.x / cols
	var font := UIKit.FONT_BODY
	var accents := [UIKit.RED, UIKit.PURPLE, UIKit.GREEN, Color("#e3a92b"), UIKit.BLUE, Color("#7a3d8f"), Color("#d9822b")]
	for k in Pictogram.KEYS.size():
		var x := (k % cols) * cell
		var y := (k / cols) * cell * 1.15
		var r := Rect2(x + cell * 0.15, y + cell * 0.08, cell * 0.7, cell * 0.7)
		Pictogram.paint(self, Pictogram.KEYS[k], r, accents[k % accents.size()])
		var t: String = Pictogram.KEYS[k]
		var ts := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
		draw_string(font, Vector2(x + (cell - ts.x) / 2.0, y + cell * 0.95), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UIKit.TEXT)
