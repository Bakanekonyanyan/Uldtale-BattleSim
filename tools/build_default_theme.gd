# res://tools/build_default_theme.gd
# Generates res://ui/default_theme.tres - the project-wide default UI theme
# (set in project.godot under [gui] theme/custom). Edit the constants below and
# re-run:   godot --headless --script res://tools/build_default_theme.gd
#
# Look: Persona-like slanted, high-contrast buttons and tabs (red on hover /
# selected) on Etrian Odyssey-like dark panels with a gold trim. The colours
# match the battle HUD (ui/HudStyle.gd). Art can replace this file later.
extends SceneTree

const INK := Color(0.045, 0.04, 0.06)
const BG := Color(0.07, 0.065, 0.09, 0.94)          # panels / lists
const BG_SOFT := Color(0.08, 0.075, 0.1, 0.86)      # detail text panels
const BUTTON := Color(0.1, 0.09, 0.13, 0.96)
const BUTTON_HOVER := Color("e0383e")               # Persona red
const BUTTON_PRESSED := Color("7a1a1f")
const GOLD := Color("e5c34a")                       # Etrian gold trim
const GOLD_DIM := Color("8a7430")
const ACCENT := GOLD
const TEXT := Color("f1e9dc")
const TEXT_MUTED := Color("a99f90")
const TEXT_DARK := Color("0b0a0d")
const SELECT_BG := Color("e0383e")
const SKEW := 0.18                                  # slant of buttons and tabs
const FONT_SIZE := 16
const TITLE_SIZE := 30

func _init():
	var t := Theme.new()
	t.default_font_size = FONT_SIZE

	# --- Buttons: slanted plates, red on hover (also OptionButton / MenuButton) ---
	for type in ["Button", "OptionButton", "MenuButton"]:
		t.set_stylebox("normal", type, _slant(BUTTON, GOLD_DIM, 12, 6))
		t.set_stylebox("hover", type, _slant(BUTTON_HOVER, BUTTON_HOVER.lightened(0.2), 12, 6))
		t.set_stylebox("pressed", type, _slant(BUTTON_PRESSED, BUTTON_HOVER, 12, 6))
		t.set_stylebox("hover_pressed", type, _slant(BUTTON_HOVER.lightened(0.1), GOLD, 12, 6))
		t.set_stylebox("disabled", type, _slant(Color(0.06, 0.06, 0.08, 0.75), Color(0.2, 0.19, 0.22), 12, 6))
		t.set_stylebox("focus", type, _slant(Color(0, 0, 0, 0), GOLD, 12, 6))
		t.set_color("font_color", type, TEXT)
		t.set_color("font_hover_color", type, Color.WHITE)
		t.set_color("font_pressed_color", type, Color.WHITE)
		t.set_color("font_hover_pressed_color", type, Color.WHITE)
		t.set_color("font_focus_color", type, TEXT)
		t.set_color("font_disabled_color", type, TEXT_MUTED.darkened(0.35))

	# --- Panels, lists, rich text: dark with a gold trim and a soft shadow ---
	t.set_stylebox("panel", "Panel", _frame(BG, GOLD_DIM, 2, 12, 10))
	t.set_stylebox("panel", "PanelContainer", _frame(BG, GOLD_DIM, 2, 12, 10))
	t.set_stylebox("panel", "ItemList", _frame(BG, GOLD_DIM, 2, 8, 8))
	t.set_stylebox("focus", "ItemList", _box(Color(0, 0, 0, 0), GOLD, 2, 8, 8))
	t.set_stylebox("selected", "ItemList", _slant(SELECT_BG, SELECT_BG, 6, 2))
	t.set_stylebox("selected_focus", "ItemList", _slant(SELECT_BG, GOLD, 6, 2))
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
		t.set_stylebox("normal", type, _box(INK, GOLD_DIM, 2, 8, 4))
		t.set_stylebox("focus", type, _box(INK, BUTTON_HOVER, 2, 8, 4))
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
	t.set_stylebox("tab_selected", "TabBar", _slant(BUTTON_HOVER, BUTTON_HOVER, 14, 6))
	t.set_stylebox("tab_unselected", "TabBar", _slant(BUTTON, GOLD_DIM, 14, 6))
	t.set_stylebox("tab_hovered", "TabBar", _slant(BUTTON_PRESSED, BUTTON_HOVER, 14, 6))
	t.set_color("font_selected_color", "TabBar", Color.WHITE)
	t.set_color("font_unselected_color", "TabBar", TEXT)
	t.set_color("font_hovered_color", "TabBar", Color.WHITE)
	t.set_stylebox("panel", "PopupMenu", _frame(BG, GOLD_DIM, 2, 8, 6))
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
	t.set_stylebox("grabber", "VScrollBar", _box(GOLD_DIM, Color(0, 0, 0, 0), 0, 4, 4))
	t.set_stylebox("grabber_highlight", "VScrollBar", _box(BUTTON_HOVER, Color(0, 0, 0, 0), 0, 4, 4))
	t.set_stylebox("grabber_pressed", "VScrollBar", _box(GOLD, Color(0, 0, 0, 0), 0, 4, 4))

	# --- Type variations used by ScreenChrome ---
	var marker = load("res://assets/fonts/PermanentMarker.woff2")
	t.set_type_variation("ScreenTitle", "Label")
	if marker:
		t.set_font("font", "ScreenTitle", marker)
	t.set_font_size("font_size", "ScreenTitle", TITLE_SIZE)
	t.set_color("font_color", "ScreenTitle", Color.WHITE)
	t.set_color("font_outline_color", "ScreenTitle", BUTTON_HOVER)
	t.set_constant("outline_size", "ScreenTitle", 6)
	t.set_type_variation("HeaderInfo", "Label")
	t.set_color("font_color", "HeaderInfo", GOLD)
	t.set_type_variation("HeaderBar", "Panel")
	var head := _box(Color(0.045, 0.04, 0.06, 0.96), BUTTON_HOVER, 0, 0, 0, 4)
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

## A panel frame: gold trim, slight rounding and a soft drop shadow.
func _frame(bg: Color, border: Color, border_w: int, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var b := _box(bg, border, border_w, pad_x, pad_y)
	b.set_corner_radius_all(4)
	b.shadow_color = Color(0, 0, 0, 0.45)
	b.shadow_size = 6
	b.shadow_offset = Vector2(2, 3)
	return b

## A slanted plate (buttons, tabs, selections): thin border, bottom edge a touch heavier.
func _slant(bg: Color, border: Color, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var b := _box(bg, border, 1, pad_x + 4, pad_y)
	b.border_width_bottom = 3
	b.set_corner_radius_all(0)
	b.skew = Vector2(SKEW, 0)
	b.anti_aliasing = true
	return b
