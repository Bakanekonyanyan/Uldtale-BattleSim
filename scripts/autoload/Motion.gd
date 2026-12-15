# res://scripts/autoload/Motion.gd
# Small motion everywhere, so screens don't feel static:
#   - every new screen fades in from black (SceneManager calls fade_in())
#   - buttons lift a little on hover and dip on press (all of them, automatically;
#     set meta "still" on a button to opt out)
# Nothing here delays game logic: the fade starts after the screen is loaded.
extends Node

const FADE_TIME := 0.28
const HOVER_SCALE := 1.035
const PRESS_SCALE := 0.97

var _veil: ColorRect
var _layer: CanvasLayer
var enabled := true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_layer = CanvasLayer.new()
	_layer.layer = 100
	add_child(_layer)
	_veil = ColorRect.new()
	_veil.color = Color(0.03, 0.03, 0.05, 0.0)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_veil)
	get_tree().node_added.connect(_on_node_added)
	enabled = DisplayServer.get_name() != "headless"

## Cover the screen and fade it in (call right after a new screen is added).
func fade_in(time: float = FADE_TIME) -> void:
	if not enabled:
		return
	_veil.color.a = 1.0
	var tw := create_tween()
	tw.tween_property(_veil, "color:a", 0.0, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func _on_node_added(node: Node) -> void:
	if node is AcceptDialog:
		_style_dialog(node)
		return
	if not enabled or not (node is Button) or node.has_meta("still"):
		return
	if node is CheckBox or node is CheckButton or node is OptionButton or node is MenuButton or node is ColorPickerButton:
		return
	var b: Button = node
	b.mouse_entered.connect(func(): _scale(b, HOVER_SCALE, 0.08))
	b.mouse_exited.connect(func(): _scale(b, 1.0, 0.12))
	b.button_down.connect(func(): _scale(b, PRESS_SCALE, 0.05))
	b.button_up.connect(func(): _scale(b, HOVER_SCALE if b.is_hovered() else 1.0, 0.08))

## Dialogs: gold-edged frame with a red title band (embedded windows don't
## always pick these up from the project theme, so set them on each dialog).
func _style_dialog(d: AcceptDialog) -> void:
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(0.07, 0.065, 0.085, 1)
	frame.border_color = HudStyle.ACCENT
	frame.set_border_width_all(2)
	frame.border_width_top = 30
	frame.expand_margin_left = 2
	frame.expand_margin_right = 2
	frame.expand_margin_bottom = 2
	frame.expand_margin_top = 30
	frame.shadow_color = Color(0, 0, 0, 0.6)
	frame.shadow_size = 12
	d.add_theme_stylebox_override("embedded_border", frame)
	d.add_theme_stylebox_override("embedded_unfocused_border", frame)
	d.add_theme_color_override("title_color", Color.WHITE)
	d.add_theme_color_override("title_outline_modulate", Color(0, 0, 0, 0.6))

func _scale(b: Button, to: float, time: float) -> void:
	if not is_instance_valid(b) or b.disabled:
		return
	b.pivot_offset = b.size * 0.5
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector2(to, to), time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
