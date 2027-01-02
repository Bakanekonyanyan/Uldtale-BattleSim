# res://scripts/autoload/MapManager.gd
# Exploration maps (Etrian Odyssey style). Every floor of an exploration
# location is generated from the world's seed (FloorGen). What you know about
# it is yours, kept per character in town_state["maps"]:
#   seen     - fog: tiles you have laid eyes on
#   paint    - YOUR drawing: '.' blank, 'f' path, 'w' wall; 'F'/'W' copied from a bought map
#   edges    - walls YOU drew on the lines between tiles (see EDGES below)
#   icons    - icons you placed: {"x,y": "chest"}; icon_dirs - which way the
#              turnable ones (one-way, door) point: {"x,y": 0..3, 0 = north}
#   opened / gathered / elites / boss - what you have done there
#   secrets  - hidden passages you found; cuts - shortcuts you cleared
#   sold     - what the Guild has paid you for this map so far
# Completion % has categories (data/exploration.json "completion"): routes you
# drew, landmarks you marked, chests opened, spots gathered, Elites defeated.
#
# The Guild buys finished maps and sells copies (town_state["map_guild"], a
# world key, so every character in the world can buy what another sold).
# The Guild's own surveyors chart the floors NPC adventurers have reached.
extends Node

const PAINT_BLANK := "."
const ICONS := ["exit", "stairs", "campfire", "chest", "gather", "elite", "door", "shortcut", "oneway", "mark", "danger", "star",
	"arrow", "trap", "warp", "key", "event", "skull"]
const ICON_NAMES := {"exit": "Exit", "stairs": "Stairs down", "campfire": "Campfire", "chest": "Chest",
	"gather": "Gathering spot", "elite": "Elite foe", "door": "Door", "shortcut": "Shortcut", "oneway": "One-way", "mark": "Mark (!)", "danger": "Danger", "star": "Point of interest",
	"arrow": "Arrow (route)", "trap": "Trap / damage floor", "warp": "Warp / pit", "key": "Key or switch", "event": "Event / person", "skull": "Deadly foe"}
## Floor colours you can paint paths with (Etrian-style map colouring). 0 is plain.
const TINTS := 6
## Icons you can turn to face a way (R on the map, or click them again).
const DIR_ICONS := ["oneway", "door", "arrow"]
## Longest note you can write on a map tile.
const NOTE_MAX := 80
const CATEGORIES := ["routes", "landmarks", "chests", "gather", "elites", "secrets"]

var _floor_cache: Dictionary = {}

## The expedition in progress: position, facing, danger meter, campfires used.
var run: Dictionary = {}

func cfg() -> Dictionary:
	var d = DataRegistry.get_data("exploration")
	return d if d is Dictionary else {}

func is_explore(location_id: String) -> bool:
	return String(LocationManager.get_location(location_id).get("mode", "waves")) == "explore"

# === LAYOUT ===

func world_seed(player: CharacterData) -> int:
	var id = WorldShare.world_id(player)
	return hash(id if id != "" else ("solo:" + (player.name if player else "")))

func key(location_id: String, floor_num: int) -> String:
	return "%s|%d" % [location_id, floor_num]

static func ck(c: Vector2i) -> String:
	return "%d,%d" % [c.x, c.y]

static func parse_ck(s: String) -> Vector2i:
	var p = s.split(",")
	return Vector2i(int(p[0]), int(p[1])) if p.size() == 2 else Vector2i(-1, -1)

## The generated floor for this player's world.
func layout(player: CharacterData, location_id: String, floor_num: int) -> Dictionary:
	var s = world_seed(player)
	var k = "%d|%s" % [s, key(location_id, floor_num)]
	if not _floor_cache.has(k):
		if _floor_cache.size() > 24:
			_floor_cache.clear()
		_floor_cache[k] = FloorGen.generate(s, location_id, floor_num)
	return _floor_cache[k]

# === YOUR MAP ===

func _maps(player: CharacterData) -> Dictionary:
	if not player.town_state.has("maps"):
		player.town_state["maps"] = {}
	_check_layouts(player)
	return player.town_state["maps"]

## Maps drawn for an older floor layout (FloorGen.LAYOUT_VERSION) no longer
## fit the floor, so they are dropped: yours, and the Guild's copies. Once per
## character per layout change, with a line in the town news if any went.
func _check_layouts(player: CharacterData) -> void:
	var ts: Dictionary = player.town_state
	if int(ts.get("maps_layout", 1)) == FloorGen.LAYOUT_VERSION:
		return
	ts["maps_layout"] = FloorGen.LAYOUT_VERSION
	var dropped := 0
	for store in ["maps", "map_guild"]:
		var d: Dictionary = ts.get(store, {})
		for k in d.keys():
			if int(d[k].get("layout", 1)) != FloorGen.LAYOUT_VERSION:
				d.erase(k)
				dropped += 1
	if dropped > 0:
		WorldClock.add_news(player, String(cfg().get("maps", {}).get("layout_news", "The wilds have shifted: old maps no longer fit, and the Guild has cleared its map table.")), "info")

func has_map(player: CharacterData, location_id: String, floor_num: int) -> bool:
	return _maps(player).has(key(location_id, floor_num))

## Your record of a floor (created blank on first use).
func state(player: CharacterData, location_id: String, floor_num: int) -> Dictionary:
	var maps = _maps(player)
	var k = key(location_id, floor_num)
	var f = layout(player, location_id, floor_num)
	var n = int(f.w) * int(f.h)
	if not maps.has(k):
		maps[k] = {"layout": FloorGen.LAYOUT_VERSION, "paint": PAINT_BLANK.repeat(n), "seen": "0".repeat(n), "icons": {}, "opened": [],
			"gathered": {}, "elites": [], "boss": false, "sold": 0, "bought": "", "secrets": [], "cuts": [], "notes": {}, "tint": "0".repeat(n)}
	var m: Dictionary = maps[k]
	# a layout change (new data) must not break an old save
	if String(m.get("paint", "")).length() != n:
		m["paint"] = PAINT_BLANK.repeat(n)
		m["seen"] = "0".repeat(n)
	if String(m.get("tint", "")).length() != n:
		m["tint"] = "0".repeat(n)
	if String(m.get("edges", "")).length() != edges_len(f):
		m["edges"] = PAINT_BLANK.repeat(edges_len(f))
	for fld in ["icons", "gathered", "notes", "icon_dirs"]:
		if not m.has(fld):
			m[fld] = {}
	for fld in ["opened", "elites", "secrets", "cuts"]:
		if not m.has(fld):
			m[fld] = []
	return m

func idx(f: Dictionary, c: Vector2i) -> int:
	return c.y * int(f.w) + c.x

func in_bounds(f: Dictionary, c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < int(f.w) and c.y < int(f.h)

func paint_at(m: Dictionary, f: Dictionary, c: Vector2i) -> String:
	return String(m.paint)[idx(f, c)] if in_bounds(f, c) else PAINT_BLANK

func set_paint(m: Dictionary, f: Dictionary, c: Vector2i, ch: String) -> void:
	if not in_bounds(f, c):
		return
	var p: String = m.paint
	var i = idx(f, c)
	m["paint"] = p.substr(0, i) + ch + p.substr(i + 1)

## Floor colour of a tile on your map (0 = plain).
func tint_at(m: Dictionary, f: Dictionary, c: Vector2i) -> int:
	return int(String(m.get("tint", ""))[idx(f, c)]) if in_bounds(f, c) and String(m.get("tint", "")).length() > idx(f, c) else 0

func set_tint(m: Dictionary, f: Dictionary, c: Vector2i, t: int) -> void:
	if not in_bounds(f, c):
		return
	var s: String = m.get("tint", "0".repeat(int(f.w) * int(f.h)))
	var i = idx(f, c)
	m["tint"] = s.substr(0, i) + str(clampi(t, 0, TINTS - 1)) + s.substr(i + 1)

# === EDGES ===
# Walls you draw on the lines between tiles (Etrian style). One slot per tile
# corner point, (w+1) x (h+1) of them, 2 characters each: the slot's north
# edge, then its west edge. A tile's south edge is the north edge of the tile
# below it, its east edge the west edge of the tile to its right, so each line
# is stored once. '.' none, 'w' a wall you drew, 'W' one copied from a bought map.

func edges_len(f: Dictionary) -> int:
	return (int(f.w) + 1) * (int(f.h) + 1) * 2

## Where side `dir` of tile `c` is kept in m.edges, or -1 if it's off the floor.
func edge_slot(f: Dictionary, c: Vector2i, dir: int) -> int:
	var at := c
	var k := 0
	match dir:
		1:
			at = c + Vector2i(1, 0)
			k = 1
		2:
			at = c + Vector2i(0, 1)
		3:
			k = 1
	if at.x < 0 or at.y < 0 or at.x > int(f.w) or at.y > int(f.h):
		return -1
	return (at.y * (int(f.w) + 1) + at.x) * 2 + k

## The tile and side a slot index stands for (the tile may be just off the floor).
func slot_edge(f: Dictionary, i: int) -> Array:
	var p := i / 2
	var c := Vector2i(p % (int(f.w) + 1), p / (int(f.w) + 1))
	return [c, 0 if i % 2 == 0 else 3]

func edge_at(m: Dictionary, f: Dictionary, c: Vector2i, dir: int) -> String:
	var i := edge_slot(f, c, dir)
	var e := String(m.get("edges", ""))
	return e[i] if i >= 0 and i < e.length() else PAINT_BLANK

## Is there a wall drawn on side `dir` of tile `c` on your map?
func has_edge_wall(m: Dictionary, f: Dictionary, c: Vector2i, dir: int) -> bool:
	return edge_at(m, f, c, dir) in ["w", "W"]

func set_edge(m: Dictionary, f: Dictionary, c: Vector2i, dir: int, ch: String) -> void:
	var i := edge_slot(f, c, dir)
	var e := String(m.get("edges", ""))
	if e.length() != edges_len(f):
		e = PAINT_BLANK.repeat(edges_len(f))
	if i < 0:
		return
	m["edges"] = e.substr(0, i) + ch + e.substr(i + 1)

func is_seen(m: Dictionary, f: Dictionary, c: Vector2i) -> bool:
	return in_bounds(f, c) and String(m.seen)[idx(f, c)] == "1"

## Your note on a tile ("" if none).
func note_at(m: Dictionary, c: Vector2i) -> String:
	return String(m.get("notes", {}).get(ck(c), ""))

## Write (or, with "", remove) a note on a tile. Trimmed to NOTE_MAX characters.
func set_note(m: Dictionary, c: Vector2i, text: String) -> void:
	if not m.has("notes"):
		m["notes"] = {}
	var t := text.strip_edges().replace("\n", " ").left(NOTE_MAX)
	if t == "":
		m.notes.erase(ck(c))
	else:
		m.notes[ck(c)] = t

func set_icon(m: Dictionary, c: Vector2i, icon: String, dir := -1) -> void:
	if not m.has("icon_dirs"):
		m["icon_dirs"] = {}
	if icon == "":
		m.icons.erase(ck(c))
		m.icon_dirs.erase(ck(c))
	else:
		m.icons[ck(c)] = icon
		if icon in DIR_ICONS and dir >= 0:
			m.icon_dirs[ck(c)] = dir % 4
		elif not icon in DIR_ICONS:
			m.icon_dirs.erase(ck(c))

## Which way a turnable icon points (0 north .. 3 west), or -1 if you never set it.
func icon_dir_at(m: Dictionary, c: Vector2i) -> int:
	return int(m.get("icon_dirs", {}).get(ck(c), -1))

# === WHAT'S OPEN ===

## Does side `dir` of tile `a` look open (for the view and line of sight)?
## Walls don't; hidden passages look like walls until found, and shortcuts
## until cleared.
func edge_looks_open(player: CharacterData, location_id: String, floor_num: int, a: Vector2i, dir: int) -> bool:
	var f = layout(player, location_id, floor_num)
	if FloorGen.wall_between(f, a, dir):
		return false
	var k := FloorGen.ekey(a, dir)
	var m = state(player, location_id, floor_num)
	if f.get("shortcuts", {}).has(k) and not m.cuts.has(FloorGen.ek_str(k)):
		return false
	if f.get("secret_doors", {}).has(k) and not m.secrets.has(FloorGen.ek_str(k)):
		return false
	return true

## Can you step from `from` to the next tile `to`? (Walls, uncleared shortcuts
## and going up a one-way ledge say no.)
func can_step(player: CharacterData, location_id: String, floor_num: int, from: Vector2i, to: Vector2i) -> bool:
	var dir := FloorGen.DIRS.find(to - from)
	return dir >= 0 and can_pass(player, location_id, floor_num, from, dir)

## The one movement question for you: can you leave `from` over side `dir`?
## A wall, an uncleared shortcut, or climbing a ledge say no. (A hidden
## passage lets you through: that's how you find it.)
func can_pass(player: CharacterData, location_id: String, floor_num: int, from: Vector2i, dir: int) -> bool:
	return blocked_by(player, location_id, floor_num, from, dir) == ""

## Why you can't leave `from` over side `dir`: "" (you can), "wall",
## "shortcut" (an uncleared one) or "ledge" (it can't be climbed from here).
func blocked_by(player: CharacterData, location_id: String, floor_num: int, from: Vector2i, dir: int) -> String:
	var f = layout(player, location_id, floor_num)
	if FloorGen.wall_between(f, from, dir):
		return "wall"
	if is_shortcut(player, location_id, floor_num, from, dir):
		return "shortcut"
	if not FloorGen.step_ok(f, from, from + FloorGen.DIRS[dir]):
		return "ledge"
	return ""

## Does a wall face show on side `dir` of tile `a` (for the view)? Real walls,
## plus uncleared shortcuts and hidden passages you haven't found, which look
## like walls.
func sees_wall(player: CharacterData, location_id: String, floor_num: int, a: Vector2i, dir: int) -> bool:
	return not edge_looks_open(player, location_id, floor_num, a, dir)

## The way a ledge on side `dir` of `a` may be crossed, or -1 if there's none.
func ledge_dir(player: CharacterData, location_id: String, floor_num: int, a: Vector2i, dir: int) -> int:
	return FloorGen.ledge_at(layout(player, location_id, floor_num), a, dir)

func is_door(player: CharacterData, location_id: String, floor_num: int, a: Vector2i, dir: int) -> bool:
	return FloorGen.door_at(layout(player, location_id, floor_num), a, dir)

## An uncleared shortcut on side `dir` of `a`.
func is_shortcut(player: CharacterData, location_id: String, floor_num: int, a: Vector2i, dir: int) -> bool:
	var k := FloorGen.ekey(a, dir)
	return layout(player, location_id, floor_num).get("shortcuts", {}).has(k) and not state(player, location_id, floor_num).cuts.has(FloorGen.ek_str(k))

## A hidden passage you haven't found yet, on side `dir` of `a`.
func is_hidden(player: CharacterData, location_id: String, floor_num: int, a: Vector2i, dir: int) -> bool:
	var k := FloorGen.ekey(a, dir)
	return layout(player, location_id, floor_num).get("secret_doors", {}).has(k) and not state(player, location_id, floor_num).secrets.has(FloorGen.ek_str(k))

func find_secret(player: CharacterData, location_id: String, floor_num: int, a: Vector2i, dir: int) -> void:
	var m = state(player, location_id, floor_num)
	var k := FloorGen.ek_str(FloorGen.ekey(a, dir))
	if not m.secrets.has(k):
		m.secrets.append(k)

## The shortcut you are facing, if you can clear it from here: its edge key;
## (-1,-1,-1) if there's none, (-2,-2,-2) if it clears from the other side.
func shortcut_ahead(player: CharacterData, location_id: String, floor_num: int, pos: Vector2i, facing: int) -> Vector3i:
	if not is_shortcut(player, location_id, floor_num, pos, facing):
		return Vector3i(-1, -1, -1)
	var cut := FloorGen.shortcut_at(layout(player, location_id, floor_num), pos, facing)
	return FloorGen.ekey(pos, facing) if cut.from == pos else Vector3i(-2, -2, -2)

func open_shortcut(player: CharacterData, location_id: String, floor_num: int, k: Vector3i) -> void:
	var m = state(player, location_id, floor_num)
	if not m.cuts.has(FloorGen.ek_str(k)):
		m.cuts.append(FloorGen.ek_str(k))

## Clear the fog around `pos` looking `facing`: the tile, its sides, and the
## line ahead until a wall (view_depth tiles).
func reveal(player: CharacterData, location_id: String, floor_num: int, pos: Vector2i, facing: int, auto_path := true, auto_walls := false) -> void:
	var f = layout(player, location_id, floor_num)
	var m = state(player, location_id, floor_num)
	var s: String = m.seen
	var depth = int(FloorGen.settings(location_id).get("view_depth", 3))
	var fwd: Vector2i = FloorGen.DIRS[facing]
	# a tile counts as seen if no wall or closed door stands between you and
	# it (solid obstacles show from any side)
	var cells: Array[Vector2i] = [pos]
	var look_side := func(at: Vector2i, i: int) -> void:
		var nb: Vector2i = at + FloorGen.DIRS[i]
		if not FloorGen.open_tile(f, nb) or not (sees_wall(player, location_id, floor_num, at, i) or FloorGen.door_at(f, at, i)):
			cells.append(nb)
	for i in range(4):
		look_side.call(pos, i)
	var c := pos
	var looked: Array[Vector2i] = [pos]   # open tiles you looked along
	for i in range(depth):
		if sees_wall(player, location_id, floor_num, c, facing) or FloorGen.door_at(f, c, facing):
			break   # walls and closed doors end the view
		c += fwd
		cells.append(c)
		looked.append(c)
		look_side.call(c, (facing + 1) % 4)
		look_side.call(c, (facing + 3) % 4)
	for cell in cells:
		if in_bounds(f, cell):
			var i = idx(f, cell)
			s = s.substr(0, i) + "1" + s.substr(i + 1)
	m["seen"] = s
	if auto_path:
		var cur = paint_at(m, f, pos)
		if cur != "f":
			set_paint(m, f, pos, "f")
	if auto_walls:
		# the walls along what you looked at, drawn on the tiles' edges
		for cell in looked:
			for i in range(4):
				if edge_at(m, f, cell, i) in [PAINT_BLANK, "W"] and sees_wall(player, location_id, floor_num, cell, i):
					set_edge(m, f, cell, i, "w")

# === COMPLETION ===

## {"routes": 0..1, "landmarks", "chests", "gather", "elites", "total": 0..1}
func completion(player: CharacterData, location_id: String, floor_num: int) -> Dictionary:
	var f = layout(player, location_id, floor_num)
	if not has_map(player, location_id, floor_num):
		return {"routes": 0.0, "landmarks": 0.0, "chests": 0.0, "gather": 0.0, "elites": 0.0, "secrets": 0.0, "total": 0.0}
	var m = state(player, location_id, floor_num)
	var p: String = m.paint
	var drawn := 0
	var hidden: Dictionary = f.get("secret_cells", {})
	for i in range(p.length()):
		if p[i] == "f" and f.grid[i] == FloorGen.PATH and not hidden.has(Vector2i(i % int(f.w), i / int(f.w))):
			drawn += 1
	var out := {"routes": float(drawn) / max(1, int(f.walkable))}
	var marks := [0, 0]
	var counts := {"chest": [0, 0], "gather": [0, 0], "elite": [0, 0]}
	for c in f.features:
		var t := String(f.features[c].type)
		var k := ck(c)
		if t in FloorGen.LANDMARKS:
			marks[1] += 1
			if String(m.icons.get(k, "")) == t:
				marks[0] += 1
		elif counts.has(t):
			counts[t][1] += 1
			var done := false
			match t:
				"chest": done = m.opened.has(k)
				"gather": done = m.gathered.has(k)
				"elite": done = m.elites.has(k)
			if done:
				counts[t][0] += 1
	out["landmarks"] = float(marks[0]) / marks[1] if marks[1] > 0 else 1.0
	out["chests"] = float(counts.chest[0]) / counts.chest[1] if counts.chest[1] > 0 else 1.0
	out["gather"] = float(counts.gather[0]) / counts.gather[1] if counts.gather[1] > 0 else 1.0
	out["elites"] = float(counts.elite[0]) / counts.elite[1] if counts.elite[1] > 0 else 1.0
	var secret_total: int = f.get("secret_doors", {}).size()
	out["secrets"] = float(m.secrets.size()) / secret_total if secret_total > 0 else 1.0
	var weights: Dictionary = cfg().get("completion", {})
	var tot := 0.0
	var wsum := 0.0
	for cat in CATEGORIES:
		var wt = float(weights.get(cat, {}).get("weight", 20))
		tot += wt * float(out[cat])
		wsum += wt
	out["total"] = tot / wsum if wsum > 0 else 0.0
	return out

## "Routes 64%  Landmarks 33%  ..." for one floor.
func completion_text(player: CharacterData, location_id: String, floor_num: int, bb := true) -> String:
	var c = completion(player, location_id, floor_num)
	var weights: Dictionary = cfg().get("completion", {})
	var parts: Array = []
	for cat in CATEGORIES:
		parts.append("%s %d%%" % [String(weights.get(cat, {}).get("label", cat.capitalize())), int(round(float(c[cat]) * 100))])
	var head = "Map %d%%" % int(round(float(c.total) * 100))
	return ("[b]%s[/b]   " % head if bb else head + "   ") + "   ".join(parts)

## Floors of a location you have a map for: [floor numbers], ascending.
func mapped_floors(player: CharacterData, location_id: String) -> Array:
	var out: Array = []
	for k in _maps(player):
		var parts = String(k).split("|")
		if parts.size() == 2 and parts[0] == location_id:
			out.append(int(parts[1]))
	out.sort()
	return out

# === THINGS ON THE FLOOR ===

func feature_at(player: CharacterData, location_id: String, floor_num: int, c: Vector2i) -> Dictionary:
	return layout(player, location_id, floor_num).features.get(c, {})

## Is this feature used up? (chest opened, Elite beaten, spot gathered today)
func is_done(player: CharacterData, location_id: String, floor_num: int, c: Vector2i) -> bool:
	var f = feature_at(player, location_id, floor_num, c)
	if f.is_empty():
		return false
	var m = state(player, location_id, floor_num)
	var k = ck(c)
	match String(f.type):
		"chest": return m.opened.has(k)
		"elite": return m.elites.has(k)
		"gather": return int(m.gathered.get(k, -1)) >= WorldClock.day(player)
		"stairs": return bool(m.get("boss", false))
		"campfire": return bool(run.get("camps", {}).get(k, false))
	return false

## Open a chest: gold and maybe an item, carried until you rest (banked).
func open_chest(player: CharacterData, location_id: String, floor_num: int, c: Vector2i) -> Dictionary:
	var m = state(player, location_id, floor_num)
	var k = ck(c)
	if m.opened.has(k):
		return {}
	m.opened.append(k)
	var r: Dictionary = cfg().get("rewards", {})
	var secret := bool(feature_at(player, location_id, floor_num, c).get("secret", false))
	var mult := float(r.get("secret_chest_mult", 2.5)) if secret else 1.0
	var loot := {"currency": int(round(float(r.get("chest_gold", 90)) * mult * RewardsManager.floor_scale(floor_num) * RandomManager.randf_range(0.8, 1.25))),
		"equipment_instances": []}
	RewardsManager.add_random_item_to_rewards(loot, "consumable", float(r.get("chest_consumable_chance", 0.8)), floor_num)
	if not ItemManager.field_consumables.is_empty() and RandomManager.randf() < float(r.get("warp_item_chance", 0.15)):
		var wid := String(ItemManager.field_consumables[RandomManager.randi() % ItemManager.field_consumables.size()])
		loot[wid] = int(loot.get(wid, 0)) + 1
	RewardsManager.add_random_item_to_rewards(loot, "equipment", 1.0 if secret else float(r.get("chest_equipment_chance", 0.35)), floor_num, player.character_class)
	MomentumSystem.bank_rewards(loot)
	return loot

## Gather materials (once per day per spot), carried until you rest.
func gather(player: CharacterData, location_id: String, floor_num: int, c: Vector2i) -> Dictionary:
	var m = state(player, location_id, floor_num)
	var k = ck(c)
	var today = WorldClock.day(player)
	if int(m.gathered.get(k, -1)) >= today:
		return {}
	m.gathered[k] = today
	var r: Dictionary = cfg().get("rewards", {})
	var tables = DataRegistry.get_data("loot/material_tables")
	var races: Array = LocationManager.get_races(location_id, [])
	var got := {}
	if tables is Dictionary and tables.has("races"):
		var pools: Array = []
		for race in races:
			if tables.races.has(race):
				pools.append(tables.races[race])
		if pools.is_empty():
			pools = tables.races.values()
		var n = RandomManager.randi_range(int(r.get("gather_min", 1)), int(r.get("gather_max", 3))) + int((floor_num - 1) / 5)
		for i in range(n):
			var t: Dictionary = pools[RandomManager.randi() % pools.size()]
			var pool: Array = t.get("uncommon", []) if RandomManager.randf() < float(tables.get("uncommon_chance", 0.25)) else t.get("common", [])
			if not pool.is_empty():
				var id = String(pool[RandomManager.randi() % pool.size()])
				got[id] = int(got.get(id, 0)) + 1
	var loot := {"currency": 0, "equipment_instances": []}
	loot.merge(got)
	MomentumSystem.bank_rewards(loot)
	return got

func mark_elite_beaten(player: CharacterData, location_id: String, floor_num: int, c: Vector2i) -> void:
	var m = state(player, location_id, floor_num)
	if not m.elites.has(ck(c)):
		m.elites.append(ck(c))
	if run.has("elites"):
		run.elites.erase(ck(c))

# === MOVING ELITES (FOE-style) ===
# Each takes one step whenever you do: "still" stands guard, "patrol" walks its
# beat back and forth, "wander" roams, "chase" comes for you once you're close.
# They never enter campfires, exits, stairs, chests or gathering spots, so
# those tiles are safe. Run into one, or let one reach you, and you fight it.

## Who a map Elite is, chosen when the floor starts so the view can show it
## and its fight brings it: {"race", "arch"} (an EnemyArchetypes id).
func elite_look(location_id: String) -> Dictionary:
	var pool: Array = LocationManager.get_races(location_id, EnemyFactory.races.get("non_playable", {}).keys())
	if pool.is_empty():
		return {}
	var race := String(pool[RandomManager.randi() % pool.size()])
	return {"race": race, "arch": EnemyArchetypes.pick_archetype(race)}

## The look of the Elite at a tile ({} for none, the Stalker, or an old save).
func elite_look_at(c: Vector2i) -> Dictionary:
	var k := elite_at(c)
	if k == "" or k == STALKER:
		return {}
	var e: Dictionary = run.elites[k]
	return {"race": String(e.get("race", "")), "arch": String(e.get("arch", ""))} if e.has("arch") else {}

## The Stalker's key in run.elites (it moves like an Elite, with move "stalk").
const STALKER := "stalker"

## The Elite on this tile (its spawn key, or STALKER), or "".
func elite_at(c: Vector2i) -> String:
	for k in run.get("elites", {}):
		if run.elites[k].pos == c:
			return String(k)
	return ""

func _elite_can_enter(f: Dictionary, from: Vector2i, c: Vector2i, me: String) -> bool:
	var dir := FloorGen.DIRS.find(c - from)
	if dir < 0 or not FloorGen.monster_cross(f, from, dir):
		return false   # Elites keep off shortcuts (even cleared) and hidden passages
	if not FloorGen.is_path(f, c) or f.get("secret_cells", {}).has(c):
		return false   # ... and out of secret areas
	var ft: Dictionary = f.features.get(c, {})
	if not ft.is_empty() and String(ft.type) != "elite":
		return false
	var other = elite_at(c)
	return other == "" or other == me

## Move every Elite one step. Returns the spawn key of one that reached you, or "".
func move_elites(player: CharacterData, player_pos: Vector2i) -> String:
	var loc := String(run.get("location", ""))
	var fl := int(run.get("floor", 1))
	if loc == "":
		return ""
	var f = layout(player, loc, fl)
	var s = FloorGen.settings(loc)
	var caught := ""
	run["steps"] = int(run.get("steps", 0)) + 1
	_maybe_spawn_stalker(player, f, s, player_pos)
	for k in run.get("elites", {}).keys():
		var e: Dictionary = run.elites[k]
		var here: Vector2i = e.pos
		var to := here
		match String(e.move):
			"patrol":
				var route: Array = e.route
				if route.size() >= 2:
					var ni := int(e.ri) + int(e.rd)
					if ni < 0 or ni >= route.size():
						e["rd"] = -int(e.rd)
						ni = int(e.ri) + int(e.rd)
					if _elite_can_enter(f, here, route[ni], String(k)):
						to = route[ni]
						e["ri"] = ni
			"wander":
				if RandomManager.randf() < 0.5:
					to = _random_step(f, here, String(k))
			"chase":
				var near = abs(here.x - player_pos.x) + abs(here.y - player_pos.y) <= int(s.get("chase_range", 4))
				e["alert"] = near
				if near:
					to = _step_toward(f, here, player_pos, String(k))
				elif RandomManager.randf() < 0.35:
					to = _random_step(f, here, String(k))
			"stalk":
				e["alert"] = true
				if int(run.steps) % max(1, int(s.get("stalker_step_every", 2))) == 0:
					to = _step_toward(f, here, player_pos, String(k), 9999)
					if to == player_pos and not f.features.get(player_pos, {}).is_empty() and String(f.features[player_pos].type) != "elite":
						to = here   # you're on a safe tile: it circles, but can't reach you
		e["pos"] = to
		if to == player_pos and caught == "":
			caught = String(k)
	return caught

func _random_step(f: Dictionary, from: Vector2i, me: String) -> Vector2i:
	var opts: Array = []
	for d in FloorGen.DIRS:
		if _elite_can_enter(f, from, from + d, me):
			opts.append(from + d)
	return opts[RandomManager.randi() % opts.size()] if not opts.is_empty() else from

## First step on the shortest path to `target` (within `reach` steps), or stay put.
func _step_toward(f: Dictionary, from: Vector2i, target: Vector2i, me: String, reach := 12) -> Vector2i:
	var prev := {from: from}
	var queue: Array[Vector2i] = [from]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		if c == target:
			var step := c
			while prev[step] != from:
				step = prev[step]
			return step
		if abs(c.x - from.x) + abs(c.y - from.y) > reach:
			continue
		for d in FloorGen.DIRS:
			var nb: Vector2i = c + d
			if not prev.has(nb) and ((nb == target and FloorGen.monster_cross(f, c, FloorGen.DIRS.find(d))) or _elite_can_enter(f, c, nb, me)):
				prev[nb] = c
				queue.append(nb)
	return from

# === THE STALKER ===
# On deeper floors something follows you in. After `stalker_after_steps` steps
# it enters at the floor's entrance and hunts you from anywhere, one step for
# every `stalker_step_every` of yours. It can't enter safe tiles (campfires,
# chests, gathering spots, the exit or stairs), and it can't climb ledges, so
# you can lose it. Beat it and it's gone until you next come to this floor.

## Does this floor get a Stalker? (and is it still to come or hunting)
func stalker_floor(location_id: String, floor_num: int) -> bool:
	var s = FloorGen.settings(location_id)
	var from := int(s.get("stalker_from_floor", 0))
	return from > 0 and floor_num >= from

func stalker_name(location_id: String) -> String:
	return String(FloorGen.settings(location_id).get("stalker_name", "the Stalker"))

func has_stalker() -> bool:
	return run.get("elites", {}).has(STALKER)

func _maybe_spawn_stalker(player: CharacterData, f: Dictionary, s: Dictionary, player_pos: Vector2i) -> void:
	if has_stalker() or bool(run.get("stalker_beaten", false)):
		return
	if not stalker_floor(String(run.location), int(run.floor)) or int(run.steps) < int(s.get("stalker_after_steps", 25)):
		return
	var at: Vector2i = f.start
	if abs(at.x - player_pos.x) + abs(at.y - player_pos.y) < 4:
		return   # not right on top of you: it waits until you've moved on
	run.elites[STALKER] = {"pos": at, "move": "stalk", "route": [at], "ri": 0, "rd": 1, "alert": true}
	run["stalker_arrived"] = true

## Steps the Stalker needs to reach `pos` (-1 if it isn't here or can't).
func stalker_distance(player: CharacterData, pos: Vector2i) -> int:
	if not has_stalker():
		return -1
	var f = layout(player, String(run.location), int(run.floor))
	var from: Vector2i = run.elites[STALKER].pos
	var dist := {from: 0}
	var queue: Array[Vector2i] = [from]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		if c == pos:
			return int(dist[c])
		for d in FloorGen.DIRS:
			var nb: Vector2i = c + d
			if not dist.has(nb) and ((nb == pos and FloorGen.monster_cross(f, c, FloorGen.DIRS.find(d))) or _elite_can_enter(f, c, nb, STALKER)):
				dist[nb] = int(dist[c]) + 1
				queue.append(nb)
	return -1

func mark_stalker_beaten() -> void:
	run.get("elites", {}).erase(STALKER)
	run["stalker_beaten"] = true

## Elites within `r` steps you can't see (for "footsteps nearby").
func elites_near(pos: Vector2i, r: int) -> int:
	var n := 0
	for k in run.get("elites", {}):
		var p: Vector2i = run.elites[k].pos
		if abs(p.x - pos.x) + abs(p.y - pos.y) <= r:
			n += 1
	return n

# === WARPS (field items) ===
# Items with "field_use" in items/consumables.json work while exploring:
#   "warp_town" - back to town with everything you carry (like the exit)
#   "warp_camp" - to a campfire on this floor that YOUR map marks correctly

## Field items you carry: [{id, name, use, count}]
func field_items(player: CharacterData) -> Array:
	var out: Array = []
	for id in player.inventory.items:
		var it = player.inventory.items[id].item
		if it is Item and String(it.field_use) != "":
			out.append({"id": String(id), "name": it.display_name, "use": String(it.field_use), "count": int(player.inventory.items[id].quantity)})
	out.sort_custom(func(a, b): return String(a.id) < String(b.id))
	return out

## Campfires on this floor your map marks with the campfire icon (where you can
## warp with a Waystone): [Vector2i], in reading order.
func warp_camps(player: CharacterData, location_id: String, floor_num: int) -> Array:
	var f = layout(player, location_id, floor_num)
	var m = state(player, location_id, floor_num)
	var out: Array = []
	for c in f.features:
		if String(f.features[c].type) == "campfire" and String(m.icons.get(ck(c), "")) == "campfire":
			out.append(c)
	out.sort_custom(func(a, b): return a.y < b.y or (a.y == b.y and a.x < b.x))
	return out

# === RESTORATIVES (potions etc. from the Items button) ===
# Consumables that heal, restore MP/SP, cure or revive work outside battle too.
# A single-target item (SELF or ALLY) can go to anyone in the party; ALL_ALLIES
# items hit everyone. Knocked-out party members only take revive items (Hel's
# Tear), and an item nobody needs is not spent.

const FIELD_KINDS := [Item.ConsumableType.HEAL, Item.ConsumableType.RESTORE, Item.ConsumableType.CURE, Item.ConsumableType.REVIVE]

## Restoratives you carry: [{id, name, count, all}] (all = hits the whole party).
func field_consumables(player: CharacterData) -> Array:
	var out: Array = []
	for id in player.inventory.items:
		var it = player.inventory.items[id].item
		if it is Item and it.item_type == Item.ItemType.CONSUMABLE and String(it.field_use) == "" and it.consumable_type in FIELD_KINDS:
			out.append({"id": String(id), "name": it.display_name, "count": int(player.inventory.items[id].quantity),
				"all": it.target_type == Item.TargetType.ALL_ALLIES})
	out.sort_custom(func(a, b): return String(a.name) < String(b.name))
	return out

## Would this item do anything for this character?
func item_helps(it: Item, c: CharacterData) -> bool:
	if c == null:
		return false
	if it.consumable_type == Item.ConsumableType.REVIVE:
		return not c.is_alive()
	if not c.is_alive():
		return false
	match it.consumable_type:
		Item.ConsumableType.HEAL:
			return c.current_hp < c.max_hp
		Item.ConsumableType.RESTORE:
			var mp: bool = it.restore_resource in ["MP", "BOTH"] and c.current_mp < c.max_mp
			var sp: bool = it.restore_resource in ["SP", "BOTH"] and c.current_sp < c.max_sp
			return mp or sp
		Item.ConsumableType.CURE:
			var heals: bool = (it.effect_power > 0 or (it.is_percentage_based and it.effect_percent > 0)) and c.current_hp < c.max_hp
			var fx: Dictionary = c.status_manager.active_effects if c.status_manager else {}
			var cures: bool = (not fx.is_empty()) if it.status_effect == Skill.StatusEffect.NONE else fx.has(it.status_effect)
			return heals or cures
	return false

## Use a restorative. target = index into crew for single-target items (ignored
## for ALL_ALLIES). Returns {ok, reason}; on failure the item is kept.
func use_consumable(player: CharacterData, crew: Array, item_id: String, target := 0) -> Dictionary:
	var it = ItemManager.get_item(item_id)
	if not (it is Item) or player.inventory.get_quantity(item_id) <= 0:
		return {"ok": false, "reason": "You don't have that."}
	if not (it.consumable_type in FIELD_KINDS) or String(it.field_use) != "":
		return {"ok": false, "reason": "The %s is no use here." % it.display_name}
	var targets: Array = []
	if it.target_type == Item.TargetType.ALL_ALLIES:
		targets = crew.filter(func(c): return item_helps(it, c))
	elif target >= 0 and target < crew.size() and item_helps(it, crew[target]):
		targets = [crew[target]]
	if targets.is_empty():
		var who: String = "Nobody" if it.target_type == Item.TargetType.ALL_ALLIES else (String(crew[target].name) if target >= 0 and target < crew.size() else "Nobody")
		return {"ok": false, "reason": "%s needs the %s right now." % [who, it.display_name] if who == "Nobody" else "%s doesn't need the %s right now." % [who, it.display_name]}
	var msg: String = it.use(player, targets)
	player.inventory.remove_item(item_id, 1)
	if targets.size() == 1 and it.target_type != Item.TargetType.ALL_ALLIES:
		msg += " (%s)" % String(targets[0].name)
	return {"ok": true, "reason": msg}

## Spend one field item. False if you don't have it.
func spend_field_item(player: CharacterData, item_id: String) -> bool:
	return player.inventory.remove_item(item_id, 1)

## Move to a tile (a warp): no danger, the Elites don't get a step.
func warp_to(player: CharacterData, c: Vector2i) -> void:
	run["pos"] = c
	run["danger"] = 0
	reveal(player, String(run.location), int(run.floor), c, int(run.facing), auto_path(player), auto_walls(player))

func mark_boss_beaten(player: CharacterData, location_id: String, floor_num: int) -> void:
	state(player, location_id, floor_num)["boss"] = true

# === THE EXPEDITION IN PROGRESS ===

func start_run(player: CharacterData, location_id: String, floor_num: int) -> void:
	var f = layout(player, location_id, floor_num)
	run = {"location": location_id, "floor": floor_num, "pos": f.start, "facing": int(f.facing),
		"danger": 0, "threshold": _roll_threshold(location_id), "camps": {}, "pending": {}, "elites": {}}
	var m = state(player, location_id, floor_num)
	for c in f.features:
		var ft: Dictionary = f.features[c]
		if String(ft.type) == "elite" and not m.elites.has(ck(c)):
			run.elites[ck(c)] = {"pos": c, "move": String(ft.get("move", "still")), "route": ft.get("route", [c]), "ri": 0, "rd": 1, "alert": false}
			run.elites[ck(c)].merge(elite_look(location_id))
	reveal(player, location_id, floor_num, f.start, int(f.facing), auto_path(player), auto_walls(player))
	run["tip"] = companion_tip(player, location_id, floor_num)
	CampfireMeet.place(player, location_id, floor_num)

## A companion who trusts you (bonds.json "tips") marks one thing they know of
## on a floor's map the first time you enter it: an Elite, a chest or a
## campfire. Returns the line to show, or "".
## `companions` defaults to your party (tests pass their own).
func companion_tip(player: CharacterData, location_id: String, floor_num: int, companions = null) -> String:
	var cfg: Dictionary = BondManager.cfg().get("tips", {})
	if cfg.is_empty() or not bool(cfg.get("enabled", true)):
		return ""
	var m = state(player, location_id, floor_num)
	if bool(m.get("tipped", false)):
		return ""
	var guide: Dictionary = {}
	for n in (PartyManager.members(player) if companions == null else companions):
		if PartyManager.is_hired(n) or BondManager.tier_reached(n) < int(cfg.get("tier", 1)):
			continue
		if guide.is_empty() or int(n.get("rapport", 0)) > int(guide.get("rapport", 0)):
			guide = n
	if guide.is_empty():
		return ""
	m["tipped"] = true
	if RandomManager.randf() > float(cfg.get("chance", 1.0)):
		return ""
	return mark_tip(player, location_id, floor_num, guide)

## `guide` marks one unfound Elite, chest or campfire (bonds.json tips.kinds)
## on your map. Returns the line to show, or "" if there's nothing to mark.
func mark_tip(player: CharacterData, location_id: String, floor_num: int, guide: Dictionary) -> String:
	var cfg: Dictionary = BondManager.cfg().get("tips", {})
	var m = state(player, location_id, floor_num)
	var f = layout(player, location_id, floor_num)
	for kind in cfg.get("kinds", ["elite", "chest", "campfire"]):
		var spots: Array = []
		for c in f.features:
			if String(f.features[c].type) == kind and not is_done(player, location_id, floor_num, c) and not m.icons.has(ck(c)):
				spots.append(c)
		if spots.is_empty():
			continue
		var c: Vector2i = spots[RandomManager.randi_range(0, spots.size() - 1)]
		set_icon(m, c, kind)
		var who := String(guide.get("name", "Your companion"))
		var line := String(cfg.get("lines", {}).get(kind, "%s marks something on your map."))
		if note_at(m, c) == "":
			set_note(m, c, "%s's tip" % who)
		return line % who
	return ""

func _roll_threshold(location_id: String) -> int:
	var s = FloorGen.settings(location_id)
	return RandomManager.randi_range(int(s.get("encounter_min", 8)), int(s.get("encounter_max", 16)))

## One step taken: returns true when a random encounter starts.
func step_danger(location_id: String) -> bool:
	var s = FloorGen.settings(location_id)
	run["danger"] = int(run.get("danger", 0)) + int(round(RandomManager.randi_range(int(s.get("danger_per_step_min", 1)), int(s.get("danger_per_step_max", 2))) * RunState.mult("encounter_mult")))
	if int(run.danger) >= int(run.get("threshold", 12)):
		run["danger"] = 0
		run["threshold"] = _roll_threshold(location_id)
		return true
	return false

## 0..1 for the danger gauge.
func danger_ratio() -> float:
	return clamp(float(run.get("danger", 0)) / max(1, int(run.get("threshold", 12))), 0.0, 1.0)

# === SETTINGS (per character) ===

func auto_path(player: CharacterData) -> bool:
	return bool(player.town_state.get("map_settings", {}).get("auto_path", true))

func auto_walls(player: CharacterData) -> bool:
	return bool(player.town_state.get("map_settings", {}).get("auto_walls", false))

func set_setting(player: CharacterData, k: String, v: bool) -> void:
	if not player.town_state.has("map_settings"):
		player.town_state["map_settings"] = {}
	player.town_state.map_settings[k] = v

# === THE GUILD MAP TRADE ===

func _market(player: CharacterData) -> Dictionary:
	if not player.town_state.has("map_guild"):
		player.town_state["map_guild"] = {}
	_check_layouts(player)
	return player.town_state["map_guild"]

func _mcfg() -> Dictionary:
	return cfg().get("maps", {})

func value_of(total: float, floor_num: int) -> int:
	return int(round(float(_mcfg().get("base_value", 220)) * RewardsManager.floor_scale(floor_num) * total * total))

## {ok, pay, reason}
func sell_quote(player: CharacterData, location_id: String, floor_num: int) -> Dictionary:
	var c = completion(player, location_id, floor_num)
	if float(c.routes) < float(_mcfg().get("min_routes_to_sell", 0.5)):
		return {"ok": false, "pay": 0, "reason": "The Guild wants at least %d%% of the routes drawn." % int(round(float(_mcfg().get("min_routes_to_sell", 0.5)) * 100))}
	var m = state(player, location_id, floor_num)
	var pay = value_of(float(c.total), floor_num) - int(m.get("sold", 0))
	if pay <= 0:
		return {"ok": false, "pay": 0, "reason": "You've already sold this map. Improve it to sell an update."}
	return {"ok": true, "pay": pay, "reason": ""}

func sell(player: CharacterData, location_id: String, floor_num: int) -> int:
	var q = sell_quote(player, location_id, floor_num)
	if not q.ok:
		return 0
	var m = state(player, location_id, floor_num)
	m["sold"] = int(m.get("sold", 0)) + int(q.pay)
	player.currency.add(int(q.pay))
	var c = completion(player, location_id, floor_num)
	var k = key(location_id, floor_num)
	var market = _market(player)
	var have: Dictionary = market.get(k, {})
	if have.is_empty() or float(c.routes) >= float(have.get("routes", 0.0)):
		# secrets stay secret: the Guild's copy never shows hidden passages or what's behind them
		var lf = layout(player, location_id, floor_num)
		var hidden: Dictionary = lf.get("secret_cells", {})
		var fw := int(lf.w)
		var own := ""
		var paint: String = m.paint
		for i in range(paint.length()):
			var ch := paint[i]
			if hidden.has(Vector2i(i % fw, i / fw)):
				ch = PAINT_BLANK
			own += ch if ch in ["f", "w"] else PAINT_BLANK
		var edges := ""
		var mine_e: String = m.get("edges", "")
		for i in range(mine_e.length()):
			var se: Array = slot_edge(lf, i)
			var t0: Vector2i = se[0]
			var t1: Vector2i = t0 + FloorGen.DIRS[int(se[1])]
			if FloorGen.secret_at(lf, t0, int(se[1])) and mine_e[i] != PAINT_BLANK:
				edges += "w"   # a hidden passage you mapped sells as plain wall
			else:
				edges += "w" if mine_e[i] == "w" and not hidden.has(t0) and not hidden.has(t1) else PAINT_BLANK
		var icons := {}
		var dirs := {}
		for ik in m.icons:
			if String(m.icons[ik]) in FloorGen.LANDMARKS + ["door", "shortcut", "oneway"] and not hidden.has(parse_ck(String(ik))):
				icons[ik] = m.icons[ik]
				if m.get("icon_dirs", {}).has(ik):
					dirs[ik] = int(m.icon_dirs[ik])
		var notes := {}
		for nk in m.get("notes", {}):
			if not hidden.has(parse_ck(String(nk))):
				notes[nk] = m.notes[nk]
		market[k] = {"layout": FloorGen.LAYOUT_VERSION, "by": player.name, "paint": own, "edges": edges, "icons": icons, "icon_dirs": dirs, "notes": notes, "routes": float(c.routes),
			"total": float(c.total), "day": WorldClock.day(player)}
	return int(q.pay)

## Maps on sale for a location: [{floor, by, routes, price, survey}] (floors you
## could reach, better than what you already drew).
func offers(player: CharacterData, location_id: String) -> Array:
	var out: Array = []
	var market = _market(player)
	var npc_top = _npc_deepest(player, location_id)
	var top = max(player.get_max_floor(location_id), 1)
	for fl in range(1, top + 1):
		var k = key(location_id, fl)
		var sale: Dictionary = market.get(k, {})
		var survey := false
		if (sale.is_empty() or String(sale.get("by", "")) == player.name) and fl <= npc_top:
			sale = _npc_survey(player, location_id, fl)
			survey = true
		if sale.is_empty():
			continue
		var mine = completion(player, location_id, fl)
		if float(sale.get("routes", 0)) <= float(mine.routes) + 0.01:
			continue
		if String(state(player, location_id, fl).get("bought", "")) == String(sale.get("by", "")) + str(sale.get("day", 0)):
			continue
		var price = int(round(value_of(float(sale.get("routes", 0)), fl) * float(_mcfg().get("buy_markup", 1.4))))
		out.append({"floor": fl, "by": String(sale.get("by", "")), "routes": float(sale.get("routes", 0)), "price": max(10, price), "survey": survey})
	return out

func buy(player: CharacterData, location_id: String, floor_num: int) -> bool:
	var offer = null
	for o in offers(player, location_id):
		if int(o.floor) == floor_num:
			offer = o
	if offer == null or not player.currency.subtract(int(offer.price)):
		return false
	var sale: Dictionary = _npc_survey(player, location_id, floor_num) if offer.survey else _market(player).get(key(location_id, floor_num), {})
	var f = layout(player, location_id, floor_num)
	var m = state(player, location_id, floor_num)
	var theirs: String = sale.get("paint", "")
	var mine: String = m.paint
	var out := ""
	for i in range(mine.length()):
		var ch := mine[i]
		if ch == PAINT_BLANK and i < theirs.length() and theirs[i] in ["f", "w"]:
			ch = theirs[i].to_upper()
		out += ch
	m["paint"] = out
	var their_e: String = sale.get("edges", "")
	var my_e: String = m.get("edges", "")
	if their_e.length() == my_e.length():
		var oe := ""
		for i in range(my_e.length()):
			oe += "W" if my_e[i] == PAINT_BLANK and their_e[i] == "w" else my_e[i]
		m["edges"] = oe
	for ik in sale.get("icons", {}):
		if not m.icons.has(ik):
			m.icons[ik] = sale.icons[ik]
			if sale.get("icon_dirs", {}).has(ik):
				m.icon_dirs[ik] = int(sale.icon_dirs[ik])
	for nk in sale.get("notes", {}):
		if not m.notes.has(nk):
			m.notes[nk] = String(sale.notes[nk])
	# a bought map lifts the fog where it shows the way
	var s: String = m.seen
	var seen := ""
	for i in range(s.length()):
		seen += "1" if (i < out.length() and out[i] != PAINT_BLANK) else s[i]
	m["seen"] = seen
	m["bought"] = String(sale.get("by", "")) + str(sale.get("day", 0))
	return true

## Deepest floor at a location that the Guild's adventurers have worked.
func _npc_deepest(player: CharacterData, location_id: String) -> int:
	var top := 0
	for npc in player.town_state.get("adventurers", {}).get("list", []):
		for jk in ["last_job", "job"]:
			var j = npc.get(jk, {})
			if j is Dictionary and String(j.get("location", "")) == location_id:
				top = max(top, int(j.get("floor", 0)) - (1 if jk == "job" else 0))
	return max(top, 2)

## A Guild surveyor's partial map: the routes nearest the entrance, walls beside
## them, the exit and (if reached) the stairs.
func _npc_survey(player: CharacterData, location_id: String, floor_num: int) -> Dictionary:
	var f = layout(player, location_id, floor_num)
	var rng := RandomNumberGenerator.new()
	rng.seed = FloorGen.floor_seed(world_seed(player), location_id, floor_num) + 77
	var frac = rng.randf_range(float(_mcfg().get("npc_route_min", 0.55)), float(_mcfg().get("npc_route_max", 0.85)))
	var want = int(f.walkable * frac)
	var paint := PackedStringArray()
	paint.resize(int(f.w) * int(f.h))
	paint.fill(PAINT_BLANK)
	var seen := {f.start: true}
	var queue: Array[Vector2i] = [f.start]
	var got := 0
	var icons := {ck(f.start): "exit"}
	var notes := {}
	var edges := PackedStringArray()
	edges.resize(edges_len(f))
	edges.fill(PAINT_BLANK)
	while not queue.is_empty() and got < want:
		var c: Vector2i = queue.pop_front()
		paint[idx(f, c)] = "f"
		got += 1
		var ft: Dictionary = f.features.get(c, {})
		if String(ft.get("type", "")) in ["stairs", "campfire"]:
			icons[ck(c)] = String(ft.type)
			var line := String(_mcfg().get("survey_note_" + String(ft.type), ""))
			if line != "":
				notes[ck(c)] = line
		for di in range(4):
			var nb: Vector2i = c + FloorGen.DIRS[di]
			if FloorGen.wall_between(f, c, di) or FloorGen.secret_at(f, c, di) or not FloorGen.shortcut_at(f, c, di).is_empty():
				var es := edge_slot(f, c, di)   # surveyors draw walls on the edges
				if es >= 0:
					edges[es] = "w"
			elif not seen.has(nb):
				seen[nb] = true
				queue.append(nb)
	return {"by": "Guild survey", "paint": "".join(paint), "edges": "".join(edges), "icons": icons, "notes": notes, "routes": float(min(got, int(f.walkable))) / max(1, int(f.walkable)), "day": 0}
