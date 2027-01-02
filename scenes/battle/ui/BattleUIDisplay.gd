# res://scenes/battle/ui/BattleUIDisplay.gd
# What the player SEES during a battle: the HUD (turn order, Link, challenges),
# the party strip, enemy panels and their info dialog, hero info, the combat log
# and dungeon info. BattleUIController extends this with what the player CLICKS.
class_name BattleUIDisplay
extends Node

## The hero whose turn it is (the player, or a party member you control)
var player: CharacterData
## Everyone on your side: the player first, then the party
var heroes: Array[CharacterData] = []
var enemies: Array[CharacterData] = []
## Emitted when you flip a party member's Auto toggle
signal ally_auto_toggled(ally: CharacterData, auto: bool)
var party_strip: VBoxContainer
## Set by BattleOrchestrator (PvE): combat rules, turn order and battle state
var rules: BattleRules
var turn_queue: TurnQueue
var battle_context: BattleContext
var timeline_label: RichTextLabel
var link_label: RichTextLabel
var challenge_label: RichTextLabel

# UI Components
@onready var player_info: RichTextLabel = $PlayerInfo
@onready var turn_label: Label = $TurnLabel
@onready var action_buttons: VBoxContainer = $ActionButtons
@onready var wave_label: Label = $WaveLabel
@onready var floor_label: Label = $FloorLabel
@onready var dungeon_description_label: RichTextLabel = $DungeonDescriptionLabel
@onready var xp_label: Label = $XPLabel
@onready var combat_log: RichTextLabel = $CombatLog
@onready var combat_log_label: Label = $CombatLogLabel
@onready var combat_log_window: Panel = $CombatLogWindow
@onready var debug_window: Panel = $DebugWindow
@onready var debug_log: RichTextLabel = $DebugWindow/DebugLog
@onready var debug_toggle: Button = $DebugToggleButton
@onready var inventory_menu = $InventoryMenu
@onready var enemy_scroll_container: ScrollContainer = $EnemyScrollContainer
@onready var enemy_info_container: VBoxContainer = $EnemyScrollContainer/EnemyInfoContainer
@onready var target_selector: TargetSelector = $TargetSelector
@onready var skill_menu_panel: Panel = $SkillMenuPanel
@onready var skill_menu_vbox: VBoxContainer = $SkillMenuPanel/SkillMenuVBox
@onready var skill_buttons_container: VBoxContainer = $SkillMenuPanel/SkillMenuVBox/SkillButtonsContainer
@onready var no_skills_label: Label = $SkillMenuPanel/SkillMenuVBox/NoSkillsLabel
@onready var skill_menu_cancel_button: Button = $SkillMenuPanel/SkillMenuVBox/SkillMenuCancelButton
@onready var skill_info_dialog: AcceptDialog = $SkillInfoDialog
@onready var skill_info_rich_label: RichTextLabel = $SkillInfoDialog/SkillInfoRichLabel
@onready var enemy_info_dialog: AcceptDialog = $EnemyInfoDialog
@onready var enemy_info_rich_label: RichTextLabel = $EnemyInfoDialog/EnemyInfoRichLabel

var enemy_panels: Array[Panel] = []
## The combat log (replaces the old CombatLog label; see CombatLogPanel).
var log_panel: CombatLogPanel
## The new HUD (party cards, enemy plates, commands; see BattleHUD).
var hud: BattleHUD
var ui_locked: bool = false

# === INITIALIZATION ===

func initialize_multi(p_player: CharacterData, p_enemies: Array[CharacterData], p_allies: Array[CharacterData] = []):
	player = p_player
	heroes.clear()
	heroes.append(p_player)
	heroes.append_array(p_allies)
	enemies = p_enemies
	_create_hud()
	_create_log_panel()
	_create_enemy_panels()
	_create_party_strip()
	_create_rules_hud()
	update_all_character_info()

func _create_hud() -> void:
	if hud == null:
		hud = BattleHUD.new()
		add_child(hud)
		move_child(hud, 0)   # under the skill/item menus and dialogs
		hud.setup(self)
		# the HUD replaces these
		for n in [player_info, xp_label, turn_label, wave_label, floor_label, dungeon_description_label, enemy_scroll_container]:
			if n:
				n.hide()
		if skill_menu_panel:
			skill_menu_panel.position = Vector2(470, 96)

func _create_log_panel() -> void:
	if log_panel == null:
		log_panel = CombatLogPanel.new()
		log_panel.position = Vector2(BattleHUD.RIGHT_X, 48)
		log_panel.size = Vector2(286, 300)
		log_panel.visible = false   # the HUD's Log button opens it
		add_child(log_panel)
		for n in [combat_log, combat_log_label, combat_log_window]:
			if n:
				n.hide()
	log_panel.set_sides(heroes, enemies)

## Turn-order timeline (top) and the party Link gauge (by the XP line).
func _create_rules_hud() -> void:
	for n in [timeline_label, link_label, challenge_label]:
		if n:
			n.queue_free()
	timeline_label = null
	link_label = null
	challenge_label = null
	if hud:          # the HUD draws turn order, Link and the challenge
		return
	if rules == null:
		return
	timeline_label = RichTextLabel.new()
	timeline_label.bbcode_enabled = true
	timeline_label.scroll_active = false
	timeline_label.position = Vector2(192, 54)   # right under the dungeon banner
	timeline_label.size = Vector2(768, 21)
	timeline_label.add_theme_stylebox_override("normal", _slim_box())
	timeline_label.add_theme_font_size_override("normal_font_size", 14)
	timeline_label.add_theme_font_size_override("bold_font_size", 14)
	timeline_label.tooltip_text = "Turn order. After | is next round (re-rolled, so it's a preview)."
	add_child(timeline_label)
	link_label = RichTextLabel.new()
	link_label.bbcode_enabled = true
	link_label.scroll_active = false
	link_label.position = Vector2(64, 258)      # right under the player panel
	link_label.size = Vector2(304, 21)
	link_label.add_theme_stylebox_override("normal", _slim_box())
	link_label.add_theme_font_size_override("normal_font_size", 14)
	link_label.tooltip_text = "Party Link gauge: fills from hits, combos and Breaks. Ultimates cost %d; Unison Strike at full." % int(BattleRules.cfg().get("link", {}).get("ultimate_cost", 50))
	add_child(link_label)
	challenge_label = RichTextLabel.new()
	challenge_label.bbcode_enabled = true
	challenge_label.scroll_active = false
	challenge_label.position = Vector2(384, 78)   # under the timeline, clear of the enemy sprites
	challenge_label.size = Vector2(340, 21)
	challenge_label.add_theme_font_size_override("normal_font_size", 13)
	challenge_label.add_theme_stylebox_override("normal", _slim_box())
	challenge_label.visible = false
	add_child(challenge_label)
	# make room: turn label below the timeline, XP line below the Link bar
	if turn_label:
		turn_label.position.y = 76
	if xp_label:
		xp_label.position.y = 284

## Thin dark strip: the theme's padded panel is too tall for a one-line HUD row.
func _slim_box() -> StyleBoxFlat:
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.05, 0.08, 0.75)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	return sb

func _update_rules_hud() -> void:
	if timeline_label and turn_queue:
		var parts: Array = []
		var crossed := false
		for e in turn_queue.upcoming(9):
			var c: CharacterData = e.character
			if e.next_round and not crossed and not parts.is_empty():
				parts[-1] += " [color=#777777]|[/color]"
				crossed = true
			var nm = c.name.get_slice(" ", 0) if heroes.has(c) else c.name.replace("Goblin ", "Gob ").replace("Troll ", "").replace("Fairy ", "").replace("Orc ", "")
			var col = "#7bd389" if heroes.has(c) else ("#ffd166" if c.get_meta("broken", false) else "#ff8c69")
			parts.append("[color=%s]%s%s[/color]" % [col, "[b]" if parts.is_empty() else "", nm + ("[/b]" if parts.is_empty() else "")])
		timeline_label.text = "Next: " + " › ".join(parts)
	if challenge_label:
		var ch: Dictionary = rules.challenge
		challenge_label.visible = not ch.is_empty() and timeline_label and timeline_label.visible
		if not ch.is_empty():
			var st = rules.battle_stats()
			var ok = WaveChallenges.met(ch, st)
			challenge_label.text = "[color=%s]%s %s[/color]" % ["#7bd389" if ok else "#ffd166", "✔" if ok else "◎", WaveChallenges.progress(ch, st)]
	if link_label and battle_context:
		var g = battle_context.link_gauge
		var full = rules.link_max()
		var filled = int(round(10.0 * g / max(1, full)))
		var col = "#ffd166" if rules.unison_ready() else "#90e0ef"
		link_label.text = "Link [color=%s]%s[/color][color=#444444]%s[/color] %d" % [col, "▰".repeat(filled), "▱".repeat(10 - filled), g]

## Party members under your info panel: HP/MP/SP and an Auto toggle each.
func _create_party_strip() -> void:
	if party_strip:
		party_strip.queue_free()
		party_strip = null
	if hud:          # party cards replace the strip
		hud.rebuild_cards()
		return
	if heroes.size() <= 1:
		return
	party_strip = VBoxContainer.new()
	party_strip.position = Vector2(64, 310)
	party_strip.size = Vector2(300, 100)
	party_strip.add_theme_constant_override("separation", 0)
	add_child(party_strip)
	if action_buttons:
		action_buttons.position.y = 416   # make room for the party rows
	for h in heroes:
		var row = HBoxContainer.new()
		var lbl = Label.new()
		lbl.name = "Info"
		lbl.custom_minimum_size = Vector2(230, 30)
		lbl.add_theme_font_size_override("font_size", 13)
		row.add_child(lbl)
		if h != heroes[0]:   # companions only: you always play yourself
			var auto = CheckBox.new()
			auto.text = "Auto"
			auto.add_theme_font_size_override("font_size", 13)
			auto.tooltip_text = "Let %s act on their own." % h.name
			auto.button_pressed = bool(h.get_meta("auto", false))
			auto.toggled.connect(func(on): ally_auto_toggled.emit(h, on))
			row.add_child(auto)
		row.set_meta("hero", h)
		party_strip.add_child(row)

func _update_party_strip() -> void:
	if not party_strip:
		return
	for row in party_strip.get_children():
		var h: CharacterData = row.get_meta("hero")
		var lbl: Label = row.get_node("Info")
		var ko = not h.is_alive()
		lbl.text = "%s%s   HP %d/%d  MP %d  SP %d  %s" % ["> " if h == player else "", h.name.get_slice(" ", 0), h.current_hp, h.max_hp, h.current_mp, h.current_sp, _break_text(h, false)] if not ko else "%s   Knocked out" % h.name.get_slice(" ", 0)
		lbl.modulate = Color(0.55, 0.55, 0.55) if ko else (Color(1, 0.55, 0.5) if h.get_meta("broken", false) else (Color(1, 0.9, 0.5) if h == player else Color.WHITE))

## Point the action buttons and the info panel at the hero whose turn it is.
func set_active_hero(h: CharacterData) -> void:
	player = h
	update_all_character_info()

func _create_enemy_panels():
	if hud:
		hud.rebuild_plates()
	enemy_panels.clear()
	if not enemy_info_container:
		return
	
	# Free the whole per-enemy VBox (panel + inspect button), not just the panel
	for child in enemy_info_container.get_children():
		child.queue_free()
	
	for i in range(enemies.size()):
		var vbox = VBoxContainer.new()
		
		var panel = Panel.new()
		panel.custom_minimum_size = Vector2(300, 128)
		
		var rich_label = RichTextLabel.new()
		rich_label.bbcode_enabled = true
		rich_label.fit_content = true
		rich_label.scroll_active = true
		rich_label.custom_minimum_size = Vector2(285, 112)
		rich_label.position = Vector2(10, 10)
		
		panel.add_child(rich_label)
		vbox.add_child(panel)
		
		# Inspect button
		var inspect_btn = Button.new()
		inspect_btn.text = "Inspect %s" % enemies[i].name
		inspect_btn.custom_minimum_size = Vector2(280, 30)
		var enemy_index = i
		inspect_btn.pressed.connect(func(): _show_enemy_info(enemy_index))
		vbox.add_child(inspect_btn)
		
		enemy_info_container.add_child(vbox)
		enemy_panels.append(panel)

# === DISPLAY UPDATES ===

func update_all_character_info():
	if hud:
		hud.refresh()
	update_player_info()
	update_enemies_info()
	_update_party_strip()
	_update_rules_hud()

func update_player_info():
	if not player or not player_info:
		return
	
	var status_text = player.get_status_effects_string()
	player_info.text = "[b]%s[/b]%s\nHP: %d/%d   %s\nMP: %d/%d   SP: %d/%d\nStatus: %s" % [
		player.name, ("  [color=gray](%s)[/color]" % player.character_class) if heroes.size() > 1 else "",
		player.current_hp, player.max_hp, _break_text(player, true),
		player.current_mp, player.max_mp,
		player.current_sp, player.max_sp,
		status_text
	]
	if rules:
		var weak = BattleRules.weaknesses(player)
		player_info.text += "\n[color=#a89cb0]Weak:[/color] %s" % (", ".join(weak) if not weak.is_empty() else "[color=#666666]none[/color]")

## Break meter as pips: "Break ◆◇◇" or "BROKEN" (BBCode, or plain for Labels).
func _break_text(c: CharacterData, bbcode: bool) -> String:
	if rules == null:
		return ""
	var hero = battle_context.is_hero(c) if battle_context else true
	if c.get_meta("broken", false):
		return "[color=#ff6b6b][b]BROKEN[/b][/color]" if bbcode else "BROKEN"
	var bm = BattleRules.break_max(c, hero)
	var bn = int(c.get_meta("break_meter", 0))
	if not bbcode:
		return "%s%s" % ["◆".repeat(bn), "◇".repeat(max(0, bm - bn))]
	return "Break [color=#ffd166]%s[/color][color=#555555]%s[/color]" % ["◆".repeat(bn), "◇".repeat(max(0, bm - bn))]

func update_enemies_info():
	for i in range(min(enemies.size(), enemy_panels.size())):
		var enemy = enemies[i]
		var panel = enemy_panels[i]
		var rich_label = panel.get_child(0) if panel.get_child_count() > 0 else null
		
		if not rich_label or not (rich_label is RichTextLabel):
			continue
		
		var status_text = enemy.get_status_effects_string()
		var hp_percent = float(enemy.current_hp) / float(enemy.max_hp) * 100.0
		
		var color = _get_hp_color(hp_percent)
		var alive_status = "[color=lime]ALIVE[/color]" if enemy.is_alive() else "[color=red]DEFEATED[/color]"
		
		rich_label.clear()
		if rules == null:   # PvP: plain panel
			rich_label.append_text("[b][color=%s]%s[/color][/b] %s\nHP: %d/%d (%.0f%%)\nMP: %d/%d | SP: %d/%d\nStatus: %s" % [
				color, enemy.name, alive_status,
				enemy.current_hp, enemy.max_hp, hp_percent,
				enemy.current_mp, enemy.max_mp,
				enemy.current_sp, enemy.max_sp,
				status_text
			])
			continue
		var name_col = "#ffd166" if enemy.has_meta("elite_affix") else color
		var t = "[b][color=%s]%s%s[/color][/b]\n" % [name_col, "★ " if enemy.has_meta("elite_affix") else "", enemy.name]
		if not enemy.is_alive():
			rich_label.append_text(t + "[color=red]DEFEATED[/color]")
			continue
		var barrier = int(enemy.get_meta("barrier", 0))
		t += "HP %d/%d%s   " % [enemy.current_hp, enemy.max_hp, ("  [color=#90e0ef]+%d shield[/color]" % barrier) if barrier > 0 else ""]
		if enemy.get_meta("broken", false):
			t += "[color=#ffd166][b]BROKEN[/b][/color]\n"
		else:
			var bm = BattleRules.break_max(enemy, false)
			var bn = int(enemy.get_meta("break_meter", 0))
			t += "Break [color=#ffd166]%s[/color][color=#555555]%s[/color]\n" % ["◆".repeat(bn), "◇".repeat(max(0, bm - bn))]
		var weak = Bestiary.shown_weaknesses(battle_context.player if battle_context else null, enemy)
		t += "[color=#a89cb0]Weak:[/color] %s\n" % (", ".join(weak) if not weak.is_empty() else "[color=#666666]none[/color]")
		var intent = BattleRules.describe_intent(enemy, battle_context.intents if battle_context else {})
		t += "[color=#a89cb0]Next:[/color] %s" % (intent if intent != "" else "[color=#666666]?[/color]")
		var tags: Array = []
		if enemy.status_manager:
			for k in enemy.status_manager.get_active_effects().keys():
				tags.append(String(Skill.StatusEffect.keys()[k] if k is int else k).capitalize())
		if enemy.buff_manager and enemy.buff_manager.has_buffs():
			tags.append("buffed")
		if enemy.buff_manager and enemy.buff_manager.has_debuffs():
			tags.append("debuffed")
		if not tags.is_empty():
			t += "\n[color=#c77dff]%s[/color]" % ", ".join(tags)
		rich_label.append_text(t)

func _get_hp_color(hp_percent: float) -> String:
	if hp_percent < 25: return "red"
	if hp_percent < 50: return "orange"
	if hp_percent < 75: return "yellow"
	return "white"

## Used by BattleNetworkSync (PvP)
func update_character_info(p_player: CharacterData, _single_enemy: CharacterData):
	player = p_player
	update_all_character_info()

func update_turn_display(text: String):
	if turn_label:
		turn_label.text = text

func update_xp_display():
	var you: CharacterData = heroes[0] if not heroes.is_empty() else player   # companions don't earn XP
	if xp_label and you:
		var xp_required = LevelSystem.calculate_xp_for_level(you.level)
		xp_label.text = "XP: %d/%d (Level %d)" % [you.xp, xp_required, you.level]

func update_debug_display():
	if not debug_log:
		return
	
	debug_log.clear()
	debug_log.append_text("[b]Player Stats:[/b]\n")
	debug_log.append_text("ATK: %d | DEF: %d\n" % [player.get_attack_power(), player.get_defense()])
	debug_log.append_text("Accuracy: %.2f | Dodge: %.2f\n" % [player.accuracy, player.dodge])
	debug_log.append_text("Crit Rate: %.2f\n\n" % player.critical_hit_rate)
	
	for i in range(enemies.size()):
		var enemy = enemies[i]
		debug_log.append_text("[b]%s Stats:[/b]\n" % enemy.name)
		debug_log.append_text("ATK: %d | DEF: %d\n" % [enemy.get_attack_power(), enemy.get_defense()])
		debug_log.append_text("Accuracy: %.2f | Dodge: %.2f\n" % [enemy.accuracy, enemy.dodge])
		debug_log.append_text("Crit Rate: %.2f\n\n" % enemy.critical_hit_rate)

func update_dungeon_info(wave: int, floor: int, description: String):
	if hud:
		hud.set_place(description, floor, wave)
	if wave_label:
		wave_label.text = "Wave: %d" % wave
	if floor_label:
		floor_label.text = "Floor: %d" % floor
	if dungeon_description_label:
		dungeon_description_label.text = description

func hide_dungeon_info():
	if wave_label: wave_label.hide()
	if floor_label: floor_label.hide()
	if dungeon_description_label: dungeon_description_label.hide()

# === COMBAT LOG ===

func add_combat_log(message: String, color: String = "white"):
	if log_panel:
		log_panel.add(message, color)
	# the message box shows actions, results and Breaks (not the small print)
	if hud and color in ["red", "orange", "gold", "yellow", "lime", "green"] and not message.ends_with("'s turn"):
		hud.message(BattleHUD._plain(message.get_slice("\n", 0)))
	elif combat_log:
		combat_log.append_text("[color=%s]%s[/color]\n" % [color, message])

## A character speaking: in the log, and a speech bubble on the field.
func say(who: CharacterData, line: String) -> void:
	if line == "" or who == null:
		return
	if log_panel:
		log_panel.say(who.name.get_slice(" ", 0), line)
	var fx = get_tree().get_first_node_in_group("battle_fx")
	if fx:
		fx.bubble(who, line)

func display_result(result: ActionResult, action: BattleAction):
	if not result:
		return
	add_combat_log(result.get_description(), result.get_log_color())
	update_all_character_info()

# === HELPERS ===

func _fallen_heroes() -> Array[CharacterData]:
	var out: Array[CharacterData] = []
	for h in heroes:
		if not h.is_alive():
			out.append(h)
	return out

func _living_heroes() -> Array[CharacterData]:
	var out: Array[CharacterData] = []
	for h in heroes:
		if h.is_alive():
			out.append(h)
	return out

func _get_living_enemies() -> Array[CharacterData]:
	var living: Array[CharacterData] = []
	for e in enemies:
		if e.is_alive():
			living.append(e)
	return living

func _toggle_debug():
	if debug_window:
		debug_window.visible = !debug_window.visible

func _show_enemy_info(enemy_index: int):
	"""The enemy's card: weaknesses, vitals, attributes, combat stats, gear, skills."""
	if enemy_index < 0 or enemy_index >= enemies.size():
		return
	var enemy = enemies[enemy_index]
	var card := InfoCard.open(self, enemy.name, "Level %d %s%s" % [enemy.level, enemy.character_class, "" if enemy.is_alive() else "  -  defeated"])
	if enemy.has_meta("elite_affix"):
		card.chips([["ELITE", HudStyle.GOLD, HudStyle.INK]])
		card.text("[color=#ffd166]%s[/color]" % EliteAffixes.describe(enemy))
	if rules:
		if Bestiary.tracks(battle_context) and Bestiary.party_can_study(battle_context.player, heroes) and enemy.is_alive():
			var learned = Bestiary.study(battle_context.player, enemy)
			if not learned.is_empty():
				add_combat_log("Your scholar studies %s: weak to %s." % [enemy.name, ", ".join(learned)], "purple")
				update_enemies_info()
		var shown = Bestiary.shown_weaknesses(battle_context.player if battle_context else null, enemy)
		card.section("Weak to")
		var w: Array = []
		for x in shown:
			w.append([String(x).to_upper(), HudStyle.BRUISE if String(x) == "???" else HudStyle.MOSS])
		if w.is_empty():
			w.append(["NONE", HudStyle.BRUISE])
		w.append(["BREAK x%d" % BattleRules.break_max(enemy), HudStyle.ACCENT_DARK])
		card.chips(w)
		if shown.has("???"):
			card.text("[color=#a89cb0]Find weaknesses by hitting them, Breaking the enemy, or bringing a scholar (%s, or a Scholarly companion).[/color]" % ", ".join(Bestiary.cfg().get("scholar_classes", [])), 14)
	_fill_sheet(card, enemy)
	card.section("Skills")
	var sk: Array = []
	for skill_name in enemy.skills:
		var skill = enemy.get_skill_instance(skill_name)
		if skill:
			sk.append(["%s  %s" % [skill.name, skill.get_level_string() if skill.has_method("get_level_string") else ""], HudStyle.PURPLE])
	if sk.is_empty():
		card.text("[color=#a89cb0]No special skills.[/color]", 14)
	else:
		card.chips(sk)

## A hero's card (party card "i"): vitals, what's on them, attributes, gear.
func _show_hero_info(h: CharacterData) -> void:
	var sub := "Level %d %s %s" % [h.level, h.race, h.character_class]
	var card := InfoCard.open(self, h.name, sub, HudStyle.ACID)
	card.section("Vitals", HudStyle.MOSS)
	card.bar_row("HP", h.current_hp, h.max_hp, HudStyle.HP)
	card.bar_row("MP", h.current_mp, h.max_mp, HudStyle.MP)
	card.bar_row("SP", h.current_sp, h.max_sp, HudStyle.SP)
	var style := WeaponStyle.describe(h)
	if style != "":
		card.text("[color=#bfb4c6]%s[/color]" % style, 14)
	card.section("Right now", HudStyle.MOSS)
	var now: Array = []
	if not h.is_alive():
		now.append(["KNOCKED OUT", HudStyle.ACCENT])
	elif h.get_meta("broken", false):
		now.append(["BROKEN", HudStyle.ACCENT])
	elif rules:
		now.append(["BREAK " + _break_text(h, false), HudStyle.BRUISE])
	if h.is_defending:
		now.append(["DEFENDING", HudStyle.MOSS])
	if h.status_manager:
		var fx: Dictionary = h.status_manager.get_active_effects()
		for k in fx:
			now.append(["%s (%d)" % [String(Skill.StatusEffect.keys()[k]).capitalize(), int(fx[k])], HudStyle.ACCENT_DARK])
	if h.buff_manager:
		for a in h.buff_manager.buffs:
			now.append(["%s +%d (%d)" % [String(Skill.AttributeTarget.keys()[a]).capitalize(), int(h.buff_manager.buffs[a].value), int(h.buff_manager.buffs[a].duration)], HudStyle.MOSS])
		for a in h.buff_manager.debuffs:
			now.append(["%s -%d (%d)" % [String(Skill.AttributeTarget.keys()[a]).capitalize(), int(h.buff_manager.debuffs[a].value), int(h.buff_manager.debuffs[a].duration)], HudStyle.ACCENT_DARK])
	if now.size() <= 1 and h.is_alive():
		now.append(["NO EFFECTS", HudStyle.BRUISE])
	card.chips(now)
	var notes: Array = []
	var mech := ClassMechanic.describe(h)
	if mech != "":
		notes.append("[color=#c7a6ff]%s[/color]" % mech)
	if SpiritHost.hosted(h) != "":
		notes.append("[color=#c7a6ff]%s[/color]" % SpiritHost.describe(h))
	if h.has_meta("bb_morale"):
		notes.append("[color=#ffd166]%s[/color]" % BattleBonds.morale_tooltip(h))
	if h.is_player:
		var ob := Packs.describe(h)
		if ob != "":
			notes.append("[color=#ff6b6b]%s[/color]" % ob)
	if not notes.is_empty():
		card.text("\n".join(notes), 15)
	_fill_sheet(card, h, false)

## Attributes, combat stats and gear, shared by the enemy and hero cards.
func _fill_sheet(card: InfoCard, c: CharacterData, vitals: bool = true) -> void:
	if vitals:
		card.section("Vitals")
		card.bar_row("HP", c.current_hp, c.max_hp, HudStyle.ENEMY_HP)
		card.bar_row("MP", c.current_mp, c.max_mp, HudStyle.MP)
		card.bar_row("SP", c.current_sp, c.max_sp, HudStyle.SP)
	card.section("Attributes", HudStyle.PURPLE)
	var attrs: Array = []
	for a in [["Vit", "vitality"], ["Str", "strength"], ["Dex", "dexterity"], ["Int", "intelligence"], ["Fth", "faith"], ["Mnd", "mind"], ["End", "endurance"], ["Arc", "arcane"], ["Agi", "agility"], ["Fort", "fortitude"]]:
		attrs.append([a[0], int(c.get_attribute_breakdown(a[1]).get("total", c.get(a[1])))])
	card.grid(attrs, 3)
	card.section("Combat", HudStyle.PURPLE)
	card.grid([["ATK", int(round(c.get_attack_power()))], ["Spell", int(round(c.spell_power))], ["DEF", int(round(c.get_defense()))],
		["Tough", "%.1f" % c.toughness], ["Ward", "%.1f" % c.spell_ward], ["Crit", "%.1f%%" % (c.critical_hit_rate * 100)],
		["Dodge", "%.1f%%" % (c.dodge * 100)], ["Acc", "%.0f%%" % (c.accuracy * 100)]], 3)
	var gear: Array = []
	for slot in ["main_hand", "off_hand", "head", "chest", "hands", "legs", "feet"]:
		var item = c.equipment.get(slot)
		if item and item is Equipment:
			var color = item.get_rarity_color() if item.has_method("get_rarity_color") else "white"
			var extra := ""
			if item.damage > 0:
				extra = "  [color=#a89cb0]%d dmg[/color]" % item.damage
			elif item.armor_value > 0:
				extra = "  [color=#a89cb0]%d armor[/color]" % item.armor_value
			gear.append("[color=#a89cb0]%s[/color]  [color=%s]%s[/color]%s" % [slot.capitalize(), color, item.display_name, extra])
	if not gear.is_empty():
		card.section("Gear", HudStyle.PURPLE)
		card.text("\n".join(gear), 15)
