# res://ui/HudStyle.gd
# The game's look ("Punk Edge"), built from Godot shapes so art can replace it
# later: slanted slabs, hard offset shadows and big bold type (Persona-like),
# in dingy colours - soot black, bruise purple, moss/acid green, blood red and
# mustard - with graffiti, drip and marker fonts for the big moments.
# Every colour, font and shape lives here (the default theme matches it:
# tools/build_default_theme.gd).
class_name HudStyle
extends RefCounted

const INK := Color("#0c0a0d")
const PANEL := Color(0.085, 0.07, 0.095, 0.95)
const PANEL_SOFT := Color(0.085, 0.07, 0.095, 0.8)
const GOLD := Color("#dfa226")         # mustard: highlights, titles, money
const GOLD_DIM := Color("#5c3d6c")     # the quiet frame edge (dusty purple; name kept from the old gold look)
const ACCENT := Color("#b3262d")       # blood red: the active hero, hover, danger
const ACCENT_DARK := Color("#5e1218")
const PURPLE := Color("#6b3a7d")       # bruise purple: frames, shadows, MP
const BRUISE := Color("#3a2148")
const ACID := Color("#94b83a")         # acid green: selection, HP, "yes"
const MOSS := Color("#4d6a1f")
const TEXT := Color("#e8dfc9")         # bone
const MUTED := Color("#a89cb0")
const HERO := Color("#b5d65a")
const ENEMY := Color("#e0703f")
const HP := Color("#94b83a")
const HP_LOW := Color("#d8402e")
const ENEMY_HP := Color("#c42d32")
const MP := Color("#9a5fc4")
const SP := Color("#dfa226")
const LINK := Color("#cfe35a")

# Fonts (all free: SIL OFL / Apache 2.0, see assets/fonts/LICENSE-*)
const F_BODY := preload("res://assets/fonts/BarlowCondensed-SemiBold.ttf")
const F_BOLD := preload("res://assets/fonts/BarlowCondensed-ExtraBold.ttf")
const F_BLOCK := preload("res://assets/fonts/BebasNeue-Regular.ttf")              # tall caps: names, commands
const F_DRIP := preload("res://assets/fonts/RubikWetPaint-Regular.ttf")           # dripping paint: big numbers, titles
const F_GRAFFITI := preload("res://assets/fonts/SedgwickAveDisplay-Regular.ttf")  # tags: turn and result banners
const F_MARKER := preload("res://assets/fonts/PermanentMarker.woff2")             # marker: hero names, labels
const F_TYPE := preload("res://assets/fonts/SpecialElite-Regular.ttf")            # typewriter: intents, flavour

const SKEW := 0.28                     # the slant used everywhere

## A frame: dark slab, square corners, a hard drop shadow. `skew` > 0 slants it.
static func frame(bg: Color = PANEL, border: Color = BRUISE, width: int = 2, skew: float = 0.0, radius: int = 0) -> StyleBoxFlat:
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
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 1
	sb.shadow_offset = Vector2(4, 4)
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

## A label in one of the display fonts (F_BLOCK, F_DRIP, F_GRAFFITI, F_MARKER, F_TYPE).
static func label_in(font: Font, text: String, size: int, color: Color = TEXT, outline: int = 0) -> Label:
	var l := label(text, size, color, outline)
	l.add_theme_font_override("font", font)
	return l

## Switch an existing label to a display font.
static func use_font(c: Control, font: Font, size: int = 0) -> void:
	c.add_theme_font_override("font", font)
	if size > 0:
		c.add_theme_font_size_override("font_size", size)

## A hard offset shadow (the punk "sticker" look) for a StyleBoxFlat.
static func hard_shadow(sb: StyleBoxFlat, col: Color = PURPLE, offset := Vector2(5, 5)) -> StyleBoxFlat:
	sb.shadow_color = col
	sb.shadow_size = 1
	sb.shadow_offset = offset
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
	var normal := slant(Color(0.07, 0.055, 0.08, 0.9), SKEW, 18)
	normal.border_width_left = 5
	normal.border_color = BRUISE
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hard_shadow(slant(ACCENT, SKEW, 18), INK, Vector2(4, 3)))
	b.add_theme_stylebox_override("focus", hard_shadow(slant(ACCENT, SKEW, 18), INK, Vector2(4, 3)))
	b.add_theme_stylebox_override("pressed", slant(ACCENT_DARK, SKEW, 18))
	b.add_theme_stylebox_override("disabled", slant(Color(0.06, 0.06, 0.08, 0.7), SKEW, 18))
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_focus_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(0.45, 0.41, 0.46))
	b.add_theme_font_override("font", F_BLOCK)
	b.add_theme_font_size_override("font_size", 22)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(250, 30)
	for st in ["normal", "hover", "focus", "pressed", "disabled"]:
		var sb: StyleBoxFlat = b.get_theme_stylebox(st)
		sb.content_margin_top = 1
		sb.content_margin_bottom = 0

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
