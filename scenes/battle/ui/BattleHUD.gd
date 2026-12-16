# res://scenes/battle/ui/BattleHUD.gd
# The battle HUD (Persona-meets-Etrian-Odyssey look, see ui/HudStyle.gd):
#   top      location chip, turn-order chips, message box, challenge
#   field    a plate above every enemy: name, HP bar, Break pips, intent, (i)
#   right    the combat log (collapsible) and the active hero's commands
#   bottom   party cards: HP / MP / SP bars, status, Break, Auto; Link gauge
# It only draws; BattleUIDisplay / BattleUIController still own the battle UI
# logic (their old panels are hidden). refresh() redraws everything; enemy
# plates follow their sprites every frame.
class_name BattleHUD
extends Control

const CARD_W := 284.0
const CARD_H := 128.0
const CARDS_Y := 556.0
const RIGHT_X := 900.0

var ui                                    # BattleUIDisplay
var location_label: Label
var location_chip: PanelContainer
var turn_row: HBoxContainer
var message_box: PanelContainer
var message_label: Label
var challenge_chip: PanelContainer
var challenge_label: Label
var link_bar: ProgressBar
var link_label: Label
var cards_box: Control
var cards: Dictionary = {}                # hero -> {root, header, name, hp, mp, sp, hp_txt, mp_txt, sp_txt, status, auto}
var plates: Dictionary = {}               # enemy -> {root, name, hp, hp_txt, brk, intent, tags}
var turn_header: Label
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
	chip.add_theme_stylebox_override("panel", HudStyle.hard_shadow(HudStyle.slant(HudStyle.GOLD, HudStyle.SKEW, 18), HudStyle.PURPLE, Vector2(5, 4)))
	chip.position = Vector2(14, 8)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	location_label = HudStyle.label_in(HudStyle.F_DRIP, "", 19, HudStyle.INK)
	chip.add_child(location_label)
	add_child(chip)
	turn_row = HBoxContainer.new()
	turn_row.position = Vector2(300, 12)
	turn_row.add_theme_constant_override("separation", 2)
	turn_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	turn_row.tooltip_text = "Turn order (after the bar: next round, a preview)."
	add_child(turn_row)
	message_box = PanelContainer.new()
	message_box.add_theme_stylebox_override("panel", HudStyle.frame(HudStyle.PANEL, HudStyle.GOLD, 2))
	message_box.position = Vector2(250, 44)
	message_box.custom_minimum_size = Vector2(620, 34)
	message_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	message_label = HudStyle.label("", 15, HudStyle.TEXT)
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.clip_text = true
	message_box.add_child(message_label)
	message_box.modulate.a = 0.0
	add_child(message_box)
	challenge_chip = PanelContainer.new()
	challenge_chip.add_theme_stylebox_override("panel", HudStyle.slant(Color(0.1, 0.09, 0.13, 0.9), HudStyle.SKEW, 12))
	challenge_chip.position = Vector2(14, 48)
	challenge_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	challenge_label = HudStyle.label("", 13, HudStyle.GOLD)
	challenge_chip.add_child(challenge_label)
	challenge_chip.visible = false
	add_child(challenge_chip)

func set_location(text: String) -> void:
	location_label.text = text.to_upper()
	location_chip.reset_size()
	turn_row.position.x = location_chip.position.x + location_chip.get_combined_minimum_size().x + 16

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
			var bar := HudStyle.label("|", 16, HudStyle.MUTED)
			turn_row.add_child(bar)
			crossed = true
		var hero: bool = ui.heroes.has(c)
		var chip := PanelContainer.new()
		var bg := HudStyle.ACCENT if first else (Color(0.12, 0.2, 0.14, 0.92) if hero else Color(0.22, 0.1, 0.08, 0.92))
		chip.add_theme_stylebox_override("panel", HudStyle.slant(bg, HudStyle.SKEW, 8 if not first else 12))
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var nm: String = c.name.get_slice(" ", 0) if hero else c.name.replace("Goblin ", "Gob ").replace("Troll ", "").replace("Fairy ", "").replace("Orc ", "")
		var l := HudStyle.label(nm, 14 if first else 12, Color.WHITE if first else (HudStyle.HERO if hero else HudStyle.ENEMY))
		chip.add_child(l)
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
		var plate_sb := HudStyle.frame(HudStyle.PANEL, HudStyle.GOLD_DIM, 1, 0.0, 0)
		plate_sb.border_width_left = 6
		root.add_theme_stylebox_override("panel", plate_sb)
		root.custom_minimum_size = Vector2(150, 0)
		root.mouse_filter = Control.MOUSE_FILTER_STOP
		root.gui_input.connect(_plate_clicked.bind(e))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 1)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(v)
		var top := HBoxContainer.new()
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var name := HudStyle.label_in(HudStyle.F_BLOCK, "", 19, HudStyle.TEXT, 2)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name.clip_text = true
		top.add_child(name)
		var info := HudStyle.info_button("Inspect %s" % e.name)
		var idx := i
		info.pressed.connect(func(): ui._show_enemy_info(idx))
		top.add_child(info)
		v.add_child(top)
		var hp := HudStyle.bar(130, 8, HudStyle.ENEMY_HP)
		v.add_child(hp)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var hp_txt := HudStyle.label("", 11, HudStyle.MUTED)
		hp_txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(hp_txt)
		var brk := HudStyle.label("", 11, HudStyle.GOLD)
		row.add_child(brk)
		v.add_child(row)
		var intent := HudStyle.label_in(HudStyle.F_TYPE, "", 11, HudStyle.TEXT)
		intent.clip_text = true
		intent.custom_minimum_size = Vector2(130, 0)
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
		p.name.text = ("★ " if elite else "") + e.name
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
		var sb: StyleBoxFlat = p.root.get_theme_stylebox("panel")
		sb.border_color = HudStyle.ACID if e in picking else (HudStyle.GOLD if elite else HudStyle.ACCENT)
		sb.set_border_width_all(2 if e in picking else 1)
		sb.border_width_left = 6
		p.root.tooltip_text = "Click to target" if e in picking else ""

func _process(_delta: float) -> void:
	var fx = get_tree().get_first_node_in_group("battle_fx")
	var visual = fx.visual if fx else null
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
			p.root.position = xf.origin + Vector2(-p.root.size.x * 0.5, -lift - p.root.size.y)

# ------------------------------------------------------------------ party

func _build_party() -> void:
	link_bar = HudStyle.bar(300, 8, HudStyle.LINK)
	link_bar.position = Vector2(110, CARDS_Y - 22)
	add_child(link_bar)
	link_label = HudStyle.label_in(HudStyle.F_MARKER, "LINK", 15, HudStyle.LINK, 3)
	link_label.position = Vector2(18, CARDS_Y - 30)
	add_child(link_label)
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
		root.add_theme_stylebox_override("panel", HudStyle.hard_shadow(HudStyle.frame(HudStyle.PANEL, HudStyle.BRUISE, 2, 0.0, 0), Color(0, 0, 0, 0.6)))
		root.mouse_filter = Control.MOUSE_FILTER_PASS
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 3)
		root.add_child(v)
		var header := PanelContainer.new()
		header.add_theme_stylebox_override("panel", HudStyle.slant(HudStyle.BRUISE, HudStyle.SKEW, 10))
		var hrow := HBoxContainer.new()
		var name := HudStyle.label_in(HudStyle.F_MARKER, "", 16, HudStyle.TEXT, 3)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hrow.add_child(name)
		var auto: CheckBox = null
		if h != ui.heroes[0]:
			auto = CheckBox.new()
			auto.text = "Auto"
			auto.add_theme_font_size_override("font_size", 12)
			auto.tooltip_text = "Let %s act on their own." % h.name
			auto.button_pressed = bool(h.get_meta("auto", false))
			var hero := h
			auto.toggled.connect(func(on): ui.ally_auto_toggled.emit(hero, on))
			hrow.add_child(auto)
		header.add_child(hrow)
		v.add_child(header)
		var bars := {}
		for row in [["HP", HudStyle.HP], ["MP", HudStyle.MP], ["SP", HudStyle.SP]]:
			var r := HBoxContainer.new()
			r.add_theme_constant_override("separation", 6)
			r.add_child(HudStyle.label(row[0], 12, row[1], 2))
			var b := HudStyle.bar(150, 9 if row[0] == "HP" else 6, row[1])
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			r.add_child(b)
			var t := HudStyle.label("", 12, HudStyle.TEXT)
			r.add_child(t)
			v.add_child(r)
			bars[row[0]] = [b, t]
		var status := HudStyle.label("", 11, HudStyle.MUTED)
		status.clip_text = true
		status.custom_minimum_size = Vector2(CARD_W - 24, 0)
		v.add_child(status)
		cards_box.add_child(root)
		cards[h] = {"root": root, "header": header, "name": name, "hp": bars.HP[0], "hp_txt": bars.HP[1],
			"mp": bars.MP[0], "mp_txt": bars.MP[1], "sp": bars.SP[0], "sp_txt": bars.SP[1], "status": status, "auto": auto}
	_refresh_cards()

func _refresh_cards() -> void:
	for h in cards:
		var c: Dictionary = cards[h]
		var ko: bool = not h.is_alive()
		var active: bool = h == ui.player
		c.name.text = "%s  %s" % [h.name.get_slice(" ", 0), ("Lv%d %s" % [h.level, h.character_class])]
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
		var st: String = h.get_status_effects_string() if h.has_method("get_status_effects_string") else ""
		if st != "" and st != "None":
			bits.append(st)
		if h != ui.heroes[0] and String(h.get_meta("order", "")) != "":
			bits.append("Order: " + String(h.get_meta("order", "")).replace("_", " "))
		c.status.text = "  ·  ".join(bits)
		c.root.modulate = Color(0.5, 0.5, 0.5) if ko else Color.WHITE
		var frame: StyleBoxFlat = c.root.get_theme_stylebox("panel")
		frame.border_color = HudStyle.GOLD if active else HudStyle.BRUISE
		frame.set_border_width_all(3 if active else 2)
		frame.shadow_color = HudStyle.ACCENT if active else Color(0, 0, 0, 0.6)
		frame.shadow_offset = Vector2(7, 7) if active else Vector2(5, 5)
		var head: StyleBoxFlat = c.header.get_theme_stylebox("panel")
		head.bg_color = HudStyle.ACCENT if active else HudStyle.BRUISE
		c.name.add_theme_color_override("font_color", HudStyle.GOLD if active else HudStyle.TEXT)
		c.root.position.y = -10.0 if active else 0.0
		if c.auto:
			c.auto.set_pressed_no_signal(bool(h.get_meta("auto", false)))
	if ui.rules and ui.battle_context:
		var full: float = ui.rules.link_max()
		HudStyle.set_bar(link_bar, ui.battle_context.link_gauge, full, HudStyle.GOLD if ui.rules.unison_ready() else HudStyle.LINK)
		link_label.text = "LINK  %d" % int(ui.battle_context.link_gauge)
	link_bar.visible = ui.rules != null
	link_label.visible = ui.rules != null

## The hero card's on-screen rect (for floating numbers and bubbles).
func card_rect(h: CharacterData) -> Rect2:
	return cards[h].root.get_global_rect() if cards.has(h) else Rect2()

func card_control(h: CharacterData) -> Control:
	return cards[h].root if cards.has(h) else null

# ------------------------------------------------------------------ commands / log

func _build_commands_header() -> void:
	turn_header = HudStyle.label_in(HudStyle.F_GRAFFITI, "", 30, HudStyle.GOLD, 7)
	turn_header.add_theme_color_override("font_shadow_color", HudStyle.PURPLE)
	turn_header.add_theme_constant_override("shadow_offset_x", 3)
	turn_header.add_theme_constant_override("shadow_offset_y", 3)
	turn_header.rotation = -0.05
	turn_header.position = Vector2(RIGHT_X + 4, 428)
	add_child(turn_header)

## Style and place the active hero's command buttons.
func style_commands(box: Control) -> void:
	if box == null:
		return
	box.add_theme_constant_override("separation", 3)
	var tall := 0.0
	for b in box.get_children():
		if b is Button and not b.is_queued_for_deletion():
			HudStyle.command_button(b)
			tall += b.get_combined_minimum_size().y + 3.0
	# below the log when it fits; a long menu (duo techs, Unison) climbs higher
	box.position = Vector2(RIGHT_X, minf(474.0, 708.0 - tall * 1.12))
	turn_header.position = Vector2(RIGHT_X + 4, box.position.y - 46)
	turn_header.text = "%s's turn" % ui.player.name.get_slice(" ", 0) if ui.player else ""

func _build_log_toggle() -> void:
	log_toggle = Button.new()
	log_toggle.text = "Log"
	log_toggle.toggle_mode = true
	log_toggle.button_pressed = true
	log_toggle.tooltip_text = "Show or hide the combat log."
	log_toggle.position = Vector2(1128, 10)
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
