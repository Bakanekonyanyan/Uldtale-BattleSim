# res://ui/ZineList.gd
# A scrolling list of slanted command-button rows (the battle menu's look)
# for the guide popups: the picked row sits on mustard tape, hover is acid,
# and each row can carry a small coloured tag on its right ("12 DEFEATED",
# "PRIMED") and a coloured stripe on its left.
#
#   var l := ZineList.new()
#   l.add_row("Goblin", "12 defeated", HudStyle.BRUISE)
#   l.selected.connect(_show)
#   l.select(0)
class_name ZineList
extends ScrollContainer

signal selected(index: int)

var rows: VBoxContainer
var group := ButtonGroup.new()

func _init() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rows = VBoxContainer.new()
	rows.add_theme_constant_override("separation", 4)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(rows)

func clear() -> void:
	for c in rows.get_children():
		rows.remove_child(c)
		c.queue_free()

func count() -> int:
	return rows.get_child_count()

## Add a row; `stripe` (if set) recolours the left stripe (e.g. gold = primed).
func add_row(text: String, side_tag: String = "", tag_color: Color = HudStyle.BRUISE, stripe: Color = Color(0, 0, 0, 0), tag_text: Color = HudStyle.TEXT) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.button_group = group
	b.focus_mode = Control.FOCUS_NONE
	b.set_meta("still", true)   # no hover bounce (Motion): rows sit in a scroll list
	HudStyle.command_button(b, 18)
	b.custom_minimum_size = Vector2(0, 34)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if stripe.a > 0:
		var n: TornStyleBox = b.get_theme_stylebox("normal").duplicate()
		n.stripe_color = stripe
		b.add_theme_stylebox_override("normal", n)
	if side_tag != "":
		var t := HudStyle.tag(side_tag.to_upper(), tag_color, tag_text)
		b.add_child(t)
		var place := func():   # a small chip at the row's right end, centred
			t.size = t.get_combined_minimum_size()
			t.position = Vector2(b.size.x - t.size.x - 14.0, (b.size.y - t.size.y) * 0.5)
		b.resized.connect(place)
		t.minimum_size_changed.connect(place)
	var idx := rows.get_child_count()
	b.pressed.connect(func(): selected.emit(idx))
	rows.add_child(b)
	return b

## Pick row `i` (as if clicked) and scroll to it.
func select(i: int) -> void:
	if i < 0 or i >= rows.get_child_count():
		return
	var b: Button = rows.get_child(i)
	b.button_pressed = true
	ensure_control_visible.call_deferred(b)
	selected.emit(i)
