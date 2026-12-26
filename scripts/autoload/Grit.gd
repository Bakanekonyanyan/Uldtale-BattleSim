# res://scripts/autoload/Grit.gd
# The "Punk Edge" grime: a tiling grain and stain texture laid over every
# screen (only darkens; never catches the mouse), and a dingy purple-grey tint
# on every background picture (assets/Images/backgrounds/) so the art sits in
# the palette. Settings > "Grit overlay" turns both off.
# Texture: tools/art/make_grit.py.
# It also keeps the lettering consistent on every screen: big labels (titles a
# screen builds itself) get the graffiti title font, and buttons carrying long
# or two-line text drop to the bold body font so they stay readable.
extends CanvasLayer

const TEX := "res://assets/Images/ui/grit.png"
const BG_TINT := Color(0.62, 0.54, 0.66)
const TITLE_MIN_SIZE := 30        # a label this big (font size override) is a heading (smaller ones stay readable)
const BUTTON_LONG := 30           # a button with more characters than this reads as body text
var rect: TextureRect

func _ready() -> void:
	layer = 90
	HudStyle.apply_theme_fonts()
	rect = TextureRect.new()
	rect.texture = load(TEX) if ResourceLoader.exists(TEX) else null
	rect.stretch_mode = TextureRect.STRETCH_TILE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.modulate.a = 0.8
	add_child(rect)
	get_tree().node_added.connect(_on_node_added)
	refresh()

func refresh() -> void:
	visible = rect.texture != null and bool(Sound.setting("grit", true))

## Backgrounds (TextureRect or Sprite2D showing a picture from
## assets/Images/backgrounds/) get the dingy tint as they enter the tree.
func _on_node_added(n: Node) -> void:
	if n is Label or n is Button:
		var c := _letter.bind(n)
		if n.is_node_ready():
			c.call_deferred()   # moved in the tree: already set up
		elif not n.ready.is_connected(c):
			n.ready.connect(c, CONNECT_ONE_SHOT)
		return
	if n == rect or not (n is TextureRect or n is Sprite2D):
		return
	n.ready.connect(func():
		if is_instance_valid(n) and visible and n.texture and n.texture.resource_path.contains("/backgrounds/"):
			n.self_modulate = BG_TINT, CONNECT_ONE_SHOT)

## Headings in the title font; long button text in the readable body font.
func _letter(n: Control) -> void:
	if not is_instance_valid(n) or n.has_theme_font_override("font"):
		return
	if n is Label:
		if n.theme_type_variation == "" and n.has_theme_font_size_override("font_size") \
				and n.get_theme_font_size("font_size") >= TITLE_MIN_SIZE:
			n.add_theme_font_override("font", HudStyle.font("title"))
	elif n is Button and not (n is CheckBox or n is CheckButton):
		var b: Button = n
		if b.text.length() > BUTTON_LONG or "\n" in b.text:
			b.add_theme_font_override("font", HudStyle.F_BOLD)
