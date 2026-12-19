# res://scripts/exploration/FloorGen.gd
# Builds one exploration floor from a seed: by default a maze of corridors one
# tile wide with a solid tile between them, some loops and a few wide rooms
# ("walls": "edge" builds the older thin-walled maze instead), then an exit
# back to town, the boss guarding the stairs down, chests, gathering spots,
# campfires, Elite foes (each with its own way of moving), and on the lines:
# doors, shortcuts (cleared from the deep side), one-way ledges (slide down,
# can't climb back) and hidden passages into secret areas. The same seed always
# gives the same floor, so a world (one seed) keeps its layouts and every
# character in it walks the same ones. See "EDGE WALLS" below.
#
#   var f := FloorGen.generate(seed, "goblin_forest", 3)
#   FloorGen.wall_between(f, Vector2i(2, 3), 1)   # a wall east of tile (2, 3)?
class_name FloorGen
extends RefCounted

const WALL := 0
const PATH := 1

## N, E, S, W
const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

## Feature types and whether they count as a landmark on the map.
const LANDMARKS := ["exit", "stairs", "campfire"]

## Settings for a location (defaults merged with the location's own).
static func settings(location_id: String) -> Dictionary:
	var data = DataRegistry.get_data("exploration")
	if not (data is Dictionary):
		return {}
	var out: Dictionary = data.get("defaults", {}).duplicate(true)
	var own: Dictionary = data.get("locations", {}).get(location_id, {})
	for k in own:
		if k == "theme" and out.has("theme"):
			var t: Dictionary = out.theme.duplicate()
			t.merge(own.theme, true)
			out["theme"] = t
		else:
			out[k] = own[k]
	return out

static func size_for(location_id: String, floor_num: int) -> int:
	var s = settings(location_id)
	var n = int(s.get("size_base", 15)) + 2 * int((floor_num - 1) / max(1, int(s.get("size_per_floors", 3))))
	n = min(n, int(s.get("size_max", 31)))
	return n if n % 2 == 1 else n + 1

static func floor_seed(world_seed: int, location_id: String, floor_num: int) -> int:
	return hash("%d|%s|%d" % [world_seed, location_id, floor_num])

## Edge-wall floors are smaller than tile mazes for the same walk: the size
## for tile walls times "edge_scale" (a 15-tile maze becomes 11 tiles across,
## about the same walk: every tile of a thin-walled maze is ground).
static func edge_size(location_id: String, floor_num: int) -> int:
	var s = settings(location_id)
	return max(5, int(round(size_for(location_id, floor_num) * float(s.get("edge_scale", 0.7)))))

## Does this location build tile-wall mazes ("walls": "tile") instead of edge walls?
static func tile_walls(location_id: String) -> bool:
	return String(settings(location_id).get("walls", "tile")) == "tile"

static func generate(world_seed: int, location_id: String, floor_num: int) -> Dictionary:
	var hm := handmade(location_id, floor_num)
	if not hm.is_empty():
		var built := build_handmade(hm, location_id, floor_num)
		if not built.is_empty():
			return built
	if tile_walls(location_id):
		return _generate_tiles(world_seed, location_id, floor_num)
	return _generate_edges(world_seed, location_id, floor_num)

## A tile-wall maze (walls are whole tiles), turned into the edge model.
static func _generate_tiles(world_seed: int, location_id: String, floor_num: int) -> Dictionary:
	var s = settings(location_id)
	var rng := RandomNumberGenerator.new()
	rng.seed = floor_seed(world_seed, location_id, floor_num)
	var n := size_for(location_id, floor_num)
	var w := n
	var h := n
	var grid := PackedByteArray()
	grid.resize(w * h)
	grid.fill(WALL)

	# 1. Maze (iterative backtracker on odd cells), starting at the bottom edge
	var start := Vector2i(1 + 2 * rng.randi_range(0, (w - 3) / 2), h - 2)
	grid[start.y * w + start.x] = PATH
	var stack: Array[Vector2i] = [start]
	while not stack.is_empty():
		var c: Vector2i = stack.back()
		var options: Array[Vector2i] = []
		for d in DIRS:
			var nxt: Vector2i = c + d * 2
			if nxt.x > 0 and nxt.y > 0 and nxt.x < w - 1 and nxt.y < h - 1 and grid[nxt.y * w + nxt.x] == WALL:
				options.append(d)
		if options.is_empty():
			stack.pop_back()
			continue
		var pick: Vector2i = options[rng.randi() % options.size()]
		var mid: Vector2i = c + pick
		var to: Vector2i = c + pick * 2
		grid[mid.y * w + mid.x] = PATH
		grid[to.y * w + to.x] = PATH
		stack.append(to)

	# 2. Loops: knock out some walls between two paths
	var loop_chance := float(s.get("loop_chance", 0.12))
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			if grid[y * w + x] != WALL or rng.randf() >= loop_chance:
				continue
			var horiz = grid[y * w + x - 1] == PATH and grid[y * w + x + 1] == PATH
			var vert = grid[(y - 1) * w + x] == PATH and grid[(y + 1) * w + x] == PATH
			if horiz != vert:
				grid[y * w + x] = PATH

	# 3. Rooms: wide open rectangles laid on the maze's grid (they start and end
	# on odd tiles, so their sides line up with the corridors around them).
	# Bigger floors get bigger rooms; rooms keep a wall tile between them.
	var want_rooms := int(s.get("clearings", 2)) + int((floor_num - 1) / max(1, int(s.get("clearings_per_floors", 99))))
	var room_min: int = max(3, int(s.get("room_min", 3)))
	var room_max: int = max(room_min, int(s.get("room_max", 7)))
	room_max = min(room_max, max(3, (n - 3) / 2))
	var rooms: Array[Rect2i] = []
	var tries := 0
	while rooms.size() < want_rooms and tries < 60:
		tries += 1
		var rw: int = room_min + 2 * rng.randi_range(0, (room_max - room_min) / 2)
		var rh: int = room_min + 2 * rng.randi_range(0, (room_max - room_min) / 2)
		rw |= 1
		rh |= 1
		if rw > w - 2 or rh > h - 4:
			continue
		# rooms stay off the bottom corridor row, so the entrance opens on a path
		var rx := 1 + 2 * rng.randi_range(0, (w - 2 - rw) / 2)
		var ry := 1 + 2 * rng.randi_range(0, (h - 4 - rh) / 2)
		var r := Rect2i(rx, ry, rw, rh)
		var clash := false
		for o in rooms:
			if o.grow(1).intersects(r):
				clash = true
				break
		if clash:
			continue
		rooms.append(r)
		for yy in range(ry, ry + rh):
			for xx in range(rx, rx + rw):
				grid[yy * w + xx] = PATH
	# A room is entered by a few doorways, not from every side: close the gaps
	# in its rim (in a random order) while the floor stays in one piece.
	var max_ways: int = max(1, int(s.get("room_entrances", 3)))
	for r in rooms:
		var ways: Array[Vector2i] = []
		for x in range(r.position.x, r.end.x):
			ways.append(Vector2i(x, r.position.y - 1))
			ways.append(Vector2i(x, r.end.y))
		for y in range(r.position.y, r.end.y):
			ways.append(Vector2i(r.position.x - 1, y))
			ways.append(Vector2i(r.end.x, y))
		var open: Array[Vector2i] = []
		for c in ways:
			if c.x > 0 and c.y > 0 and c.x < w - 1 and c.y < h - 1 and grid[c.y * w + c.x] == PATH:
				open.append(c)
		for i in range(open.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp := open[i]
			open[i] = open[j]
			open[j] = tmp
		var left := open.size()
		for c in open:
			if left <= max_ways:
				break
			grid[c.y * w + c.x] = WALL
			if _tiles_in_one_piece(grid, w, h, start):
				left -= 1
			else:
				grid[c.y * w + c.x] = PATH

	# 4. Distances from the entrance
	var dist := {}
	dist[start] = 0
	var queue: Array[Vector2i] = [start]
	var far := start
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		if dist[c] > dist[far]:
			far = c
		for d in DIRS:
			var nb: Vector2i = c + d
			if not dist.has(nb) and _is_path(grid, w, h, nb):
				dist[nb] = dist[c] + 1
				queue.append(nb)
	var max_d: int = max(1, int(dist[far]))

	var features := {}
	features[start] = {"type": "exit"}
	features[far] = {"type": "stairs"}   # the floor boss guards it

	var nbcount := func(c: Vector2i) -> int:
		var cnt := 0
		for d in DIRS:
			if _is_path(grid, w, h, c + d):
				cnt += 1
		return cnt
	var key_order := func(a: Vector2i, b: Vector2i) -> bool: return (a.y * w + a.x) < (b.y * w + b.x)

	# Dead ends, farthest first
	var dead_ends: Array[Vector2i] = []
	for c in dist:
		if not features.has(c) and nbcount.call(c) == 1:
			dead_ends.append(c)
	dead_ends.sort_custom(func(a, b): return dist[a] > dist[b] or (dist[a] == dist[b] and (a.y * w + a.x) < (b.y * w + b.x)))

	# 5. Secret areas: a dead-end branch walled off by a hidden passage. The
	# passage looks like a wall; the branch holds a richer chest.
	var secret_cells := {}
	var secret_doors := {}
	var want_secrets := int(s.get("secrets", 1)) + int((floor_num - 1) / max(1, int(s.get("secrets_per_floors", 6))))
	var candidates := dead_ends.duplicate()
	_shuffle(candidates, rng)
	for de in candidates:
		if secret_doors.size() >= want_secrets:
			break
		var branch: Array[Vector2i] = [de]
		var prev: Vector2i = de
		var cur: Vector2i = de
		var junction := Vector2i(-1, -1)
		while true:
			var nxt := Vector2i(-1, -1)
			for d in DIRS:
				var nb: Vector2i = cur + d
				if nb != prev and _is_path(grid, w, h, nb):
					nxt = nb
					break
			if nxt.x < 0:
				break
			if nbcount.call(nxt) >= 3:
				junction = nxt
				break
			prev = cur
			cur = nxt
			branch.append(cur)
			if branch.size() > 8:
				break
		if junction.x < 0 or branch.size() < 2 or branch.size() > 8:
			continue
		var clash := false
		for c in branch:
			if features.has(c) or secret_cells.has(c) or secret_cells.has(junction):
				clash = true
		if clash:
			continue
		for c in branch:
			secret_cells[c] = true
		secret_doors[branch.back()] = true
		features[de] = {"type": "chest", "secret": true}

	# Normal chests in the remaining dead ends
	var open_dead: Array[Vector2i] = []
	for c in dead_ends:
		if not secret_cells.has(c):
			open_dead.append(c)
	var chests := int(s.get("chests", 3))
	for i in range(min(chests, open_dead.size())):
		features[open_dead[i]] = {"type": "chest"}
	var spare: Array[Vector2i] = []
	for i in range(chests, open_dead.size()):
		spare.append(open_dead[i])

	var corridors: Array[Vector2i] = []
	for c in dist:
		if not features.has(c) and not secret_cells.has(c) and nbcount.call(c) == 2:
			corridors.append(c)
	corridors.sort_custom(key_order)
	var shuffled := corridors.duplicate()
	_shuffle(shuffled, rng)

	# Gathering spots: leftover dead ends, then corridors
	var gather_pool: Array[Vector2i] = spare.duplicate()
	gather_pool.append_array(shuffled)
	var placed := 0
	for c in gather_pool:
		if placed >= int(s.get("gather_spots", 3)):
			break
		if features.has(c) or int(dist[c]) < 3:
			continue
		features[c] = {"type": "gather"}
		placed += 1

	# Campfires about halfway in
	var camps := int(s.get("campfires", 1))
	var mid_tiles: Array[Vector2i] = []
	for c in dist:
		var fr := float(dist[c]) / max_d
		if fr > 0.4 and fr < 0.65 and not features.has(c) and not secret_cells.has(c):
			mid_tiles.append(c)
	mid_tiles.sort_custom(key_order)
	_shuffle(mid_tiles, rng)
	for i in range(min(camps, mid_tiles.size())):
		features[mid_tiles[i]] = {"type": "campfire"}

	# 6. Shortcuts: a wall between two paths that are far apart by foot. It can
	# only be cleared from the deeper side, and then it stays open.
	var shortcuts := {}
	var want_cuts := int(s.get("shortcuts", 1)) + int((floor_num - 1) / max(1, int(s.get("shortcuts_per_floors", 8))))
	var cut_options: Array = []
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			var c := Vector2i(x, y)
			if grid[y * w + x] != WALL:
				continue
			for pair in [[Vector2i(-1, 0), Vector2i(1, 0)], [Vector2i(0, -1), Vector2i(0, 1)]]:
				var a1: Vector2i = c + pair[0]
				var b1: Vector2i = c + pair[1]
				if dist.has(a1) and dist.has(b1) and not secret_cells.has(a1) and not secret_cells.has(b1):
					var gap = abs(int(dist[a1]) - int(dist[b1]))
					if gap >= max(10, int(max_d * 0.4)):
						var deep: Vector2i = a1 if int(dist[a1]) > int(dist[b1]) else b1
						var near: Vector2i = b1 if deep == a1 else a1
						cut_options.append({"cell": c, "gap": gap, "from": deep, "to": near})
	cut_options.sort_custom(func(p, q): return p.gap > q.gap or (p.gap == q.gap and (p.cell.y * w + p.cell.x) < (q.cell.y * w + q.cell.x)))
	for o in cut_options:
		if shortcuts.size() >= want_cuts:
			break
		var too_close := false
		for k in shortcuts:
			if (k - o.cell).length() < 4:
				too_close = true
		if not too_close and not features.has(o.from) and not features.has(o.to):
			shortcuts[o.cell] = {"from": o.from, "to": o.to}

	# 7. Doors on straight corridors: they hide what lies beyond
	var doors := {}
	for c in shuffled:
		if doors.size() >= int(s.get("doors", 3)):
			break
		if features.has(c) or int(dist[c]) < 3 or _near_feature(features, c):
			continue
		var straight = (_is_path(grid, w, h, c + DIRS[0]) and _is_path(grid, w, h, c + DIRS[2])) or (_is_path(grid, w, h, c + DIRS[1]) and _is_path(grid, w, h, c + DIRS[3]))
		var near_door := false
		for d in DIRS:
			if doors.has(c + d) or shortcuts.has(c + d):
				near_door = true
		if straight and not near_door:
			doors[c] = true

	# 8. One-way ledges: a corridor tile you can only cross one way (toward the
	# entrance - a quick way back). Only where the floor stays fully connected
	# both ways, so a ledge never traps you.
	var one_ways := {}
	var want_ledges := int(s.get("one_ways", 1)) + int((floor_num - 1) / max(1, int(s.get("one_ways_per_floors", 5))))
	if want_ledges > 0:
		var total_paths := 0
		for i in range(grid.size()):
			if grid[i] == PATH:
				total_paths += 1
		for c in shuffled:
			if one_ways.size() >= want_ledges:
				break
			if features.has(c) or doors.has(c) or int(dist[c]) < 3 or _near_feature(features, c):
				continue
			var axis := -1
			if _is_path(grid, w, h, c + DIRS[0]) and _is_path(grid, w, h, c + DIRS[2]):
				axis = 0
			elif _is_path(grid, w, h, c + DIRS[1]) and _is_path(grid, w, h, c + DIRS[3]):
				axis = 1
			if axis < 0:
				continue
			var near_other := false
			for d in DIRS:
				if one_ways.has(c + d) or doors.has(c + d) or shortcuts.has(c + d):
					near_other = true
			if near_other:
				continue
			# point toward the side nearer the entrance
			var a_side: Vector2i = c + DIRS[axis]
			var b_side: Vector2i = c + DIRS[axis + 2]
			var dir_i: int = axis if int(dist[a_side]) < int(dist[b_side]) else axis + 2
			one_ways[c] = dir_i
			if not _connected_both_ways(grid, w, h, start, one_ways, total_paths):
				one_ways.erase(c)

	# 9. Elites on corridors, not too close to the entrance. Each one moves its
	# own way: stands guard, patrols, wanders, or chases you on sight.
	var elites := int(s.get("elites", 1)) + int((floor_num - 1) / max(1, int(s.get("elites_per_floors", 4))))
	var moves: Dictionary = s.get("elite_moves", {"still": 1, "patrol": 2, "wander": 1, "chase": 1})
	var placed_elites := 0
	for c in shuffled:
		if placed_elites >= elites:
			break
		var fr := float(dist[c]) / max_d
		if fr <= 0.3 or features.has(c) or doors.has(c) or one_ways.has(c) or _near_feature(features, c):
			continue
		var mv := _pick_weighted(moves, rng)
		var route: Array = [c]
		if mv == "patrol":
			var cur: Vector2i = c
			var dir := -1
			for i in range(int(s.get("patrol_length", 5)) - 1):
				var step := Vector2i(-1, -1)
				var order: Array = [dir] if dir >= 0 else []
				for k in range(4):
					if k != dir:
						order.append(k)
				for k in order:
					var nb: Vector2i = cur + DIRS[k]
					if _is_path(grid, w, h, nb) and not route.has(nb) and not features.has(nb) and not secret_cells.has(nb) and not one_ways.has(nb):
						step = nb
						dir = k
						break
				if step.x < 0:
					break
				route.append(step)
				cur = step
		features[c] = {"type": "elite", "move": mv, "route": route}
		placed_elites += 1

	var walkable := 0
	for i in range(grid.size()):
		if grid[i] == PATH and not secret_cells.has(Vector2i(i % w, i / w)):
			walkable += 1
	var facing := 0
	for i in range(4):
		if _is_path(grid, w, h, start + DIRS[i]):
			facing = i
			break
	return _tile_to_edges({"w": w, "h": h, "grid": grid, "start": start, "facing": facing, "features": features,
		"walkable": walkable, "location": location_id, "floor": floor_num,
		"doors": doors, "shortcuts": shortcuts, "one_ways": one_ways, "secret_doors": secret_doors, "secret_cells": secret_cells})

## Can you step from `a` to the next tile `b`? Not up a one-way ledge.
## (one_ways: {edge key: the direction index it may be crossed in})
static func _step_ok(one_ways: Dictionary, a: Vector2i, b: Vector2i) -> bool:
	if one_ways.is_empty():
		return true
	var k := DIRS.find(b - a)
	if k < 0:
		return true
	var l := int(one_ways.get(ekey(a, k), -1))
	return l < 0 or l == k

static func step_ok(f: Dictionary, a: Vector2i, b: Vector2i) -> bool:
	return _step_ok(f.get("one_ways", {}), a, b)

## Every open tile reachable from the entrance, and the entrance reachable from
## every open tile, over open edges (not `blocked` ones) with the ledge rules.
static func _edges_connected(wl: PackedByteArray, w: int, h: int, start: Vector2i, one_ways: Dictionary, blocked: Dictionary, total: int) -> bool:
	for backward in [false, true]:
		var seen := {start: true}
		var queue: Array[Vector2i] = [start]
		while not queue.is_empty():
			var c: Vector2i = queue.pop_back()
			for i in range(4):
				var nb: Vector2i = c + DIRS[i]
				if seen.has(nb) or (wl[c.y * w + c.x] & (1 << i)) != 0 or blocked.has(ekey(c, i)):
					continue
				var ok := _step_ok(one_ways, nb, c) if backward else _step_ok(one_ways, c, nb)
				if ok:
					seen[nb] = true
					queue.append(nb)
		if seen.size() != total:
			return false
	return true

## Tile-maze ledges (before they become edges): one_ways is {tile: direction
## it may be crossed in}; you can't enter or leave that tile against it.
static func _tile_step_ok(one_ways: Dictionary, a: Vector2i, b: Vector2i) -> bool:
	var k := DIRS.find(b - a)
	if one_ways.is_empty() or k < 0:
		return true
	var against := (k + 2) % 4
	return not ((one_ways.has(b) and int(one_ways[b]) == against) or (one_ways.has(a) and int(one_ways[a]) == against))

static func _connected_both_ways(grid: PackedByteArray, w: int, h: int, start: Vector2i, one_ways: Dictionary, total: int) -> bool:
	for backward in [false, true]:
		var seen := {start: true}
		var queue: Array[Vector2i] = [start]
		while not queue.is_empty():
			var c: Vector2i = queue.pop_back()
			for d in DIRS:
				var nb: Vector2i = c + d
				if seen.has(nb) or not _is_path(grid, w, h, nb):
					continue
				var ok := _tile_step_ok(one_ways, nb, c) if backward else _tile_step_ok(one_ways, c, nb)
				if ok:
					seen[nb] = true
					queue.append(nb)
		if seen.size() != total:
			return false
	return true

static func _pick_weighted(weights: Dictionary, rng: RandomNumberGenerator) -> String:
	var total := 0.0
	var keys: Array = weights.keys()
	keys.sort()
	for k in keys:
		total += float(weights[k])
	var r := rng.randf() * total
	for k in keys:
		r -= float(weights[k])
		if r <= 0.0:
			return String(k)
	return String(keys[0]) if not keys.is_empty() else "still"

# === HANDMADE FLOORS ===
# data/explore_floors.json holds floors drawn by hand (in the content manager)
# as rows of characters. A handmade floor replaces the generated one for that
# location and floor, in every world. Legend (see LEGEND):
#   #  wall              .  path               S  entrance (you start here)
#   B  stairs + guardian C  chest              F  campfire
#   G  gathering spot    D  door               T  shortcut (cleared from the deep side)
#   H  hidden passage    h  secret path        $  hidden chest (in a secret area)
#   E  Elite (stands guard)  P  Elite (patrols)  W  Elite (wanders)  X  Elite (chases)
#   ^ > v <  one-way ledge: the way you may cross it

const LEGEND := {"#": "wall", ".": "path", "S": "entrance", "B": "stairs + guardian", "C": "chest",
	"F": "campfire", "G": "gathering spot", "D": "door", "T": "shortcut", "H": "hidden passage",
	"h": "secret path", "$": "hidden chest", "E": "Elite (still)", "P": "Elite (patrol)",
	"W": "Elite (wander)", "X": "Elite (chase)", "^": "ledge (cross north)", ">": "ledge (cross east)",
	"v": "ledge (cross south)", "<": "ledge (cross west)"}
const _ELITE_CHARS := {"E": "still", "P": "patrol", "W": "wander", "X": "chase"}
const _LEDGE_CHARS := {"^": 0, ">": 1, "v": 2, "<": 3}

## The handmade floor for a location and floor ({} if it's generated).
static func handmade(location_id: String, floor_num: int) -> Dictionary:
	var data = DataRegistry.get_data("explore_floors")
	if not (data is Dictionary):
		return {}
	for id in data.get("floors", {}):
		var fd: Dictionary = data.floors[id]
		if String(fd.get("location", "")) == location_id and int(fd.get("floor", 0)) == floor_num and not bool(fd.get("disabled", false)):
			var out := fd.duplicate(true)
			out["id"] = String(id)
			return out
	return {}

## Problems with a handmade floor's rows ([] when it's playable). The content
## manager checks the same rules (DevTools/cm/validate.py).
static func check_rows(rows: Array) -> Array:
	if is_edge_rows(rows):
		return _check_edge_rows(rows)
	var errs: Array = []
	if rows.size() < 3:
		return ["needs at least 3 rows"]
	var w := String(rows[0]).length()
	var counts := {}
	for y in range(rows.size()):
		var r := String(rows[y])
		if r.length() != w:
			errs.append("row %d is %d wide, row 1 is %d" % [y + 1, r.length(), w])
		for x in range(r.length()):
			var ch := r[x]
			if not LEGEND.has(ch):
				errs.append("row %d: unknown tile '%s'" % [y + 1, ch])
			counts[ch] = int(counts.get(ch, 0)) + 1
			if (y == 0 or y == rows.size() - 1 or x == 0 or x == w - 1) and ch != "#":
				errs.append("row %d: the edge must be wall (#)" % (y + 1))
	if int(counts.get("S", 0)) != 1:
		errs.append("needs exactly one entrance (S)")
	if int(counts.get("B", 0)) != 1:
		errs.append("needs exactly one stairs + guardian (B)")
	return errs

## Build the floor dictionary (same shape as generate()) from handmade rows.
static func build_handmade(hm: Dictionary, location_id: String, floor_num: int) -> Dictionary:
	var rows: Array = hm.get("rows", [])
	if not check_rows(rows).is_empty():
		push_warning("FloorGen: handmade floor %s has problems: %s" % [String(hm.get("id", "")), ", ".join(check_rows(rows))])
		return {}
	if is_edge_rows(rows):
		return _build_edge_rows(hm, location_id, floor_num)
	var s = settings(location_id)
	var h := rows.size()
	var w := String(rows[0]).length()
	var grid := PackedByteArray()
	grid.resize(w * h)
	grid.fill(WALL)
	var features := {}
	var doors := {}
	var one_ways := {}
	var secret_cells := {}
	var secret_doors := {}
	var cut_cells: Array[Vector2i] = []
	var start := Vector2i(-1, -1)
	for y in range(h):
		var r := String(rows[y])
		for x in range(w):
			var ch := r[x]
			var c := Vector2i(x, y)
			if ch == "#" or ch == "T":
				if ch == "T":
					cut_cells.append(c)
				continue
			grid[y * w + x] = PATH
			match ch:
				"S":
					start = c
					features[c] = {"type": "exit"}
				"B": features[c] = {"type": "stairs"}
				"C": features[c] = {"type": "chest"}
				"F": features[c] = {"type": "campfire"}
				"G": features[c] = {"type": "gather"}
				"D": doors[c] = true
				"H":
					secret_cells[c] = true
					secret_doors[c] = true
				"h": secret_cells[c] = true
				"$":
					secret_cells[c] = true
					features[c] = {"type": "chest", "secret": true}
			if _ELITE_CHARS.has(ch):
				features[c] = {"type": "elite", "move": String(_ELITE_CHARS[ch]), "route": [c]}
			if _LEDGE_CHARS.has(ch):
				one_ways[c] = int(_LEDGE_CHARS[ch])
	# distances from the entrance (for shortcut sides)
	var dist := {start: 0}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		for d in DIRS:
			var nb: Vector2i = c + d
			if not dist.has(nb) and _is_path(grid, w, h, nb) and _tile_step_ok(one_ways, c, nb):
				dist[nb] = int(dist[c]) + 1
				queue.append(nb)
	var shortcuts := {}
	for c in cut_cells:
		for pair in [[Vector2i(-1, 0), Vector2i(1, 0)], [Vector2i(0, -1), Vector2i(0, 1)]]:
			var a1: Vector2i = c + pair[0]
			var b1: Vector2i = c + pair[1]
			if dist.has(a1) and dist.has(b1):
				var deep: Vector2i = a1 if int(dist[a1]) > int(dist[b1]) else b1
				shortcuts[c] = {"from": deep, "to": b1 if deep == a1 else a1}
				break
	# patrol routes: along the corridor from the Elite, up to patrol_length
	for c in features:
		var ft: Dictionary = features[c]
		if String(ft.type) != "elite" or String(ft.move) != "patrol":
			continue
		var route: Array = [c]
		var cur: Vector2i = c
		var dir := -1
		for i in range(int(s.get("patrol_length", 5)) - 1):
			var step := Vector2i(-1, -1)
			var order: Array = [dir] if dir >= 0 else []
			for k in range(4):
				if k != dir:
					order.append(k)
			for k in order:
				var nb: Vector2i = cur + DIRS[k]
				if _is_path(grid, w, h, nb) and not route.has(nb) and not features.has(nb) and not secret_cells.has(nb) and not one_ways.has(nb):
					step = nb
					dir = k
					break
			if step.x < 0:
				break
			route.append(step)
			cur = step
		ft["route"] = route
	var walkable := 0
	for i in range(grid.size()):
		if grid[i] == PATH and not secret_cells.has(Vector2i(i % w, i / w)):
			walkable += 1
	var facing := 0
	for i in range(4):
		if _is_path(grid, w, h, start + DIRS[i]):
			facing = i
			break
	return _tile_to_edges({"w": w, "h": h, "grid": grid, "start": start, "facing": facing, "features": features,
		"walkable": walkable, "location": location_id, "floor": floor_num,
		"doors": doors, "shortcuts": shortcuts, "one_ways": one_ways, "secret_doors": secret_doors, "secret_cells": secret_cells,
		"handmade": String(hm.get("id", "")), "name": String(hm.get("name", "")), "intro": String(hm.get("intro", "")),
		"guardian_name": String(hm.get("guardian_name", ""))})

# === HANDMADE FLOORS WITH EDGE WALLS ===
# The edge format draws a floor of W x H tiles at double resolution: 2H+1 rows
# of 2W+1 characters. "+" sits on every corner; between two corners is a line
# (a wall or not), and in between four lines a tile:
#
#   +-+-+-+     line across (between a tile and the one above/below):
#   |S  |B|       "-" wall, " " open, D door, T shortcut, H hidden passage,
#   + +-+ +       ^ v ledge (the way you may cross it)
#   |. . .|     line up and down (between a tile and its left/right one):
#   +-+-+-+       "|" wall, " " open, D, T, H, < > ledge
#               tile: "." or " " ground, "#" solid, and S B C F G h $ E P W X
#                     as in LEGEND (h and $ are the secret area)
# The rim must be walled. A shortcut is cleared from its deeper side.

const EDGE_TILES := {".": "ground", " ": "ground", "#": "solid", "S": "entrance", "B": "stairs + guardian",
	"C": "chest", "F": "campfire", "G": "gathering spot", "h": "secret ground", "$": "hidden chest",
	"E": "Elite (still)", "P": "Elite (patrol)", "W": "Elite (wander)", "X": "Elite (chase)"}
const EDGE_ACROSS := {"-": "wall", " ": "open", "D": "door", "T": "shortcut", "H": "hidden passage", "^": "ledge (cross north)", "v": "ledge (cross south)"}
const EDGE_UPDOWN := {"|": "wall", " ": "open", "D": "door", "T": "shortcut", "H": "hidden passage", ">": "ledge (cross east)", "<": "ledge (cross west)"}

## Are these rows in the edge format (they start on a corner)?
static func is_edge_rows(rows: Array) -> bool:
	return not rows.is_empty() and String(rows[0]).begins_with("+")

## The character on side `dir` of tile `c` in edge rows.
static func _edge_char(rows: Array, c: Vector2i, dir: int) -> String:
	var x: int = 2 * c.x + 1 + int([0, 1, 0, -1][dir])
	var y: int = 2 * c.y + 1 + int([-1, 0, 1, 0][dir])
	return String(rows[y])[x]

static func _check_edge_rows(rows: Array) -> Array:
	var errs: Array = []
	var rh := rows.size()
	var rw := String(rows[0]).length()
	if rh < 5 or rh % 2 == 0 or rw < 5 or rw % 2 == 0:
		return ["an edge floor needs an odd number of rows and columns, at least 5 (2 x tiles + 1)"]
	var counts := {}
	for y in range(rh):
		var r := String(rows[y])
		if r.length() != rw:
			errs.append("row %d is %d wide, row 1 is %d" % [y + 1, r.length(), rw])
			continue
		for x in range(rw):
			var ch := r[x]
			var rim := y == 0 or y == rh - 1 or x == 0 or x == rw - 1
			if y % 2 == 0 and x % 2 == 0:
				if ch != "+":
					errs.append("row %d, column %d: corners are +" % [y + 1, x + 1])
			elif y % 2 == 0:
				if not EDGE_ACROSS.has(ch):
					errs.append("row %d, column %d: unknown line '%s'" % [y + 1, x + 1, ch])
				elif rim and ch != "-":
					errs.append("row %d, column %d: the rim must be wall (-)" % [y + 1, x + 1])
			elif x % 2 == 0:
				if not EDGE_UPDOWN.has(ch):
					errs.append("row %d, column %d: unknown line '%s'" % [y + 1, x + 1, ch])
				elif rim and ch != "|":
					errs.append("row %d, column %d: the rim must be wall (|)" % [y + 1, x + 1])
			else:
				if not EDGE_TILES.has(ch):
					errs.append("row %d, column %d: unknown tile '%s'" % [y + 1, x + 1, ch])
				counts[ch] = int(counts.get(ch, 0)) + 1
	if int(counts.get("S", 0)) != 1:
		errs.append("needs exactly one entrance (S)")
	if int(counts.get("B", 0)) != 1:
		errs.append("needs exactly one stairs + guardian (B)")
	return errs

## Build the floor dictionary (same shape as generate()) from edge rows.
static func _build_edge_rows(hm: Dictionary, location_id: String, floor_num: int) -> Dictionary:
	var rows: Array = hm.get("rows", [])
	var s = settings(location_id)
	var w := (String(rows[0]).length() - 1) / 2
	var h := (rows.size() - 1) / 2
	var grid := PackedByteArray()
	grid.resize(w * h)
	grid.fill(PATH)
	var wl := PackedByteArray()
	wl.resize(w * h)
	wl.fill(0)
	var features := {}
	var secret_cells := {}
	var start := Vector2i(-1, -1)
	for y in range(h):
		for x in range(w):
			var c := Vector2i(x, y)
			var ch := String(rows[2 * y + 1])[2 * x + 1]
			match ch:
				"#": grid[y * w + x] = WALL
				"S":
					start = c
					features[c] = {"type": "exit"}
				"B": features[c] = {"type": "stairs"}
				"C": features[c] = {"type": "chest"}
				"F": features[c] = {"type": "campfire"}
				"G": features[c] = {"type": "gather"}
				"h": secret_cells[c] = true
				"$":
					secret_cells[c] = true
					features[c] = {"type": "chest", "secret": true}
			if _ELITE_CHARS.has(ch):
				features[c] = {"type": "elite", "move": String(_ELITE_CHARS[ch]), "route": [c]}
	var doors := {}
	var cut_keys: Array[Vector3i] = []
	var secret_doors := {}
	var one_ways := {}
	for y in range(h):
		for x in range(w):
			var c := Vector2i(x, y)
			var bits := 0
			for i in range(4):
				var ch := _edge_char(rows, c, i)
				var nb: Vector2i = c + DIRS[i]
				var solid := grid[y * w + x] == WALL or nb.x < 0 or nb.y < 0 or nb.x >= w or nb.y >= h or grid[nb.y * w + nb.x] == WALL
				if solid or ch == "-" or ch == "|":
					bits |= 1 << i
					continue
				var k := ekey(c, i)
				match ch:
					"D": doors[k] = true
					"T":
						if not cut_keys.has(k):
							cut_keys.append(k)
					"H": secret_doors[k] = true
					"^": one_ways[k] = 0
					">": one_ways[k] = 1
					"v": one_ways[k] = 2
					"<": one_ways[k] = 3
			wl[y * w + x] = bits
	# distances from the entrance (shortcuts closed) for the shortcuts' sides
	var dist := {start: 0}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		for i in range(4):
			var nb: Vector2i = c + DIRS[i]
			if (wl[c.y * w + c.x] & (1 << i)) == 0 and not dist.has(nb) and not cut_keys.has(ekey(c, i)) and _step_ok(one_ways, c, nb):
				dist[nb] = int(dist[c]) + 1
				queue.append(nb)
	var shortcuts := {}
	for k in cut_keys:
		var a := Vector2i(k.x, k.y)
		var b: Vector2i = a + DIRS[0 if k.z == 0 else 3]
		var deep: Vector2i = a if int(dist.get(a, -1)) > int(dist.get(b, -1)) else b
		shortcuts[k] = {"from": deep, "to": b if deep == a else a}
	# patrol routes: along the corridor from the Elite, up to patrol_length
	for c in features:
		var ft: Dictionary = features[c]
		if String(ft.type) != "elite" or String(ft.move) != "patrol":
			continue
		var route: Array = [c]
		var cur: Vector2i = c
		var dir := -1
		for i in range(int(s.get("patrol_length", 5)) - 1):
			var step := Vector2i(-1, -1)
			var order: Array = [dir] if dir >= 0 else []
			for k in range(4):
				if k != dir:
					order.append(k)
			for k in order:
				var nb: Vector2i = cur + DIRS[k]
				var ek := ekey(cur, k)
				if (wl[cur.y * w + cur.x] & (1 << k)) == 0 and not route.has(nb) and not features.has(nb) and not secret_cells.has(nb) \
						and not one_ways.has(ek) and not shortcuts.has(ek) and not secret_doors.has(ek):
					step = nb
					dir = k
					break
			if step.x < 0:
				break
			route.append(step)
			cur = step
		ft["route"] = route
	var walkable := 0
	for i in range(grid.size()):
		if grid[i] == PATH and not secret_cells.has(Vector2i(i % w, i / w)):
			walkable += 1
	var facing := 0
	for i in range(4):
		if (wl[start.y * w + start.x] & (1 << i)) == 0 and not shortcuts.has(ekey(start, i)):
			facing = i
			break
	return {"w": w, "h": h, "grid": grid, "walls": wl, "start": start, "facing": facing, "features": features,
		"walkable": walkable, "location": location_id, "floor": floor_num, "edge_maze": true,
		"doors": doors, "shortcuts": shortcuts, "one_ways": one_ways, "secret_doors": secret_doors, "secret_cells": secret_cells,
		"handmade": String(hm.get("id", "")), "name": String(hm.get("name", "")), "intro": String(hm.get("intro", "")),
		"guardian_name": String(hm.get("guardian_name", ""))}

# === EDGE WALLS ===
# Walls live on the edges between tiles (docs/design/EDGE_WALLS_PLAN.md). Each
# tile has 4 bits, one per side in DIRS order (N=1, E=2, S=4, W=8); a solid
# tile (an obstacle: a thicket, a boulder) has all four. Every floor carries
# its bits in f.walls: thin-walled mazes are built that way, and tile mazes
# (handmade floors, "walls": "tile" places) are turned into it.
# Doors, shortcuts, hidden passages and one-way ledges are edge objects, kept
# by edge key (ekey): f.doors {key: true}, f.shortcuts {key: {from, to}},
# f.secret_doors {key: true}, f.one_ways {key: the direction it may be crossed
# in}. Their edges have no wall bit; whether you get through is a rule on top
# (MapManager). Everything that moves or looks asks wall_between / can_cross.

const SOLID := 15

## Bump when generated layouts change for existing worlds: maps drawn for an
## older layout are dropped (MapManager._check_layouts). 1 = tile mazes,
## 2 = thin-walled mazes with edge doors, shortcuts, passages and ledges.
const LAYOUT_VERSION := 3

## The key of side `dir` of tile `c`: a tile's north line is (x, y, 0) and its
## west line (x, y, 1), so both tiles of an edge give the same key.
static func ekey(c: Vector2i, dir: int) -> Vector3i:
	match dir:
		0: return Vector3i(c.x, c.y, 0)
		1: return Vector3i(c.x + 1, c.y, 1)
		2: return Vector3i(c.x, c.y + 1, 0)
	return Vector3i(c.x, c.y, 1)

## An edge key as text, for saves ("x,y,k").
static func ek_str(k: Vector3i) -> String:
	return "%d,%d,%d" % [k.x, k.y, k.z]

static func door_at(f: Dictionary, c: Vector2i, dir: int) -> bool:
	return f.get("doors", {}).has(ekey(c, dir))

## The shortcut on side `dir` of `c` ({from, to}: cleared from `from`), or {}.
static func shortcut_at(f: Dictionary, c: Vector2i, dir: int) -> Dictionary:
	return f.get("shortcuts", {}).get(ekey(c, dir), {})

static func secret_at(f: Dictionary, c: Vector2i, dir: int) -> bool:
	return f.get("secret_doors", {}).has(ekey(c, dir))

## The way a ledge on side `dir` of `c` may be crossed (0..3), or -1.
static func ledge_at(f: Dictionary, c: Vector2i, dir: int) -> int:
	return int(f.get("one_ways", {}).get(ekey(c, dir), -1))

## A ledge on any side of `c`: the way it may be crossed, or -1.
static func ledge_near(f: Dictionary, c: Vector2i) -> int:
	for i in range(4):
		var l := ledge_at(f, c, i)
		if l >= 0:
			return l
	return -1

## A tile you can stand on (not solid, on the floor).
static func open_tile(f: Dictionary, c: Vector2i) -> bool:
	return is_path(f, c)

static func _walls_from_grid(grid: PackedByteArray, w: int, h: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(w * h)
	for y in range(h):
		for x in range(w):
			var c := Vector2i(x, y)
			if not _is_path(grid, w, h, c):
				out[y * w + x] = SOLID
				continue
			var bits := 0
			for i in range(4):
				if not _is_path(grid, w, h, c + DIRS[i]):
					bits |= 1 << i
			out[y * w + x] = bits
	return out

## The floor's wall bits, one byte per tile.
static func walls(f: Dictionary) -> PackedByteArray:
	var wl = f.get("walls", null)
	if wl is PackedByteArray and wl.size() == int(f.w) * int(f.h):
		return wl
	var out := _walls_from_grid(f.grid, int(f.w), int(f.h))
	f["walls"] = out
	return out

## Is there a wall on side `dir` (0 N .. 3 W) of tile `a`? Off the floor is wall.
static func wall_between(f: Dictionary, a: Vector2i, dir: int) -> bool:
	if a.x < 0 or a.y < 0 or a.x >= int(f.w) or a.y >= int(f.h):
		return true
	return (walls(f)[a.y * int(f.w) + a.x] & (1 << dir)) != 0

## Can anything cross from `a` over side `dir`? The ground only: no wall there
## and not up a one-way ledge. (Doors open, shortcuts and hidden passages are
## MapManager's rules on top.)
static func can_cross(f: Dictionary, a: Vector2i, dir: int) -> bool:
	return not wall_between(f, a, dir) and step_ok(f, a, a + DIRS[dir])

## Can a monster (an Elite, the Stalker) cross? Not through shortcuts (even
## cleared ones) or hidden passages.
static func monster_cross(f: Dictionary, a: Vector2i, dir: int) -> bool:
	if not can_cross(f, a, dir):
		return false
	var k := ekey(a, dir)
	return not f.get("shortcuts", {}).has(k) and not f.get("secret_doors", {}).has(k)

static func _open_edge(wl: PackedByteArray, w: int, c: Vector2i, i: int) -> void:
	var b: Vector2i = c + DIRS[i]
	wl[c.y * w + c.x] &= ~(1 << i)
	wl[b.y * w + b.x] &= ~(1 << ((i + 2) % 4))

## A tile maze (walls are tiles; doors, shortcuts, hidden passages and ledges
## sit on tiles) turned into the edge model. A shortcut's tile becomes ground
## with the shortcut on its near side; a door goes on the deeper side of its
## corridor tile; a hidden passage on the side toward the open floor; a ledge
## on the side it drops toward.
static func _tile_to_edges(f: Dictionary) -> Dictionary:
	var w := int(f.w)
	var h := int(f.h)
	var grid: PackedByteArray = f.grid.duplicate()
	var t_cuts: Dictionary = f.get("shortcuts", {})
	for c in t_cuts:
		grid[c.y * w + c.x] = PATH
	f["grid"] = grid
	f["walls"] = _walls_from_grid(grid, w, h)
	var dist := {f.start: 0}
	var queue: Array[Vector2i] = [f.start]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		for d in DIRS:
			if not dist.has(c + d) and _is_path(grid, w, h, c + d):
				dist[c + d] = int(dist[c]) + 1
				queue.append(c + d)
	var shortcuts := {}
	for c in t_cuts:
		var to: Vector2i = t_cuts[c].to
		var i := DIRS.find(to - c)
		if i >= 0:
			shortcuts[ekey(c, i)] = {"from": c, "to": to}
	var doors := {}
	for c in f.get("doors", {}):
		var best := -1
		for i in range(4):
			var nb: Vector2i = c + DIRS[i]
			if _is_path(grid, w, h, nb) and (best < 0 or int(dist.get(nb, -1)) > int(dist.get(c + DIRS[best], -1))):
				best = i
		if best >= 0:
			doors[ekey(c, best)] = true
	var hidden: Dictionary = f.get("secret_cells", {})
	var secrets := {}
	var wl: PackedByteArray = f.walls
	for c in f.get("secret_doors", {}):
		var first := true
		for i in range(4):
			var nb: Vector2i = c + DIRS[i]
			if _is_path(grid, w, h, nb) and not hidden.has(nb):
				if first:
					secrets[ekey(c, i)] = true
					first = false
				else:
					# only one way in: the other sides into the open floor are walled
					wl[c.y * w + c.x] |= 1 << i
					wl[nb.y * w + nb.x] |= 1 << ((i + 2) % 4)
	var one_ways := {}
	var t_ways: Dictionary = f.get("one_ways", {})
	for c in t_ways:
		var i := int(t_ways[c])
		if _is_path(grid, w, h, c + DIRS[i]):
			one_ways[ekey(c, i)] = i
	var walkable := 0
	for i in range(grid.size()):
		if grid[i] == PATH and not hidden.has(Vector2i(i % w, i / w)):
			walkable += 1
	f["shortcuts"] = shortcuts
	f["doors"] = doors
	f["secret_doors"] = secrets
	f["one_ways"] = one_ways
	f["walkable"] = walkable
	return f

## A thin-walled maze: every tile is ground, walls are lines between them.
## Same recipe as the tile maze (backtracker, loops, clearings) and the same
## feature rules, with doors, shortcuts, hidden passages and ledges on edges.
static func _generate_edges(world_seed: int, location_id: String, floor_num: int) -> Dictionary:
	var s = settings(location_id)
	var rng := RandomNumberGenerator.new()
	rng.seed = floor_seed(world_seed, location_id, floor_num)
	var n := edge_size(location_id, floor_num)
	var w := n
	var h := n
	var grid := PackedByteArray()
	grid.resize(w * h)
	grid.fill(PATH)
	var wl := PackedByteArray()
	wl.resize(w * h)
	wl.fill(SOLID)
	var start := Vector2i(rng.randi_range(0, w - 1), h - 1)

	# 0. Obstacles: a few solid tiles (thickets, boulders), never touching
	# each other, so the floor stays in one piece
	var want_ob := int(s.get("obstacles", 0)) + int((floor_num - 1) / max(1, int(s.get("obstacles_per_floors", 99))))
	var solid := {}
	for t in range(want_ob * 20):
		if solid.size() >= want_ob:
			break
		var c := Vector2i(rng.randi_range(1, w - 2), rng.randi_range(1, h - 3))
		var clash := false
		for yy in range(-1, 2):
			for xx in range(-1, 2):
				if solid.has(c + Vector2i(xx, yy)):
					clash = true
		if not clash:
			solid[c] = true
			grid[c.y * w + c.x] = WALL
	var ground := func(c: Vector2i) -> bool: return c.x >= 0 and c.y >= 0 and c.x < w and c.y < h and grid[c.y * w + c.x] == PATH

	# 1. Maze: a backtracker over tiles, knocking out the walls between them
	var seen := {start: true}
	var stack: Array[Vector2i] = [start]
	while not stack.is_empty():
		var c: Vector2i = stack.back()
		var options: Array[int] = []
		for i in range(4):
			var nb: Vector2i = c + DIRS[i]
			if ground.call(nb) and not seen.has(nb):
				options.append(i)
		if options.is_empty():
			stack.pop_back()
			continue
		var pick: int = options[rng.randi() % options.size()]
		_open_edge(wl, w, c, pick)
		seen[c + DIRS[pick]] = true
		stack.append(c + DIRS[pick])

	# 2. Loops: knock out some more walls
	var loop_chance := float(s.get("loop_chance", 0.12))
	for y in range(h):
		for x in range(w):
			var c := Vector2i(x, y)
			if not ground.call(c):
				continue
			for i in [1, 2]:
				if ground.call(c + DIRS[i]) and (wl[y * w + x] & (1 << i)) != 0 and rng.randf() < loop_chance:
					_open_edge(wl, w, c, i)

	# 3. Clearings: every wall inside a block comes down
	var cs := int(s.get("clearing_size", 2))
	for k in range(int(s.get("clearings", 2))):
		var cx := rng.randi_range(0, max(0, w - cs))
		var cy := rng.randi_range(0, max(0, h - cs - 1))
		for yy in range(cy, min(h, cy + cs)):
			for xx in range(cx, min(w, cx + cs)):
				var c := Vector2i(xx, yy)
				for i in [1, 2]:
					var nb: Vector2i = c + DIRS[i]
					if ground.call(c) and ground.call(nb) and nb.x < cx + cs and nb.y < cy + cs:
						_open_edge(wl, w, c, i)

	var opn := func(c: Vector2i, i: int) -> bool: return (wl[c.y * w + c.x] & (1 << i)) == 0
	var nbcount := func(c: Vector2i) -> int:
		var cnt := 0
		for i in range(4):
			if (wl[c.y * w + c.x] & (1 << i)) == 0:
				cnt += 1
		return cnt
	var key_order := func(a: Vector2i, b: Vector2i) -> bool: return (a.y * w + a.x) < (b.y * w + b.x)

	# 4. Distances from the entrance
	var dist := {start: 0}
	var queue: Array[Vector2i] = [start]
	var far := start
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		if dist[c] > dist[far]:
			far = c
		for i in range(4):
			var nb: Vector2i = c + DIRS[i]
			if opn.call(c, i) and not dist.has(nb):
				dist[nb] = dist[c] + 1
				queue.append(nb)
	var max_d: int = max(1, int(dist[far]))

	var features := {}
	features[start] = {"type": "exit"}
	features[far] = {"type": "stairs"}   # the floor boss guards it

	var dead_ends: Array[Vector2i] = []
	for c in dist:
		if not features.has(c) and nbcount.call(c) == 1:
			dead_ends.append(c)
	dead_ends.sort_custom(func(a, b): return dist[a] > dist[b] or (dist[a] == dist[b] and (a.y * w + a.x) < (b.y * w + b.x)))

	# 5. Secret areas: a dead-end branch behind a hidden passage (an edge that
	# looks like a wall). The branch holds a richer chest.
	var secret_cells := {}
	var secret_doors := {}
	var want_secrets := int(s.get("secrets", 1)) + int((floor_num - 1) / max(1, int(s.get("secrets_per_floors", 6))))
	var candidates := dead_ends.duplicate()
	_shuffle(candidates, rng)
	for de in candidates:
		if secret_doors.size() >= want_secrets:
			break
		var branch: Array[Vector2i] = [de]
		var prev: Vector2i = de
		var cur: Vector2i = de
		var junction := Vector2i(-1, -1)
		var jdir := -1
		while true:
			var nxt := Vector2i(-1, -1)
			var ndir := -1
			for i in range(4):
				var nb: Vector2i = cur + DIRS[i]
				if nb != prev and opn.call(cur, i):
					nxt = nb
					ndir = i
					break
			if nxt.x < 0:
				break
			if nbcount.call(nxt) >= 3:
				junction = nxt
				jdir = ndir
				break
			prev = cur
			cur = nxt
			branch.append(cur)
			if branch.size() > 6:
				break
		if junction.x < 0 or branch.size() > 6:
			continue
		var clash := false
		for c in branch:
			if features.has(c) or secret_cells.has(c) or secret_cells.has(junction):
				clash = true
		if clash:
			continue
		for c in branch:
			secret_cells[c] = true
		secret_doors[ekey(branch.back(), jdir)] = true
		features[de] = {"type": "chest", "secret": true}

	# Normal chests in the remaining dead ends
	var open_dead: Array[Vector2i] = []
	for c in dead_ends:
		if not secret_cells.has(c):
			open_dead.append(c)
	var chests := int(s.get("chests", 3))
	for i in range(min(chests, open_dead.size())):
		features[open_dead[i]] = {"type": "chest"}
	var spare: Array[Vector2i] = []
	for i in range(chests, open_dead.size()):
		spare.append(open_dead[i])

	var straight := func(c: Vector2i) -> int:
		# the axis (0 N-S, 1 E-W) of a corridor tile, or -1
		if nbcount.call(c) != 2:
			return -1
		if opn.call(c, 0) and opn.call(c, 2):
			return 0
		if opn.call(c, 1) and opn.call(c, 3):
			return 1
		return -1
	var corridors: Array[Vector2i] = []
	for c in dist:
		if not features.has(c) and not secret_cells.has(c) and nbcount.call(c) == 2:
			corridors.append(c)
	corridors.sort_custom(key_order)
	var shuffled := corridors.duplicate()
	_shuffle(shuffled, rng)

	# Gathering spots: leftover dead ends, then corridors
	var gather_pool: Array[Vector2i] = spare.duplicate()
	gather_pool.append_array(shuffled)
	var placed := 0
	for c in gather_pool:
		if placed >= int(s.get("gather_spots", 3)):
			break
		if features.has(c) or int(dist[c]) < 3:
			continue
		features[c] = {"type": "gather"}
		placed += 1

	# Campfires about halfway in
	var mid_tiles: Array[Vector2i] = []
	for c in dist:
		var fr := float(dist[c]) / max_d
		if fr > 0.4 and fr < 0.65 and not features.has(c) and not secret_cells.has(c):
			mid_tiles.append(c)
	mid_tiles.sort_custom(key_order)
	_shuffle(mid_tiles, rng)
	for i in range(min(int(s.get("campfires", 1)), mid_tiles.size())):
		features[mid_tiles[i]] = {"type": "campfire"}

	# tiles with a door, shortcut or ledge on a side (keep those apart)
	var busy := {}
	var mark_busy := func(c: Vector2i, i: int) -> void:
		busy[c] = true
		busy[c + DIRS[i]] = true

	# 6. Shortcuts: a wall between two tiles far apart by foot. It can only be
	# cleared from the deeper side, and then it stays open.
	var shortcuts := {}
	var want_cuts := int(s.get("shortcuts", 1)) + int((floor_num - 1) / max(1, int(s.get("shortcuts_per_floors", 8))))
	var cut_options: Array = []
	for y in range(h):
		for x in range(w):
			var c := Vector2i(x, y)
			for i in [1, 2]:
				var nb: Vector2i = c + DIRS[i]
				if not dist.has(c) or not dist.has(nb) or opn.call(c, i) or secret_cells.has(c) or secret_cells.has(nb):
					continue
				var gap = abs(int(dist[c]) - int(dist[nb]))
				if gap >= max(6, int(max_d * 0.4)):
					var deep: Vector2i = c if int(dist[c]) > int(dist[nb]) else nb
					cut_options.append({"key": ekey(c, i), "at": c, "dir": i, "gap": gap, "from": deep, "to": nb if deep == c else c})
	cut_options.sort_custom(func(p, q): return p.gap > q.gap or (p.gap == q.gap and (p.at.y * w + p.at.x) < (q.at.y * w + q.at.x)))
	for o in cut_options:
		if shortcuts.size() >= want_cuts:
			break
		var too_close := false
		for k in shortcuts:
			if (Vector2i(k.x, k.y) - o.at).length() < 3:
				too_close = true
		if not too_close and not features.has(o.from) and not features.has(o.to):
			shortcuts[o.key] = {"from": o.from, "to": o.to, "at": o.at, "dir": o.dir}
			mark_busy.call(o.at, int(o.dir))

	# 7. Doors in straight corridors, on the deeper side: they hide what lies beyond
	var doors := {}
	for c in shuffled:
		if doors.size() >= int(s.get("doors", 3)):
			break
		var axis: int = straight.call(c)
		if axis < 0 or features.has(c) or int(dist[c]) < 3 or _near_feature(features, c) or busy.has(c):
			continue
		var di: int = axis if int(dist[c + DIRS[axis]]) > int(dist[c + DIRS[axis + 2]]) else axis + 2
		if busy.has(c + DIRS[di]):
			continue
		doors[ekey(c, di)] = true
		mark_busy.call(c, di)

	# 8. One-way ledges: an edge you can only cross one way (toward the
	# entrance: a quick way back). Only where the floor stays connected both
	# ways, so a ledge never traps you.
	var one_ways := {}
	var want_ledges := int(s.get("one_ways", 1)) + int((floor_num - 1) / max(1, int(s.get("one_ways_per_floors", 5))))
	if want_ledges > 0:
		var total := w * h - solid.size()
		for c in shuffled:
			if one_ways.size() >= want_ledges:
				break
			var axis: int = straight.call(c)
			if axis < 0 or features.has(c) or int(dist[c]) < 3 or _near_feature(features, c) or busy.has(c):
				continue
			var di: int = axis if int(dist[c + DIRS[axis]]) < int(dist[c + DIRS[axis + 2]]) else axis + 2
			if busy.has(c + DIRS[di]):
				continue
			var k := ekey(c, di)
			one_ways[k] = di
			if _edges_connected(wl, w, h, start, one_ways, shortcuts, total):
				mark_busy.call(c, di)
			else:
				one_ways.erase(k)

	# 9. Elites on corridors, not too close to the entrance. Each one moves its
	# own way: stands guard, patrols, wanders, or chases you on sight.
	var elites := int(s.get("elites", 1)) + int((floor_num - 1) / max(1, int(s.get("elites_per_floors", 4))))
	var moves: Dictionary = s.get("elite_moves", {"still": 1, "patrol": 2, "wander": 1, "chase": 1})
	var placed_elites := 0
	for c in shuffled:
		if placed_elites >= elites:
			break
		var fr := float(dist[c]) / max_d
		if fr <= 0.3 or features.has(c) or busy.has(c) or _near_feature(features, c):
			continue
		var mv := _pick_weighted(moves, rng)
		var route: Array = [c]
		if mv == "patrol":
			var cur: Vector2i = c
			var dir := -1
			for i in range(int(s.get("patrol_length", 5)) - 1):
				var step := Vector2i(-1, -1)
				var order: Array = [dir] if dir >= 0 else []
				for k in range(4):
					if k != dir:
						order.append(k)
				for k in order:
					var nb: Vector2i = cur + DIRS[k]
					var ek := ekey(cur, k)
					if opn.call(cur, k) and not route.has(nb) and not features.has(nb) and not secret_cells.has(nb) \
							and not one_ways.has(ek) and not shortcuts.has(ek) and not secret_doors.has(ek):
						step = nb
						dir = k
						break
				if step.x < 0:
					break
				route.append(step)
				cur = step
		features[c] = {"type": "elite", "move": mv, "route": route}
		placed_elites += 1

	# the shortcuts' edges are ground; clearing them is MapManager's rule
	for k in shortcuts:
		_open_edge(wl, w, shortcuts[k].at, int(shortcuts[k].dir))
		shortcuts[k].erase("at")
		shortcuts[k].erase("dir")
	var walkable := 0
	for i in range(grid.size()):
		if grid[i] == PATH and not secret_cells.has(Vector2i(i % w, i / w)):
			walkable += 1
	var facing := 0
	for i in range(4):
		if (wl[start.y * w + start.x] & (1 << i)) == 0 and not shortcuts.has(ekey(start, i)):
			facing = i
			break
	return {"w": w, "h": h, "grid": grid, "walls": wl, "start": start, "facing": facing, "features": features,
		"walkable": walkable, "location": location_id, "floor": floor_num, "edge_maze": true,
		"doors": doors, "shortcuts": shortcuts, "one_ways": one_ways, "secret_doors": secret_doors, "secret_cells": secret_cells}

## Can every open tile of a tile grid be reached from `from`?
static func _tiles_in_one_piece(grid: PackedByteArray, w: int, h: int, from: Vector2i) -> bool:
	var total := 0
	for v in grid:
		if v == PATH:
			total += 1
	var seen := {from: true}
	var queue: Array[Vector2i] = [from]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		for d in DIRS:
			var nb: Vector2i = c + d
			if not seen.has(nb) and _is_path(grid, w, h, nb):
				seen[nb] = true
				queue.append(nb)
	return seen.size() == total

static func _is_path(grid: PackedByteArray, w: int, h: int, c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < w and c.y < h and grid[c.y * w + c.x] == PATH

static func is_path(f: Dictionary, c: Vector2i) -> bool:
	return _is_path(f.grid, int(f.w), int(f.h), c)

static func _near_feature(features: Dictionary, c: Vector2i) -> bool:
	for d in DIRS:
		if features.has(c + d):
			return true
	return false

static func _shuffle(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = arr[i]
		arr[i] = arr[j]
		arr[j] = t

## Count features of a type.
static func count(f: Dictionary, type: String) -> int:
	var n := 0
	for c in f.features:
		if String(f.features[c].type) == type:
			n += 1
	return n
