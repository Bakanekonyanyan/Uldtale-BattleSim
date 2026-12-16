# res://scripts/autoload/Grit.gd
# The "Punk Edge" grime: a tiling grain and stain texture laid over every
# screen (only darkens; never catches the mouse), and a dingy purple-grey tint
# on every background picture (assets/Images/backgrounds/) so the art sits in
# the palette. Settings > "Grit overlay" turns both off.
# Texture: tools/art/make_grit.py.
extends CanvasLayer

const TEX := "res://assets/Images/ui/grit.png"
const BG_TINT := Color(0.62, 0.54, 0.66)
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
	if n == rect or not (n is TextureRect or n is Sprite2D):
		return
	n.ready.connect(func():
		if is_instance_valid(n) and visible and n.texture and n.texture.resource_path.contains("/backgrounds/"):
			n.self_modulate = BG_TINT, CONNECT_ONE_SHOT)
