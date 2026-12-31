# res://ui/CardSheet.gd
# The content blocks of an info card, as a VBoxContainer you can put anywhere:
# red section tags with a rule, stat bars, wrapping keyword chips, a compact
# stat grid and BBCode text. InfoCard (popups) and the Bestiary / Combos
# detail panes build with it, so they all read the same.
#
#   var sheet := CardSheet.new()
#   sheet.heading("Goblin", "Studied")
#   sheet.section("Weak to")
#   sheet.chips([["BLUNT", HudStyle.MOSS]])
class_name CardSheet
extends VBoxContainer

var text_width := 480.0

func _init() -> void:
	add_theme_constant_override("separation", 6)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL

## Remove everything (to show another entry).
func clear() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()

## A big graffiti name on mustard tape and a typewriter line under it.
func heading(title: String, subtitle: String = "") -> void:
	var tape := PanelContainer.new()
	tape.add_theme_stylebox_override("panel", HudStyle.tape(17))
	tape.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tape.rotation = -0.02
	tape.add_child(HudStyle.label_in(HudStyle.font("title"), title, 32, HudStyle.INK))
	add_child(tape)
	if subtitle != "":
		var s := HudStyle.label_in(HudStyle.F_TYPE, subtitle, 15, HudStyle.MUTED)
		s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		s.custom_minimum_size = Vector2(text_width, 0)
		add_child(s)

## A labelled row: a small coloured step tag ("1  SET UP") followed by chips.
func step(label: String, color: Color, list: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var t := HudStyle.label_in(HudStyle.font("block"), label, 18, color)
	t.custom_minimum_size = Vector2(110, 0)
	row.add_child(t)
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 6)
	for c in list:
		flow.add_child(HudStyle.tag(String(c[0]), c[1], c[2] if c.size() > 2 else HudStyle.TEXT))
	row.add_child(flow)
	add_child(row)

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
	if get_child_count() > 0:
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(0, 4)
		add_child(gap)
	add_child(row)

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
	add_child(r)

## Coloured keyword chips that wrap: [[text, bg], ...] (optional fg third).
func chips(list: Array) -> void:
	if list.is_empty():
		return
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 6)
	for c in list:
		flow.add_child(HudStyle.tag(String(c[0]), c[1], c[2] if c.size() > 2 else HudStyle.TEXT))
	add_child(flow)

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
	add_child(g)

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
	l.custom_minimum_size = Vector2(text_width, 0)
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	l.text = bbcode
	add_child(l)
