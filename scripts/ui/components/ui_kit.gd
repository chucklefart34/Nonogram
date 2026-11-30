class_name UIKit
extends RefCounted
## Palette, theme and small widget factories shared by every screen.

const BG := Color("#120f1a")
const BG2 := Color("#1a1626")
const PANEL := Color("#211c31")
const PANEL_HI := Color("#2b2440")
const PANEL_LINE := Color("#3a3156")
const CREAM := Color("#f4ead5")
const GOLD := Color("#e0b85a")
const GOLD_DIM := Color("#9c7c3c")
const PURPLE := Color("#8a63e0")
const PURPLE_DARK := Color("#4b3484")
const BLUE := Color("#4f86e8")
const TEXT := Color("#ece6f5")
const TEXT_DIM := Color("#9a92b0")
const RED := Color("#e05a6a")
const GREEN := Color("#5ec98a")

const FS_SMALL := 21
const FS_BODY := 26
const FS_LARGE := 32
const FS_TITLE := 44
const FS_HUGE := 76

const TOUCH_MIN := 84.0


static func sb(color: Color, radius: int = 18, border: int = 0, border_color: Color = Color.TRANSPARENT, pad: int = 16) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.set_border_width_all(border)
	s.border_color = border_color
	s.set_content_margin_all(pad)
	s.anti_aliasing = true
	return s


static func build_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = FS_BODY

	# Base button (secondary look).
	_button_styles(t, "Button", PANEL_HI, PANEL_LINE, Color("#352c4f"), GOLD_DIM)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", GOLD)
	t.set_color("font_focus_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(TEXT_DIM, 0.5))
	t.set_constant("h_separation", "Button", 10)

	for v in ["PrimaryButton", "GoldButton", "GhostButton", "DangerButton", "ToolButton"]:
		t.set_type_variation(v, "Button")
	_button_styles(t, "PrimaryButton", PURPLE_DARK, PURPLE, Color("#5b41a0"), GOLD)
	_button_styles(t, "GoldButton", Color("#5a4520"), GOLD, Color("#6e5527"), Color("#ffe39a"))
	t.set_color("font_color", "GoldButton", Color("#ffe8b0"))
	_button_styles(t, "GhostButton", Color(0, 0, 0, 0), Color(PANEL_LINE, 0.0), Color(1, 1, 1, 0.06), PANEL_LINE)
	t.set_color("font_color", "GhostButton", TEXT_DIM)
	_button_styles(t, "DangerButton", Color("#4a1f2a"), RED, Color("#5c2633"), Color("#ff8a96"))
	_button_styles(t, "ToolButton", PANEL, PANEL_LINE, PANEL_HI, PURPLE)

	t.set_color("font_color", "Label", TEXT)
	t.set_stylebox("panel", "PanelContainer", sb(PANEL, 22, 1, PANEL_LINE, 20))
	t.set_stylebox("panel", "Panel", sb(PANEL, 22, 1, PANEL_LINE, 20))

	# Sliders
	var slider := sb(Color("#120f1a"), 8, 0, Color.TRANSPARENT, 0)
	slider.content_margin_top = 6
	slider.content_margin_bottom = 6
	t.set_stylebox("slider", "HSlider", slider)
	var fill := sb(PURPLE, 8, 0, Color.TRANSPARENT, 0)
	fill.content_margin_top = 6
	fill.content_margin_bottom = 6
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)

	# Scrollbars: slim.
	var bar := sb(Color(1, 1, 1, 0.04), 6, 0, Color.TRANSPARENT, 0)
	var grab := sb(Color(1, 1, 1, 0.18), 6, 0, Color.TRANSPARENT, 0)
	grab.content_margin_left = 6
	grab.content_margin_right = 6
	for sc in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", sc, bar)
		t.set_stylebox("grabber", sc, grab)
		t.set_stylebox("grabber_highlight", sc, grab)
		t.set_stylebox("grabber_pressed", sc, grab)

	t.set_stylebox("panel", "TooltipPanel", sb(Color("#0d0b14"), 10, 1, GOLD_DIM, 12))
	t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_font_size("font_size", "TooltipLabel", FS_SMALL)
	return t


static func _button_styles(t: Theme, type: String, base: Color, line: Color, hover: Color, focus: Color) -> void:
	t.set_stylebox("normal", type, sb(base, 18, 2, line, 18))
	t.set_stylebox("hover", type, sb(hover, 18, 2, line.lightened(0.15), 18))
	t.set_stylebox("pressed", type, sb(base.darkened(0.2), 18, 2, focus, 18))
	t.set_stylebox("disabled", type, sb(Color(base, base.a * 0.45), 18, 2, Color(line, 0.3), 18))
	var f := sb(Color.TRANSPARENT, 20, 3, focus, 18)
	f.draw_center = false
	f.set_expand_margin_all(3)
	t.set_stylebox("focus", type, f)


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


static func title(text: String, size: int = FS_TITLE, color: Color = GOLD) -> Label:
	var l := label(text, size, color, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.5))
	l.add_theme_constant_override("outline_size", 6)
	return l


static func panel(color: Color = PANEL, radius: int = 22, pad: int = 20, border_color: Color = PANEL_LINE) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", sb(color, radius, 1 if border_color.a > 0.0 else 0, border_color, pad))
	return p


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
	var s := ScrollContainer.new()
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
