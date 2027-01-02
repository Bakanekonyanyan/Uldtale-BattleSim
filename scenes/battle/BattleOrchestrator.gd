# res://scenes/battle/BattleOrchestrator.gd
# Root script of Battle.tscn. Builds the battle components and runs the turn loop.
#
# The whole fight reads top-to-bottom in _run_battle_loop() / _run_turn():
#
#   loop until battle_over:
#       actor = turn_queue.current_actor()
#       TurnStartProcessor.run(actor)        -> CAN_ACT / STUNNED / DIED
#       player  -> wait for UI action  -> ActionExecutor.execute()
#       enemy   -> EnemyTurnPlanner     -> ActionExecutor.execute()
#       remote  -> wait for BattleNetworkSync (PvP)
#       BattleOutcomeHandler.handle_deaths() / check_battle_end()
#       turn_queue.advance()
#
# See scenes/battle/README.md for a map of every component.

extends Node

## Emitted for SceneManager. xp_gained == -1 means the player chose "Press On".
signal battle_completed(player_won: bool, xp_gained: int)

signal _player_turn_finished
signal _remote_turn_finished

# --- Scene nodes ---
var ui_controller: BattleUIController
var visual_manager: BattleVisualManager

# --- Components (created in start_battle) ---
var context: BattleContext
var combat_engine: CombatEngine
var turn_queue: TurnQueue
var turn_start: TurnStartProcessor
var action_executor: ActionExecutor
var enemy_planner: EnemyTurnPlanner
var outcome: BattleOutcomeHandler
var network_sync: BattleNetworkSync  # PvP only
var rules: BattleRules              # break, Link, intents, turn order (PvE)

# Expedition encounter for this battle (EncounterManager), and people waiting
# to join: [{side: "enemy"/"ally", chars, trigger: "round"/"victory", round, text}]
var encounter: Dictionary = {}
var _pending_joins: Array = []
var _encounter_joined: Array = []

# Player-input guards
var _awaiting_player_action: bool = false
var _action_in_progress: bool = false

# Read-only accessors used by BattleNetworkSync
var player: CharacterData:
	get: return context.player if context else null
var enemy: CharacterData:
	get: return context.enemies[0] if context and not context.enemies.is_empty() else null

func _ready():
	ui_controller = get_node_or_null("BattleUIController")
	visual_manager = get_node_or_null("BattleVisualManager")

	if not ui_controller:
		push_error("BattleOrchestrator: BattleUIController not found!")
		return
	if not visual_manager:
		push_error("BattleOrchestrator: BattleVisualManager not found!")
		return

	var camera = get_node_or_null("Camera2D")
	var player_container = visual_manager.get_node_or_null("PlayerSpriteContainer")
	var enemy_container = visual_manager.get_node_or_null("EnemySpriteContainer")
	if camera and player_container and enemy_container:
		visual_manager.initialize(camera, player_container, enemy_container)

	ui_controller.action_selected.connect(_on_player_action_selected)
	_area_backdrop()

## Explored areas fight in front of their own art; the Tower keeps the painted wave background.
func _area_backdrop() -> void:
	var loc := String(DungeonStateManager.current_location) if DungeonStateManager.exploring else ""
	var old := get_node_or_null("Sprite2D")
	if old:
		old.light_mask = 1 | BattleLighting.SCENERY_MASK   # a boss halo lights the painted Tower too
	var lit := BattleLighting.create(loc, visual_manager)
	add_child(lit)
	if visual_manager:
		lit.place_atmosphere(self, visual_manager)
	if loc == "":
		return
	var b := AreaBackdrop.for_location(loc)
	if b == null:
		return
	add_child(b)
	move_child(b, 0)
	if old:
		old.visible = false

# =============================================================
# PUBLIC SETUP API (called by SceneManager / ArenaLobby)
# =============================================================

func set_player(character: CharacterData) -> void:
	_ensure_context()
	context.player = character
	if character and character.is_player:
		character.set_meta("auto", bool(character.town_state.get("auto_battle", false)))   # your AUTO toggle, kept between fights
		character.calculate_secondary_attributes()   # an Overburdened pack (Packs) counts from the first swing

## An expedition encounter rolled for this wave (EncounterManager.roll).
func set_encounter(enc: Dictionary) -> void:
	encounter = enc

## Party members fighting beside the player (PartyManager).
func set_allies(ally_list: Array) -> void:
	_ensure_context()
	context.allies.clear()
	for a in ally_list:
		if a is CharacterData and a.is_alive():
			context.allies.append(a)

func set_enemies(enemy_list: Array[CharacterData]) -> void:
	_ensure_context()
	context.enemies = enemy_list
	for e in context.enemies:
		e.calculate_secondary_attributes()
	if DungeonStateManager.dungeon_active:
		RunState.apply_to_enemies(context.enemies)   # Omens / boons


## Last setup call for PvE - starts the battle on the next frames.
func set_dungeon_info(boss_fight: bool, wave: int, floor_num: int, max_floor: int, description: String) -> void:
	_ensure_context()
	context.set_dungeon_info(boss_fight, wave, floor_num, max_floor, description)
	call_deferred("_deferred_start_battle")

func setup_pvp_battle(local_player: CharacterData, remote_opponent: CharacterData) -> void:
	_ensure_context()
	context.is_pvp_mode = true
	context.player = local_player
	context.enemies = [remote_opponent]

	local_player.reset_for_new_battle()
	remote_opponent.reset_for_new_battle()
	if not remote_opponent.elemental_resistances:
		remote_opponent.elemental_resistances = ElementalResistanceManager.new(remote_opponent)
	remote_opponent.calculate_secondary_attributes()

	context.set_dungeon_info(false, 1, 1, 1, "Arena PvP Battle")
	call_deferred("start_battle")

## Called by BattleNetworkSync when the opponent finished their main action.
func finish_remote_turn() -> void:
	_remote_turn_finished.emit()

## Called by BattleNetworkSync when the match was decided on the other client.
func end_battle_from_network() -> void:
	if context:
		context.battle_over = true
	_awaiting_player_action = false
	if ui_controller:
		ui_controller.disable_actions()
	_remote_turn_finished.emit()
	_player_turn_finished.emit()

func _ensure_context() -> void:
	if not context:
		context = BattleContext.new()

func _deferred_start_battle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	start_battle()

# =============================================================
# BATTLE START
# =============================================================

func start_battle() -> void:
	Sound.music("boss" if context and context.is_boss_battle else "battle")
	if not context or context.battle_started:
		return
	if not _validate_setup():
		return
	context.battle_started = true

	Log.debug("battle", "BattleOrchestrator: Starting battle - %s vs %d enemies%s" % [
		context.player.name, context.enemies.size(), " (PvP)" if context.is_pvp_mode else ""
	])

	_build_components()
	_initialize_resources()
	_initialize_ui()
	_initialize_visuals()

	await get_tree().process_frame
	await get_tree().process_frame

	ui_controller.update_all_character_info()
	ui_controller.update_turn_display("Battle starting...")
	ui_controller.add_combat_log("Initiative order: " + turn_queue.describe_order(), "cyan")
	ui_controller.setup_player_actions(false, false)
	ui_controller.disable_actions()
	ui_controller.set_commands_visible(false)

	if not encounter.is_empty() and not context.is_pvp_mode:
		await _begin_encounter()
	if not context.is_pvp_mode:
		_bond_openers()
	if enemy_planner:
		enemy_planner.plan_all_intents()       # intents are visible from the first turn
		ui_controller.update_all_character_info()
	_start_challenge()

	_run_battle_loop()

# --- Wave challenges (WaveChallenges.gd) ---

## Companions in this battle: [[hero, npc dict], ...] (PersonalityManager voices).
# =============================================================
# ORDERS (talk to your companions)
# =============================================================

const ORDER_NAMES := {
	"": "Your call", "focus": "Follow my lead", "protect": "Protect me", "heal": "Heal up",
	"all_out": "Go all out", "conserve": "Save your strength",
}

## Give an order to every companion (free action, once per turn). They answer
## in their own voice; low rapport can mean grumbling, or ignoring you.
## Returns a short summary for the UI.
func give_order(order: String) -> String:
	if context == null or context.battle_over:
		return ""
	if context.get_meta("ordered_this_turn", false):
		return "You've already given an order this turn."
	context.set_meta("ordered_this_turn", true)
	var you: String = context.player.name.get_slice(" ", 0)
	ui_controller.say(context.player, _order_shout(order))
	var obeyed := 0
	var comps = _companions()
	for c in comps:
		var hero: CharacterData = c[0]
		var npc: Dictionary = c[1]
		if not hero.is_alive():
			continue
		var r := int(npc.get("rapport", 0))
		var refuse_chance := clampf(0.2 - r / 100.0, 0.0, 0.6) if r < 10 else 0.0
		var refused := RandomManager.randf() < refuse_chance
		if not refused:
			hero.set_meta("order", order)
			obeyed += 1
		var ctx_name := "order_grumble" if refused or r < 10 else "order_ok"
		var line := PersonalityManager.line(npc, ctx_name, context.player)
		if line == "":
			line = "Right." if not refused else "...No."
		await get_tree().create_timer(0.35).timeout
		ui_controller.say(hero, line)
	# hired hands without a personality file still follow orders
	for h in context.get_heroes():
		if h != context.player and h.is_alive() and not comps.any(func(c): return c[0] == h):
			h.set_meta("order", order)
			obeyed += 1
	ui_controller.refresh_orders()
	return "%s: %s (%d of %d)" % [you, ORDER_NAMES.get(order, order), obeyed, context.get_heroes().size() - 1]

func _on_order_chosen(order: String) -> void:
	var msg := await give_order(order)
	if msg != "":
		ui_controller.add_combat_log(msg, "gray")

func _order_shout(order: String) -> String:
	return {
		"": "Do what you think is best!", "focus": "Follow my lead - hit what I hit!",
		"protect": "Watch my back!", "heal": "Patch everyone up!",
		"all_out": "Everything you've got!", "conserve": "Save your strength!",
	}.get(order, "Listen up!")

func _companions() -> Array:
	var out: Array = []
	for h in context.get_heroes():
		if h != context.player:
			var n = PartyManager.npc_of(h, context.player)
			if not n.is_empty():
				out.append([h, n])
	return out

func _bark(hero: CharacterData, npc: Dictionary, ctx_name: String) -> void:
	var l = PersonalityManager.line(npc, ctx_name, context.player if context else null)
	if l != "":
		ui_controller.say(hero, l)

## Low HP and fallen-ally barks, once each per battle.
func _companion_barks() -> void:
	var comps = _companions()
	for c in comps:
		var h: CharacterData = c[0]
		if h.is_alive() and h.current_hp < h.max_hp * 0.3 and not h.get_meta("barked_low", false):
			h.set_meta("barked_low", true)
			_bark(h, c[1], "low_hp")
	for hero in context.get_heroes():
		if not hero.is_alive() and not hero.get_meta("mourned", false):
			hero.set_meta("mourned", true)
			var others = comps.filter(func(c): return c[0] != hero and c[0].is_alive())
			if not others.is_empty():
				var o = others[RandomManager.randi() % others.size()]
				_bark(o[0], o[1], "ally_down")

# --- Morale and memory (BattleBonds) ---

## Opening lines: companions and foes speak from what they remember; morale.
func _bond_openers() -> void:
	var summary := BattleBonds.morale_summary(context)
	if summary != "":
		ui_controller.add_combat_log(summary, "gray")
	for h in context.allies:
		var l := BattleBonds.companion_line(context.player, h)
		if l != "":
			ui_controller.say(h, l)
	for e in context.enemies:
		var f := BattleBonds.foe_line(context.player, e)
		if f != "":
			ui_controller.add_combat_log("%s: \"%s\"" % [e.name, f], "orange")

func _bonds_after_turn() -> void:
	var r := BattleBonds.after_turn(context)
	for l in r.log:
		ui_controller.add_combat_log(String(l), "orange")
	for h in r.fled:
		_flee(h)

## A companion breaks and runs: out of this fight and the rest of the expedition.
func _flee(h: CharacterData) -> void:
	context.allies.erase(h)
	turn_queue.leave(h)   # remove() alone lets rejoin_revived bring them back
	ui_controller.heroes.erase(h)
	PartyManager.allies.erase(h)
	ui_controller._create_party_strip()
	ui_controller.update_all_character_info()

func _start_challenge() -> void:
	if rules == null or context.is_pvp_mode:
		return
	var comps = _companions()
	for c in comps:   # personality: a Genki companion lifts the party's Link
		c[0].remove_meta("barked_low")
		c[0].remove_meta("mourned")
		var lk = PersonalityManager.mods_sum(c[1], "start_link")
		if lk > 0:
			rules.add_link(lk)
	context.player.remove_meta("mourned")
	if not comps.is_empty() and RandomManager.randf() < 0.6:
		var c = comps[RandomManager.randi() % comps.size()]
		_bark(c[0], c[1], "battle_start")
	if not DungeonStateManager.dungeon_active:
		return
	var wave_heal = RunState.add("wave_heal")   # boon: Second Wind
	if wave_heal > 0.0:
		for h in context.get_living_heroes():
			h.heal(int(round(h.max_hp * wave_heal)))
			h.current_mp = min(h.max_mp, h.current_mp + int(round(h.max_mp * wave_heal)))
		ui_controller.add_combat_log("Second Wind: your party recovers %d%% HP and MP." % int(round(wave_heal * 100)), "lime")
	rules.challenge = WaveChallenges.pick(context.is_boss_battle, context.enemies.size(), context.get_heroes().size())
	if not rules.challenge.is_empty():
		ui_controller.add_combat_log("[b]Challenge - %s:[/b] %s (bonus loot if you win)" % [rules.challenge.name, rules.challenge.description], "yellow")
	ui_controller.update_all_character_info()

func _finish_challenge(won: bool) -> void:
	if won:
		var comps = _companions().filter(func(c): return c[0].is_alive())
		if not comps.is_empty():
			var c = comps[RandomManager.randi() % comps.size()]
			_bark(c[0], c[1], "victory")
	if won and DungeonStateManager.dungeon_active:   # a rumoured Elite was beaten
		for e in context.enemies:
			if e.has_meta("rumour_id"):
				var line = RumorManager.claim(context.player, int(e.get_meta("rumour_id")), context.enemies)
				if line != "":
					ui_controller.add_combat_log(line, "lime")
	if rules == null or rules.challenge.is_empty() or not won:
		return
	if WaveChallenges.met(rules.challenge, rules.battle_stats()):
		var reward = WaveChallenges.roll_reward(context.current_floor, context.is_boss_battle, context.enemies)
		MomentumSystem.bank_rewards(reward)
		ui_controller.add_combat_log("[b]Challenge complete: %s![/b] +%d gold and materials banked with the wave's loot%s." % [
			rules.challenge.name, reward.currency, " (and gear!)" if not reward.equipment_instances.is_empty() else ""], "lime")
		GameEvents.challenge_completed.emit(String(rules.challenge.id))
		for l in BondManager.react(context.player, "challenge_done"):
			ui_controller.add_combat_log(l, "pink")
	else:
		ui_controller.add_combat_log("Challenge failed: %s." % rules.challenge.name, "gray")

func _validate_setup() -> bool:
	if not context.player:
		push_error("BattleOrchestrator: Missing player")
		return false
	if context.enemies.is_empty():
		push_error("BattleOrchestrator: No enemies")
		return false
	if not ui_controller:
		push_error("BattleOrchestrator: Missing UI")
		return false
	return true

func _build_components() -> void:
	combat_engine = CombatEngine.new()
	combat_engine.initialize_multi(context.player, context.enemies, context.allies)

	turn_queue = TurnQueue.new()
	turn_queue.initialize(context.player, context.enemies, context.allies)

	if context.is_pvp_mode:
		network_sync = BattleNetworkSync.new()
		network_sync.initialize(self, true)
	else:
		rules = BattleRules.new(context, turn_queue)
		enemy_planner = EnemyTurnPlanner.new()
		enemy_planner.initialize(context)

	if visual_manager and visual_manager.fx == null:
		visual_manager.fx = BattleFX.new()
		add_child(visual_manager.fx)
	if visual_manager:
		visual_manager.fx.setup(context, visual_manager, ui_controller)

	turn_start = TurnStartProcessor.new()
	turn_start.initialize(combat_engine, visual_manager, ui_controller, context, network_sync)

	action_executor = ActionExecutor.new()
	action_executor.initialize(combat_engine, visual_manager, ui_controller, context)

	outcome = BattleOutcomeHandler.new()
	outcome.initialize(combat_engine, visual_manager, ui_controller, turn_queue, context, self, network_sync)
	outcome.battle_ended.connect(func(won, xp):
		_finish_challenge(won)
		battle_completed.emit(won, xp))

func _initialize_resources() -> void:
	for c in context.get_heroes() + context.enemies:
		if c.current_sp == 0:
			c.current_sp = c.max_sp

func _initialize_ui() -> void:
	ui_controller.rules = rules
	ui_controller.turn_queue = turn_queue
	ui_controller.battle_context = context
	ui_controller.initialize_multi(context.player, context.enemies, context.allies)
	if not ui_controller.ally_auto_toggled.is_connected(_on_ally_auto_toggled):
		ui_controller.ally_auto_toggled.connect(_on_ally_auto_toggled)
	if not ui_controller.order_chosen.is_connected(_on_order_chosen):
		ui_controller.order_chosen.connect(_on_order_chosen)
	if not ui_controller.free_action_chosen.is_connected(_on_free_action):
		ui_controller.free_action_chosen.connect(_on_free_action)
		ui_controller.steal_chosen.connect(_on_steal)
	if not ui_controller.end_turn_requested.is_connected(_on_end_turn_requested):
		ui_controller.end_turn_requested.connect(_on_end_turn_requested)
	ui_controller.update_xp_display()
	ui_controller.update_debug_display()
	if context.is_pvp_mode:
		ui_controller.hide_dungeon_info()
	else:
		ui_controller.update_dungeon_info(context.current_wave, context.current_floor, context.dungeon_description)

func _initialize_visuals() -> void:
	if visual_manager:
		visual_manager.setup_player_sprite(context.player)
		visual_manager.setup_enemy_sprites(context.enemies)

# =============================================================
# TURN LOOP
# =============================================================

func _run_battle_loop() -> void:
	while not context.battle_over:
		await _check_joins("round")
		var actor := turn_queue.current_actor()
		if actor == null:
			break

		await _run_turn(actor)
		_after_turn(actor)
		_bonds_after_turn()
		# revived heroes rejoin the turn order
		for h in turn_queue.rejoin_revived():
			ui_controller.add_combat_log("%s is back in the fight!" % h.name, "lime")
			ui_controller.update_all_character_info()

		# an ambush waiting for the wave to end strikes now
		if context.get_living_enemies().is_empty() and not context.get_living_heroes().is_empty():
			await _check_joins("victory")
		if await outcome.check_battle_end():
			break
		turn_queue.advance()

	Log.debug("battle", "BattleOrchestrator: Battle loop finished")

func _run_turn(actor: CharacterData) -> void:
	var turn_no = turn_queue.begin_turn()
	var is_player_turn = turn_queue.is_hero(actor) if not context.is_pvp_mode else turn_queue.is_player(actor)
	Log.debug("battle", "BattleOrchestrator: Turn %d - %s" % [turn_no, actor.name])

	if network_sync:
		network_sync.on_turn_started(actor, is_player_turn)

	if rules:
		var recover = rules.on_turn_start(actor)
		if recover != "":
			ui_controller.add_combat_log(recover, "gray")
	if context.is_hero(actor) and actor == context.player:
		context.set_meta("ordered_this_turn", false)
	var start_result: TurnStartProcessor.Result = await turn_start.run(actor)
	match start_result:
		TurnStartProcessor.Result.DIED:
			await outcome.handle_deaths([actor])
			return
		TurnStartProcessor.Result.STUNNED:
			return

	if context.battle_over:
		return

	if Summons.is_summon(actor):
		await _run_summon_turn(actor)
	elif is_player_turn and actor.get_meta("auto", false) and not (actor == context.player and context.is_pvp_mode):
		await _run_auto_hero_turn(actor)
	elif is_player_turn:
		await _run_player_turn(actor)
	elif context.is_pvp_mode:
		await _run_remote_turn()
	else:
		await _run_enemy_turn(actor)

	ui_controller.disable_actions()
	ui_controller.set_commands_visible(false)   # back when a hero you control chooses

# --- Player ---

func _run_player_turn(actor: CharacterData = null) -> void:
	ui_controller.set_active_hero(actor if actor else context.player)
	if actor and actor != context.player:
		ui_controller.add_combat_log("%s's turn" % actor.name, "cyan")
	context.reset_turn_state()
	context.set_meta("attack_only", false)
	_awaiting_player_action = true
	_present_player_actions()
	await _player_turn_finished
	_awaiting_player_action = false

func _present_player_actions() -> void:
	ui_controller.setup_player_actions(context.item_action_used, context.main_action_taken)
	ui_controller.set_commands_visible(true)
	ui_controller.unlock_ui()
	ui_controller.enable_actions()
	# AUTO switched on mid-turn: the policy answers every prompt, the second
	# attack of a class that strikes twice included (it used to wait for you)
	var h: CharacterData = ui_controller.player
	if h and h.get_meta("auto", false) and _awaiting_player_action and not (h == context.player and context.is_pvp_mode):
		_auto_continue.call_deferred(h)

## Pick for a hero on AUTO during a turn that began under your control.
func _auto_continue(h: CharacterData) -> void:
	if not _awaiting_player_action or _action_in_progress or context.battle_over or ui_controller.player != h \
			or not h.get_meta("auto", false):
		return
	var action: BattleAction = AutoBattler.next_attack(h, context) if context.get_meta("attack_only", false) \
		else AutoBattler.hero_policy(h, context)
	if action == null:
		if context.get_meta("attack_only", false):
			_player_turn_finished.emit()   # no second target: the turn ends
		return
	ui_controller.lock_ui()
	ui_controller.action_selected.emit(action)

func _on_player_action_selected(action: BattleAction) -> void:
	if not _awaiting_player_action or _action_in_progress or context.battle_over:
		return
	if SpiritHost.forbids(action.actor, action.type):
		ui_controller.add_combat_log("The spirit inside %s won't allow that!" % action.actor.name, "orange")
		_present_player_actions()
		return
	if ClassMechanic.forbids(action.actor, action.type):
		ui_controller.add_combat_log("%s can't do that right now!" % action.actor.name, "orange")
		_present_player_actions()
		return
	if context.get_meta("attack_only", false) and action.type != BattleAction.ActionType.ATTACK and action.type != BattleAction.ActionType.ITEM:
		ui_controller.add_combat_log("Only another attack now - or end your turn.", "orange")
		_present_player_actions()
		return
	# "Follow my lead": companions go after what you last attacked
	if action.actor == context.player and action.targets.size() == 1 and action.targets[0] in context.enemies:
		context.set_meta("focus_target", action.targets[0])

	match action.type:
		BattleAction.ActionType.ITEM:
			await _handle_player_item(action)
		BattleAction.ActionType.ATTACK, BattleAction.ActionType.SKILL, BattleAction.ActionType.DEFEND, BattleAction.ActionType.UNISON:
			await _handle_player_main_action(action)
		_:
			_present_player_actions()

## Items are a free action: they don't end the turn, but only one per turn.
func _handle_player_item(action: BattleAction) -> void:
	if context.item_action_used:
		ui_controller.add_combat_log("You've already used an item this turn!", "red")
		_present_player_actions()
		return

	_action_in_progress = true
	ui_controller.disable_actions()

	var result: ActionExecutor.Outcome = await action_executor.execute(action)
	context.item_action_used = true
	if network_sync:
		network_sync.on_action_selected(action, result.result)

	await outcome.handle_deaths(result.dead)
	_action_in_progress = false

	if context.is_battle_decided():
		_player_turn_finished.emit()  # loop runs the victory/defeat sequence
	else:
		_present_player_actions()

## Attack / Skill / Defend - ends the player's turn.
func _handle_player_main_action(action: BattleAction) -> void:
	if context.main_action_taken:
		ui_controller.add_combat_log("You've already taken your action!", "red")
		_present_player_actions()
		return

	if action.type != BattleAction.ActionType.DEFEND:
		var needs_target = not (action.skill_data and action.skill_data.target == Skill.TargetType.ALL_ALLIES)
		if needs_target and action.targets.is_empty():
			ui_controller.add_combat_log("Error: No target", "red")
			_present_player_actions()
			return
		var reviving = action.skill_data and action.skill_data.type == Skill.SkillType.REVIVE
		if action.primary_target and not action.primary_target.is_alive() and not reviving:
			ui_controller.add_combat_log("Target already defeated!", "red")
			_present_player_actions()
			return

	_action_in_progress = true
	ui_controller.disable_actions()

	var result: ActionExecutor.Outcome = await action_executor.execute(action)
	context.main_action_taken = true
	if network_sync:
		network_sync.on_action_selected(action, result.result)

	await outcome.handle_deaths(result.dead)
	_action_in_progress = false
	# a class that strikes twice (ClassMechanic): the turn goes on after an attack
	if action.type == BattleAction.ActionType.ATTACK and ClassMechanic.note_attack(action.actor) \
			and action.actor.is_alive() and not context.is_battle_decided() and not context.battle_over:
		context.main_action_taken = false
		context.set_meta("attack_only", true)
		ui_controller.add_combat_log("%s can strike again." % action.actor.name, "cyan")
		ui_controller.update_all_character_info()
		_present_player_actions()
		return
	_player_turn_finished.emit()

## A class mechanic's free action (ClassMechanic): swap weapons, sheathe...
func _on_free_action(id: String) -> void:
	if not _awaiting_player_action or _action_in_progress or context.battle_over:
		return
	var actor: CharacterData = ui_controller.player
	var msg := ClassMechanic.do_free_action(actor, id)
	if msg != "":
		ui_controller.add_combat_log(msg, "cyan")
	ui_controller.update_all_character_info()
	_present_player_actions()

## Steal (BattleBonds): uses your action.
func _on_steal(target: CharacterData) -> void:
	if not _awaiting_player_action or _action_in_progress or context.battle_over or context.main_action_taken:
		return
	_action_in_progress = true
	ui_controller.disable_actions()
	var actor: CharacterData = ui_controller.player
	ui_controller.add_combat_log(BattleBonds.steal(actor, target), "gold")
	await get_tree().create_timer(0.4).timeout
	context.main_action_taken = true
	_action_in_progress = false
	ui_controller.update_all_character_info()
	_player_turn_finished.emit()

## After a won fight: beaten adventurers - help them up, take their purse, or walk away.
func aftermath() -> void:
	if context == null or context.is_pvp_mode or encounter.is_empty():
		return
	var npcs := BattleBonds.beaten_npcs(context, String(encounter.get("type", "")))
	if npcs.is_empty():
		return
	var pick := await EncounterManager.choice(self, "After the fight", BattleBonds.aftermath_text(npcs),
		[["spare", "Help them up"], ["humiliate", "Take their purse"], ["leave", "Walk away"]])
	for line in BattleBonds.aftermath(context.player, npcs, pick):
		ui_controller.add_combat_log(String(line), "gold")

func _on_end_turn_requested() -> void:
	if not _awaiting_player_action or _action_in_progress:
		return
	context.main_action_taken = true
	_player_turn_finished.emit()

# --- Rules bookkeeping after each turn ---

## Plan the next intents, bring in split-off enemies, refresh the HUD.
func _after_turn(actor: CharacterData) -> void:
	if not rules or not enemy_planner:
		return
	if not context.is_hero_side(actor):
		enemy_planner.plan_intent(actor)
	var spawned = rules.take_spawns()
	for c in spawned:
		if visual_manager:
			visual_manager.add_enemy_sprite(c)   # fragments: art, and a place in the row
		enemy_planner.add_enemy(c)
	if not spawned.is_empty():
		ui_controller._create_enemy_panels()
	enemy_planner.plan_all_intents()
	_companion_barks()
	ui_controller.update_all_character_info()

# --- Expedition encounters ---

func _begin_encounter() -> void:
	var r: Dictionary = await EncounterManager.begin(encounter, context.player, self)
	for line in r.get("log", []):
		ui_controller.add_combat_log(line, "gold")
	for a in r.get("allies_now", []):
		_join("ally", a)
	_pending_joins = r.get("pending", [])

## Bring in waiting encounter combatants whose trigger has come.
func _check_joins(trigger: String) -> void:
	for p in _pending_joins.duplicate():
		var due = p.trigger == trigger and (trigger != "round" or turn_queue.round_number >= int(p.get("round", 2)))
		if not due:
			continue
		_pending_joins.erase(p)
		ui_controller.add_combat_log(String(p.get("text", "")), "orange" if p.side == "enemy" else "lime")
		for c in p.chars:
			_join(p.side, c)
			var f := BattleBonds.foe_line(context.player, c) if p.side == "enemy" else ""
			if f != "":
				ui_controller.add_combat_log("%s: \"%s\"" % [c.name, f], "orange")
		if visual_manager:
			visual_manager.shake_and_flash_screen(0.2)
		await get_tree().create_timer(1.0).timeout

func _join(side: String, c: CharacterData) -> void:
	_encounter_joined.append(c)
	if side == "ally":
		context.allies.append(c)
		turn_queue.join(c, true)
		ui_controller.heroes.append(c)
		ui_controller._create_party_strip()
	else:
		context.enemies.append(c)
		turn_queue.join(c, false)
		if visual_manager:
			visual_manager.add_enemy_sprite(c)   # without one their plate sat in the top-left corner
		if enemy_planner:
			enemy_planner.add_enemy(c)
			enemy_planner.plan_intent(c)
		ui_controller._create_enemy_panels()
	ui_controller.update_all_character_info()

## Encounter consequences (called by BattleOutcomeHandler when the fight ends).
func finish_encounter(won: bool) -> void:
	if not context.is_pvp_mode:
		for line in BattleBonds.finish(context):
			ui_controller.add_combat_log(line, "orange")
	if encounter.is_empty():
		return
	for line in EncounterManager.finish(encounter, context.player, won, _encounter_joined):
		ui_controller.add_combat_log(line, "gold")
	encounter = {}

# --- Party member on Auto ---

func _on_ally_auto_toggled(ally: CharacterData, auto: bool) -> void:
	ally.set_meta("auto", auto)
	if ally == context.player:
		context.player.town_state["auto_battle"] = auto   # your own AUTO, kept for the next fight
	else:
		PartyManager.set_auto(ally, auto)
	# flipping it during their own turn hands the turn over right away
	if auto and _awaiting_player_action and ui_controller.player == ally and not _action_in_progress:
		_auto_continue(ally)

func _run_auto_hero_turn(ally: CharacterData) -> void:
	ui_controller.set_active_hero(ally)
	ui_controller.update_turn_display("%s is acting..." % ally.name)
	await get_tree().create_timer(0.7).timeout
	if not ally.is_alive() or context.is_battle_decided():
		return
	var action = AutoBattler.hero_policy(ally, context)
	if not action:
		return
	if ally.has_meta("temperament_bark"):   # e.g. a coward freezing up
		ui_controller.add_combat_log(String(ally.get_meta("temperament_bark")), "orange")
		ally.remove_meta("temperament_bark")
	if action.type == BattleAction.ActionType.UNISON:
		ui_controller.add_combat_log("%s calls the party together!" % ally.name, "gold")
	var result: ActionExecutor.Outcome = await action_executor.execute(action, true)
	await outcome.handle_deaths(result.dead)
	# a class that strikes twice (ClassMechanic) keeps going after an attack
	while action and action.type == BattleAction.ActionType.ATTACK and not context.battle_over:
		action = AutoBattler.follow_up_attack(ally, context)
		if action == null:
			break
		await get_tree().create_timer(0.4).timeout
		result = await action_executor.execute(action, true)
		await outcome.handle_deaths(result.dead)

# --- Summons (Summons.gd) ---

func _run_summon_turn(s: CharacterData) -> void:
	ui_controller.update_turn_display("%s is acting..." % s.name)
	await get_tree().create_timer(0.5).timeout
	if not s.is_alive() or context.is_battle_decided():
		return
	var action = Summons.choose_action(s, context)
	if not action:
		return
	var result: ActionExecutor.Outcome = await action_executor.execute(action, true)
	await outcome.handle_deaths(result.dead)

# --- Enemy (PvE) ---

func _run_enemy_turn(enemy_character: CharacterData) -> void:
	ui_controller.add_combat_log("%s's turn" % enemy_character.name, "red")
	ui_controller.update_turn_display("%s is acting..." % enemy_character.name)

	await get_tree().create_timer(1.0).timeout

	if not enemy_character.is_alive() or context.get_living_heroes().is_empty():
		return

	var action = enemy_planner.take_intent(enemy_character)   # what its intent showed
	if not action:
		return

	var result: ActionExecutor.Outcome = await action_executor.execute(action, true)
	await outcome.handle_deaths(result.dead)

# --- Remote opponent (PvP) ---

func _run_remote_turn() -> void:
	ui_controller.add_combat_log("Opponent's turn", "red")
	ui_controller.update_turn_display("Waiting for opponent...")
	await _remote_turn_finished
