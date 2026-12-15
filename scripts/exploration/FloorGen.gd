# res://scripts/exploration/FloorGen.gd
# Builds one exploration floor from a seed: a grid maze with loops and
# clearings, an exit back to town, the boss guarding the stairs down, chests,
# gathering spots, campfires and Elite foes. The same seed always gives the
# same floor, so a world (one seed) keeps its layouts and every character in
# it walks the same ones.
#
#   var f := FloorGen.generate(seed, "goblin_forest", 3)
#   f.grid[y * f.w + x] == FloorGen.PATH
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

static func generate(world_seed: int, location_id: String, floor_num: int) -> Dictionary:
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

	# 3. Clearings (3x3 open areas)
	for i in range(int(s.get("clearings", 2))):
		var cx := 2 + rng.randi_range(0, w - 5)
		var cy := 2 + rng.randi_range(0, h - 6)
		for yy in range(cy - 1, cy + 2):
			for xx in range(cx - 1, cx + 2):
				if xx > 0 and yy > 0 and xx < w - 1 and yy < h - 1:
					grid[yy * w + xx] = PATH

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

	# Dead ends, farthest first, for treasure
	var dead_ends: Array[Vector2i] = []
	var corridors: Array[Vector2i] = []
	for c in dist:
		if features.has(c):
			continue
		var nbs := 0
		for d in DIRS:
			if _is_path(grid, w, h, c + d):
				nbs += 1
		if nbs == 1:
			dead_ends.append(c)
		elif nbs == 2:
			corridors.append(c)
	dead_ends.sort_custom(func(a, b): return dist[a] > dist[b] or (dist[a] == dist[b] and (a.y * w + a.x) < (b.y * w + b.x)))
	corridors.sort_custom(func(a, b): return (a.y * w + a.x) < (b.y * w + b.x))

	var chests := int(s.get("chests", 3))
	for i in range(min(chests, dead_ends.size())):
		features[dead_ends[i]] = {"type": "chest"}
	var spare: Array[Vector2i] = []
	for i in range(chests, dead_ends.size()):
		spare.append(dead_ends[i])

	# Gathering spots: leftover dead ends, then corridors
	var gather_pool: Array[Vector2i] = spare.duplicate()
	var shuffled := corridors.duplicate()
	_shuffle(shuffled, rng)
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
		var f := float(dist[c]) / max_d
		if f > 0.4 and f < 0.65 and not features.has(c):
			mid_tiles.append(c)
	mid_tiles.sort_custom(func(a, b): return (a.y * w + a.x) < (b.y * w + b.x))
	_shuffle(mid_tiles, rng)
	for i in range(min(camps, mid_tiles.size())):
		features[mid_tiles[i]] = {"type": "campfire"}

	# Elites on corridors, not too close to the entrance
	var elites := int(s.get("elites", 1)) + int((floor_num - 1) / max(1, int(s.get("elites_per_floors", 4))))
	var elite_spots: Array[Vector2i] = []
	for c in shuffled:
		var f := float(dist[c]) / max_d
		if f > 0.3 and not features.has(c) and not _near_feature(features, c):
			elite_spots.append(c)
	for i in range(min(elites, elite_spots.size())):
		features[elite_spots[i]] = {"type": "elite"}

	var walkable := 0
	for v in grid:
		if v == PATH:
			walkable += 1
	var facing := 0
	for i in range(4):
		if _is_path(grid, w, h, start + DIRS[i]):
			facing = i
			break
	return {"w": w, "h": h, "grid": grid, "start": start, "facing": facing, "features": features,
		"walkable": walkable, "location": location_id, "floor": floor_num}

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
