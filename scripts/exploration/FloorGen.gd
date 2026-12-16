# res://scripts/exploration/FloorGen.gd
# Builds one exploration floor from a seed: a grid maze with loops and
# clearings, an exit back to town, the boss guarding the stairs down, chests,
# gathering spots, campfires, Elite foes (each with its own way of moving),
# doors, shortcuts (cleared from the deep side), one-way ledges (slide down,
# can't climb back) and secret areas behind hidden passages. The same seed
# always gives the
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
	var hm := handmade(location_id, floor_num)
	if not hm.is_empty():
		var built := build_handmade(hm, location_id, floor_num)
		if not built.is_empty():
			return built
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
	return {"w": w, "h": h, "grid": grid, "start": start, "facing": facing, "features": features,
		"walkable": walkable, "location": location_id, "floor": floor_num,
		"doors": doors, "shortcuts": shortcuts, "one_ways": one_ways, "secret_doors": secret_doors, "secret_cells": secret_cells}

## Can you step from `a` to the next tile `b`? Not up a one-way ledge.
## (one_ways: {cell: direction index you may cross it in})
static func _step_ok(one_ways: Dictionary, a: Vector2i, b: Vector2i) -> bool:
	if one_ways.is_empty():
		return true
	var k := DIRS.find(b - a)
	if k < 0:
		return true
	var against := (k + 2) % 4
	if one_ways.has(b) and int(one_ways[b]) == against:
		return false
	if one_ways.has(a) and int(one_ways[a]) == against:
		return false
	return true

static func step_ok(f: Dictionary, a: Vector2i, b: Vector2i) -> bool:
	return _step_ok(f.get("one_ways", {}), a, b)

## Every path tile reachable from the entrance, and the entrance reachable from
## every path tile, with the one-way rules applied.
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
				var ok := _step_ok(one_ways, nb, c) if backward else _step_ok(one_ways, c, nb)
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
			if not dist.has(nb) and _is_path(grid, w, h, nb) and _step_ok(one_ways, c, nb):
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
	return {"w": w, "h": h, "grid": grid, "start": start, "facing": facing, "features": features,
		"walkable": walkable, "location": location_id, "floor": floor_num,
		"doors": doors, "shortcuts": shortcuts, "one_ways": one_ways, "secret_doors": secret_doors, "secret_cells": secret_cells,
		"handmade": String(hm.get("id", "")), "name": String(hm.get("name", "")), "intro": String(hm.get("intro", "")),
		"guardian_name": String(hm.get("guardian_name", ""))}

# === EDGE WALLS ===
# Walls live on the edges between tiles (docs/design/EDGE_WALLS_PLAN.md). Each
# tile has 4 bits, one per side in DIRS order (N=1, E=2, S=4, W=8); a solid
# tile has all four. Today's floors are tile mazes, so the walls are worked out
# from the grid: an edge is a wall when either side is solid. A shortcut's
# tile counts as open ground here; whether it is cleared is a rule on top
# (MapManager), like doors, hidden passages and ledges.
# Everything that moves or looks asks wall_between / can_cross, never the grid.

const SOLID := 15

## A tile the walls are drawn around: a path, or a shortcut's tile.
static func open_tile(f: Dictionary, c: Vector2i) -> bool:
	return is_path(f, c) or f.get("shortcuts", {}).has(c)

## The floor's wall bits, one byte per tile (built once, kept on the floor).
static func walls(f: Dictionary) -> PackedByteArray:
	var wl = f.get("walls", null)
	if wl is PackedByteArray and wl.size() == int(f.w) * int(f.h):
		return wl
	var w := int(f.w)
	var h := int(f.h)
	var out := PackedByteArray()
	out.resize(w * h)
	for y in range(h):
		for x in range(w):
			var c := Vector2i(x, y)
			if not open_tile(f, c):
				out[y * w + x] = SOLID
				continue
			var bits := 0
			for i in range(4):
				if not open_tile(f, c + DIRS[i]):
					bits |= 1 << i
			out[y * w + x] = bits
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
