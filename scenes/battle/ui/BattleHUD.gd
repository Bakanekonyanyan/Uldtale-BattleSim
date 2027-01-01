# res://scenes/battle/ui/BattleHUD.gd
# The battle HUD in the Punk Edge look (see ui/HudStyle.gd, ui/TornStyleBox.gd
# and docs/mockups/ui_style/d_punk_edge.png):
#   top      location tape, floor box, wave tag, NEXT turn chips, message box
#            and challenge
#   field    a torn plate above every enemy: name, HP bar, Break pips, intent, (i)
#   right    a black slab with "X's Turn" over the active hero's commands; the
#            combat log (collapsed by default, the Log button opens it)
#   bottom   tilted party cards: HP / MP / SP bars, status, Break, Auto; Link gauge
# It only draws; BattleUIDisplay / BattleUIController still own the battle UI
# logic (their old panels are hidden). refresh() redraws everything; enemy
# plates follow their sprites every frame.
class_name BattleHUD
extends Control

const CARD_W := 284.0
const CARD_H := 124.0
const CARDS_Y := 574.0
const RIGHT_X := 900.0
const SUMMON_BOX_H := 120.0   # room for the header and five summons
const PLATE_W := 190.0
const PLATE_TILT := [-0.03, 0.022, -0.016, 0.028, -0.024]
const CARD_TILT := [-0.018, 0.012, -0.01, 0.014]
const PLATE_BG := Color(0.06, 0.05, 0.07, 0.94)
const CARD_BG := Color(0.07, 0.06, 0.08, 0.96)

var ui                                    # BattleUIDisplay
var location_label: Label
var location_chip: PanelContainer
var floor_chip: PanelContainer
var floor_label: Label
var wave_label: Label
var next_label: Label
var turn_row: HBoxContainer
var message_box: PanelContainer
var message_label: Label
var challenge_chip: PanelContainer
var challenge_label: Label
var link_bar: ProgressBar
var link_label: Label
var link_pct: Label
var summons_label: Label                  # the party's summons (Summons.gd), one line
var cards_box: Control
var cards: Dictionary = {}                # hero -> {root, header, name, cls, hp, mp, sp, hp_txt, mp_txt, sp_txt, status, auto}
var plates: Dictionary = {}               # enemy -> {root, name, hp, hp_txt, brk, intent, tags}
var turn_header: Label
var turn_slab: PanelContainer
var skill_desc: Label
var log_toggle: Button

func setup(p_ui) -> void:
	ui = p_ui
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_top()
	_build_party()
	_build_commands_header()
	_build_log_toggle()

# ------------------------------------------------------------------ top

func _build_top() -> void:
	var chip := PanelContainer.new()
	location_chip = chip
	var tape_sb := TornStyleBox.make(HudStyle.GOLD, Color(0, 0, 0, 0), 3)
	tape_sb.shadow_color = HudStyle.PURPLE
	tape_sb.shadow_offset = Vector2(5, 4)
	tape_sb.content_margin_left = 16
	tape_sb.content_margin_right = 16
	tape_sb.content_margin_top = 2
	tape_sb.content_margin_bottom = 2
	chip.add_theme_stylebox_override("panel", tape_sb)
	chip.position = Vector2(16, 12)
	chip.rotation = -0.025
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	location_label = HudStyle.label_in(HudStyle.font("title"), "", 30, HudStyle.INK)
	chip.add_child(location_label)
	add_child(chip)
	floor_chip = PanelContainer.new()
	var fsb := TornStyleBox.make(HudStyle.PURPLE, Color(0, 0, 0, 0), 4)
	fsb.rag = 0.0
	fsb.border_color = HudStyle.TEXT
	fsb.border_width = 2.0
	fsb.dashed = true
	fsb.shadow_color = Color(0, 0, 0, 0.7)
	fsb.shadow_offset = Vector2(4, 4)
	fsb.content_margin_top = 1
	fsb.content_margin_bottom = 0
	floor_chip.add_theme_stylebox_override("panel", fsb)
	floor_chip.rotation = 0.02
	floor_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	floor_label = HudStyle.label_in(HudStyle.font("caps"), "", 26, HudStyle.TEXT)
	floor_chip.add_child(floor_label)
	add_child(floor_chip)
	wave_label = HudStyle.label_in(HudStyle.font("tag"), "", 28, HudStyle.ACID, 5)
	wave_label.rotation = -0.06
	add_child(wave_label)
	next_label = HudStyle.label_in(HudStyle.font("tag"), "NEXT", 20, HudStyle.ACID, 4)
	next_label.position = Vector2(20, 70)
	add_child(next_label)
	turn_row = HBoxContainer.new()
	turn_row.position = Vector2(80, 68)
	turn_row.add_theme_constant_override("separation", 7)
	turn_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	turn_row.tooltip_text = "Turn order (after the slash: next round, a preview)."
	add_child(turn_row)
	message_box = PanelContainer.new()
	var msb := TornStyleBox.make(Color(0.05, 0.04, 0.06, 0.92), HudStyle.ACCENT, 9)
	msb.stripe_width = 5.0
	message_box.add_theme_stylebox_override("panel", msb)
	message_box.position = Vector2(620, 14)
	message_box.custom_minimum_size = Vector2(490, 32)
	message_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	message_label = HudStyle.label_in(HudStyle.F_TYPE, "", 14, HudStyle.TEXT)
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.clip_text = true
	message_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	message_box.add_child(message_label)
	message_box.modulate.a = 0.0
	add_child(message_box)
	challenge_chip = PanelContainer.new()
	var csb := TornStyleBox.make(Color(0.05, 0.04, 0.06, 0.9), HudStyle.GOLD, 11)
	csb.stripe_width = 4.0
	challenge_chip.add_theme_stylebox_override("panel", csb)
	challenge_chip.position = Vector2(620, 54)
	challenge_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	challenge_label = HudStyle.label("", 13, HudStyle.GOLD)
	challenge_chip.add_child(challenge_label)
	challenge_chip.visible = false
	add_child(challenge_chip)

## "Goblin Forest", 2, 3 -> the location tape, the floor box and the wave tag.
func set_place(place: String, floor_n: int, wave: int) -> void:
	place = place.get_slice(":", 0).strip_edges()   # callers may pass "Tower: <flavour line>"
	location_label.text = place.to_upper()
	location_chip.reset_size()
	floor_label.text = "FLOOR %d" % floor_n
	floor_chip.reset_size()
	floor_chip.position = Vector2(location_chip.position.x + location_chip.get_combined_minimum_size().x + 12, 14)
	wave_label.text = wave_tag(wave)
	wave_label.visible = wave_label.text != ""
	wave_label.position = Vector2(floor_chip.position.x + floor_chip.get_combined_minimum_size().x + 18, 16)

## Waves are a Tower thing (Press On, momentum). On an explored floor the
## wave is only a hidden difficulty tier, so name the fight instead.
static func wave_tag(wave: int) -> String:
	if not DungeonStateManager.exploring or DungeonStateManager.explore_kind == "":
		return "Wave %d" % wave
	return {"elite": "Elite", "boss": "Boss", "stalker": "Stalker"}.get(DungeonStateManager.explore_kind, "")

## Older callers: "Goblin Forest  ·  Floor 2  ·  Wave 3".
func set_location(text: String) -> void:
	var bits := text.split("·")
	var fl := int(bits[1].strip_edges().get_slice(" ", 1)) if bits.size() > 1 else 1
	var wv := int(bits[2].strip_edges().get_slice(" ", 1)) if bits.size() > 2 else 1
	set_place(bits[0].strip_edges(), fl, wv)

## The message box: the latest thing that happened (fades after a while).
func message(text: String) -> void:
	if text.strip_edges() == "":
		return
	message_label.text = text
	message_box.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(3.5)
	tw.tween_property(message_box, "modulate:a", 0.6, 0.6)

func _refresh_turns() -> void:
	for c in turn_row.get_children():
		c.queue_free()
	if ui.turn_queue == null:
		return
	var first := true
	var crossed := false
	for e in ui.turn_queue.upcoming(8):
		var c: CharacterData = e.character
		if e.next_round and not crossed and not first:
			var bar := HudStyle.label_in(HudStyle.font("tag"), "/", 18, HudStyle.MUTED)
			turn_row.add_child(bar)
			crossed = true
		var hero: bool = ui.heroes.has(c)
		var chip := PanelContainer.new()
		var bg: Color = HudStyle.ACID if first else (HudStyle.TEXT if hero else Color(0.05, 0.04, 0.06, 0.94))
		var sb := TornStyleBox.make(bg)
		sb.rag = 0.0
		sb.skew = 0.3
		sb.content_margin_left = 9
		sb.content_margin_right = 9
		sb.content_margin_top = 0
		sb.content_margin_bottom = 0
		sb.shadow_color = HudStyle.PURPLE if first else Color(0, 0, 0, 0.5)
		sb.shadow_offset = Vector2(4, 3) if first else Vector2(2, 2)
		if not hero and not first:
			sb.border_color = HudStyle.ACCENT
			sb.border_width = 2.0
		chip.add_theme_stylebox_override("panel", sb)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var nm: String = c.name.get_slice(" ", 0) if hero else c.name.replace("Goblin ", "").replace("Troll ", "").replace("Fairy ", "").replace("Orc ", "")
		var col: Color = HudStyle.INK if (first or hero) else HudStyle.ENEMY
		chip.add_child(HudStyle.label_in(HudStyle.font("caps"), nm.to_upper(), 20 if first else 16, col))
		turn_row.add_child(chip)
		first = false

# ------------------------------------------------------------------ enemy plates

## How far above an enemy's origin its plate's bottom edge sits (fallback when
## the sprite has no Sprite2D body), and the gap between a sprite's head and
## its plate.
const PLATE_LIFT := 84.0
const PLATE_GAP := 34.0

func rebuild_plates() -> void:
	for p in plates.values():
		p.root.queue_free()
	plates.clear()
	for i in range(ui.enemies.size()):
		var e: CharacterData = ui.enemies[i]
		var root := PanelContainer.new()
		var plate_sb := TornStyleBox.make(PLATE_BG, HudStyle.ACCENT, 5 + i * 7)
		plate_sb.rag = 2.5
		plate_sb.content_margin_left = 14
		plate_sb.content_margin_right = 8
		root.add_theme_stylebox_override("panel", plate_sb)
		root.custom_minimum_size = Vector2(PLATE_W, 0)
		root.rotation = PLATE_TILT[i % PLATE_TILT.size()]
		root.mouse_filter = Control.MOUSE_FILTER_STOP
		root.gui_input.connect(_plate_clicked.bind(e))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 2)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(v)
		var top := HBoxContainer.new()
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top.add_theme_constant_override("separation", 5)
		var name := HudStyle.label_in(HudStyle.font("block"), "", 18, HudStyle.TEXT, 2)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name.clip_text = true
		top.add_child(name)
		top.add_child(HudStyle.label_in(HudStyle.font("tag"), "Lv%d" % e.level, 14, HudStyle.GOLD, 3))
		var info := HudStyle.info_button("Inspect %s" % e.name)
		var idx := i
		info.pressed.connect(func(): ui._show_enemy_info(idx))
		top.add_child(info)
		v.add_child(top)
		var hp := HudStyle.bar(PLATE_W - 24, 9, HudStyle.ENEMY_HP)
		v.add_child(hp)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var hp_txt := HudStyle.label("", 11, HudStyle.MUTED)
		hp_txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(hp_txt)
		var brk := HudStyle.label("", 11, HudStyle.GOLD)
		row.add_child(brk)
		v.add_child(row)
		var intent := HudStyle.label_in(HudStyle.F_TYPE, "", 12, HudStyle.TEXT)
		intent.clip_text = true
		intent.custom_minimum_size = Vector2(PLATE_W - 24, 0)
		v.add_child(intent)
		var tags := HudStyle.label("", 10, Color("#c7a6ff"))
		tags.clip_text = true
		v.add_child(tags)
		add_child(root)
		plates[e] = {"root": root, "name": name, "hp": hp, "hp_txt": hp_txt, "brk": brk, "intent": intent, "tags": tags}
	_refresh_plates()

func _plate_clicked(event: InputEvent, e: CharacterData) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var ts = ui.target_selector
	if ts and ts.visible and e in ts.available_targets:
		ts._on_target_button_pressed(ts.available_targets.find(e))   # click the enemy to target it

func _refresh_plates() -> void:
	var picking: Array = ui.target_selector.available_targets if ui.target_selector and ui.target_selector.visible else []
	for e in plates:
		var p: Dictionary = plates[e]
		if not e.is_alive():
			p.root.visible = false
			continue
		p.root.visible = true
		var elite: bool = e.has_meta("elite_affix")
		p.name.text = ("★ " if elite else "") + e.name.to_upper()
		# long names (Goblin Guard King) shrink to fit rather than lose letters
		var room := PLATE_W - 24.0 - 64.0
		var fs := 18
		var fnt: Font = p.name.get_theme_font("font")
		while fs > 11 and fnt and fnt.get_string_size(p.name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
			fs -= 1
		p.name.add_theme_font_size_override("font_size", fs)
		p.name.add_theme_color_override("font_color", HudStyle.GOLD if elite else HudStyle.TEXT)
		HudStyle.set_bar(p.hp, e.current_hp, e.max_hp)
		var barrier: int = int(e.get_meta("barrier", 0))
		p.hp_txt.text = "%d/%d%s" % [e.current_hp, e.max_hp, ("  +%d" % barrier) if barrier > 0 else ""]
		if ui.rules:
			if e.get_meta("broken", false):
				p.brk.text = "BROKEN"
				p.brk.add_theme_color_override("font_color", HudStyle.HP_LOW)
			else:
				var bm: int = BattleRules.break_max(e, false)
				var bn: int = int(e.get_meta("break_meter", 0))
				p.brk.text = "◆".repeat(bn) + "◇".repeat(max(0, bm - bn))
				p.brk.add_theme_color_override("font_color", HudStyle.GOLD)
			var it: String = BattleRules.describe_intent(e, ui.battle_context.intents if ui.battle_context else {})
			p.intent.text = _plain("› " + it) if it != "" else ""
			p.intent.add_theme_color_override("font_color", HudStyle.HP_LOW if "CHARG" in it or "⚠" in it else HudStyle.TEXT)
		var tags: Array = []
		if e.status_manager:
			for k in e.status_manager.get_active_effects().keys():
				tags.append(String(Skill.StatusEffect.keys()[k] if k is int else k).capitalize())
		p.tags.text = ", ".join(tags)
		p.tags.visible = not tags.is_empty()
		var sb: TornStyleBox = p.root.get_theme_stylebox("panel")
		var picked: bool = e in picking
		sb.bg_color = HudStyle.BRUISE if picked else PLATE_BG
		sb.stripe_color = HudStyle.ACID if picked else (HudStyle.GOLD if elite else HudStyle.ACCENT)
		sb.shadow_color = HudStyle.MOSS if picked else Color(0, 0, 0, 0.6)
		p.root.queue_redraw()
		p.root.tooltip_text = "Click to target" if picked else ""

func _process(_delta: float) -> void:
	var fx = get_tree().get_first_node_in_group("battle_fx")
	var visual = fx.visual if fx else null
	var placed: Array = []   # [x, plate] in sprite order
	for e in plates:
		var p: Dictionary = plates[e]
		if not p.root.visible:
			continue
		var spr = visual.enemy_sprites.get(e) if visual else null
		if spr and is_instance_valid(spr):
			var xf: Transform2D = spr.get_global_transform_with_canvas()
			var lift := PLATE_LIFT
			var body = spr.get_node_or_null("Sprite2D")
			if body is Sprite2D:
				# the sprite's top edge at rest (ignores the idle bob), then a gap
				var top: float = body.position.y + body.get_rect().position.y
				lift = -top * xf.get_scale().y + PLATE_GAP
			p.root.pivot_offset = p.root.size * 0.5
			var at: Vector2 = xf.origin + Vector2(-p.root.size.x * 0.5, -lift - p.root.size.y)
			at.x = clampf(at.x, 8.0, size.x - p.root.size.x - 8.0)
			at.y = maxf(at.y, 104.0)   # below the NEXT row
			p.root.position = at
			placed.append([at.x, p.root])
	_spread_plates(placed)

## Push overlapping plates apart sideways (a pack of goblins stands close
## together), then pull the row back on screen if it ran off the right edge.
func _spread_plates(placed: Array) -> void:
	if placed.size() < 2:
		return
	placed.sort_custom(func(a, b): return a[0] < b[0])
	# overlapping neighbours each move half the overlap, in both directions,
	# so a crowd fans out around its foes instead of drifting one way
	for _pass in range(12):
		var moved := false
		for i in range(placed.size() - 1):
			var l: Control = placed[i][1]
			var r: Control = placed[i + 1][1]
			var over := l.position.x + l.size.x + 6.0 - r.position.x
			if over > 0.5:
				l.position.x -= over * 0.5
				r.position.x += over * 0.5
				moved = true
		for it in placed:
			var c: Control = it[1]
			c.position.x = clampf(c.position.x, 8.0, size.x - c.size.x - 8.0)
		if not moved:
			break

# ------------------------------------------------------------------ party

func _build_party() -> void:
	link_bar = HudStyle.bar(190, 10, HudStyle.LINK)
	link_bar.position = Vector2(88, CARDS_Y - 30)
	add_child(link_bar)
	link_label = HudStyle.label_in(HudStyle.font("tag"), "LINK", 24, HudStyle.ACID, 4)
	link_label.position = Vector2(20, CARDS_Y - 44)
	link_label.rotation = -0.05
	add_child(link_label)
	link_pct = HudStyle.label_in(HudStyle.font("caps"), "", 22, HudStyle.GOLD, 3)
	link_pct.position = Vector2(288, CARDS_Y - 42)
	add_child(link_pct)
	# one summon per line, stacked upward from just above the cards; stops
	# short of the command menu (RIGHT_X - 80)
	summons_label = HudStyle.label_in(HudStyle.font("caps"), "", 15, HudStyle.HERO, 3)
	summons_label.position = Vector2(356, CARDS_Y - 14 - SUMMON_BOX_H)
	summons_label.size = Vector2(RIGHT_X - 96 - 356, SUMMON_BOX_H)
	summons_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	summons_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	summons_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(summons_label)
	cards_box = Control.new()
	cards_box.position = Vector2(14, CARDS_Y)
	cards_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cards_box)

func rebuild_cards() -> void:
	for c in cards_box.get_children():
		c.queue_free()
	cards.clear()
	for i in range(ui.heroes.size()):
		var h: CharacterData = ui.heroes[i]
		var root := PanelContainer.new()
		root.custom_minimum_size = Vector2(CARD_W, CARD_H)
		root.position = Vector2(i * (CARD_W + 10), 0)
		root.rotation = CARD_TILT[i % CARD_TILT.size()]
		root.pivot_offset = Vector2(CARD_W, CARD_H) * 0.5
		var csb := TornStyleBox.make(CARD_BG, Color(0, 0, 0, 0), 20 + i * 5)
		csb.cap_color = HudStyle.PURPLE
		csb.cap_width = 5.0
		csb.content_margin_left = 14
		csb.content_margin_top = 8
		root.add_theme_stylebox_override("panel", csb)
		root.mouse_filter = Control.MOUSE_FILTER_PASS
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 1)
		root.add_child(v)
		var header := HBoxContainer.new()
		header.add_theme_constant_override("separation", 8)
		var name := HudStyle.label_in(HudStyle.font("title"), "", 28, HudStyle.TEXT, 4)
		header.add_child(name)
		var cls := HudStyle.label_in(HudStyle.font("caps"), "", 15, HudStyle.MUTED)
		cls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cls.size_flags_vertical = Control.SIZE_SHRINK_END
		header.add_child(cls)
		var info := HudStyle.info_button("%s: status, attributes and gear" % h.name)   # the hero's card (InfoCard)
		info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		info.focus_mode = Control.FOCUS_NONE
		info.pressed.connect(func(): ui._show_hero_info(h))
		header.add_child(info)
		var auto: Button = null
		if h != ui.heroes[0] or not (ui.battle_context and ui.battle_context.is_pvp_mode):   # you too, outside PvP
			auto = _auto_button(h)
			header.add_child(auto)
		v.add_child(header)
		var bars := {}
		for row in [["HP", HudStyle.HP], ["MP", HudStyle.MP], ["SP", HudStyle.SP]]:
			var r := HBoxContainer.new()
			r.add_theme_constant_override("separation", 6)
			var tag := HudStyle.label_in(HudStyle.font("caps"), row[0], 15, HudStyle.MUTED)
			tag.custom_minimum_size = Vector2(22, 0)
			r.add_child(tag)
			var b := HudStyle.bar(160, 10 if row[0] == "HP" else 8, row[1])
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			r.add_child(b)
			var t := HudStyle.label_in(HudStyle.font("caps"), "", 16, HudStyle.TEXT)
			t.custom_minimum_size = Vector2(66, 0)
			t.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			r.add_child(t)
			v.add_child(r)
			bars[row[0]] = [b, t]
		var status := HudStyle.label("", 12, Color("#c7a6ff"))   # long text: body font
		status.clip_text = true
		status.custom_minimum_size = Vector2(CARD_W - 28, 0)
		v.add_child(status)
		cards_box.add_child(root)
		cards[h] = {"root": root, "header": header, "name": name, "cls": cls, "hp": bars.HP[0], "hp_txt": bars.HP[1],
			"mp": bars.MP[0], "mp_txt": bars.MP[1], "sp": bars.SP[0], "sp_txt": bars.SP[1], "status": status, "auto": auto}
	_refresh_cards()

## The mustard AUTO tag on an ally's card (a toggle).
func _auto_button(h: CharacterData) -> Button:
	var auto := Button.new()
	auto.text = "AUTO"
	auto.toggle_mode = true
	auto.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	HudStyle.use_font(auto, HudStyle.font("caps"), 15)
	var off := TornStyleBox.make(Color(0, 0, 0, 0.5))
	off.rag = 0.0
	off.skew = 0.25
	off.border_color = HudStyle.GOLD_DIM
	off.border_width = 1.5
	off.shadow_color = Color(0, 0, 0, 0)
	off.content_margin_left = 8
	off.content_margin_right = 8
	off.content_margin_top = 0
	off.content_margin_bottom = 0
	var on: TornStyleBox = off.duplicate()
	on.bg_color = HudStyle.GOLD
	on.border_width = 0.0
	on.shadow_color = HudStyle.INK
	on.shadow_offset = Vector2(2, 2)
	for st in ["normal", "hover", "focus"]:
		auto.add_theme_stylebox_override(st, off)
	for st in ["pressed", "hover_pressed"]:
		auto.add_theme_stylebox_override(st, on)
	auto.add_theme_color_override("font_color", HudStyle.MUTED)
	auto.add_theme_color_override("font_hover_color", HudStyle.TEXT)
	auto.add_theme_color_override("font_pressed_color", HudStyle.INK)
	auto.add_theme_color_override("font_hover_pressed_color", HudStyle.INK)
	auto.tooltip_text = "Let %s act on their own." % h.name
	auto.button_pressed = bool(h.get_meta("auto", false))
	auto.toggled.connect(func(on_now): ui.ally_auto_toggled.emit(h, on_now))
	return auto

func _refresh_cards() -> void:
	for h in cards:
		var c: Dictionary = cards[h]
		var ko: bool = not h.is_alive()
		var active: bool = h == ui.player
		c.name.text = h.name.get_slice(" ", 0)
		c.cls.text = ("%s · Lv%d" % [h.character_class, h.level]).to_upper()
		HudStyle.set_bar(c.hp, h.current_hp, h.max_hp, HudStyle.HP if float(h.current_hp) / max(1, h.max_hp) > 0.3 else HudStyle.HP_LOW)
		HudStyle.set_bar(c.mp, h.current_mp, h.max_mp)
		HudStyle.set_bar(c.sp, h.current_sp, h.max_sp)
		c.hp_txt.text = "%d/%d" % [h.current_hp, h.max_hp]
		c.mp_txt.text = "%d/%d" % [h.current_mp, h.max_mp]
		c.sp_txt.text = "%d/%d" % [h.current_sp, h.max_sp]
		var bits: Array = []
		if ko:
			bits.append("KNOCKED OUT")
		elif h.get_meta("broken", false):
			bits.append("BROKEN")
		elif ui.rules:
			bits.append("Break " + ui._break_text(h, false))
		if not ko and h.has_meta("bb_morale"):   # BattleBonds: a companion's nerve
			bits.insert(0, BattleBonds.morale_marker(h))
			c.root.tooltip_text = BattleBonds.morale_tooltip(h)
		if SpiritHost.hosted(h) != "":
			bits.append(SpiritHost.describe(h))
		var mech := ClassMechanic.describe(h)
		if mech != "":
			bits.append(mech)
		var st: String = h.get_status_effects_string() if h.has_method("get_status_effects_string") else ""
		if st != "" and st != "None":
			bits.append(st)
		if h != ui.heroes[0] and String(h.get_meta("order", "")) != "":
			bits.append("Order: " + String(h.get_meta("order", "")).replace("_", " "))
		c.status.text = "  ·  ".join(bits)
		c.root.modulate = Color(0.5, 0.5, 0.5) if ko else Color.WHITE
		var frame: TornStyleBox = c.root.get_theme_stylebox("panel")
		frame.bg_color = HudStyle.ACCENT.darkened(0.12) if active else CARD_BG
		frame.cap_color = HudStyle.GOLD if active else HudStyle.PURPLE
		frame.shadow_color = HudStyle.PURPLE if active else Color(0, 0, 0, 0.6)
		frame.shadow_offset = Vector2(8, 7) if active else Vector2(5, 5)
		frame.tape = 2 if active else 0
		c.root.queue_redraw()
		c.name.add_theme_color_override("font_color", HudStyle.GOLD if active else HudStyle.TEXT)
		c.cls.add_theme_color_override("font_color", HudStyle.TEXT if active else HudStyle.MUTED)
		c.root.position.y = -14.0 if active else 0.0
		c.root.z_index = 1 if active else 0
		if c.auto:
			c.auto.set_pressed_no_signal(bool(h.get_meta("auto", false)))
	if ui.rules and ui.battle_context:
		var full: float = ui.rules.link_max()
		HudStyle.set_bar(link_bar, ui.battle_context.link_gauge, full, HudStyle.GOLD if ui.rules.unison_ready() else HudStyle.LINK)
		link_pct.text = "%d%%" % int(round(100.0 * ui.battle_context.link_gauge / maxf(1.0, full)))
	link_bar.visible = ui.rules != null
	link_label.visible = ui.rules != null
	link_pct.visible = ui.rules != null
	var called: Array = []
	if ui.battle_context:
		for s in ui.battle_context.summons:
			if s.is_alive():
				called.append(Summons.describe(s, ui.battle_context))
	summons_label.text = ("SUMMONS\n" + "\n".join(called)) if not called.is_empty() else ""
	summons_label.visible = not called.is_empty()

## The hero card's on-screen rect (for floating numbers and bubbles).
func card_rect(h: CharacterData) -> Rect2:
	return cards[h].root.get_global_rect() if cards.has(h) else Rect2()

func card_control(h: CharacterData) -> Control:
	return cards[h].root if cards.has(h) else null

# ------------------------------------------------------------------ commands / log

func _build_commands_header() -> void:
	turn_slab = PanelContainer.new()
	var sb := TornStyleBox.make(Color(0.03, 0.025, 0.035, 0.94), Color(0, 0, 0, 0), 77)
	sb.rag = 5.0
	sb.skew = 0.12
	sb.shadow_color = HudStyle.ACCENT_DARK
	sb.shadow_offset = Vector2(-6, 6)
	sb.content_margin_left = 34
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	turn_slab.add_theme_stylebox_override("panel", sb)
	turn_slab.custom_minimum_size = Vector2(420, 0)
	turn_slab.rotation = -0.035
	turn_slab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	turn_header = HudStyle.label_in(HudStyle.font("title"), "", 48, HudStyle.GOLD, 8)
	turn_header.add_theme_color_override("font_shadow_color", HudStyle.PURPLE)
	turn_header.add_theme_constant_override("shadow_offset_x", 4)
	turn_header.add_theme_constant_override("shadow_offset_y", 4)
	turn_slab.add_child(turn_header)
	turn_slab.position = Vector2(RIGHT_X - 80, 380)
	add_child(turn_slab)

## Style and place the active hero's command buttons.
func style_commands(box: Control) -> void:
	if box == null:
		return
	box.add_theme_constant_override("separation", 2)
	for b in box.get_children():
		if b is Button and not b.is_queued_for_deletion():
			HudStyle.command_button(b, 22)
			b.clip_text = true
			b.custom_minimum_size.x = 286
	turn_header.text = "%s's Turn" % ui.player.name.get_slice(" ", 0) if ui.player else ""
	_place_commands(box)
	_place_commands.call_deferred(box)   # again once the new fonts have laid out

## Hug the bottom-right corner; a long menu (duo techs, Unison) climbs higher.
func _place_commands(box: Control) -> void:
	if not is_instance_valid(box):
		return
	box.reset_size()
	var h := 0.0   # only the buttons that stay (not any still waiting to be freed)
	var n := 0
	for b in box.get_children():
		if b is Control and b.visible and not b.is_queued_for_deletion():
			h += b.get_combined_minimum_size().y
			n += 1
	h += maxf(0.0, n - 1) * float(box.get_theme_constant("separation"))
	box.position = Vector2(RIGHT_X + 4, 714.0 - h)
	turn_slab.reset_size()
	turn_slab.position = Vector2(RIGHT_X - 80, box.position.y - turn_slab.get_combined_minimum_size().y - 4)

## The skill menu as a taped-up zine panel, sized to its rows and parked over
## the field (above the party cards, left of the commands).
func style_skill_menu(panel: Control, vbox: VBoxContainer) -> void:
	if panel == null or vbox == null:
		return
	if not panel.has_meta("punk"):
		panel.set_meta("punk", true)
		var sb := TornStyleBox.make(Color(0.04, 0.035, 0.05, 0.96), Color(0, 0, 0, 0), 31)
		sb.tape = 3
		sb.border_color = HudStyle.BRUISE
		sb.border_width = 2.0
		sb.shadow_color = HudStyle.ACCENT_DARK
		sb.shadow_offset = Vector2(7, 7)
		panel.add_theme_stylebox_override("panel", sb)
		panel.rotation = -0.012
		for c in vbox.get_children():
			if c is HSeparator:
				var line := StyleBoxLine.new()
				line.color = HudStyle.BRUISE
				line.thickness = 2
				c.add_theme_stylebox_override("separator", line)
			elif c is Label and c.name == "SkillMenuTitle":
				c.text = "Skills"
				c.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
				HudStyle.use_font(c, HudStyle.font("tag"), 26)
				c.add_theme_color_override("font_color", HudStyle.ACCENT)
				c.add_theme_color_override("font_outline_color", HudStyle.INK)
				c.add_theme_constant_override("outline_size", 5)
			elif c is Button:
				HudStyle.command_button(c)
				c.custom_minimum_size = Vector2(0, 30)
				c.alignment = HORIZONTAL_ALIGNMENT_CENTER
		skill_desc = HudStyle.label_in(HudStyle.F_TYPE, "", 13, HudStyle.TEXT)
		skill_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		skill_desc.custom_minimum_size = Vector2(380, 34)
		var cancel_sep := vbox.get_node_or_null("CancelSeparator")
		vbox.add_child(skill_desc)
		if cancel_sep:
			vbox.move_child(skill_desc, cancel_sep.get_index())
	skill_desc.text = ""
	vbox.position = Vector2(14, 10)
	vbox.custom_minimum_size = Vector2(396, 0)
	vbox.size = Vector2(396, 0)
	var need := vbox.get_combined_minimum_size()
	panel.custom_minimum_size = Vector2.ZERO
	panel.size = need + Vector2(28, 20)
	panel.position = Vector2(maxf(16.0, RIGHT_X - 110 - panel.size.x), CARDS_Y - 50 - panel.size.y)
	panel.pivot_offset = panel.size * 0.5

## The skill menu's hint line (the hovered skill's description).
func skill_hint(text: String) -> void:
	if skill_desc:
		skill_desc.text = text

func _build_log_toggle() -> void:
	log_toggle = Button.new()
	log_toggle.text = "Log"
	log_toggle.toggle_mode = true
	log_toggle.button_pressed = false
	log_toggle.tooltip_text = "Show or hide the combat log."
	log_toggle.position = Vector2(1128, 14)
	log_toggle.custom_minimum_size = Vector2(60, 26)
	log_toggle.toggled.connect(func(on): if ui.log_panel: ui.log_panel.visible = on)
	add_child(log_toggle)

# ------------------------------------------------------------------ all

func refresh() -> void:
	if ui == null:
		return
	_refresh_turns()
	_refresh_plates()
	_refresh_cards()
	if ui.rules and not ui.rules.challenge.is_empty():
		var ch: Dictionary = ui.rules.challenge
		var st = ui.rules.battle_stats()
		var ok: bool = WaveChallenges.met(ch, st)
		challenge_label.text = "%s %s" % ["✔" if ok else "◎", WaveChallenges.progress(ch, st)]
		challenge_label.add_theme_color_override("font_color", HudStyle.HERO if ok else HudStyle.GOLD)
		challenge_chip.visible = true
	else:
		challenge_chip.visible = false

static func _plain(s: String) -> String:
	var re := RegEx.new()
	re.compile("\\[[^\\]]*\\]")
	return re.sub(s, "", true)
