class_name UIKit
extends RefCounted
## Palette, theme and small widget factories shared by every screen.

# "Field journal" palette: watercolour paper, ink linework, sky / sap / ochre
# washes and vermilion seal-stamp accents. Names are kept from the original
# theme (GOLD = accent ochre, PURPLE = primary indigo ink) so every screen
# picks the new look up automatically.
const BG := Color("#efe6cf")          # paper
const BG2 := Color("#e6dab9")         # deeper paper
const PANEL := Color("#f7f0dc")       # card paper
const PANEL_HI := Color("#fcf7ea")    # raised card / button paper
const PANEL_LINE := Color("#3a342c")  # ink line
const CREAM := Color("#fbf6e6")
const GOLD := Color("#a8701a")        # ochre (readable on paper)
const GOLD_DIM := Color("#c9a35a")
const OCHRE_WASH := Color("#e8bf55")  # light ochre wash for buttons
const PURPLE := Color("#2f5d8a")      # indigo ink
const PURPLE_DARK := Color("#24476b")
const BLUE := Color("#3f7fb8")        # sky
const SKY := Color("#bcd6e6")
const TEXT := Color("#2b2722")        # sumi ink
const TEXT_DIM := Color("#6f6553")
const RED := Color("#c2412d")         # vermilion
const GREEN := Color("#4c8a37")       # sap green
const INK := Color("#2b2722")

const FS_SMALL := 22
const FS_BODY := 27
const FS_LARGE := 33
const FS_TITLE := 46
const FS_HUGE := 80

const TOUCH_MIN := 84.0

const FONT_BODY := preload("res://assets/fonts/KleeOne-SemiBold.ttf")
const FONT_TITLE := preload("res://assets/fonts/Kalam-Bold.ttf")


static func sb(color: Color, radius: int = 18, border: int = 0, border_color: Color = Color.TRANSPARENT, pad: int = 16) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.set_border_width_all(border)
	s.border_color = border_color
	s.set_content_margin_all(pad)
	s.anti_aliasing = true
	return s


## Printed-card look: ink border with a small offset ink shadow.
static func card(color: Color, radius: int = 14, border: int = 2, border_color: Color = PANEL_LINE, pad: int = 16) -> StyleBoxFlat:
	var s := sb(color, radius, border, border_color, pad)
	s.shadow_color = Color(INK, 0.18)
	s.shadow_size = 1
	s.shadow_offset = Vector2(0, 4)
	return s


static func build_theme() -> Theme:
	var t := Theme.new()
	t.default_font = FONT_BODY
	t.default_font_size = FS_BODY

	_button_styles(t, "Button", PANEL_HI, PANEL_LINE, Color("#f1e7cd"), PURPLE)
	_button_fonts(t, "Button", TEXT, TEXT, PURPLE)

	for v in ["PrimaryButton", "GoldButton", "GhostButton", "DangerButton", "ToolButton"]:
		t.set_type_variation(v, "Button")
	_button_styles(t, "PrimaryButton", PURPLE, Color("#1d3550"), Color("#3a6c9c"), INK)
	_button_fonts(t, "PrimaryButton", CREAM, Color.WHITE, Color("#ffe7a8"))
	_button_styles(t, "GoldButton", OCHRE_WASH, PANEL_LINE, Color("#efcb6c"), INK)
	_button_fonts(t, "GoldButton", INK, INK, Color("#5a3d0a"))
	_button_styles(t, "GhostButton", Color(0, 0, 0, 0), Color(PANEL_LINE, 0.0), Color(INK, 0.06), PANEL_LINE)
	for st in ["normal", "hover", "pressed"]:
		(t.get_stylebox(st, "GhostButton") as StyleBoxFlat).shadow_size = 0
	_button_fonts(t, "GhostButton", TEXT_DIM.darkened(0.25), TEXT, PURPLE)
	t.set_color("font_outline_color", "GhostButton", Color(BG, 0.9))
	t.set_constant("outline_size", "GhostButton", 8)
	_button_styles(t, "DangerButton", RED, Color("#6e1f14"), Color("#d45038"), INK)
	_button_fonts(t, "DangerButton", CREAM, Color.WHITE, Color("#ffe7a8"))
	_button_styles(t, "ToolButton", PANEL, PANEL_LINE, Color("#f1e7cd"), PURPLE)
	_button_fonts(t, "ToolButton", TEXT, TEXT, PURPLE)
	t.set_constant("h_separation", "Button", 10)

	t.set_color("font_color", "Label", TEXT)
	t.set_stylebox("panel", "PanelContainer", card(PANEL, 16, 2, PANEL_LINE, 20))
	t.set_stylebox("panel", "Panel", card(PANEL, 16, 2, PANEL_LINE, 20))

	# Sliders: ink groove with an indigo wash.
	var slider := sb(Color(INK, 0.12), 8, 1, Color(INK, 0.5), 0)
	slider.content_margin_top = 6
	slider.content_margin_bottom = 6
	t.set_stylebox("slider", "HSlider", slider)
	var fill := sb(PURPLE, 8, 0, Color.TRANSPARENT, 0)
	fill.content_margin_top = 6
	fill.content_margin_bottom = 6
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)

	var bar := sb(Color(INK, 0.05), 6, 0, Color.TRANSPARENT, 0)
	var grab := sb(Color(INK, 0.28), 6, 0, Color.TRANSPARENT, 0)
	grab.content_margin_left = 6
	grab.content_margin_right = 6
	for sc in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", sc, bar)
		t.set_stylebox("grabber", sc, grab)
		t.set_stylebox("grabber_highlight", sc, grab)
		t.set_stylebox("grabber_pressed", sc, grab)

	t.set_stylebox("panel", "TooltipPanel", card(PANEL_HI, 8, 2, PANEL_LINE, 12))
	t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_font_size("font_size", "TooltipLabel", FS_SMALL)
	return t


static func _button_styles(t: Theme, type: String, base: Color, line: Color, hover: Color, focus: Color) -> void:
	t.set_stylebox("normal", type, card(base, 14, 2, line, 18))
	t.set_stylebox("hover", type, card(hover, 14, 2, line, 18))
	var pr := card(base.darkened(0.08), 14, 2, line, 18)
	pr.shadow_offset = Vector2(0, 1)
	t.set_stylebox("pressed", type, pr)
	var dis := sb(Color(base, base.a * 0.45), 14, 2, Color(line, 0.3), 18)
	t.set_stylebox("disabled", type, dis)
	var f := sb(Color.TRANSPARENT, 16, 3, focus, 18)
	f.draw_center = false
	f.set_expand_margin_all(4)
	t.set_stylebox("focus", type, f)


static func _button_fonts(t: Theme, type: String, normal: Color, hover: Color, pressed: Color) -> void:
	t.set_color("font_color", type, normal)
	t.set_color("font_hover_color", type, hover)
	t.set_color("font_pressed_color", type, pressed)
	t.set_color("font_focus_color", type, hover)
	t.set_color("font_hover_pressed_color", type, pressed)
	t.set_color("font_disabled_color", type, Color(normal, 0.45))


# --- Factories ----------------------------------------------------------------

static func button(text: String, cb: Callable, variant: String = "Button", min_h: float = TOUCH_MIN) -> Button:
	var b := Button.new()
	b.text = text
	if variant != "Button":
		b.theme_type_variation = StringName(variant)
	b.custom_minimum_size = Vector2(0, min_h)
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.pressed.connect(func() -> void: UIKit._feedback())
	if cb.is_valid():
		b.pressed.connect(cb)
	juice(b)
	return b


static func _feedback() -> void:
	AudioManager.play("click", randf_range(0.95, 1.05), -4.0)
	Haptics.light()


## Subtle press-scale animation.
static func juice(c: Control) -> void:
	if c is BaseButton:
		var b := c as BaseButton
		b.button_down.connect(func() -> void:
			b.pivot_offset = b.size / 2.0
			var tw := b.create_tween()
			tw.tween_property(b, "scale", Vector2(0.96, 0.96), 0.05))
		b.button_up.connect(func() -> void:
			var tw := b.create_tween()
			tw.tween_property(b, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))


static func label(text: String, size: int = FS_BODY, color: Color = TEXT, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 40
	return l


static func title(text: String, size: int = FS_TITLE, color: Color = INK) -> Label:
	var l := label(text, size, color, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_font_override("font", FONT_TITLE)
	# Paper halo keeps hand-lettered titles readable over the landscape.
	l.add_theme_color_override("font_outline_color", Color(BG, 0.85))
	l.add_theme_constant_override("outline_size", 8)
	return l


static func panel(color: Color = PANEL, radius: int = 22, pad: int = 20, border_color: Color = PANEL_LINE) -> PanelContainer:
	var p := PanelContainer.new()
	var st := card(color, mini(radius, 16), 2 if border_color.a > 0.0 else 0, border_color, pad)
	p.add_theme_stylebox_override("panel", st)
	return p


## Text field in the journal style (password fields hide their text).
static func input(placeholder: String, secret: bool = false) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = placeholder
	e.secret = secret
	e.custom_minimum_size.y = TOUCH_MIN
	e.add_theme_font_override("font", FONT_BODY)
	e.add_theme_font_size_override("font_size", FS_BODY)
	e.add_theme_color_override("font_color", TEXT)
	e.add_theme_color_override("font_placeholder_color", TEXT_DIM)
	e.add_theme_color_override("caret_color", INK)
	e.add_theme_stylebox_override("normal", card(Color(1, 1, 1, 0.75), 12, 2, PANEL_LINE, 14))
	e.add_theme_stylebox_override("focus", card(Color(1, 1, 1, 0.0), 12, 3, GOLD, 14))
	e.virtual_keyboard_enabled = true
	if secret:
		e.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_PASSWORD
	return e


static func vbox(sep: int = 12) -> VBoxContainer:
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", sep)
	return b


static func hbox(sep: int = 12) -> HBoxContainer:
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", sep)
	return b


static func margin(l: int, t: int, r: int, b: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", l)
	m.add_theme_constant_override("margin_top", t)
	m.add_theme_constant_override("margin_right", r)
	m.add_theme_constant_override("margin_bottom", b)
	return m


static func spacer(expand: bool = true, min_size: float = 0.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(min_size, min_size)
	if expand:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func expand(c: Control, h: bool = true, v: bool = false) -> Control:
	if h:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if v:
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c


static func scroll(content: Control) -> ScrollContainer:
	var s := DragScroll.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(content)
	return s


static func max_width(child: Control, w: float) -> MaxWidthContainer:
	var m := MaxWidthContainer.new()
	m.max_width = w
	m.add_child(child)
	return m


static func rarity_name(r: String) -> String:
	return r.capitalize()


static func format_time(seconds: float) -> String:
	var s := maxi(0, int(ceil(seconds)))
	return "%d:%02d" % [s / 60, s % 60]


## Removes and frees every child.
static func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()
