# res://tools/build_default_theme.gd
# Generates res://ui/default_theme.tres - the project-wide default UI theme
# (set in project.godot under [gui] theme/custom). Edit the constants below and
# re-run:   godot --headless --script res://tools/build_default_theme.gd
#
# Look ("Punk Edge", the same art direction as the battle HUD): torn-paper
# panels with hard offset shadows (ui/TornStyleBox.gd), buttons that turn into
# acid-green slabs on hover, Most Wasted graffiti lettering for buttons, tabs
# and titles, condensed body type, in dingy colours (soot black, bruise purple,
# acid green, blood red, mustard). Colours match ui/HudStyle.gd.
extends SceneTree

const INK := Color("0c0a0d")
const BG := Color(0.085, 0.07, 0.095, 0.95)         # panels / lists
const BG_SOFT := Color(0.09, 0.075, 0.1, 0.86)      # detail text panels
const BUTTON := Color(0.1, 0.08, 0.11, 0.96)
const BUTTON_HOVER := Color("94b83a")               # acid green (the battle commands' hover)
const BLOOD := Color("b3262d")
const BUTTON_PRESSED := Color("dfa226")             # mustard (toggled / pressed)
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
const FONT_SIZE := 18
const TITLE_SIZE := 30

func _init():
	var t := Theme.new()
	t.default_font_size = FONT_SIZE
	var body = load("res://assets/fonts/BarlowCondensed-SemiBold.ttf")
	if body:
		t.default_font = body

	# Buttons, tabs and window titles use the bold body font: the graffiti tag
	# was hard to read at UI sizes, so it is kept for big titles only.
	var wasted = load("res://assets/fonts/BarlowCondensed-ExtraBold.ttf")

	# --- Buttons: a dark slab on a purple stripe; acid green on hover, mustard when
	# pressed or toggled, both with ink text (also OptionButton / MenuButton) ---
	for type in ["Button", "OptionButton", "MenuButton"]:
		var normal := _torn(BUTTON, 0.0, 12, 5)
		normal.stripe_color = BRUISE
		normal.stripe_width = 5.0
		normal.skew = SKEW
		normal.shadow_offset = Vector2(3, 3)
		var hover := _torn(BUTTON_HOVER, 2.0, 12, 5, 12)
		hover.skew = SKEW
		hover.shadow_color = PURPLE
		hover.shadow_offset = Vector2(5, 4)
		var pressed: TornStyleBox = hover.duplicate()
		pressed.bg_color = BUTTON_PRESSED
		var hover_pressed: TornStyleBox = hover.duplicate()
		hover_pressed.bg_color = BUTTON_PRESSED.lightened(0.15)
		var disabled: TornStyleBox = normal.duplicate()
		disabled.bg_color = Color(0.06, 0.05, 0.07, 0.75)
		disabled.stripe_color = EDGE
		disabled.shadow_color = Color(0, 0, 0, 0)
		var focus := _torn(Color(0, 0, 0, 0), 0.0, 12, 5)
		focus.skew = SKEW
		focus.border_color = BUTTON_HOVER
		focus.border_width = 2.0
		focus.shadow_color = Color(0, 0, 0, 0)
		t.set_stylebox("normal", type, normal)
		t.set_stylebox("hover", type, hover)
		t.set_stylebox("pressed", type, pressed)
		t.set_stylebox("hover_pressed", type, hover_pressed)
		t.set_stylebox("disabled", type, disabled)
		t.set_stylebox("focus", type, focus)
		if wasted:
			t.set_font("font", type, wasted)
		t.set_font_size("font_size", type, FONT_SIZE + 2)
		t.set_color("font_color", type, TEXT)
		t.set_color("font_hover_color", type, TEXT_DARK)
		t.set_color("font_pressed_color", type, TEXT_DARK)
		t.set_color("font_hover_pressed_color", type, TEXT_DARK)
		t.set_color("font_focus_color", type, TEXT)
		t.set_color("font_disabled_color", type, TEXT_MUTED.darkened(0.35))

	# --- Panels, lists, rich text: torn paper with a purple top band ---
	t.set_stylebox("panel", "Panel", _panel(BG, 12, 10, 1))
	t.set_stylebox("panel", "PanelContainer", _panel(BG, 12, 10, 2))
	t.set_stylebox("panel", "ItemList", _panel(BG, 8, 8, 3))
	t.set_stylebox("focus", "ItemList", _box(Color(0, 0, 0, 0), BUTTON_HOVER, 2, 8, 8))
	var sel := _torn(SELECT_BG, 0.0, 6, 2)
	sel.skew = SKEW
	sel.stripe_color = BUTTON_HOVER
	sel.stripe_width = 4.0
	sel.shadow_color = Color(0, 0, 0, 0)
	t.set_stylebox("selected", "ItemList", sel)
	var sel_focus: TornStyleBox = sel.duplicate()
	sel_focus.shadow_color = INK
	sel_focus.shadow_offset = Vector2(3, 3)
	t.set_stylebox("selected_focus", "ItemList", sel_focus)
	t.set_stylebox("hovered", "ItemList", _slant(Color(1, 1, 1, 0.06), Color(0, 0, 0, 0), 6, 2))
	t.set_stylebox("cursor", "ItemList", StyleBoxEmpty.new())
	t.set_stylebox("cursor_unfocused", "ItemList", StyleBoxEmpty.new())
	t.set_color("font_color", "ItemList", TEXT)
	t.set_color("font_selected_color", "ItemList", Color.WHITE)
	t.set_color("font_hovered_color", "ItemList", Color.WHITE)
	t.set_color("guide_color", "ItemList", Color(1, 1, 1, 0.05))
	t.set_constant("v_separation", "ItemList", 6)
	# Tree (the Compendium's topic list): same selection slab as ItemList
	t.set_stylebox("panel", "Tree", _panel(BG, 6, 6, 5))
	t.set_stylebox("focus", "Tree", StyleBoxEmpty.new())
	t.set_stylebox("selected", "Tree", sel)
	t.set_stylebox("selected_focus", "Tree", sel_focus)
	t.set_stylebox("cursor", "Tree", StyleBoxEmpty.new())
	t.set_stylebox("cursor_unfocused", "Tree", StyleBoxEmpty.new())
	t.set_stylebox("hovered", "Tree", _slant(Color(1, 1, 1, 0.06), Color(0, 0, 0, 0), 6, 2))
	t.set_color("font_color", "Tree", TEXT)
	t.set_color("font_selected_color", "Tree", Color.WHITE)
	t.set_color("guide_color", "Tree", Color(1, 1, 1, 0.05))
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
	var tab_sel := _torn(GOLD, 1.5, 14, 5, 21)
	tab_sel.skew = SKEW
	tab_sel.shadow_color = PURPLE
	tab_sel.shadow_offset = Vector2(4, 3)
	var tab_off := _torn(BUTTON, 0.0, 14, 5)
	tab_off.skew = SKEW
	tab_off.stripe_color = BRUISE
	tab_off.stripe_width = 4.0
	tab_off.shadow_color = Color(0, 0, 0, 0)
	var tab_hot: TornStyleBox = tab_off.duplicate()
	tab_hot.bg_color = BUTTON_HOVER
	for st in [["tab_selected", tab_sel], ["tab_unselected", tab_off], ["tab_hovered", tab_hot]]:
		t.set_stylebox(st[0], "TabBar", st[1])
		t.set_stylebox(st[0], "TabContainer", st[1])
	t.set_stylebox("panel", "TabContainer", _panel(BG, 12, 10, 4))
	for type in ["TabBar", "TabContainer"]:
		if wasted:
			t.set_font("font", type, wasted)
		t.set_font_size("font_size", type, FONT_SIZE + 2)
		t.set_color("font_selected_color", type, TEXT_DARK)
		t.set_color("font_unselected_color", type, TEXT)
		t.set_color("font_hovered_color", type, TEXT_DARK)
	t.set_stylebox("panel", "PopupMenu", _frame(BG, EDGE, 2, 8, 6))
	var pm_hot := _torn(BUTTON_HOVER, 0.0, 6, 2)
	pm_hot.skew = SKEW
	pm_hot.shadow_color = Color(0, 0, 0, 0)
	t.set_stylebox("hover", "PopupMenu", pm_hot)
	t.set_color("font_hover_color", "PopupMenu", TEXT_DARK)
	t.set_stylebox("panel", "AcceptDialog", _box(Color(0.07, 0.065, 0.085, 1), Color(0, 0, 0, 0), 0, 14, 12))
	# dialog frame: a blood-red title band (the thick top border) and a purple edge
	var frame := _box(Color(0.07, 0.065, 0.085, 1), BLOOD, 2, 4, 30)
	frame.border_width_top = 30
	frame.set_corner_radius_all(0)
	frame.shadow_color = Color(0, 0, 0, 0.6)
	frame.shadow_size = 10
	t.set_stylebox("embedded_border", "Window", frame)
	t.set_stylebox("embedded_unfocused_border", "Window", frame)
	t.set_color("title_color", "Window", GOLD)
	if wasted:
		t.set_font("title_font", "Window", wasted)
	t.set_font_size("title_font_size", "Window", FONT_SIZE + 3)
	t.set_color("title_outline_modulate", "Window", INK)
	t.set_constant("title_outline_size", "Window", 4)
	t.set_stylebox("scroll", "VScrollBar", _box(Color(0, 0, 0, 0.3), Color(0, 0, 0, 0), 0, 4, 4))
	t.set_stylebox("grabber", "VScrollBar", _box(PURPLE, Color(0, 0, 0, 0), 0, 4, 4))
	t.set_stylebox("grabber_highlight", "VScrollBar", _box(BLOOD, Color(0, 0, 0, 0), 0, 4, 4))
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
	if wasted:
		t.set_font("font", "HeaderInfo", wasted)
	t.set_font_size("font_size", "HeaderInfo", FONT_SIZE + 3)
	t.set_type_variation("HeaderBar", "Panel")
	var head := _torn(Color(0.04, 0.035, 0.045, 0.97), 5.0, 0, 0, 33)
	head.shadow_color = Color("5e1218")
	head.shadow_offset = Vector2(0, 6)
	t.set_stylebox("panel", "HeaderBar", head)

	var err = ResourceSaver.save(t, "res://ui/default_theme.tres")
	print("default theme saved: ", error_string(err))
	quit()

## A torn-paper slab (ui/TornStyleBox.gd) with a hard black shadow.
func _torn(bg: Color, rag: float, pad_x: int, pad_y: int, p_seed: int = 1) -> TornStyleBox:
	var b := TornStyleBox.make(bg, Color(0, 0, 0, 0), p_seed)
	b.rag = rag
	b.shadow_color = Color(0, 0, 0, 0.55)
	b.shadow_offset = Vector2(5, 5)
	b.content_margin_left = pad_x
	b.content_margin_right = pad_x
	b.content_margin_top = pad_y
	b.content_margin_bottom = pad_y
	return b

## A panel: torn edges, a bruise-purple band along the top, a hard shadow.
func _panel(bg: Color, pad_x: int, pad_y: int, p_seed: int) -> TornStyleBox:
	var b := _torn(bg, 3.0, pad_x, pad_y + 2, p_seed)
	b.cap_color = BRUISE
	b.cap_width = 4.0
	b.shadow_offset = Vector2(6, 6)
	return b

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
