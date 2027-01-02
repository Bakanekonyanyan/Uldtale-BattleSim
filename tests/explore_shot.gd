# res://tests/explore_shot.gd
# Walks a few steps of an exploration floor and screenshots the first-person
# view, the minimap and the map editor. Needs a display:
#   godot res://tests/explore_shot.tscn
# Prints "SHOT|<file>" per screenshot (user://explore_shots/) and "SHOT DONE".
extends Node

var scene: Node
## Location to shoot: pass `-- loc=troll_caves` (default goblin_forest).
var LOC := "goblin_forest"
## Floor: `-- fl=5`. With `-- full=1` the map shot shows the whole floor drawn.
var FL := 1
var FULL := false

func _ready() -> void:
	await get_tree().process_frame
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("loc="):
			LOC = String(a).substr(4)
		if String(a).begins_with("fl="):
			FL = int(String(a).substr(3))
		if String(a) == "full=1":
			FULL = true
	RandomManager.seed = 5
	OS.low_processor_usage_mode = false   # a still screen must still draw frames for the shots
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://explore_shots"))
	var player = CharacterFactory.create_character("Mira", "Hume", "Paladin", true)
	player.unlock_floor(LOC, FL)
	player.current_hp = player.max_hp
	DungeonStateManager.start_dungeon(player, FL, LOC)
	MapManager.start_run(player, LOC, FL)
	MapManager.set_setting(player, "auto_walls", true)
	scene = load("res://scenes/explore/ExploreScene.tscn").instantiate()
	get_tree().root.add_child(scene)
	await get_tree().process_frame
	scene.set_player(player)
	await _wait(0.4)
	await _shot("start")
	var f = MapManager.layout(player, LOC, FL)
	var home: Vector2i = MapManager.run.pos
	var home_face := int(MapManager.run.facing)
	# face a door, a hidden passage and a shortcut (all on the lines between tiles)
	for k in f.doors:
		if await _face_edge(f, k, "door", false):
			break
	for k in f.secret_doors:
		if await _face_edge(f, k, "hidden_passage", false):
			break
	for k in f.shortcuts:
		var cut: Dictionary = f.shortcuts[k]
		MapManager.run["pos"] = cut.from
		MapManager.run["facing"] = FloorGen.DIRS.find(cut.to - cut.from)
		scene._refresh()
		scene._describe_tile()
		await _wait(0.3)
		await _shot("shortcut")
		break
	# a one-way ledge, from below (can't climb) and above (a drop)
	for k in f.get("one_ways", {}):
		var down_dir := int(f.one_ways[k])
		var t := Vector2i(k.x, k.y)
		var kd := 0 if k.z == 0 else 3
		var up: Vector2i = t if down_dir == kd else t + FloorGen.DIRS[kd]
		var below: Vector2i = up + FloorGen.DIRS[down_dir]
		if _stand(f, below + FloorGen.DIRS[(down_dir + 2) % 4], (down_dir + 2) % 4, 1):
			await _shot("ledge_below")
		if _stand(f, up + FloorGen.DIRS[down_dir], down_dir, 1):
			await _shot("ledge_above")
		break
	# props: a chest, the campfire, the stairs (with its guardian)
	for want in ["chest", "campfire", "stairs"]:
		for c in f.features:
			if String(f.features[c].type) == want and not f.secret_cells.has(c):
				var done := false
				for i in range(4):
					if _stand(f, c, i, 2):
						await _shot(want)
						done = true
						break
				if done:
					break
	# an Elite two tiles ahead
	for c in f.features:
		if String(f.features[c].type) != "elite":
			continue
		for i in range(4):
			if _stand(f, c, i, 2):
				MapManager.run["elites"] = {"shot": {"pos": c, "move": "still", "route": [c], "ri": 0, "rd": 1, "alert": false, "race": "goblin", "arch": "Brute"}}
				scene._refresh()
				scene._describe_tile()
				await _shot("elite")
				for arch in ["Minion", "Mage", "Hexer"]:
					MapManager.run.elites.shot["arch"] = arch
					scene._refresh()
					await _shot("elite_" + arch.to_lower())
				# the Stalker in the same spot (and its HUD readout)
				MapManager.run["elites"] = {MapManager.STALKER: {"pos": c, "move": "stalk", "route": [c], "ri": 0, "rd": 1, "alert": true}}
				scene._refresh()
				scene._say(scene._stalker_line())
				await _shot("stalker")
				MapManager.run["elites"] = {}
				break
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
	# the Items button with warp items
	player.inventory.add_item(ItemManager.get_item("homeward_thread"), 2)
	player.inventory.add_item(ItemManager.get_item("waystone"), 1)
	scene._open_items(scene.get_children().filter(func(n): return n is Button and n.text == "Items")[0])
	await _wait(0.3)
	await _shot("items")
	for n in scene.get_children():
		if n is PopupMenu:
			n.hide()
	var fm = MapManager.state(player, LOC, FL)
	var here: Vector2i = MapManager.run.pos
	MapManager.set_note(fm, here, "Elite patrols this hall. Wait for it to pass.")
	MapManager.set_note(fm, MapManager.layout(player, LOC, FL).start, "Way home.")
	if FULL:
		var lf = MapManager.layout(player, LOC, FL)
		var paint := ""
		var seen := ""
		for i in range(int(lf.w) * int(lf.h)):
			var cc := Vector2i(i % int(lf.w), i / int(lf.w))
			paint += "f" if FloorGen.is_path(lf, cc) and not lf.secret_cells.has(cc) else "w"
			seen += "1"
		fm["paint"] = paint
		fm["seen"] = seen
		for cc in lf.features:
			var ty := String(lf.features[cc].type)
			if ty in ["exit", "stairs", "campfire", "chest", "gather"] and not lf.secret_cells.has(cc):
				fm.icons[MapManager.ck(cc)] = ty
		for y in range(int(lf.h)):
			for x in range(int(lf.w)):
				for i in range(4):
					if FloorGen.wall_between(lf, Vector2i(x, y), i) and FloorGen.open_tile(lf, Vector2i(x, y)):
						MapManager.set_edge(fm, lf, Vector2i(x, y), i, "w")
		for k in lf.doors:
			MapManager.set_icon(fm, Vector2i(k.x, k.y), "door", 0 if k.z == 0 else 3)
	scene._open_map()
	await _wait(0.3)
	scene._show_hover_note(here)
	await _shot("map")
	scene._pick_tool("note")
	scene._edit_note(here)
	await _wait(0.2)
	await _shot("map_note_edit")
	# the map tools: colour-coded areas, warning and star icons, a box being dragged
	scene._close_note()
	var tm = MapManager.state(player, LOC, FL)
	var tf = MapManager.layout(player, LOC, FL)
	for i in range(int(tf.w) * int(tf.h)):
		var tc := Vector2i(i % int(tf.w), i / int(tf.w))
		if MapManager.paint_at(tm, tf, tc) in ["f", "F"]:
			var zone := (1 if tc.x > int(tf.w) / 2 else 0) + (2 if tc.y > int(tf.h) / 2 else 0)
			MapManager.set_tint(tm, tf, tc, [0, 2, 3, 4][zone])
	var placed := 0
	for tc in tf.features:
		if placed < 3 and String(tf.features[tc].type) == "chest":
			MapManager.set_icon(tm, tc + Vector2i(0, 0), "star")
			placed += 1
	for k in MapManager.run.get("elites", {}):
		MapManager.set_icon(tm, MapManager.run.elites[k].pos, "danger")
	scene._pick_tool("box")
	scene._pick_brush("t1")
	scene.big_map._drag_from = Vector2i(1, 1)
	scene.big_map.hover = Vector2i(6, 4)
	scene._refresh_map_tools()
	scene.big_map.queue_redraw()
	await _wait(0.3)
	await _shot("map_tools")
	# v1.8: one-ways and doors turned four ways, zoomed in on you
	scene.big_map._drag_from = Vector2i(-1, -1)
	var ph: Vector2i = MapManager.run.pos
	for i in range(4):
		MapManager.set_icon(tm, ph + Vector2i(i - 1, 2), "oneway", i)
		MapManager.set_icon(tm, ph + Vector2i(i - 1, -2), "door", i)
	scene._pick_tool("oneway")
	scene._turn_icon()
	scene._center_big_map()
	await _wait(0.3)
	await _shot("map_zoom")
	# drawing on the minimap as you walk
	scene._close_map()
	scene._pick_brush("t2")
	scene.minimap.zoom_at(Vector2(166, 166), 2.0)
	scene.minimap.hover = ph + Vector2i(1, 0)
	scene.minimap.queue_redraw()
	await _wait(0.3)
	await _shot("minimap_draw")
	# edge walls: a walled room being dragged, and the Edge tool on a line
	scene._open_map()
	scene._pick_tool("box")
	scene._pick_brush("wall")
	scene.big_map.room(ph + Vector2i(-3, -5), ph + Vector2i(-1, -4))
	scene.big_map._drag_from = ph + Vector2i(1, -5)
	scene.big_map.hover = ph + Vector2i(3, -4)
	scene.big_map.queue_redraw()
	await _wait(0.3)
	await _shot("map_room")
	scene.big_map._drag_from = Vector2i(-1, -1)
	scene._pick_tool("edge")
	scene.big_map.hover = ph
	scene.big_map.hover_dir = 1
	scene.big_map.queue_redraw()
	await _wait(0.3)
	await _shot("map_edge_tool")
	print("SHOT DONE")
	get_tree().quit()

## Stand `dist` tiles before `cell`, facing it along direction `face` (the
## tiles between must be open). False if that doesn't fit.
func _stand(f: Dictionary, cell: Vector2i, face: int, dist: int) -> bool:
	var at: Vector2i = cell - FloorGen.DIRS[face] * dist
	for i in range(dist):
		var c: Vector2i = at + FloorGen.DIRS[face] * i
		if not FloorGen.is_path(f, c) or f.secret_cells.has(c) or (i < dist - 1 and FloorGen.wall_between(f, c, face)):
			return false
	MapManager.run["pos"] = at
	MapManager.run["facing"] = face
	scene._refresh()
	scene._describe_tile()
	return true

## Stand before the line `k` (a tile and its north or west side) facing it,
## from the open side (not in a secret area), and take a shot.
func _face_edge(f: Dictionary, k: Vector3i, label: String, _inside: bool) -> bool:
	var t := Vector2i(k.x, k.y)
	var d := 0 if k.z == 0 else 3
	var sides := [[t, d], [t + FloorGen.DIRS[d], (d + 2) % 4]]
	for sd in sides:
		var at: Vector2i = sd[0]
		var face: int = sd[1]
		if f.secret_cells.has(at):
			continue
		# a tile further back if there's no wall behind you
		var back: Vector2i = at - FloorGen.DIRS[face]
		if FloorGen.is_path(f, back) and not FloorGen.wall_between(f, at, (face + 2) % 4) and not f.secret_cells.has(back):
			at = back
		MapManager.run["pos"] = at
		MapManager.run["facing"] = face
		scene._refresh()
		scene._describe_tile()
		await _wait(0.3)
		await _shot(label)
		return true
	return false

## Stand two tiles before `cell` facing it, and take a shot.
func _face(f: Dictionary, cell: Vector2i, label: String) -> bool:
	for i in range(4):
		var a: Vector2i = cell - FloorGen.DIRS[i]
		var b: Vector2i = cell - FloorGen.DIRS[i] * 2
		if FloorGen.is_path(f, a) and FloorGen.is_path(f, b) and not FloorGen.wall_between(f, a, i) and not FloorGen.wall_between(f, b, i):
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
	return FloorGen.is_path(f, c) and not (String(MapManager.feature_at(player, LOC, FL, c).get("type", "")) in ["elite", "stairs"])

func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout

func _shot(n: String) -> void:
	if DisplayServer.get_name() == "headless":
		print("SHOT|skipped (headless) ", n)
		return
	await RenderingServer.frame_post_draw
	var img = get_viewport().get_texture().get_image()
	var p = "user://explore_shots/%s%s%s.png" % ["" if LOC == "goblin_forest" else LOC + "_", "" if FL == 1 else "f%d_" % FL, n]
	img.save_png(p)
	print("SHOT|", ProjectSettings.globalize_path(p))
