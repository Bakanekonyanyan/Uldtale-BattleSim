# res://tests/smoke/battle_runs.gd
# Full battles auto-played through Battle.tscn, encounters mid-expedition, leaks, the data registry.
# Part of the smoke test (tests/battle_smoke_test.gd): each part extends the one
# before it, so every check can call the shared helpers directly.
extends "res://tests/smoke/signature_checks.gd"

func _battle_run(label: String, enemy_count: int, boss: bool, player_hp: int) -> void:
	print("=== BATTLE: ", label)
	var player = make_player(player_hp)
	var enemies: Array[CharacterData] = []
	if boss:
		enemies.append(EnemyFactory.create_boss(1, 1, 0))
	else:
		for i in range(enemy_count):
			enemies.append(EnemyFactory.create_enemy(1, 1, 1))

	var kills_seen_before := kills_seen
	var battle = load("res://scenes/battle/Battle.tscn").instantiate()
	get_tree().root.add_child(battle)

	var completed := [false, false, 0, 0]  # done, won, xp, count
	battle.battle_completed.connect(func(won, xp):
		completed[0] = true; completed[1] = won; completed[2] = xp; completed[3] += 1)

	battle.set_player(player)
	battle.set_enemies(enemies)
	battle.set_dungeon_info(boss, 1, 1, 5, "Smoke test")

	var defended_turns := 0
	var stale_defense := false
	var actions := 0
	var frames := 0
	while not completed[0] and frames < 60000:
		frames += 1
		await get_tree().process_frame

		# Auto-click the post-battle dialog
		for child in battle.get_children():
			if child.has_signal("take_breather_selected") and not child.has_meta("clicked"):
				child.set_meta("clicked", true)
				child.take_breather_selected.emit()

		if battle.get("_awaiting_player_action") and not battle.get("_action_in_progress") and not battle.context.main_action_taken:
			if player.is_defending:
				stale_defense = true  # defend should have been reset at turn start
			var living = battle.context.get_living_enemies()
			if living.is_empty():
				continue
			var action: BattleAction
			var skill_to_use: Skill = null
			for sn in player.skills:
				var sk: Skill = player.get_skill_instance(sn)
				if sk.type == Skill.SkillType.DAMAGE and player.get_skill_cooldown(sn) == 0 and sk.can_afford(player):
					skill_to_use = sk
			if actions % 4 == 3:
				action = BattleAction.defend(player)
				defended_turns += 1
			elif actions % 4 == 1 and skill_to_use:
				var tg: Array = living if skill_to_use.target == Skill.TargetType.ALL_ENEMIES else [living[0]]
				action = BattleAction.skill(player, skill_to_use, tg)
			else:
				action = BattleAction.attack(player, living[0])
			actions += 1
			battle.ui_controller.action_selected.emit(action)

	check(completed[0], "%s: battle completed (frames=%d, player actions=%d)" % [label, frames, actions])
	check(completed[3] == 1, "%s: battle_completed emitted exactly once (%d)" % [label, completed[3]])
	if player_hp == -2:
		check(completed[1] and completed[2] > 0, "%s: player won with XP reward via breather (xp=%d)" % [label, completed[2]])
	if player_hp == 1:
		check(not completed[1], "%s: player lost" % label)
	else:
		check(completed[1] == player.is_alive(), "%s: result matches player state (won=%s)" % [label, completed[1]])
	check(not stale_defense, "%s: defend stance never carried into the next player turn" % label)
	if completed[1]:
		check(kills_seen_before + enemies.size() == kills_seen,
			"%s: GameEvents.enemy_killed fired once per enemy (%d)" % [label, kills_seen - kills_seen_before])
	battle.queue_free()
	await get_tree().process_frame

## A real Battle.tscn fight with two companions: one you control, one on Auto.
func _party_battle_run() -> void:
	print("=== BATTLE: party of 3")
	var player = make_player(-2)
	var manual = AutoBattler.build_hero({"name": "Ally Manual", "race": "Hume", "cls": "Cleric", "level": 5, "gear_floor": 3, "branch": 0})
	var auto = AutoBattler.build_hero({"name": "Ally Auto", "race": "Durgar", "cls": "Berserker", "level": 5, "gear_floor": 3, "branch": 0})
	auto.set_meta("auto", true)
	for a in [manual, auto]:
		a.inventory = player.inventory
	var g = EnemyGroup.new()
	g.ally_count = 2
	EnemyFactory.set_location("the_dungeon")
	g.initialize(1, 3, false)
	var enemies: Array[CharacterData] = g.enemies
	var kills_before := kills_seen
	var battle = load("res://scenes/battle/Battle.tscn").instantiate()
	get_tree().root.add_child(battle)
	var done := [false, false]
	battle.battle_completed.connect(func(won, _xp): done[0] = true; done[1] = won)
	battle.set_player(player)
	battle.set_allies([manual, auto])
	battle.set_enemies(enemies)
	battle.set_dungeon_info(false, 3, 1, 5, "Party smoke test")
	# orders: once per turn, set on the companions, "focus" retargets their attacks
	for _i in range(30):
		await get_tree().process_frame
	var said = await battle.give_order("focus")
	check(said != "" and manual.get_meta("order", "") == "focus" and auto.get_meta("order", "") == "focus", "orders reach the companions (%s)" % said)
	check((await battle.give_order("protect")).contains("already"), "one order per turn")
	var living_now = battle.context.get_living_enemies()
	if living_now.size() >= 2:
		battle.context.set_meta("focus_target", living_now[1])
		var act = AutoBattler.hero_policy(auto, battle.context)
		check(act != null and (act.targets[0] == living_now[1] or act.targets[0] in battle.context.get_heroes() or act.type == BattleAction.ActionType.DEFEND), "'Follow my lead' points the companion at your target")
	for h in [manual, auto]:
		h.remove_meta("order")
	var acted := {}
	var frames := 0
	var auto_mine := false
	while not done[0] and frames < 90000:
		frames += 1
		await get_tree().process_frame
		for child in battle.get_children():
			if child.has_signal("take_breather_selected") and not child.has_meta("clicked"):
				child.set_meta("clicked", true)
				child.take_breather_selected.emit()
		if battle.get("_awaiting_player_action") and not battle.get("_action_in_progress") and not battle.context.main_action_taken:
			var who: CharacterData = battle.ui_controller.player
			if who == auto:
				auto_mine = true   # an Auto ally should never wait for input
			var living = battle.context.get_living_enemies()
			if living.is_empty():
				continue
			acted[who.name] = acted.get(who.name, 0) + 1
			battle.ui_controller.action_selected.emit(BattleAction.attack(who, living[0]))
		elif battle.get("turn_queue") and battle.turn_queue.current_actor() == auto:
			acted["auto"] = 1
	check(done[0], "party battle completed (frames=%d)" % frames)
	check(acted.get(player.name, 0) > 0 and acted.get("Ally Manual", 0) > 0, "you act for yourself and for the manual companion (%s)" % str(acted))
	check(not auto_mine and acted.has("auto"), "the Auto companion acts on its own")
	check(enemies.size() == 4 or enemies.size() >= 3, "a party of 3 faces a bigger wave (%d enemies)" % enemies.size())
	var heroes_alive = [player, manual, auto].any(func(h): return h.is_alive())
	check(done[1] == heroes_alive, "party result matches the heroes' state (won=%s)" % done[1])
	if done[1]:
		check(kills_seen - kills_before == enemies.size(), "only enemies count as kills (%d)" % (kills_seen - kills_before))
		check([player, manual, auto].all(func(h): return h.current_hp > 0), "knocked-out heroes get back up after a win")
	battle.queue_free()
	await get_tree().process_frame

## A real Battle.tscn wave with an encounter: someone joins mid-battle or
## after the wave's enemies fall.
func _encounter_battle_run(type: String, mode: String) -> void:
	print("=== BATTLE: encounter ", type, " ", mode)
	var player = make_player(-2)
	player.name = "ZZ_SmokeTest_EncB"
	DungeonStateManager.active_player = player
	var npc: Dictionary = AdventurerManager.active(player)[0]
	npc.status = "idle"
	var enemies: Array[CharacterData] = [EnemyFactory.create_enemy(1, 1, 2), EnemyFactory.create_enemy(1, 1, 2)]
	var battle = load("res://scenes/battle/Battle.tscn").instantiate()
	get_tree().root.add_child(battle)
	var done := [false, false]
	battle.battle_completed.connect(func(won, _xp): done[0] = true; done[1] = won)
	battle.set_player(player)
	battle.set_enemies(enemies)
	battle.set_encounter({"type": type, "npc_id": int(npc.id), "location": "the_dungeon", "mode": mode, "round": 2})
	battle.set_dungeon_info(false, 2, 1, 5, "Encounter smoke test")
	EncounterManager.auto_choice = "humiliate"   # the after-fight choice (BattleBonds.aftermath)
	var frames := 0
	var joined_at_round := -1
	var n0 = enemies.size()
	while not done[0] and frames < 90000:
		frames += 1
		await get_tree().process_frame
		for child in battle.get_children():
			if child.has_signal("take_breather_selected") and not child.has_meta("clicked"):
				child.set_meta("clicked", true)
				child.take_breather_selected.emit()
		if joined_at_round < 0 and battle.get("_encounter_joined") and not battle._encounter_joined.is_empty():
			joined_at_round = battle.turn_queue.round_number
		if battle.get("_awaiting_player_action") and not battle.get("_action_in_progress") and not battle.context.main_action_taken:
			var living = battle.context.get_living_enemies()
			if living.is_empty():
				continue
			battle.ui_controller.action_selected.emit(BattleAction.attack(battle.ui_controller.player, living[0]))
	check(done[0], "%s/%s: battle completed (frames=%d)" % [type, mode, frames])
	check(joined_at_round >= 0, "%s/%s: they joined the fight (round %d)" % [type, mode, joined_at_round])
	if type == "saboteur":
		check(battle.context.enemies.size() == n0 + 1, "%s/%s: the saboteur fought on the enemy side" % [type, mode])
		if done[1]:
			check(npc.status == "injured" and int(npc.rivalry) > 0, "%s/%s: a beaten saboteur limps off injured" % [type, mode])
			check(MemoryManager.about_of(npc, "you").any(func(m): return m.kind == "shamed_me"), "%s/%s: and you took their purse (the after-fight choice)" % [type, mode])
	else:
		check(battle.context.allies.size() == 1 and battle.context.allies[0].has_meta("npc_id"), "helper/mid: they fought on your side")
	EncounterManager.auto_choice = ""
	battle.queue_free()
	await get_tree().process_frame

## A real clan battle: your clan's rivals bar the way after the wave (never in town).
func _clan_battle_run() -> void:
	print("=== BATTLE: clan battle")
	var player = make_player(-2)
	player.name = "ZZ_SmokeTest_Clan"
	DungeonStateManager.active_player = player
	var roster: Array = AdventurerManager.active(player)
	for n in roster:
		n.status = "idle"
	var mine = {"id": 901, "name": "Smoke Wardens", "motto": "", "leader": Clans.YOU, "player_led": true, "sub": int(roster[0].id), "members": [int(roster[0].id)], "founded": 1, "rival": 902, "glory": 0}
	var theirs = {"id": 902, "name": "Smoke Raiders", "motto": "", "leader": int(roster[1].id), "sub": int(roster[2].id), "members": [int(roster[1].id), int(roster[2].id)], "founded": 1, "rival": 901, "glory": 0}
	Clans.all(player).append_array([mine, theirs])
	player.town_state["clan"] = 901
	EncounterManager.auto_choice = "fight"
	var enemies: Array[CharacterData] = [EnemyFactory.create_enemy(1, 1, 2)]
	var battle = load("res://scenes/battle/Battle.tscn").instantiate()
	get_tree().root.add_child(battle)
	var done := [false, false]
	battle.battle_completed.connect(func(won, _xp): done[0] = true; done[1] = won)
	battle.set_player(player)
	battle.set_enemies(enemies)
	battle.set_encounter({"type": "clan_battle", "npc_id": int(roster[1].id), "others": [int(roster[2].id)], "clan": 902, "location": "the_dungeon"})
	battle.set_dungeon_info(false, 2, 1, 5, "Clan battle smoke test")
	var frames := 0
	while not done[0] and frames < 90000:
		frames += 1
		await get_tree().process_frame
		for child in battle.get_children():
			if child.has_signal("take_breather_selected") and not child.has_meta("clicked"):
				child.set_meta("clicked", true)
				child.take_breather_selected.emit()
		if battle.get("_awaiting_player_action") and not battle.get("_action_in_progress") and not battle.context.main_action_taken:
			var living = battle.context.get_living_enemies()
			if living.is_empty():
				continue
			battle.ui_controller.action_selected.emit(BattleAction.attack(battle.ui_controller.player, living[0]))
	EncounterManager.auto_choice = ""
	check(done[0], "clan battle: completed (frames=%d)" % frames)
	check(battle.context.enemies.size() == 3, "clan battle: both rivals took the field after the wave (%d enemies)" % battle.context.enemies.size())
	if done[1]:
		check(int(mine.glory) > 0 and String(roster[1].status) == "injured", "clan battle: a win brings your clan glory (%d)" % int(mine.glory))
	Clans.all(player).clear()
	player.town_state.erase("clan")
	battle.queue_free()
	await get_tree().process_frame

## Bounty hunters come for a Wanted player: a real battle (Outlaw.gd).
func _bounty_hunter_run() -> void:
	print("=== BATTLE: bounty hunters")
	var player = make_player(-2)
	player.name = "ZZ_SmokeTest_Hunted"
	DungeonStateManager.active_player = player
	var roster: Array = AdventurerManager.active(player)
	for n in roster:
		n.status = "idle"
	Outlaw.st(player).notoriety = 40.0
	EncounterManager.auto_choice = "fight"
	var enemies: Array[CharacterData] = [EnemyFactory.create_enemy(1, 1, 2)]
	var battle = load("res://scenes/battle/Battle.tscn").instantiate()
	get_tree().root.add_child(battle)
	var done := [false, false]
	battle.battle_completed.connect(func(won, _xp): done[0] = true; done[1] = won)
	battle.set_player(player)
	battle.set_enemies(enemies)
	battle.set_encounter({"type": "bounty_hunter", "npc_id": int(roster[0].id), "others": [int(roster[1].id)], "location": "the_dungeon"})
	battle.set_dungeon_info(false, 2, 1, 5, "Bounty hunter smoke test")
	var frames := 0
	while not done[0] and frames < 90000:
		frames += 1
		await get_tree().process_frame
		for child in battle.get_children():
			if child.has_signal("take_breather_selected") and not child.has_meta("clicked"):
				child.set_meta("clicked", true)
				child.take_breather_selected.emit()
		if battle.get("_awaiting_player_action") and not battle.get("_action_in_progress") and not battle.context.main_action_taken:
			var living = battle.context.get_living_enemies()
			if living.is_empty():
				continue
			battle.ui_controller.action_selected.emit(BattleAction.attack(battle.ui_controller.player, living[0]))
	EncounterManager.auto_choice = ""
	check(done[0], "bounty hunters: completed (frames=%d)" % frames)
	check(battle.context.enemies.size() == 3, "bounty hunters: both hunters took the field after the wave (%d enemies)" % battle.context.enemies.size())
	if done[1]:
		check(Outlaw.notoriety(player) > 40.0 and String(roster[0].status) == "injured", "bounty hunters: beating them hurts them, and the bounty goes up")
		check(MemoryManager.about_of(roster[0], "you").any(func(m): return m.kind == "made_peace"), "bounty hunters: after the fight you chose - and helped them up (auto)")
	player.town_state.erase("outlaw")
	battle.queue_free()
	await get_tree().process_frame

## A companion at the end of their nerve breaks and runs, for real (BattleBonds).
func _morale_run() -> void:
	print("=== BATTLE: morale breaks")
	var player = make_player(-2)
	DungeonStateManager.active_player = player
	var n: Dictionary = AdventurerManager.active(player)[0]
	n.status = "party"
	n.rapport = -60
	n.traits = ["cowardly"]
	var ally = AutoBattler.build_hero(n)
	ally.set_meta("npc_id", int(n.id))
	ally.set_meta("auto", true)
	ally.inventory = player.inventory
	PartyManager.allies.clear()
	PartyManager.allies.append(ally)
	var mc = BattleBonds._mc()
	var keep = [float(mc.flee_chance), float(mc.flee_hp)]
	mc["flee_chance"] = 5.0
	mc["flee_hp"] = 1.1
	var g = EnemyGroup.new()
	EnemyFactory.set_location("the_dungeon")
	g.initialize(1, 3, false)
	var enemies: Array[CharacterData] = g.enemies
	var battle = load("res://scenes/battle/Battle.tscn").instantiate()
	get_tree().root.add_child(battle)
	var done := [false, false]
	battle.battle_completed.connect(func(won, _xp): done[0] = true; done[1] = won)
	battle.set_player(player)
	battle.set_allies([ally])
	battle.set_enemies(enemies)
	battle.set_dungeon_info(false, 2, 1, 5, "Morale smoke test")
	var stole := false
	var frames := 0
	while not done[0] and frames < 90000:
		frames += 1
		await get_tree().process_frame
		for child in battle.get_children():
			if child.has_signal("take_breather_selected") and not child.has_meta("clicked"):
				child.set_meta("clicked", true)
				child.take_breather_selected.emit()
		if battle.get("_awaiting_player_action") and not battle.get("_action_in_progress") and not battle.context.main_action_taken:
			var living = battle.context.get_living_enemies()
			if living.is_empty():
				continue
			if not stole and battle.ui_controller.player == player:
				stole = true
				await battle._on_steal(living[0])
				continue
			battle.ui_controller.action_selected.emit(BattleAction.attack(battle.ui_controller.player, living[0]))
	mc["flee_chance"] = keep[0]
	mc["flee_hp"] = keep[1]
	check(done[0], "morale: the battle finished (frames=%d)" % frames)
	check(not ally in battle.context.allies and not ally in PartyManager.allies, "morale: a Breaking companion ran - gone for the rest of the expedition")
	check(not ally in battle.turn_queue.heroes and not ally in battle.turn_queue.queue, "morale: and out of the turn order for good (never rejoined)")
	check(MemoryManager.about_of(player, MemoryManager.key_npc(n)).any(func(m): return m.kind == "abandoned_me"), "morale: and you remember it")
	check(stole and battle.context.enemies.any(func(e): return e.has_meta("bb_stolen_from")), "steal: a real Steal in battle uses your turn")
	PartyManager.allies.clear()
	battle.queue_free()
	await get_tree().process_frame

## A wanted adventurer, brought in for real (Outlaw.gd).
func _outlaw_run() -> void:
	print("=== BATTLE: wanted outlaw")
	var player = make_player(-2)
	player.name = "ZZ_SmokeTest_Warden"
	DungeonStateManager.active_player = player
	var roster: Array = AdventurerManager.active(player)
	for n in roster:
		n.status = "idle"
	var o: Dictionary = roster[0]
	o.level = 1
	o["outlaw_notoriety"] = 30.0
	Outlaw.warrants(player).append({"npc": int(o.id), "posted": 1, "reward": 400})
	EncounterManager.auto_choice = "fight"
	var enemies: Array[CharacterData] = [EnemyFactory.create_enemy(1, 1, 2)]
	var battle = load("res://scenes/battle/Battle.tscn").instantiate()
	get_tree().root.add_child(battle)
	var done := [false, false]
	battle.battle_completed.connect(func(won, _xp): done[0] = true; done[1] = won)
	battle.set_player(player)
	battle.set_enemies(enemies)
	battle.set_encounter({"type": "outlaw", "npc_id": int(o.id), "location": "the_dungeon"})
	battle.set_dungeon_info(false, 2, 1, 5, "Outlaw smoke test")
	var frames := 0
	while not done[0] and frames < 90000:
		frames += 1
		await get_tree().process_frame
		for child in battle.get_children():
			if child.has_signal("take_breather_selected") and not child.has_meta("clicked"):
				child.set_meta("clicked", true)
				child.take_breather_selected.emit()
		if battle.get("_awaiting_player_action") and not battle.get("_action_in_progress") and not battle.context.main_action_taken:
			var living = battle.context.get_living_enemies()
			if living.is_empty():
				continue
			battle.ui_controller.action_selected.emit(BattleAction.attack(battle.ui_controller.player, living[0]))
	EncounterManager.auto_choice = ""
	check(done[0], "outlaw: completed (frames=%d)" % frames)
	check(battle.context.enemies.size() == 2, "outlaw: they made a stand after the wave (%d enemies)" % battle.context.enemies.size())
	if done[1]:
		check(String(o.status) == "jailed" and Outlaw.warrant_for(player, o).is_empty(), "outlaw: beaten and brought in to the cells")
	player.town_state.erase("outlaw")
	battle.queue_free()
	await get_tree().process_frame

## The Breather reward screen shows the level-up screen when XP levels you.
func _levelup_on_breather_check() -> void:
	var p = make_player(-2)
	p.name = "ZZ_SmokeTest_Lvl"
	var lv = p.level
	var rs = load("res://scenes/RewardScene.tscn").instantiate()
	rs.set_player_character(p)
	rs.set_rewards({"currency": 10, "equipment_instances": []})
	rs.set_xp_gained(LevelSystem.calculate_xp_for_level(p.level) + 5)
	get_tree().root.add_child(rs)
	await get_tree().process_frame
	var watcher := [false]
	var timer = get_tree().create_timer(0.5)
	timer.timeout.connect(func():
		for n in rs.find_children("*", "Control", true, false):
			if n.has_signal("level_up_complete"):
				watcher[0] = true
				n.level_up_complete.emit())
	await rs._add_auto_rewards()
	check(p.level > lv and watcher[0], "a Breather level-up shows the level-up screen (level %d -> %d)" % [lv, p.level])
	rs.queue_free()
	await get_tree().process_frame

## Characters must be freed once nothing uses them (docs/CODE_AUDIT.md L1/L2).
func _leak_checks() -> void:
	var refs: Array = []
	for i in 20:
		refs.append(weakref(EnemyFactory.create_enemy(1, 3, 2)))
	for i in 5:
		refs.append(weakref(AutoBattler.build_hero({"name": "T", "race": "Hume", "cls": "Cleric", "level": 6, "gear_floor": 3, "branch": 0})))
	var a = EnemyFactory.create_enemy(1, 2, 1)
	var b = CharacterFactory.create_character("B", "Hume", "Paladin", true)
	a.last_attacker = b
	b.last_attacker = a
	refs.append(weakref(a)); refs.append(weakref(b))
	a = null; b = null
	var alive = refs.filter(func(w): return w.get_ref() != null).size()
	check(alive == 0, "released enemies, heroes and duelling pairs are freed (%d of %d still alive)" % [alive, refs.size()])
	var hb = AutoBattler.build_hero({"name": "T", "race": "Hume", "cls": "Paladin", "level": 6, "gear_floor": 3, "branch": 0})
	var foes: Array[CharacterData] = [EnemyFactory.create_enemy(1, 2, 3), EnemyFactory.create_enemy(1, 2, 3)]
	var wrefs = [weakref(hb), weakref(foes[0]), weakref(foes[1])]
	AutoBattler.fight(hb, foes, 2, false)
	hb = null
	foes = []
	check(wrefs.all(func(w): return w.get_ref() == null), "a full battle with intents, breaks and Link leaves nothing behind")
	var e = EnemyFactory.create_enemy(1, 1, 1)
	check(e.status_manager.character == e and e.talents.character == e, "managers still reach their character through the weak reference")

## DataRegistry: each data file parsed once and shared; reload re-reads it.
func _data_registry_checks() -> void:
	var a = DataRegistry.get_data("classes")
	check(a is Dictionary and a.has("playable") and is_same(a, DataRegistry.get_data("classes")) and is_same(a, EnemyFactory.classes), "classes.json is parsed once and shared")
	DataRegistry.reload("combos")
	check(Combos.all().size() > 0, "a reloaded file is read again on next use")
	var src = ""
	for f in ["res://scripts/autoload/EnemyFactory.gd", "res://scripts/factories/CharacterFactory.gd", "res://scripts/autoload/ItemManager.gd", "res://scripts/resources/TalentManager.gd"]:
		src += FileAccess.get_file_as_string(f)
	check(not src.contains("FileAccess.open(\"res://data"), "core systems load data only through DataRegistry")

## A real shadow job: a crew comes for you after the wave; beat them for a shadow rank.
func _shadow_job_run() -> void:
	print("=== BATTLE: shadow job")
	var player = make_player(-2)
	player.name = "ZZ_SmokeTest_Shadow"
	DungeonStateManager.active_player = player
	var roster: Array = AdventurerManager.active(player)
	for n in roster:
		n.status = "idle"
	Underworld.st(player).marks = 20.0
	Underworld.take_job(player)
	EncounterManager.auto_choice = "fight"
	var enemies: Array[CharacterData] = [EnemyFactory.create_enemy(1, 1, 2)]
	var battle = load("res://scenes/battle/Battle.tscn").instantiate()
	get_tree().root.add_child(battle)
	var done := [false, false]
	battle.battle_completed.connect(func(won, _xp): done[0] = true; done[1] = won)
	battle.set_player(player)
	battle.set_enemies(enemies)
	battle.set_encounter({"type": "shadow_job", "npc_id": int(roster[0].id), "others": [int(roster[1].id)], "location": "the_dungeon"})
	battle.set_dungeon_info(false, 3, 1, 5, "Shadow job smoke test")
	var frames := 0
	while not done[0] and frames < 90000:
		frames += 1
		await get_tree().process_frame
		for child in battle.get_children():
			if child.has_signal("take_breather_selected") and not child.has_meta("clicked"):
				child.set_meta("clicked", true)
				child.take_breather_selected.emit()
		if battle.get("_awaiting_player_action") and not battle.get("_action_in_progress") and not battle.context.main_action_taken:
			var living = battle.context.get_living_enemies()
			if living.is_empty():
				continue
			battle.ui_controller.action_selected.emit(BattleAction.attack(battle.ui_controller.player, living[0]))
	EncounterManager.auto_choice = ""
	check(done[0], "shadow job: completed (frames=%d)" % frames)
	check(battle.context.enemies.size() == 3, "shadow job: the crew took the field after the wave (%d enemies)" % battle.context.enemies.size())
	if done[1]:
		check(Underworld.shadow_rank(player) == "Cutpurse" and Underworld.shadow_job(player).is_empty(), "shadow job: beat the crew, a Cutpurse now")
	player.town_state.erase("outlaw")
	battle.queue_free()
	await get_tree().process_frame
