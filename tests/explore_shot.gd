# res://tests/explore_shot.gd
# Walks a few steps of an exploration floor and screenshots the first-person
# view, the minimap and the map editor. Needs a display:
#   godot res://tests/explore_shot.tscn
# Prints "SHOT|<file>" per screenshot (user://explore_shots/) and "SHOT DONE".
extends Node

var scene: Node

func _ready() -> void:
	await get_tree().process_frame
	RandomManager.seed = 5
	OS.low_processor_usage_mode = false   # a still screen must still draw frames for the shots
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://explore_shots"))
	var player = CharacterFactory.create_character("Mira", "Hume", "Paladin", true)
	player.current_hp = player.max_hp
	DungeonStateManager.start_dungeon(player, 1, "goblin_forest")
	MapManager.start_run(player, "goblin_forest", 1)
	MapManager.set_setting(player, "auto_walls", true)
	scene = load("res://scenes/explore/ExploreScene.tscn").instantiate()
	get_tree().root.add_child(scene)
	await get_tree().process_frame
	scene.set_player(player)
	await _wait(0.4)
	await _shot("start")
	# walk: keep left-hand rule for a while, no fights
	var f = MapManager.layout(player, "goblin_forest", 1)
	for i in range(40):
		MapManager.run["danger"] = 0
		var face := int(MapManager.run.facing)
		var pos: Vector2i = MapManager.run.pos
		var left := (face + 3) % 4
		if _open(f, player, pos + FloorGen.DIRS[left]):
			scene._turn(-1)
		var tries := 0
		while not _open(f, player, pos + FloorGen.DIRS[int(MapManager.run.facing)]) and tries < 4:
			scene._turn(1)
			tries += 1
		scene._move(0)
		if scene.busy:
			break
	await _wait(0.3)
	await _shot("walked")
	scene._open_map()
	await _wait(0.3)
	await _shot("map")
	print("SHOT DONE")
	get_tree().quit()

## Walkable and not a fight (the walker avoids Elites and the boss).
func _open(f: Dictionary, player: CharacterData, c: Vector2i) -> bool:
	return FloorGen.is_path(f, c) and not (String(MapManager.feature_at(player, "goblin_forest", 1, c).get("type", "")) in ["elite", "stairs"])

func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout

func _shot(n: String) -> void:
	if DisplayServer.get_name() == "headless":
		print("SHOT|skipped (headless) ", n)
		return
	await RenderingServer.frame_post_draw
	var img = get_viewport().get_texture().get_image()
	var p = "user://explore_shots/%s.png" % n
	img.save_png(p)
	print("SHOT|", ProjectSettings.globalize_path(p))
