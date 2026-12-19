# res://ui/NewsTicker.gd
# A strip of scrolling headlines (town): the latest world news, looping.
#   var t = NewsTicker.new(); t.position = ...; t.size = ...; add_child(t); t.set_items([...])
class_name NewsTicker
extends Control

const SPEED := 70.0          # pixels per second
const GAP := "      ◆      "

var _label: Label
var _x := 0.0

func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.05, 0.07, 0.92)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var tag := Label.new()
	tag.text = " NEWS "
	tag.add_theme_font_size_override("font_size", 14)
	tag.add_theme_color_override("font_color", Color(0.08, 0.06, 0.05))
	var tag_bg := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#dfa226")
	sb.skew = Vector2(0.25, 0)
	sb.content_margin_left = 10
	sb.content_margin_right = 14
	tag_bg.add_theme_stylebox_override("panel", sb)
	tag_bg.add_child(tag)
	tag_bg.z_index = 1
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 14)
	_label.add_theme_color_override("font_color", Color("#e6dccb"))
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	add_child(tag_bg)

func set_items(items: Array) -> void:
	var parts: Array = []
	for it in items:
		var s := String(it).strip_edges()
		if s != "":
			parts.append(s)
	_label.text = GAP.join(parts) + GAP if not parts.is_empty() else "All quiet in Nexus."
	_x = size.x
	set_process(not parts.is_empty())
	_label.position = Vector2(_x, (size.y - _label.get_minimum_size().y) * 0.5)

func _process(delta: float) -> void:
	_x -= SPEED * delta
	var w: float = _label.get_minimum_size().x
	if _x < -w:
		_x = size.x
	_label.position.x = _x
