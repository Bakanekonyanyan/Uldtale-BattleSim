# res://ui/HudStyle.gd
# The battle HUD's look, built from Godot shapes so art can replace it later:
# bold slanted accents and high contrast (Persona-like) on dark, gold-trimmed
# frames (Etrian Odyssey-like). Every colour and shape lives here.
class_name HudStyle
extends RefCounted

const INK := Color("#0c0b10")
const PANEL := Color(0.08, 0.075, 0.105, 0.94)
const PANEL_SOFT := Color(0.08, 0.075, 0.105, 0.78)
const GOLD := Color("#e5c34a")
const GOLD_DIM := Color("#8a7430")
const ACCENT := Color("#e0383e")       # the slanted red of the active hero / commands
const ACCENT_DARK := Color("#7a1a1f")
const TEXT := Color("#f1e9dc")
const MUTED := Color("#a99f90")
const HERO := Color("#8fd18f")
const ENEMY := Color("#f0956f")
const HP := Color("#5fd36b")
const HP_LOW := Color("#e05b4a")
const ENEMY_HP := Color("#e0503c")
const MP := Color("#4f8df0")
const SP := Color("#e8b84a")
const LINK := Color("#5fd3e6")
const SKEW := 0.28                     # the slant used everywhere

## A gold-trimmed frame (Etrian Odyssey-like). `skew` > 0 slants it.
static func frame(bg: Color = PANEL, border: Color = GOLD, width: int = 2, skew: float = 0.0, radius: int = 3) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	sb.skew = Vector2(skew, 0)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	sb.anti_aliasing = true
	return sb

## A solid slanted plate (Persona-like).
static func slant(bg: Color, skew: float = SKEW, margin_x: int = 14) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.skew = Vector2(skew, 0)
	sb.content_margin_left = margin_x
	sb.content_margin_right = margin_x
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	return sb

static func label(text: String, size: int = 14, color: Color = TEXT, outline: int = 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if outline > 0:
		l.add_theme_color_override("font_outline_color", INK)
		l.add_theme_constant_override("outline_size", outline)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

## A thin bar (HP / MP / SP / Link).
static func bar(width: float, height: float, fill: Color) -> ProgressBar:
	var p := ProgressBar.new()
	p.show_percentage = false
	p.custom_minimum_size = Vector2(width, height)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.6)
	bg.border_color = Color(1, 1, 1, 0.12)
	bg.set_border_width_all(1)
	bg.skew = Vector2(SKEW * 0.6, 0)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill
	fg.skew = Vector2(SKEW * 0.6, 0)
	p.add_theme_stylebox_override("background", bg)
	p.add_theme_stylebox_override("fill", fg)
	return p

static func set_bar(p: ProgressBar, value: float, max_value: float, fill: Color = Color(0, 0, 0, 0)) -> void:
	p.max_value = max(1.0, max_value)
	p.value = clampf(value, 0.0, p.max_value)
	if fill.a > 0.0:
		var fg: StyleBoxFlat = p.get_theme_stylebox("fill")
		if fg:
			fg.bg_color = fill

## Slanted command button (red on hover / focus, dark otherwise).
static func command_button(b: Button) -> void:
	b.add_theme_stylebox_override("normal", slant(Color(0.1, 0.09, 0.13, 0.95), SKEW, 18))
	b.add_theme_stylebox_override("hover", slant(ACCENT, SKEW, 18))
	b.add_theme_stylebox_override("focus", slant(ACCENT, SKEW, 18))
	b.add_theme_stylebox_override("pressed", slant(ACCENT_DARK, SKEW, 18))
	b.add_theme_stylebox_override("disabled", slant(Color(0.06, 0.06, 0.08, 0.7), SKEW, 18))
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(0.45, 0.43, 0.42))
	b.add_theme_font_size_override("font_size", 16)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(250, 30)

## A small round "i" button.
static func info_button(tip: String) -> Button:
	var b := Button.new()
	b.text = "i"
	b.tooltip_text = tip
	b.custom_minimum_size = Vector2(20, 20)
	b.set_meta("still", true)
	var n := StyleBoxFlat.new()
	n.bg_color = Color(0.1, 0.1, 0.14, 0.9)
	n.border_color = GOLD
	n.set_border_width_all(1)
	n.set_corner_radius_all(10)
	var h: StyleBoxFlat = n.duplicate()
	h.bg_color = GOLD
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_stylebox_override("focus", n)
	b.add_theme_color_override("font_color", GOLD)
	b.add_theme_color_override("font_hover_color", INK)
	b.add_theme_font_size_override("font_size", 13)
	return b
