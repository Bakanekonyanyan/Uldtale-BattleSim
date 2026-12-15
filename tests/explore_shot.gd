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
	var f = MapManager.layout(player, "goblin_forest", 1)
	var home: Vector2i = MapManager.run.pos
	var home_face := int(MapManager.run.facing)
	# face a door, a hidden passage and a shortcut
	for d in f.doors:
		if await _face(f, d, "door"):
			break
	for d in f.secret_doors:
		var spots: Array = []
		for i in range(4):
			var nb: Vector2i = d + FloorGen.DIRS[i]
			if FloorGen.is_path(f, nb) and not f.secret_cells.has(nb):
				spots.append([nb, (i + 2) % 4])
		if not spots.is_empty():
			MapManager.run["pos"] = spots[0][0]
			MapManager.run["facing"] = spots[0][1]
			scene._refresh()
			scene._describe_tile()
			await _wait(0.3)
			await _shot("hidden_passage")
			break
	for cut_cell in f.shortcuts:
		var cut: Dictionary = f.shortcuts[cut_cell]
		MapManager.run["pos"] = cut.from
		MapManager.run["facing"] = FloorGen.DIRS.find(cut_cell - cut.from)
		scene._refresh()
		scene._describe_tile()
		await _wait(0.3)
		await _shot("shortcut")
		break
	MapManager.run["pos"] = home
	MapManager.run["facing"] = home_face
	scene._refresh()
	# walk: keep left-hand rule for a while, no fights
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

## Stand two tiles before `cell` facing it, and take a shot.
func _face(f: Dictionary, cell: Vector2i, label: String) -> bool:
	for i in range(4):
		var a: Vector2i = cell - FloorGen.DIRS[i]
		var b: Vector2i = cell - FloorGen.DIRS[i] * 2
		if FloorGen.is_path(f, a) and FloorGen.is_path(f, b):
			MapManager.run["pos"] = b
			MapManager.run["facing"] = i
			scene._refresh()
			scene._describe_tile()
			await _wait(0.3)
			await _shot(label)
			return true
	return false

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
