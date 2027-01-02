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
const MUTED := Color("#bfb4c6")
const HERO := Color("#b5d65a")
const ENEMY := Color("#e0703f")
const HP := Color("#94b83a")
const HP_LOW := Color("#d8402e")
const ENEMY_HP := Color("#c42d32")
const MP := Color("#9a5fc4")
const SP := Color("#dfa226")
const LINK := Color("#cfe35a")

# Fonts. Body text is Barlow Condensed (the default theme); intents and hints
# use the Special Elite typewriter. Big display roles (titles, banners, damage
# numbers) are Most Wasted, a graffiti tag (free for commercial use, see assets/fonts/LICENSE-MostWasted.txt).
# Roles stay separate so one can be trialled with another font by putting its
# path first; the first file that exists wins.
const F_BODY := preload("res://assets/fonts/BarlowCondensed-SemiBold.ttf")
const F_BOLD := preload("res://assets/fonts/BarlowCondensed-ExtraBold.ttf")
const F_MARKER := preload("res://assets/fonts/PermanentMarker.woff2")             # speech bubbles
const F_TYPE := preload("res://assets/fonts/SpecialElite-Regular.ttf")            # typewriter: intents, flavour
const WASTED := "res://assets/fonts/MostWasted.ttf"
const FONT_ROLES := {
	"title": [WASTED],      # location tape, screen titles, hero names, "X's Turn"
	# The roles below are read at small sizes, so they use Barlow Condensed
	# ExtraBold (an empty list = F_BOLD): the graffiti tag was hard to read there.
	"tag": [],              # Wave, NEXT, LINK, Lv, menu headings
	"block": [],            # commands, skill names, enemy names
	"caps": [],             # small labels and numbers (bars, chips, cost tags)
	"drip": [WASTED],       # damage numbers
	"banner": [WASTED],     # VICTORY / DEFEATED
}
static var _fonts := {}

## The font for a display role (see FONT_ROLES).
static func font(role: String) -> Font:
	if _fonts.has(role):
		return _fonts[role]
	var f: Font = F_BOLD
	for path in FONT_ROLES.get(role, []):
		if ResourceLoader.exists(path):
			f = load(path)
			break
	_fonts[role] = f
	return f

## Point the project theme's display variations at the role fonts, so a role
## swap in FONT_ROLES reaches the screen titles too. Called once at start-up.
static func apply_theme_fonts() -> void:
	var t := ThemeDB.get_project_theme()
	if t:
		t.set_font("font", "ScreenTitle", font("title"))
		t.set_font("title_font", "Window", font("title"))   # dialog titles on the mustard bar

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

## A torn-paper panel (the zine look shared by every screen).
static func panel(bg: Color = PANEL, stripe: Color = Color(0, 0, 0, 0), p_seed: int = 1) -> TornStyleBox:
	var sb := TornStyleBox.make(bg, stripe, p_seed)
	sb.rag = 3.0
	sb.cap_color = BRUISE if stripe.a == 0 else Color(0, 0, 0, 0)
	sb.cap_width = 4.0
	sb.shadow_offset = Vector2(6, 6)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 10
	sb.content_margin_bottom = 8
	return sb

## Mustard tape for titles (location chips, screen titles): ink text goes on it.
static func tape(p_seed: int = 3) -> TornStyleBox:
	var sb := TornStyleBox.make(GOLD, Color(0, 0, 0, 0), p_seed)
	sb.shadow_color = PURPLE
	sb.shadow_offset = Vector2(5, 4)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 0
	sb.content_margin_bottom = 0
	return sb

## A label in a display font (font("title"), font("block"), ..., F_MARKER, F_TYPE).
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

## A command button: a bone label on a purple stripe; hovered or focused it
## becomes an acid-green torn slab with ink text, kicked out to the left.
static func command_button(b: Button, size: int = 26) -> void:
	var normal := TornStyleBox.make(Color(0, 0, 0, 0), BRUISE)
	normal.stripe_width = 5.0
	normal.rag = 0.0
	normal.skew = 0.25
	normal.shadow_color = Color(0, 0, 0, 0)
	normal.content_margin_left = 26
	var hot := TornStyleBox.make(ACID, Color(0, 0, 0, 0), 12)
	hot.rag = 2.0
	hot.skew = 0.2
	hot.shadow_color = PURPLE
	hot.shadow_offset = Vector2(6, 5)
	hot.content_margin_left = 12
	var pressed: TornStyleBox = hot.duplicate()
	pressed.bg_color = GOLD
	var off: TornStyleBox = normal.duplicate()
	off.stripe_color = Color(BRUISE, 0.4)
	for pair in [["normal", normal], ["hover", hot], ["focus", hot], ["pressed", pressed], ["disabled", off]]:
		var sb: TornStyleBox = pair[1]
		sb.content_margin_top = 1
		sb.content_margin_bottom = 0
		b.add_theme_stylebox_override(pair[0], sb)
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_color_override("font_hover_color", INK)
	b.add_theme_color_override("font_focus_color", INK)
	b.add_theme_color_override("font_pressed_color", INK)
	b.add_theme_color_override("font_hover_pressed_color", INK)
	b.add_theme_color_override("font_disabled_color", Color(0.45, 0.41, 0.46))
	b.add_theme_font_override("font", font("block"))
	b.add_theme_font_size_override("font_size", size)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(270, 0)

## A small cost / keyword tag ("52 MP", "BREAK x2") on a coloured chip.
static func tag(text: String, bg: Color, fg: Color = TEXT) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.skew = Vector2(0.2, 0)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 0
	sb.content_margin_bottom = 0
	sb.shadow_color = Color(0, 0, 0, 0.6)
	sb.shadow_size = 1
	sb.shadow_offset = Vector2(2, 2)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(label_in(font("caps"), text, 15, fg))
	return p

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

## Give an older full-screen popup (a CanvasLayer holding a dim ColorRect and
## a Panel with a title Label, as LedgerBoard, JournalScreen, ... build them)
## the zine look: a darker purple dim, a torn panel with a purple drop shadow,
## the title on mustard tape in the graffiti font, and header text moved clear
## of the wider title. Call at the end of the popup's _ready().
static func dress_modal(layer: Node) -> void:
	var main: Panel = null
	for c in layer.get_children():
		if c is ColorRect:
			c.color = Color(0.04, 0.02, 0.06, 0.72)
		elif c is Panel and main == null:
			main = c
	if main == null:
		return
	var sb := panel(PANEL, Color(0, 0, 0, 0), 23)
	sb.cap_color = ACCENT
	sb.cap_width = 6.0
	sb.shadow_color = PURPLE
	sb.shadow_offset = Vector2(10, 10)
	main.add_theme_stylebox_override("panel", sb)
	# the title: the first Label near the top-left
	var title: Label = null
	for c in main.get_children():
		if c is Label and c.position.y < 30 and c.position.x < 60:
			title = c
			break
	if title:
		title.add_theme_stylebox_override("normal", tape(7))
		title.add_theme_font_override("font", font("title"))
		title.add_theme_font_size_override("font_size", 30)
		title.add_theme_color_override("font_color", INK)
		title.add_theme_constant_override("outline_size", 0)
		title.position = Vector2(maxf(14.0, title.position.x - 12.0), 10)
		title.rotation = -0.02
		title.size = title.get_minimum_size()
		var right := title.position.x + title.size.x + 18.0
		for c in main.get_children():   # header text beside the title moves clear of the tape
			if c != title and c is Control and c.position.y < 50 and c.position.x > title.position.x and c.position.x < right:
				c.position.x = right
				if c.size.x > 0:
					c.size.x = maxf(80.0, c.size.x - 40.0)
	# Close / Done buttons as slanted command buttons
	for b: Button in main.find_children("*", "Button", true, false):
		if b.text in ["Close", "Done", "Back", "Cancel"]:
			var sz: Vector2 = b.size
			command_button(b, 20)
			b.custom_minimum_size = Vector2(0, 0)
			b.alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.size = sz

## Window dialogs (UiKit.info / confirm, AcceptDialog): slanted command buttons.
## (The mustard title bar and graffiti title come from the project theme.)
static func dress_dialog(d: AcceptDialog) -> void:
	var buttons: Array = [d.get_ok_button()]
	if d is ConfirmationDialog:
		buttons.append(d.get_cancel_button())
	for b in buttons:
		command_button(b, 18)
		b.custom_minimum_size = Vector2(110, 34)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
