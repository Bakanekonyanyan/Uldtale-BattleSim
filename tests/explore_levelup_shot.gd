# res://tests/explore_levelup_shot.gd
# Wins an exploration fight that levels you up and checks the level-up screen
# sits on top of the battle (a bug once left the battle UI over it, so it
# couldn't be finished). Needs a display:
#   godot res://tests/explore_levelup_shot.tscn
# Prints "SHOT|<file>", then "LEVELUP OK" or "LEVELUP FAIL: <why>", then "SHOT DONE".
extends Node

func _ready() -> void:
	await get_tree().process_frame
	RandomManager.seed = 9
	OS.low_processor_usage_mode = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://battle_shots"))
	var player = CharacterFactory.create_character("Mira", "Hume", "Paladin", true)
	player.current_hp = player.max_hp
	DungeonStateManager.start_dungeon(player, 1, "goblin_forest")
	MapManager.start_run(player, "goblin_forest", 1)
	DungeonStateManager.explore_battle("fight")
	var enemies: Array = DungeonStateManager.active_enemies
	for e in enemies:
		e.current_hp = 1
	player.xp = LevelSystem.calculate_xp_for_level(player.level) - 1   # any win levels you up
	var battle = load("res://scenes/battle/Battle.tscn").instantiate()
	get_tree().root.add_child(battle)
	battle.set_player(player)
	battle.set_enemies(enemies)
	battle.set_dungeon_info(false, 1, 1, 3, "Goblin Forest")
	var pop: Control = null
	var frames := 0
	while pop == null and frames < 3000:
		frames += 1
		await get_tree().process_frame
		if battle.get("_awaiting_player_action") and not battle.get("_action_in_progress") and not battle.context.main_action_taken:
			var living = battle.context.get_living_enemies()
			if not living.is_empty():
				battle.ui_controller.action_selected.emit(BattleAction.attack(battle.ui_controller.player, living[0]))
		for n in get_tree().root.find_children("*", "Control", true, false):
			if n.has_signal("level_up_complete") and n.is_visible_in_tree():
				pop = n
	if pop == null:
		print("LEVELUP FAIL: no level-up screen after the win")
	else:
		await get_tree().create_timer(0.6).timeout
		await _shot("explore_levelup")
		var holder = pop.get_parent()
		var top: int = holder.layer if holder is CanvasLayer else 0
		var ui = battle.ui_controller
		var ui_layer: int = ui.layer if ui is CanvasLayer else 0
		# the clickable point in the middle of the screen must belong to the pop-up
		if top <= ui_layer or top <= 20:
			print("LEVELUP FAIL: level-up on layer %d, battle UI on %d" % [top, ui_layer])
		else:
			print("LEVELUP OK (level-up layer %d above battle UI %d and effects 20)" % [top, ui_layer])
		pop.level_up_complete.emit()
	print("SHOT DONE")
	get_tree().quit()

func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var f = "user://battle_shots/%s.png" % label
	get_viewport().get_texture().get_image().save_png(f)
	print("SHOT|", ProjectSettings.globalize_path(f))
