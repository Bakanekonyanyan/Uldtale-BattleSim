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

var card: PanelContainer
var body: VBoxContainer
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
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
	queue_free()

# ------------------------------------------------------------------ content

## A red section tag with a rule after it ("VITALS ———").
func section(name: String, color: Color = HudStyle.ACCENT) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var tag := HudStyle.tag(name.to_upper(), color, HudStyle.TEXT)
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(tag)
	var rule := ColorRect.new()
	rule.color = HudStyle.BRUISE
	rule.custom_minimum_size = Vector2(0, 2)
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(rule)
	if body.get_child_count() > 0:
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(0, 4)
		body.add_child(gap)
	body.add_child(row)

## "HP  [=======   ]  51/51"
func bar_row(label: String, cur: float, top: float, color: Color) -> void:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	var tag := HudStyle.label_in(HudStyle.font("caps"), label, 16, HudStyle.MUTED)
	tag.custom_minimum_size = Vector2(28, 0)
	r.add_child(tag)
	var b := HudStyle.bar(300, 10, color)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	HudStyle.set_bar(b, cur, maxf(1.0, top), color)
	r.add_child(b)
	r.add_child(HudStyle.label_in(HudStyle.font("caps"), "%d / %d" % [int(cur), int(top)], 16, HudStyle.TEXT))
	body.add_child(r)

## Coloured keyword chips that wrap: [[text, bg], ...] (optional fg third).
func chips(list: Array) -> void:
	if list.is_empty():
		return
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 6)
	for c in list:
		flow.add_child(HudStyle.tag(String(c[0]), c[1], c[2] if c.size() > 2 else HudStyle.TEXT))
	body.add_child(flow)

## A compact grid of [label, value] pairs.
func grid(pairs: Array, columns: int = 3) -> void:
	var g := GridContainer.new()
	g.columns = columns * 2
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 2)
	for p in pairs:
		var k := HudStyle.label_in(HudStyle.font("caps"), str(p[0]), 15, HudStyle.MUTED)
		g.add_child(k)
		var val := HudStyle.label_in(HudStyle.font("block"), str(p[1]), 17, HudStyle.TEXT)
		val.custom_minimum_size = Vector2(78, 0)
		g.add_child(val)
	body.add_child(g)

## A line of BBCode (descriptions, notes, equipment).
func text(bbcode: String, size: int = 16) -> void:
	var l := RichTextLabel.new()
	l.bbcode_enabled = true
	l.fit_content = true
	l.scroll_active = false
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("normal_font_size", size)
	l.add_theme_font_size_override("bold_font_size", size)
	l.add_theme_color_override("default_color", HudStyle.TEXT)
	l.custom_minimum_size = Vector2(W - 60, 0)
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	l.text = bbcode
	body.add_child(l)
