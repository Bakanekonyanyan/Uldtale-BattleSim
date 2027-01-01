# res://scenes/battle/ui/BattleUIController.gd
# What the player CLICKS during a battle: action buttons, the skill menu and its
# info, items, target selection, locking the UI. What they SEE (HUD, panels,
# log) is in BattleUIDisplay, which this extends.
#
# Output: emits `action_selected(BattleAction)` when the player has fully chosen
# an action (incl. target). It never executes actions or changes game state.

class_name BattleUIController
extends BattleUIDisplay

signal action_selected(action: BattleAction)
## A class mechanic's free action (weapon swap, sheathe, stance) - ClassMechanic.
signal free_action_chosen(id: String)
signal steal_chosen(target: CharacterData)
## "End Turn" after an attack that allowed another (Myrmidon's second attack).
signal end_turn_requested

func _ready():
	if debug_window:
		debug_window.hide()
	if debug_toggle:
		debug_toggle.pressed.connect(_toggle_debug)
	if skill_menu_cancel_button:
		skill_menu_cancel_button.pressed.connect(_on_skill_menu_cancelled)
	if inventory_menu:
		inventory_menu.item_selected.connect(_on_inventory_item_selected)
	if skill_menu_panel:
		skill_menu_panel.hide()
	# Guild bounty progress lines ("Bounty: Cull the Brutes 4/7")
	GuildManager.progress_message.connect(func(text): add_combat_log(text, "gold"))
	
# === ACTION BUTTONS ===

func setup_player_actions(item_used: bool, main_action_taken: bool):
	if not action_buttons:
		return
	
	for child in action_buttons.get_children():
		action_buttons.remove_child(child)   # out now: a queued button still counts toward the menu's height,
		child.queue_free()                   # which parked the menu halfway up the screen
	
	var attack_only: bool = battle_context != null and bool(battle_context.get_meta("attack_only", false))
	if attack_only and not main_action_taken:
		# a second attack (Myrmidon): attack again or stop here
		_add_attack_button()
		var stop = _create_action_button("End Turn")
		stop.tooltip_text = "Finish your turn without the extra attack."
		stop.pressed.connect(func(): lock_ui(); end_turn_requested.emit())
		action_buttons.add_child(stop)
	elif not main_action_taken:
		_add_attack_button()
		_add_defend_button()
		if player.skills.size() > 0:
			_add_skills_button()
	if not main_action_taken and not attack_only and battle_context and not battle_context.is_pvp_mode:
		var marks: Array[CharacterData] = []
		for e in _get_living_enemies():
			if BattleBonds.can_steal(player, e):
				marks.append(e)
		if not marks.is_empty():
			var sb = _create_action_button("Steal")
			sb.tooltip_text = "Try to take coin or an item from a foe (your action; once per foe). About %d%% against %s." % [int(round(BattleBonds.steal_chance(player, marks[0]) * 100)), marks[0].name]
			sb.pressed.connect(func():
				lock_ui()
				show_target_selection(marks,
					func(target): steal_chosen.emit(target),
					func(): unlock_ui(); enable_actions()))
			action_buttons.add_child(sb)
	if not main_action_taken:
		for fa in ClassMechanic.free_actions(player):
			var fb = _create_action_button(String(fa.get("label", fa.id)))
			fb.add_theme_color_override("font_color", Color("b8e986"))
			fb.tooltip_text = String(fa.get("tip", "")) + "\n(free - doesn't use your turn)"
			var fid := String(fa.id)
			fb.pressed.connect(func(): free_action_chosen.emit(fid))
			action_buttons.add_child(fb)
	
	_add_items_button(item_used)
	if not main_action_taken and rules and rules.unison_ready():
		var uni = _create_action_button("★ Unison Strike")
		uni.add_theme_color_override("font_color", Color("ffd166"))
		uni.tooltip_text = "Spend the full Link gauge: every standing hero strikes one enemy together (x%.1f)." % float(BattleRules.cfg().get("link", {}).get("unison_mult", 1.4))
		uni.pressed.connect(func():
			lock_ui()
			show_target_selection(_get_living_enemies(),
				func(target): action_selected.emit(BattleAction.unison(player, target)),
				func(): unlock_ui(); enable_actions()))
		action_buttons.add_child(uni)
	if not main_action_taken and rules and player == battle_context.player:
		for duo in BondManager.battle_duos(player, heroes):
			var s: Skill = duo.skill
			var btn = _create_action_button("♥ %s" % s.name)
			btn.add_theme_color_override("font_color", Color("ff9fbf"))
			btn.tooltip_text = "Duo tech with %s (%d Link): %s" % [duo.partner.name, rules.link_cost(s), s.description]
			btn.disabled = not rules.link_ok(player, s)
			btn.pressed.connect(func():
				lock_ui()
				if s.target == Skill.TargetType.ALL_ENEMIES:
					action_selected.emit(BattleAction.skill(player, s, _get_living_enemies()))
				else:
					show_target_selection(_get_living_enemies(),
						func(target): action_selected.emit(BattleAction.skill(player, s, [target])),
						func(): unlock_ui(); enable_actions()))
			action_buttons.add_child(btn)
	if heroes.size() > 1:
		_add_orders_button()
	var combos = _create_action_button("Combos")
	combos.tooltip_text = "Combo guide (free - doesn't use your turn)"
	combos.pressed.connect(func(): ComboGuide.open(self, heroes if not heroes.is_empty() else [player], enemies))
	action_buttons.add_child(combos)
	if hud:
		hud.style_commands(action_buttons)

## Orders for the companions on Auto (free action, once per turn).
signal order_chosen(order: String)
var orders_btn: Button

func _add_orders_button() -> void:
	orders_btn = _create_action_button("Orders")
	orders_btn.pressed.connect(_open_orders)
	action_buttons.add_child(orders_btn)
	refresh_orders()

func _open_orders() -> void:
	var menu := PopupMenu.new()
	var items := [["focus", "Follow my lead", "Hit whatever I hit."], ["protect", "Protect me", "Keep me alive; go after what's about to hit me."],
		["heal", "Heal up", "Healers look after anyone who's hurt."], ["all_out", "Go all out", "Strongest skills, every turn."],
		["conserve", "Save your strength", "Basic attacks; heal only when it's needed."], ["", "Your call", "Fight the way you think is best."]]
	for i in range(items.size()):
		menu.add_item(items[i][1], i)
		menu.set_item_tooltip(i, items[i][2])
	menu.id_pressed.connect(func(id): order_chosen.emit(String(items[id][0])); menu.queue_free())
	menu.popup_hide.connect(func(): if is_instance_valid(menu): menu.queue_free())
	add_child(menu)
	var at := orders_btn.get_global_rect()
	menu.popup(Rect2i(Vector2i(int(at.end.x) + 6, int(at.position.y)), Vector2i(0, 0)))

## Show the party's current order on the button (who follows it in the tooltip).
func refresh_orders() -> void:
	if orders_btn == null or not is_instance_valid(orders_btn):
		return
	var names := {"focus": "Follow my lead", "protect": "Protect me", "heal": "Heal up", "all_out": "Go all out", "conserve": "Save strength"}
	var current := ""
	var follow: Array = []
	for h in heroes:
		if h != heroes[0] and h.is_alive():
			var o := String(h.get_meta("order", ""))
			if o != "":
				current = o
				follow.append(h.name.get_slice(" ", 0))
	orders_btn.text = "Orders: %s" % names[current] if current != "" else "Orders"
	orders_btn.tooltip_text = "Tell your companions on Auto how to fight (free - doesn't use your turn; once per turn)." + \
		("\nFollowing \"%s\": %s" % [names.get(current, current), ", ".join(follow)] if not follow.is_empty() else "")

func _add_attack_button():
	var btn = _create_action_button("Attack")
	var ar = int(round(BattleFormulas.attack_restore(player) * 100))
	btn.tooltip_text = "A basic hit. Restores %d%% of your MP and SP, and counts double on a weakness's Break meter." % ar
	btn.pressed.connect(_on_attack_pressed)
	action_buttons.add_child(btn)

func _add_defend_button():
	var guard = rules != null and rules.is_threatened(player)
	var btn = _create_action_button("Defend  ◈ Perfect Guard" if guard else "Defend")
	if guard:
		btn.add_theme_color_override("font_color", Color("90e0ef"))
		btn.tooltip_text = "An enemy is about to hit you: Defend now to take far less damage, gain no Break pips, stagger the attacker, counter a charged strike - and hit back harder on your next move."
	var dr = int(round(float(BattleFormulas.rhythm().get("defend_restore", 0.0)) * 100)) if BattleFormulas.is_hero_side(player) else 0
	if dr > 0:
		btn.tooltip_text += ("\n" if btn.tooltip_text != "" else "") + "Halves damage until your next turn and restores %d%% of your MP and SP." % dr
	btn.pressed.connect(_on_defend_pressed)
	action_buttons.add_child(btn)

func _add_skills_button():
	var btn = _create_action_button("Skills")
	btn.pressed.connect(_on_skills_pressed)
	action_buttons.add_child(btn)

func _add_items_button(item_used: bool):
	var btn = _create_action_button("Items" + (" (Used)" if item_used else ""))
	btn.disabled = item_used
	# Remember it so enable_actions() doesn't re-enable a used Items button
	btn.set_meta("stay_disabled", item_used)
	btn.pressed.connect(_on_items_pressed)
	action_buttons.add_child(btn)

func _create_action_button(text: String) -> Button:
	var btn = Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(200, 40)
	return btn

# === ACTION HANDLERS ===

func _on_attack_pressed():
	var living_enemies = _get_living_enemies()
	if living_enemies.is_empty():
		add_combat_log("No valid targets!", "red")
		return
	
	lock_ui()
	show_target_selection(living_enemies,
		func(target): action_selected.emit(BattleAction.attack(player, target)),
		func(): unlock_ui(); enable_actions()
	)

func _on_defend_pressed():
	lock_ui()
	action_selected.emit(BattleAction.defend(player))

func _on_skills_pressed():
	_show_skill_menu()

func _on_items_pressed():
	if inventory_menu:
		lock_ui()
		inventory_menu.show_inventory(player, enemies)

# === SKILL MENU ===

## Two tabs atop the skill menu: the class-skill loadout and the weapon arts
## (arts take no loadout slot, so they get their own page).
var _skill_tab := "class"
var _skill_tabs: HBoxContainer
var _tab_class: Button
var _tab_arts: Button

func _ensure_skill_tabs() -> void:
	if _skill_tabs != null and is_instance_valid(_skill_tabs):
		return
	_skill_tabs = HBoxContainer.new()
	_skill_tabs.add_theme_constant_override("separation", 8)
	var group := ButtonGroup.new()
	_tab_class = _skill_tab_button("Class Skills", "class", group)
	_tab_arts = _skill_tab_button("Weapon Arts", "arts", group)
	var parent := skill_buttons_container.get_parent()
	parent.add_child(_skill_tabs)
	parent.move_child(_skill_tabs, skill_buttons_container.get_index())

func _skill_tab_button(text: String, tab: String, group: ButtonGroup) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.button_group = group
	b.focus_mode = Control.FOCUS_NONE
	HudStyle.command_button(b, 16)
	b.custom_minimum_size = Vector2(170, 30)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.pressed.connect(func():
		if _skill_tab != tab:
			_skill_tab = tab
			_show_skill_menu())
	_skill_tabs.add_child(b)
	return b

func _show_skill_menu():
	if not skill_menu_panel or not skill_buttons_container:
		push_error("BattleUIController: Skill menu components not found")
		return
	
	for child in skill_buttons_container.get_children():
		skill_buttons_container.remove_child(child)   # out now, so the menu sizes to the new rows
		child.queue_free()
	
	_ensure_skill_tabs()
	var arts: Array = player.get_art_skills()
	if arts.is_empty():
		_skill_tab = "class"
	_tab_arts.disabled = arts.is_empty()
	_tab_arts.text = "Weapon Arts (%d)" % arts.size() if not arts.is_empty() else "Weapon Arts"
	_tab_class.set_pressed_no_signal(_skill_tab == "class")
	_tab_arts.set_pressed_no_signal(_skill_tab == "arts")
	var has_any_skills = false
	var shown: Array = arts if _skill_tab == "arts" else player.get_loadout_skills()   # loadout max 6; arts apart
	for skill_name in shown:
		# CRITICAL: Get player's skill instance, not template
		var skill = player.get_skill_instance(skill_name)
		if not skill:
			continue
		
		has_any_skills = true
		
		var cooldown = player.get_skill_cooldown(skill_name)
		var can_use = _can_use_skill(skill, cooldown)
		
		var skill_container = _create_skill_button(skill, cooldown, can_use)
		skill_buttons_container.add_child(skill_container)
	
	if no_skills_label:
		no_skills_label.visible = not has_any_skills
	
	if hud:
		hud.style_skill_menu(skill_menu_panel, skill_menu_vbox)
	skill_menu_panel.show()
	lock_ui()

func _can_use_skill(skill: Skill, cooldown: int) -> bool:
	if cooldown > 0:
		return false
	if player.is_sealed():
		return false   # Sealed: basic attacks, Defend and items only
	if skill.type == Skill.SkillType.REVIVE and _fallen_heroes().is_empty():
		return false   # nobody to raise
	if rules and not rules.link_ok(player, skill):
		return false   # ultimates need the Link gauge
	return skill.can_afford(player)

func _create_skill_button(skill: Skill, cooldown: int, can_use: bool) -> HBoxContainer:
	"""Create skill button with info button - returns HBoxContainer"""
	var hbox = HBoxContainer.new()
	hbox.custom_minimum_size = Vector2(380, 32)
	
	# Main skill button: the name, with cost / keyword tags pinned to its right
	var btn = Button.new()
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.text = skill.name
	btn.set_meta("skill_level", skill.get_level_string() if skill.has_method("get_level_string") else "I")
	var tags := HBoxContainer.new()
	tags.add_theme_constant_override("separation", 5)
	tags.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if cooldown > 0:
		tags.add_child(HudStyle.tag("CD %d" % cooldown, HudStyle.BRUISE))
	else:
		if skill.mp_cost > 0:
			tags.add_child(HudStyle.tag("%d MP" % skill.mp_cost_for(player), HudStyle.MP.darkened(0.25)))
		if skill.sp_cost > 0:
			tags.add_child(HudStyle.tag("%d SP" % skill.sp_cost_for(player), HudStyle.GOLD, HudStyle.INK))
		if skill.mp_cost <= 0 and skill.sp_cost <= 0:
			tags.add_child(HudStyle.tag("FREE", HudStyle.MOSS))
	
	# Combo hint: this skill would pay off a set-up status on a current enemy
	var combo_hint = _combo_hint(skill)
	if combo_hint != "":
		tags.add_child(HudStyle.tag("COMBO", HudStyle.ACCENT))
		btn.tooltip_text = "COMBO: %s. Hits a target with a set-up status for bonus damage (see data/combos.json)." % combo_hint
	
	if rules and rules.link_cost(skill) > 0:
		tags.add_child(HudStyle.tag("LINK %d" % rules.link_cost(skill), HudStyle.LINK, HudStyle.INK))
		if not rules.link_ok(player, skill):
			btn.tooltip_text = "Ultimate: needs %d Link (you have %d). Hits, combos and Breaks fill it." % [rules.link_cost(skill), battle_context.link_gauge]
	btn.add_child(tags)
	tags.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 8)
	tags.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var hint: String = skill.description if skill.description != "" else ""
	if combo_hint != "":
		hint = ("%s  " % hint if hint != "" else "") + "Combo: " + combo_hint + "."
	btn.mouse_entered.connect(func(): if hud: hud.skill_hint(hint))
	btn.focus_entered.connect(func(): if hud: hud.skill_hint(hint))
	if not skill.has_weapon_for(player):
		btn.tooltip_text += ("\n" if btn.tooltip_text != "" else "") + "Weapon art: needs a %s in hand." % String(WeaponArts.cfg().get("families", {}).get(skill.weapon_family, {}).get("name", skill.weapon_family)).to_lower()
	if not skill.mutation_names().is_empty():
		btn.tooltip_text += ("\n" if btn.tooltip_text != "" else "") + "Mutated: %s" % ", ".join(skill.mutation_names())
	if skill.turn_delay > 0:
		btn.tooltip_text += ("\n" if btn.tooltip_text != "" else "") + "Knocks the target back %d place(s) in the turn order." % skill.turn_delay
	elif skill.turn_delay < 0:
		btn.tooltip_text += ("\n" if btn.tooltip_text != "" else "") + "Pulls the ally forward to act next."
	btn.disabled = not can_use
	btn.pressed.connect(func(): _on_skill_selected(skill))
	
	if hud:
		HudStyle.command_button(btn, 21)
		btn.custom_minimum_size = Vector2(330, 30)
	
	# Info button
	var info_btn = HudStyle.info_button("View skill details")
	info_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info_btn.pressed.connect(func(): _show_skill_info(skill))
	
	hbox.add_child(btn)
	hbox.add_child(info_btn)
	
	return hbox

## "Shatter on Goblin" if `skill` triggers a combo on a living enemy now, else "".
func _combo_hint(skill: Skill) -> String:
	for e in _get_living_enemies():
		var c = Combos.preview(player, skill, e)
		if not c.is_empty():
			return "%s on %s" % [c.name, e.name]
	return ""

func _on_skill_menu_cancelled():
	if skill_menu_panel:
		skill_menu_panel.hide()
	unlock_ui()
	enable_actions()

func _show_skill_info(skill: Skill):
	"""The skill's card: what it does, what it costs, how it grows."""
	var card := InfoCard.open(self, skill.name, skill.description, HudStyle.PURPLE)
	var kind: Array = [[String(Skill.SkillType.keys()[skill.type]).replace("_", " "), HudStyle.ACCENT_DARK],
		[String(Skill.TargetType.keys()[skill.target]).replace("_", " "), HudStyle.BRUISE]]
	if skill.mp_cost > 0:
		kind.append(["%d MP" % skill.mp_cost_for(player), HudStyle.MP])
	if skill.sp_cost > 0:
		kind.append(["%d SP" % skill.sp_cost_for(player), HudStyle.SP, HudStyle.INK])
	card.chips(kind)
	card.section("Numbers", HudStyle.PURPLE)
	var nums: Array = []
	if skill.power > 0:
		nums.append(["Power", skill.power])
	if skill.duration > 0:
		nums.append(["Lasts", "%d turns" % skill.duration])
	if skill.cooldown > 0:
		nums.append(["Cooldown", "%d turns" % skill.cooldown])
	var left := player.get_skill_cooldown(skill.name) if player else 0
	if left > 0:
		nums.append(["Ready in", "%d turns" % left])
	if nums.is_empty():
		nums.append(["Power", "-"])
	card.grid(nums, 2)
	var fx: Array = []
	for attr in skill.attribute_targets:
		if attr != Skill.AttributeTarget.NONE:
			fx.append([String(Skill.AttributeTarget.keys()[attr]).capitalize(), HudStyle.MOSS])
	for effect in skill.status_effects:
		if effect != Skill.StatusEffect.NONE:
			fx.append([String(Skill.StatusEffect.keys()[effect]).capitalize(), HudStyle.ACCENT])
	if not fx.is_empty():
		card.section("Effects", HudStyle.PURPLE)
		card.chips(fx)
	# how it grows with use
	card.section("Mastery", HudStyle.PURPLE)
	var level_str = skill.get_level_string() if skill.has_method("get_level_string") else "I"
	if skill.level < 6 and "LEVEL_THRESHOLDS" in skill:
		var uses := int(skill.uses) if "uses" in skill else 0
		var need := int(skill.LEVEL_THRESHOLDS[skill.level - 1])
		card.bar_row("Lv " + str(level_str), uses, need, HudStyle.GOLD)
		card.text("[color=#a89cb0]%d more uses to level up.[/color]" % maxi(0, need - uses), 14)
	else:
		card.chips([["LEVEL %s  -  MAX" % str(level_str), HudStyle.GOLD, HudStyle.INK]])

func _on_skill_selected(skill: Skill):
	if skill_menu_panel:
		skill_menu_panel.hide()
	
	lock_ui()
	
	var needs_target = (skill.target == Skill.TargetType.ENEMY)
	
	# Revive: choose a knocked-out party member
	if skill.type == Skill.SkillType.REVIVE:
		var fallen = _fallen_heroes()
		if fallen.is_empty():
			add_combat_log("No one has fallen.", "gray")
			unlock_ui()
			enable_actions()
			return
		show_target_selection(fallen,
			func(target): action_selected.emit(BattleAction.skill(player, skill, [target])),
			func(): unlock_ui(); enable_actions()
		)
		return
	
	# Ally skills: choose which party member (alone, it's yourself)
	if skill.target == Skill.TargetType.ALLY and _living_heroes().size() > 1:
		show_target_selection(_living_heroes(),
			func(target): action_selected.emit(BattleAction.skill(player, skill, [target])),
			func(): unlock_ui(); enable_actions()
		)
		return
	
	if needs_target:
		var living_enemies = _get_living_enemies()
		if living_enemies.is_empty():
			add_combat_log("No valid targets for skill!", "red")
			unlock_ui()
			enable_actions()
			return
		
		show_target_selection(living_enemies,
			func(target): action_selected.emit(BattleAction.skill(player, skill, [target])),
			func(): unlock_ui(); enable_actions()
		)
	else:
		var targets = _get_skill_targets(skill)
		action_selected.emit(BattleAction.skill(player, skill, targets))

func _get_skill_targets(skill: Skill) -> Array[CharacterData]:
	var targets: Array[CharacterData] = []
	
	match skill.target:
		Skill.TargetType.SELF, Skill.TargetType.ALLY:
			targets.append(player)
		Skill.TargetType.ALL_ALLIES:
			targets = _living_heroes()
		Skill.TargetType.ENEMY:
			var living = _get_living_enemies()
			if not living.is_empty():
				targets.append(living[0])
		Skill.TargetType.ALL_ENEMIES:
			targets = _get_living_enemies()
	
	return targets

# === INVENTORY ===

func _on_inventory_item_selected(item: Item, target: CharacterData):
	var targets: Array[CharacterData] = []
	
	# Revive items (Hel's Tear): choose a knocked-out party member
	if item.consumable_type == Item.ConsumableType.REVIVE:
		var fallen = _fallen_heroes()
		if fallen.is_empty():
			add_combat_log("No one has fallen.", "gray")
			unlock_ui()
			enable_actions()
			return
		show_target_selection(fallen,
			func(t): action_selected.emit(BattleAction.item(player, item, [t])),
			func(): unlock_ui(); enable_actions()
		)
		return
	if item.target_type == Item.TargetType.ALLY and _living_heroes().size() > 1:
		show_target_selection(_living_heroes(),
			func(t): action_selected.emit(BattleAction.item(player, item, [t])),
			func(): unlock_ui(); enable_actions()
		)
		return
	if not target:
		match item.target_type:
			Item.TargetType.ALL_ENEMIES:
				targets = _get_living_enemies()
			Item.TargetType.ALL_ALLIES:
				targets = _living_heroes()
			_:
				targets.append(player)
	elif item.target_type == Item.TargetType.ALL_ALLIES:
		targets = _living_heroes()
	else:
		targets.append(target)
	
	action_selected.emit(BattleAction.item(player, item, targets))

# === TARGET SELECTION ===

func show_target_selection(targets: Array[CharacterData], on_selected: Callable, on_cancelled: Callable):
	if not target_selector:
		push_error("BattleUIController: No target selector")
		on_cancelled.call()
		return
	
	for connection in target_selector.target_selected.get_connections():
		target_selector.target_selected.disconnect(connection.callable)
	
	for connection in target_selector.target_cancelled.get_connections():
		target_selector.target_cancelled.disconnect(connection.callable)
	
	target_selector.target_selected.connect(func(target):
		on_selected.call(target)
		target_selector.hide()
	, CONNECT_ONE_SHOT)
	
	target_selector.target_cancelled.connect(func():
		on_cancelled.call()
		target_selector.hide()
	, CONNECT_ONE_SHOT)
	
	target_selector.show_target_selection(targets, "Select Target", false)

# === UI STATE ===

func enable_actions():
	if action_buttons:
		for btn in action_buttons.get_children():
			if btn is Button and not btn.is_queued_for_deletion():
				btn.disabled = btn.get_meta("stay_disabled", false)

func disable_actions():
	if action_buttons:
		for btn in action_buttons.get_children():
			if btn is Button:
				btn.disabled = true

## The command menu and its "X's Turn" header: only while a hero you control
## is choosing (hidden on enemy and Auto turns).
func set_commands_visible(on: bool) -> void:
	if action_buttons:
		action_buttons.visible = on
	if hud and hud.turn_slab:
		hud.turn_slab.visible = on

func lock_ui():
	ui_locked = true
	disable_actions()

func unlock_ui():
	ui_locked = false

## Hide the battle HUD (used before the post-battle dialog)
func hide_battle_ui():
	if action_buttons: action_buttons.hide()
	if player_info: player_info.hide()
	if enemy_scroll_container: enemy_scroll_container.hide()
	if log_panel: log_panel.hide()
	if hud: hud.hide()
	if combat_log: combat_log.hide()
	if combat_log_label: combat_log_label.hide()
	if combat_log_window: combat_log_window.hide()
	if turn_label: turn_label.hide()
	if xp_label: xp_label.hide()
	if wave_label: wave_label.hide()
	if floor_label: floor_label.hide()
	if dungeon_description_label: dungeon_description_label.hide()
	# built in code: party rows, turn timeline, Link gauge
	for n in [party_strip, timeline_label, link_label, challenge_label]:
		if n:
			n.hide()
