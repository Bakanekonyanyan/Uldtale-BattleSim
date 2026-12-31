# res://ui/InfoCard.gd
# A zine-style info card (enemy, skill and hero details in battle): a torn
# panel with a mustard tape title, red section tags, stat bars, chips and a
# compact stat grid. Closes on the X, the button, Esc or a click outside.
#
#   var card := InfoCard.open(self, "Fairy Mage 1", "Level 2 Mage")
#   card.section("Vitals")
#   card.bar_row("HP", 51, 51, HudStyle.HP)
#   card.chips([["Weak: Blunt", HudStyle.MOSS]])
#   card.grid([["Vit", "4"], ["Str", "2"]])
#   card.text("[i]flavour[/i]")
class_name InfoCard
extends CanvasLayer

const W := 540.0
const MAX_BODY_H := 430.0

signal closed

var card: PanelContainer
var body: CardSheet
var scroll: ScrollContainer

static func open(parent: Node, title: String, subtitle: String = "", accent: Color = HudStyle.ACCENT) -> InfoCard:
	var c := InfoCard.new()
	c.layer = 60
	parent.add_child(c)
	c._build(title, subtitle, accent)
	return c

func _build(title: String, subtitle: String, accent: Color) -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.01, 0.03, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:
			close())
	add_child(dim)

	card = PanelContainer.new()
	var sb := HudStyle.panel(HudStyle.PANEL, Color(0, 0, 0, 0), 41)
	sb.cap_color = accent
	sb.cap_width = 6.0
	sb.shadow_color = HudStyle.PURPLE
	sb.shadow_offset = Vector2(9, 9)
	sb.content_margin_left = 22
	sb.content_margin_right = 20
	sb.content_margin_top = 20
	sb.content_margin_bottom = 14
	card.add_theme_stylebox_override("panel", sb)
	card.custom_minimum_size = Vector2(W, 0)
	card.rotation = -0.012
	add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	card.add_child(v)

	# header: the taped title, a typewriter subtitle, and a close tag
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	var tape := PanelContainer.new()
	tape.add_theme_stylebox_override("panel", HudStyle.tape(13))
	tape.rotation = -0.03
	var t := HudStyle.label_in(HudStyle.font("title"), title, 30, HudStyle.INK)
	tape.add_child(t)
	head.add_child(tape)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	var x := Button.new()
	x.text = "X"
	x.flat = true
	x.focus_mode = Control.FOCUS_NONE
	HudStyle.use_font(x, HudStyle.font("block"), 22)
	x.add_theme_color_override("font_color", HudStyle.MUTED)
	x.add_theme_color_override("font_hover_color", HudStyle.ACCENT)
	x.pressed.connect(close)
	head.add_child(x)
	v.add_child(head)
	if subtitle != "":
		var s := HudStyle.label_in(HudStyle.F_TYPE, subtitle, 15, HudStyle.MUTED)
		s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		s.custom_minimum_size = Vector2(W - 50, 0)
		v.add_child(s)

	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(W - 44, 0)
	v.add_child(scroll)
	body = CardSheet.new()
	body.text_width = W - 60
	scroll.add_child(body)

	var ok := Button.new()
	ok.text = "Got it"
	HudStyle.command_button(ok, 20)
	ok.custom_minimum_size = Vector2(140, 0)
	ok.alignment = HORIZONTAL_ALIGNMENT_CENTER
	ok.size_flags_horizontal = Control.SIZE_SHRINK_END
	ok.pressed.connect(close)
	v.add_child(ok)
	_fit.call_deferred()

## Size the scroll area to the content (up to MAX_BODY_H) and centre the card.
func _fit() -> void:
	for i in range(2):   # wrapped text settles its height a frame or two after it's added
		await get_tree().process_frame
	if not is_instance_valid(card):
		return
	scroll.custom_minimum_size.y = minf(body.get_combined_minimum_size().y, MAX_BODY_H)
	card.reset_size()
	var vp := card.get_viewport_rect().size
	card.position = (vp - card.size) * 0.5
	card.pivot_offset = card.size * 0.5

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()

func close() -> void:
	closed.emit()
	queue_free()

## Re-size after the body's contents change.
func refit() -> void:
	_fit()

# ------------------------------------------------------------------ content
# (the blocks live in CardSheet; these pass through so callers keep card.section(...))

func section(name: String, color: Color = HudStyle.ACCENT) -> void:
	body.section(name, color)

func bar_row(label: String, cur: float, top: float, color: Color) -> void:
	body.bar_row(label, cur, top, color)

func chips(list: Array) -> void:
	body.chips(list)

func grid(pairs: Array, columns: int = 3) -> void:
	body.grid(pairs, columns)

func text(bbcode: String, size: int = 16) -> void:
	body.text(bbcode, size)
