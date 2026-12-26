# res://tests/battle_shot.gd
# A real party battle (you + 2 companions vs a wave), auto-played, with
# screenshots of the battle screen along the way - for checking how combat
# looks and feels. Needs a display:
#   godot res://tests/battle_shot.tscn
# Prints "SHOT|<file>" per screenshot (user://battle_shots/) and "SHOT DONE".
extends Node

var shots := 0
var battle: Node

func _ready() -> void:
	await get_tree().process_frame
	RandomManager.seed = 77
	seed(77)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://battle_shots"))
	var player = CharacterFactory.create_character("Mira", "Hume", "Paladin", true)
	player.level_up_many(6) if player.has_method("level_up_many") else null
	for id in ["short_sword", "plate_armor", "buckler"]:   # geared like the allies (floor 3)
		var it = ItemManager.create_equipment_for_floor(id, 3)
		if it:
			player.inventory.add_item(it, 1)
			player.equip_item(it)
	player.current_hp = player.max_hp
	player.current_mp = player.max_mp
	player.current_sp = player.max_sp
	var ally1 = AutoBattler.build_hero({"name": "Kara", "race": "Felis", "cls": "Cleric", "level": 7, "gear_floor": 3, "branch": 0})
	var ally2 = AutoBattler.build_hero({"name": "Dao", "race": "Durgar", "cls": "Berserker", "level": 7, "gear_floor": 3, "branch": 0})
	var roster: Array = AdventurerManager.state(player).list
	for i in range(2):
		var a: CharacterData = [ally1, ally2][i]
		a.inventory = player.inventory
		a.set_meta("auto", true)
		if roster.size() > i:                 # a real personality, so they answer orders
			a.set_meta("npc_id", int(roster[i].id))
			roster[i].rapport = 30
	var g = EnemyGroup.new()
	g.ally_count = 2
	EnemyFactory.set_location("goblin_forest")
	g.initialize(3, 2, false)
	battle = load("res://scenes/battle/Battle.tscn").instantiate()
	get_tree().root.add_child(battle)
	var done := [false]
	battle.battle_completed.connect(func(_won, _xp): done[0] = true)
	battle.set_player(player)
	battle.set_allies([ally1, ally2])
	battle.set_enemies(g.enemies)
	battle.set_dungeon_info(false, 3, 2, 7, "Goblin Forest")
	await _wait(1.0)
	await _shot("start")
	while not battle.get("_awaiting_player_action"):
		await get_tree().process_frame
	await battle.give_order("protect")
	await _wait(0.5)
	await _shot("orders")
	battle.ui_controller._show_skill_menu()   # the skill menu must sit above the enemy plates
	await _wait(0.3)
	await _shot("skills")
	battle.ui_controller.skill_menu_panel.hide()
	var frames := 0
	var acted := 0
	while not done[0] and frames < 20000 and shots < 5:
		frames += 1
		await get_tree().process_frame
		if battle.get("_awaiting_player_action") and not battle.get("_action_in_progress") and not battle.context.main_action_taken:
			var who: CharacterData = battle.ui_controller.player
			var living = battle.context.get_living_enemies()
			if living.is_empty():
				continue
			battle.ui_controller.action_selected.emit(BattleAction.attack(who, living[0]))
			acted += 1
			await _wait(0.55)            # mid-impact: numbers and recoil on screen
			await _shot("action_%d" % acted)
	battle.visual_manager.fx.banner("VICTORY", Color(1.0, 0.82, 0.3), "Wave 3 cleared")
	await _wait(0.45)
	await _shot("banner")
	print("SHOT DONE")
	get_tree().quit()

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var f = "user://battle_shots/%02d_%s.png" % [shots, label]
	get_viewport().get_texture().get_image().save_png(f)
	print("SHOT|", ProjectSettings.globalize_path(f))
	shots += 1
