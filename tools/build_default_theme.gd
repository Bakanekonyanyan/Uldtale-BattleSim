# res://tools/build_default_theme.gd
# Generates res://ui/default_theme.tres - the project-wide default UI theme
# (set in project.godot under [gui] theme/custom). Edit the constants below and
# re-run:   godot --headless --script res://tools/build_default_theme.gd
#
# Look ("Punk Edge"): slanted slabs with hard offset shadows, in dingy colours
# (soot black, bruise purple, acid green, blood red, mustard), condensed body
# type and a dripping-paint font for screen titles. The colours match the
# battle HUD (ui/HudStyle.gd). Art can replace this file later.
extends SceneTree

const INK := Color("0c0a0d")
const BG := Color(0.085, 0.07, 0.095, 0.95)         # panels / lists
const BG_SOFT := Color(0.09, 0.075, 0.1, 0.86)      # detail text panels
const BUTTON := Color(0.1, 0.08, 0.11, 0.96)
const BUTTON_HOVER := Color("b3262d")               # blood red
const BUTTON_PRESSED := Color("94b83a")             # acid green (toggled / selected)
const GOLD := Color("dfa226")                       # mustard
const GOLD_DIM := Color("7a5a1c")
const PURPLE := Color("6b3a7d")
const BRUISE := Color("3a2148")
const EDGE := Color("2c2430")                       # dark panel edge
const ACCENT := GOLD
const TEXT := Color("e8dfc9")
const TEXT_MUTED := Color("a89cb0")
const TEXT_DARK := Color("0c0a0d")
const SELECT_BG := Color("6b3a7d")
const SKEW := 0.18                                  # slant of buttons and tabs
const FONT_SIZE := 17
const TITLE_SIZE := 30

func _init():
	var t := Theme.new()
	t.default_font_size = FONT_SIZE
	var body = load("res://assets/fonts/BarlowCondensed-SemiBold.ttf")
	var bold = load("res://assets/fonts/BarlowCondensed-ExtraBold.ttf")
	if body:
		t.default_font = body

	# --- Buttons: slanted plates, red on hover (also OptionButton / MenuButton) ---
	for type in ["Button", "OptionButton", "MenuButton"]:
		var normal := _slant(BUTTON, BRUISE, 12, 6)
		normal.border_width_bottom = 4
		t.set_stylebox("normal", type, normal)
		t.set_stylebox("hover", type, _hard(_slant(BUTTON_HOVER, GOLD, 12, 6), INK))
		t.set_stylebox("pressed", type, _hard(_slant(BUTTON_PRESSED, GOLD, 12, 6), PURPLE))
		t.set_stylebox("hover_pressed", type, _hard(_slant(BUTTON_PRESSED.lightened(0.15), GOLD, 12, 6), PURPLE))
		t.set_stylebox("disabled", type, _slant(Color(0.06, 0.05, 0.07, 0.75), EDGE, 12, 6))
		t.set_stylebox("focus", type, _slant(Color(0, 0, 0, 0), GOLD, 12, 6))
		if bold:
			t.set_font("font", type, bold)
		t.set_color("font_color", type, TEXT)
		t.set_color("font_hover_color", type, Color.WHITE)
		t.set_color("font_pressed_color", type, TEXT_DARK)
		t.set_color("font_hover_pressed_color", type, TEXT_DARK)
		t.set_color("font_focus_color", type, TEXT)
		t.set_color("font_disabled_color", type, TEXT_MUTED.darkened(0.35))

	# --- Panels, lists, rich text: dark with a gold trim and a soft shadow ---
	t.set_stylebox("panel", "Panel", _frame(BG, BRUISE, 2, 12, 10))
	t.set_stylebox("panel", "PanelContainer", _frame(BG, BRUISE, 2, 12, 10))
	t.set_stylebox("panel", "ItemList", _frame(BG, BRUISE, 2, 8, 8))
	t.set_stylebox("focus", "ItemList", _box(Color(0, 0, 0, 0), GOLD, 2, 8, 8))
	t.set_stylebox("selected", "ItemList", _slant(SELECT_BG, SELECT_BG, 6, 2))
	t.set_stylebox("selected_focus", "ItemList", _slant(SELECT_BG, BUTTON_PRESSED, 6, 2))
	t.set_stylebox("hovered", "ItemList", _slant(Color(1, 1, 1, 0.06), Color(0, 0, 0, 0), 6, 2))
	t.set_stylebox("cursor", "ItemList", StyleBoxEmpty.new())
	t.set_stylebox("cursor_unfocused", "ItemList", StyleBoxEmpty.new())
	t.set_color("font_color", "ItemList", TEXT)
	t.set_color("font_selected_color", "ItemList", Color.WHITE)
	t.set_color("font_hovered_color", "ItemList", Color.WHITE)
	t.set_color("guide_color", "ItemList", Color(1, 1, 1, 0.05))
	t.set_constant("v_separation", "ItemList", 6)
	t.set_stylebox("normal", "RichTextLabel", _box(BG_SOFT, Color(0, 0, 0, 0), 0, 12, 10))
	t.set_color("default_color", "RichTextLabel", TEXT)
	t.set_color("font_color", "Label", TEXT)

	# --- Inputs ---
	for type in ["LineEdit", "SpinBox"]:
		t.set_stylebox("normal", type, _box(INK, BRUISE, 2, 8, 4))
		t.set_stylebox("focus", type, _box(INK, BUTTON_PRESSED, 2, 8, 4))
		t.set_color("font_color", type, TEXT)
	t.set_color("font_color", "CheckBox", TEXT)
	t.set_color("font_hover_color", "CheckBox", Color.WHITE)
	t.set_color("font_pressed_color", "CheckBox", TEXT)

	# --- Bars ---
	var pb_bg := _box(Color(0, 0, 0, 0.55), Color(1, 1, 1, 0.12), 1, 0, 0)
	pb_bg.skew = Vector2(SKEW, 0)
	var pb_fill := _box(GOLD, Color(0, 0, 0, 0), 0, 0, 0)
	pb_fill.skew = Vector2(SKEW, 0)
	t.set_stylebox("background", "ProgressBar", pb_bg)
	t.set_stylebox("fill", "ProgressBar", pb_fill)

	# --- Tabs, popups, dialogs, scrollbars ---
	t.set_stylebox("tab_selected", "TabBar", _hard(_slant(GOLD, GOLD, 14, 6), PURPLE))
	t.set_stylebox("tab_unselected", "TabBar", _slant(BUTTON, BRUISE, 14, 6))
	t.set_stylebox("tab_hovered", "TabBar", _slant(BUTTON_HOVER, BUTTON_HOVER, 14, 6))
	if bold:
		t.set_font("font", "TabBar", bold)
	t.set_color("font_selected_color", "TabBar", TEXT_DARK)
	t.set_color("font_unselected_color", "TabBar", TEXT)
	t.set_color("font_hovered_color", "TabBar", Color.WHITE)
	t.set_stylebox("panel", "PopupMenu", _frame(BG, EDGE, 2, 8, 6))
	t.set_stylebox("hover", "PopupMenu", _slant(SELECT_BG, SELECT_BG, 6, 2))
	t.set_color("font_hover_color", "PopupMenu", Color.WHITE)
	t.set_stylebox("panel", "AcceptDialog", _box(Color(0.07, 0.065, 0.085, 1), Color(0, 0, 0, 0), 0, 14, 12))
	# dialog frame: gold edge with a red title band (the thick top border)
	var frame := _box(Color(0.07, 0.065, 0.085, 1), GOLD, 2, 4, 30)
	frame.border_width_top = 30
	frame.border_color = GOLD
	frame.shadow_color = Color(0, 0, 0, 0.6)
	frame.shadow_size = 10
	t.set_stylebox("embedded_border", "Window", frame)
	t.set_stylebox("embedded_unfocused_border", "Window", frame)
	t.set_color("title_color", "Window", TEXT_DARK)
	t.set_stylebox("scroll", "VScrollBar", _box(Color(0, 0, 0, 0.3), Color(0, 0, 0, 0), 0, 4, 4))
	t.set_stylebox("grabber", "VScrollBar", _box(PURPLE, Color(0, 0, 0, 0), 0, 4, 4))
	t.set_stylebox("grabber_highlight", "VScrollBar", _box(BUTTON_HOVER, Color(0, 0, 0, 0), 0, 4, 4))
	t.set_stylebox("grabber_pressed", "VScrollBar", _box(GOLD, Color(0, 0, 0, 0), 0, 4, 4))

	# --- Type variations used by ScreenChrome ---
	var drip = load(HudStyle.WASTED)   # the "title" role; the Grit autoload re-applies it at start-up
	t.set_type_variation("ScreenTitle", "Label")
	if drip:
		t.set_font("font", "ScreenTitle", drip)
	t.set_font_size("font_size", "ScreenTitle", TITLE_SIZE + 4)
	t.set_color("font_color", "ScreenTitle", GOLD)
	t.set_color("font_outline_color", "ScreenTitle", INK)
	t.set_constant("outline_size", "ScreenTitle", 8)
	t.set_color("font_shadow_color", "ScreenTitle", PURPLE)
	t.set_constant("shadow_offset_x", "ScreenTitle", 4)
	t.set_constant("shadow_offset_y", "ScreenTitle", 4)
	t.set_type_variation("HeaderInfo", "Label")
	t.set_color("font_color", "HeaderInfo", GOLD)
	t.set_type_variation("HeaderBar", "Panel")
	var head := _box(Color(0.05, 0.04, 0.055, 0.96), BUTTON_HOVER, 0, 0, 0, 5)
	head.shadow_color = Color(0, 0, 0, 0.5)
	head.shadow_size = 6
	t.set_stylebox("panel", "HeaderBar", head)

	var err = ResourceSaver.save(t, "res://ui/default_theme.tres")
	print("default theme saved: ", error_string(err))
	quit()

## Flat box: square-ish corners, solid border (bottom_border overrides for header bars).
func _box(bg: Color, border: Color, border_w: int, pad_x: int, pad_y: int, bottom_border := -1) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.border_color = border
	b.set_border_width_all(border_w)
	if bottom_border >= 0:
		b.border_width_bottom = bottom_border
	b.set_corner_radius_all(2)
	b.content_margin_left = pad_x
	b.content_margin_right = pad_x
	b.content_margin_top = pad_y
	b.content_margin_bottom = pad_y
	return b

## A panel frame: dark edge, a purple top stripe and a hard offset shadow.
func _frame(bg: Color, border: Color, border_w: int, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var b := _box(bg, border, border_w, pad_x, pad_y)
	b.set_corner_radius_all(0)
	b.border_width_top = 4
	b.border_color = border
	return _hard(b, Color(0, 0, 0, 0.55), Vector2(5, 5))

## A hard offset shadow (sticker / slab look).
func _hard(b: StyleBoxFlat, col: Color, offset := Vector2(4, 4)) -> StyleBoxFlat:
	b.shadow_color = col
	b.shadow_size = 1
	b.shadow_offset = offset
	return b

## A slanted plate (buttons, tabs, selections): thin border, bottom edge a touch heavier.
func _slant(bg: Color, border: Color, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var b := _box(bg, border, 1, pad_x, pad_y)
	b.border_width_bottom = 3
	b.set_corner_radius_all(0)
	b.skew = Vector2(SKEW, 0)
	b.anti_aliasing = true
	return b
