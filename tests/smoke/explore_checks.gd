# res://tests/smoke/explore_checks.gd
# Exploration mode: seeded floors, fog and drawing, completion %, chests and
# gathering, the Guild map trade, and fights found on the map.
# Part of the smoke test (tests/battle_smoke_test.gd).
extends "res://tests/smoke/social_checks.gd"

const EX_LOC := "goblin_forest"

func _explore_checks() -> void:
	print("=== EXPLORATION")
	# --- layouts are seeded per world
	var a = FloorGen.generate(111, EX_LOC, 1)
	var b = FloorGen.generate(111, EX_LOC, 1)
	var c = FloorGen.generate(222, EX_LOC, 1)
	check(a.grid == b.grid and a.start == b.start, "same world seed, same floor layout")
	check(a.grid != c.grid, "another world gets another layout")
	check(FloorGen.generate(111, EX_LOC, 25).w > a.w, "deeper floors are bigger")
	# every open tile reachable from the entrance (through the walls' gaps,
	# not through closed shortcuts); features on open tiles
	check(_edge_reach(a, a.start).size() == int(a.walkable) + a.secret_cells.size(), "every open tile can be reached from the entrance")
	check(not bool(a.get("edge_maze", false)) and a.w == FloorGen.size_for(EX_LOC, 1), "generated floors are corridor mazes with solid tiles between paths")
	# wide rooms: some 3x3 block of open tiles
	var room_found := false
	for y in range(1, int(a.h) - 3):
		for x in range(1, int(a.w) - 3):
			var all_open := true
			for yy in range(y, y + 3):
				for xx in range(x, x + 3):
					all_open = all_open and FloorGen.is_path(a, Vector2i(xx, yy))
			room_found = room_found or all_open
	check(room_found, "a floor has at least one wide room")
	var on_path := true
	for cell in a.features:
		on_path = on_path and FloorGen.is_path(a, cell)
	check(on_path, "every feature stands on a path")
	check(String(a.features[a.start].type) == "exit" and FloorGen.count(a, "stairs") == 1 and FloorGen.count(a, "chest") >= 1 and FloorGen.count(a, "gather") >= 1,
		"a floor has an exit, one stairs down, chests and gathering spots")

	# --- your map: fog, auto-path, completion
	var p = make_player()
	p.town_state["world_id"] = "smoke_map_world"
	p.unlock_floor(EX_LOC, 3)
	var f = MapManager.layout(p, EX_LOC, 1)
	check(MapManager.completion(p, EX_LOC, 1).total == 0.0, "a floor you haven't visited is 0% mapped")
	MapManager.start_run(p, EX_LOC, 1)
	var m = MapManager.state(p, EX_LOC, 1)
	check(MapManager.is_seen(m, f, f.start) and MapManager.paint_at(m, f, f.start) == "f", "arriving clears the fog and auto-draws your tile")
	var r0 = float(MapManager.completion(p, EX_LOC, 1).routes)
	check(r0 > 0.0 and r0 < 0.2, "one tile walked: a little of the routes mapped")
	# painting a wall tile as path doesn't count
	var wall_cell := Vector2i(-1, -1)
	for i in range(f.grid.size()):
		if f.grid[i] == FloorGen.WALL:
			wall_cell = Vector2i(i % int(f.w), i / int(f.w))
	check(wall_cell.x >= 0, "this floor has a solid obstacle tile")
	MapManager.set_paint(m, f, wall_cell, "f")
	check(is_equal_approx(float(MapManager.completion(p, EX_LOC, 1).routes), r0), "drawing a path on a solid tile doesn't count")
	# draw every route and mark every landmark
	for y in range(int(f.h)):
		for x in range(int(f.w)):
			var cell := Vector2i(x, y)
			if FloorGen.is_path(f, cell):
				MapManager.set_paint(m, f, cell, "f")
	for cell in f.features:
		if String(f.features[cell].type) in FloorGen.LANDMARKS:
			MapManager.set_icon(m, cell, String(f.features[cell].type))
	var comp = MapManager.completion(p, EX_LOC, 1)
	check(is_equal_approx(float(comp.routes), 1.0) and is_equal_approx(float(comp.landmarks), 1.0), "all routes drawn and landmarks marked: 100% on both")
	check(float(comp.total) > 0.5 and float(comp.total) < 0.6, "routes + landmarks alone are 60/110 of the map (weights)")

	# --- chests and gathering: carried until you rest
	MomentumSystem.clear_accumulated_loot()
	var chest := Vector2i(-1, -1)
	var spot := Vector2i(-1, -1)
	for cell in f.features:
		if String(f.features[cell].type) == "chest" and chest.x < 0:
			chest = cell
		if String(f.features[cell].type) == "gather" and spot.x < 0:
			spot = cell
	var loot = MapManager.open_chest(p, EX_LOC, 1, chest)
	check(int(loot.get("currency", 0)) > 0 and int(MomentumSystem.momentum_loot_accumulated.currency) >= int(loot.currency), "a chest's gold is carried (banked) until you rest")
	check(MapManager.open_chest(p, EX_LOC, 1, chest).is_empty() and MapManager.is_done(p, EX_LOC, 1, chest), "a chest opens once")
	MapManager.gather(p, EX_LOC, 1, spot)
	check(MapManager.is_done(p, EX_LOC, 1, spot) and MapManager.gather(p, EX_LOC, 1, spot).is_empty(), "a gathering spot is picked clean until tomorrow")
	check(float(MapManager.completion(p, EX_LOC, 1).chests) > 0.0 and float(MapManager.completion(p, EX_LOC, 1).gather) > 0.0, "opening and gathering count toward completion")
	var camp = RewardsManager.calculate_battle_rewards({"camp": true, "current_floor": 1, "momentum_level": 0})
	check(int(camp.currency) >= int(loot.currency) and MomentumSystem.momentum_loot_accumulated.currency == 0, "resting pays out what you carried, and only that")

	# --- the danger gauge
	var fights := 0
	for i in range(60):
		if MapManager.step_danger(EX_LOC):
			fights += 1
	check(fights >= 2 and fights <= 10, "random encounters come every 8-16 danger (%d in 60 steps)" % fights)

	# --- the Guild map trade
	var low = make_player()
	low.name = "Second Mapper"
	low.town_state["world_id"] = "smoke_map_world"
	MapManager.start_run(low, EX_LOC, 1)
	check(not MapManager.sell_quote(low, EX_LOC, 1).ok, "the Guild won't buy a near-blank map")
	# notes: yours travel with a sold map, except on secret tiles
	var pm = MapManager.state(p, EX_LOC, 1)
	MapManager.set_note(pm, f.start, "  Start [here]  ")
	check(MapManager.note_at(pm, f.start) == "Start [here]", "a note is trimmed and stored")
	MapManager.set_note(pm, f.start + Vector2i(1, 0), "x".repeat(200))
	check(MapManager.note_at(pm, f.start + Vector2i(1, 0)).length() == MapManager.NOTE_MAX, "notes are capped at %d characters" % MapManager.NOTE_MAX)
	MapManager.set_note(pm, f.start + Vector2i(1, 0), "")
	check(MapManager.note_at(pm, f.start + Vector2i(1, 0)) == "", "an empty note removes it")
	var secret_cells: Dictionary = f.get("secret_cells", {})
	var sc: Vector2i = secret_cells.keys()[0] if not secret_cells.is_empty() else Vector2i(-1, -1)
	if sc.x >= 0:
		MapManager.set_note(pm, sc, "Hidden loot")
	MapManager.set_edge(pm, f, f.start, 0, "w")
	var sc_side := 1
	for i in range(4):
		if sc.x >= 0 and not FloorGen.secret_at(f, sc, i):
			sc_side = i
	if sc.x >= 0:
		MapManager.set_edge(pm, f, sc, sc_side, "w")
	var pay = MapManager.sell(p, EX_LOC, 1)
	check(pay > 0, "selling a good map pays (%d)" % pay)
	check(MapManager.sell(p, EX_LOC, 1) == 0, "selling the same map twice pays nothing")
	check(p.town_state.get("map_guild", {}).has(MapManager.key(EX_LOC, 1)), "a sold map goes on the Guild's table")
	check("map_guild" in WorldShare.WORLD_KEYS, "the Guild's maps are shared by everyone in the world")
	# another character in the same world buys it
	low.town_state["map_guild"] = p.town_state.map_guild.duplicate(true)
	low.currency.add(100000)
	var offer = MapManager.offers(low, EX_LOC).filter(func(o): return int(o.floor) == 1)
	check(offer.size() == 1 and String(offer[0].by) == p.name, "another character can buy your map")
	var own_before = float(MapManager.completion(low, EX_LOC, 1).routes)
	check(MapManager.buy(low, EX_LOC, 1), "buying a map works")
	var lm = MapManager.state(low, EX_LOC, 1)
	check(MapManager.note_at(lm, f.start) == "Start [here]", "a bought map brings the seller's notes")
	check(sc.x < 0 or MapManager.note_at(lm, sc) == "", "but never notes on secret tiles")
	check(MapManager.edge_at(lm, f, f.start, 0) == "W", "a bought map brings the seller's walls on the lines")
	check(sc.x < 0 or MapManager.edge_at(lm, f, sc, sc_side) == MapManager.PAINT_BLANK, "but never walls next to secret tiles")
	var sv = MapManager._npc_survey(low, EX_LOC, 1)
	check(String(MapManager._mcfg().get("survey_note_campfire", "")) == "" or not Dictionary(sv.get("notes", {})).is_empty() or not sv.icons.values().has("campfire"), "Guild surveys write notes on campfires they chart")
	check(String(lm.paint).count("F") > 10, "a bought map fills in your blanks")
	check(is_equal_approx(float(MapManager.completion(low, EX_LOC, 1).routes), own_before), "only what you chart yourself counts toward completion")
	check(MapManager.offers(low, EX_LOC).filter(func(o): return int(o.floor) == 1 and not o.survey).is_empty(), "you can't buy the same map twice")
	# Guild surveys of the early floors
	var fresh = make_player()
	fresh.town_state["world_id"] = "smoke_map_world_2"
	fresh.unlock_floor(EX_LOC, 2)
	var surveys = MapManager.offers(fresh, EX_LOC)
	check(surveys.size() >= 1 and surveys[0].survey, "the Guild sells its own surveys of the first floors")

	# --- fights found on the map
	DungeonStateManager.start_dungeon(p, 1, EX_LOC)
	check(DungeonStateManager.exploring, "themed locations are explored by map")
	var elite = DungeonStateManager.explore_battle("elite", Vector2i(3, 3))
	check(not elite.enemies.is_empty() and (elite.enemies[0] as CharacterData).has_meta("elite_affix") and elite.get("exploring", false), "an Elite on the map is an elite fight")
	var boss = DungeonStateManager.explore_battle("boss", f.start)
	check(boss.is_boss_fight, "the stairs guardian is the floor boss")
	MapManager.mark_boss_beaten(p, EX_LOC, 1)
	var stairs := Vector2i(-1, -1)
	for cell in f.features:
		if String(f.features[cell].type) == "stairs":
			stairs = cell
	check(MapManager.is_done(p, EX_LOC, 1, stairs), "beating the guardian opens the stairs")
	DungeonStateManager.end_dungeon(true)
	check(not DungeonStateManager.exploring, "ending the expedition leaves explore mode")
	DungeonStateManager.start_dungeon(p, 1, "the_dungeon")
	check(not DungeonStateManager.exploring, "the Tower stays a wave gauntlet")
	DungeonStateManager.end_dungeon(true)
	MomentumSystem.clear_accumulated_loot()
	MapManager.run = {}
	_explore_secret_checks()
	_explore_elite_checks()
	_explore_ledge_checks()
	_explore_warp_checks()
	_explore_stalker_checks()
	_explore_handmade_checks()
	_explore_map_tool_checks()
	_explore_edge_wall_checks()

## Hidden passages, secret areas, shortcuts and doors (all on edges).
func _explore_secret_checks() -> void:
	var p = make_player()
	p.name = "Secret Seeker"
	p.town_state["world_id"] = "smoke_secret_world"
	var f = MapManager.layout(p, EX_LOC, 1)
	check(f.secret_doors.size() >= 1, "a floor hides at least one secret passage")
	var sk: Vector3i = f.secret_doors.keys()[0]
	# the two sides of the hidden passage: outside (open floor) and inside
	var outside := Vector2i(sk.x, sk.y)
	var face := 0 if sk.z == 0 else 3
	if f.secret_cells.has(outside):
		outside += FloorGen.DIRS[face]
		face = (face + 2) % 4
	var inside: Vector2i = outside + FloorGen.DIRS[face]
	check(f.secret_cells.has(inside) and not f.secret_cells.has(outside), "a hidden passage is the line between the open floor and a secret area")
	var hidden_chest := false
	for c in f.features:
		if bool(f.features[c].get("secret", false)) and f.secret_cells.has(c):
			hidden_chest = true
	check(hidden_chest, "a secret area holds a hidden chest")
	MapManager.start_run(p, EX_LOC, 1)
	check(MapManager.sees_wall(p, EX_LOC, 1, outside, face) and MapManager.can_pass(p, EX_LOC, 1, outside, face) and MapManager.is_hidden(p, EX_LOC, 1, outside, face),
		"a hidden passage looks like a wall but can be walked into")
	check(not FloorGen.monster_cross(f, outside, face), "Elites can't use a hidden passage")
	# looking at it from outside doesn't lift the fog behind it
	MapManager.reveal(p, EX_LOC, 1, outside, face, true, true)
	var m = MapManager.state(p, EX_LOC, 1)
	var behind_seen := false
	for c in f.secret_cells:
		if MapManager.is_seen(m, f, c):
			behind_seen = true
	check(not behind_seen and MapManager.has_edge_wall(m, f, outside, face), "what's behind a hidden passage stays fogged; auto-walls draws a wall on its line")
	check(float(MapManager.completion(p, EX_LOC, 1).secrets) == 0.0, "secrets start at 0%")
	for k in f.secret_doors:
		var t := Vector2i(k.x, k.y)
		MapManager.find_secret(p, EX_LOC, 1, t, 0 if k.z == 0 else 3)
	check(not MapManager.sees_wall(p, EX_LOC, 1, outside, face) and is_equal_approx(float(MapManager.completion(p, EX_LOC, 1).secrets), 1.0), "finding every hidden passage: secrets 100%")
	# the Guild's copies never show secrets
	for y in range(int(f.h)):
		for x in range(int(f.w)):
			if FloorGen.is_path(f, Vector2i(x, y)):
				MapManager.set_paint(m, f, Vector2i(x, y), "f")
	MapManager.reveal(p, EX_LOC, 1, outside, face, true, true)
	MapManager.sell(p, EX_LOC, 1)
	var sold: Dictionary = p.town_state.map_guild[MapManager.key(EX_LOC, 1)]
	var leaked := false
	for c in f.secret_cells:
		if String(sold.paint)[MapManager.idx(f, c)] == "f":
			leaked = true
	check(not leaked, "a sold map never shows secret areas")
	check(String(sold.edges)[MapManager.edge_slot(f, outside, face)] == "w", "a hidden passage you found sells as a plain wall")
	var survey = MapManager._npc_survey(p, EX_LOC, 1)
	var charted := false
	for c in f.secret_cells:
		if String(survey.paint)[MapManager.idx(f, c)] == "f":
			charted = true
	check(not charted, "Guild surveys never chart hidden passages")
	check(String(survey.get("edges", "")).count("w") > 10, "Guild surveys draw walls on the lines")
	# shortcuts: an edge between two open tiles far apart by foot
	var any_cut := false
	for fl in range(1, 10):
		var g2 = MapManager.layout(p, EX_LOC, fl)
		if g2.shortcuts.is_empty():
			continue
		any_cut = true
		var ck2: Vector3i = g2.shortcuts.keys()[0]
		var c2: Dictionary = g2.shortcuts[ck2]
		var dir_from := FloorGen.DIRS.find(c2.to - c2.from)
		var dir_to := (dir_from + 2) % 4
		check(dir_from >= 0 and FloorGen.ekey(c2.from, dir_from) == ck2 and FloorGen.is_path(g2, c2.from) and FloorGen.is_path(g2, c2.to), "a shortcut is the line between two open tiles")
		check(MapManager.blocked_by(p, EX_LOC, fl, c2.from, dir_from) == "shortcut" and MapManager.sees_wall(p, EX_LOC, fl, c2.to, dir_to), "a shortcut starts closed")
		check(MapManager.shortcut_ahead(p, EX_LOC, fl, c2.to, dir_to) == Vector3i(-2, -2, -2), "a shortcut can't be cleared from the near side")
		check(MapManager.shortcut_ahead(p, EX_LOC, fl, c2.from, dir_from) == ck2, "a shortcut can be cleared from the deep side")
		MapManager.open_shortcut(p, EX_LOC, fl, ck2)
		check(MapManager.can_pass(p, EX_LOC, fl, c2.to, dir_to) and not MapManager.sees_wall(p, EX_LOC, fl, c2.from, dir_from), "a cleared shortcut stays open, both ways")
		check(not FloorGen.monster_cross(g2, c2.from, dir_from), "Elites never use shortcuts, even cleared")
		break
	check(any_cut, "some floor in this world has a shortcut")
	# doors hide what's beyond
	check(f.doors.size() >= 1, "a floor has doors")
	var p2 = make_player()
	p2.name = "Door Watcher"
	p2.town_state["world_id"] = "smoke_secret_world"
	MapManager.start_run(p2, EX_LOC, 1)
	var dk: Vector3i = f.doors.keys()[0]
	var dt := Vector2i(dk.x, dk.y)
	var dd := 0 if dk.z == 0 else 3
	var before: Vector2i = dt
	var after: Vector2i = dt + FloorGen.DIRS[dd]
	var m2 = MapManager.state(p2, EX_LOC, 1)
	m2["seen"] = "0".repeat(String(m2.seen).length())
	MapManager.reveal(p2, EX_LOC, 1, before, dd, false, false)
	check(MapManager.can_pass(p2, EX_LOC, 1, before, dd) and MapManager.is_door(p2, EX_LOC, 1, before, dd) and MapManager.is_door(p2, EX_LOC, 1, after, (dd + 2) % 4), "a door sits on the line between two tiles and you can walk through")
	check(MapManager.is_seen(m2, f, before) and not MapManager.is_seen(m2, f, after), "you can't see past a closed door")
	MapManager.run = {}

## Elites that move (FOE-style).
func _explore_elite_checks() -> void:
	var p = make_player()
	p.name = "Hunted"
	p.town_state["world_id"] = "smoke_elite_world"
	p.unlock_floor(EX_LOC, 9)
	var fl := 9   # deeper floors have more Elites
	var f = MapManager.layout(p, EX_LOC, fl)
	MapManager.start_run(p, EX_LOC, fl)
	check(MapManager.run.elites.size() == FloorGen.count(f, "elite"), "every unbeaten Elite is on the floor at the start")
	var moves := {}
	for c in f.features:
		if String(f.features[c].type) == "elite":
			moves[String(f.features[c].move)] = true
	check(moves.size() >= 1, "Elites have ways of moving (%s)" % ", ".join(moves.keys()))
	# each Elite is someone from the start: the view shows it, its fight brings it
	var k0: String = MapManager.run.elites.keys()[0]
	var look := MapManager.elite_look_at(MapManager.run.elites[k0].pos)
	check(EnemyArchetypes.archetypes().has(String(look.get("arch", ""))) and String(look.get("race", "")) != "", "a map Elite has a race and class from the start (%s %s)" % [look.get("race", ""), look.get("arch", "")])
	DungeonStateManager.start_dungeon(p, fl, EX_LOC)
	MapManager.start_run(p, EX_LOC, fl)
	var e0: Dictionary = MapManager.run.elites[MapManager.run.elites.keys()[0]]
	e0["arch"] = "Hexer"
	e0["race"] = "goblin"
	DungeonStateManager.explore_battle("elite", e0.pos)
	var lead0: CharacterData = DungeonStateManager.active_enemies[0]
	check(String(lead0.character_class) == "Hexer" and lead0.has_meta("elite_affix"), "the Elite you saw leads its fight (%s)" % lead0.character_class)
	check(EnemyFactory.force_next.is_empty(), "and only that one enemy is forced")
	check(FirstPersonView.elite_art("goblin", "Hexer").get("path", "") != "", "a goblin Elite has art for the view")
	_leave_explore()
	MapManager.start_run(p, EX_LOC, fl)
	# make one chase, stand 3 steps away: it reaches you
	var k: String = MapManager.run.elites.keys()[0]
	var e: Dictionary = MapManager.run.elites[k]
	e["move"] = "chase"
	var start: Vector2i = e.pos
	var dist := {start: 0}
	var queue: Array[Vector2i] = [start]
	var target := Vector2i(-1, -1)
	while not queue.is_empty() and target.x < 0:
		var c: Vector2i = queue.pop_front()
		for d in FloorGen.DIRS:
			var nb: Vector2i = c + d
			if FloorGen.monster_cross(f, c, FloorGen.DIRS.find(d)) and not dist.has(nb) and not f.secret_cells.has(nb) and f.features.get(nb, {}).is_empty():
				dist[nb] = int(dist[c]) + 1
				queue.append(nb)
				if int(dist[nb]) == 3:
					target = nb
	for other in MapManager.run.elites.keys():
		if other != k:
			MapManager.run.elites.erase(other)
	var caught := ""
	for i in range(5):
		caught = MapManager.move_elites(p, target)
		if caught != "":
			break
	check(caught == k, "a chasing Elite catches you if you stand still")
	check(MapManager.elite_at(target) == k, "it stands on your tile")
	MapManager.mark_elite_beaten(p, EX_LOC, fl, MapManager.parse_ck(k))
	check(MapManager.elite_at(target) == "" and MapManager.is_done(p, EX_LOC, fl, MapManager.parse_ck(k)), "a beaten Elite leaves the floor and counts as done")
	# roaming Elites never step onto safe tiles
	MapManager.start_run(p, EX_LOC, fl)
	for kk in MapManager.run.elites:
		MapManager.run.elites[kk]["move"] = "wander"
	var stepped_on_safe := false
	for i in range(80):
		MapManager.move_elites(p, Vector2i(-9, -9))
		for kk in MapManager.run.elites:
			if kk == MapManager.STALKER:
				continue   # it enters on the entrance tile, then never steps onto a safe one
			var at: Vector2i = MapManager.run.elites[kk].pos
			var ft: Dictionary = f.features.get(at, {})
			if not ft.is_empty() and String(ft.type) != "elite":
				stepped_on_safe = true
			if f.secret_cells.has(at):
				stepped_on_safe = true
	check(not stepped_on_safe, "Elites never walk onto campfires, chests, exits or into secret areas")
	MapManager.run = {}

## One-way ledges (on edges): never trap you, block climbing back, and Elites obey them.
func _explore_ledge_checks() -> void:
	var total := 0
	var all_ok := true
	var sample := {}
	for fl_i in range(1, 13):
		var f = FloorGen.generate(4242, EX_LOC, fl_i)
		var ow: Dictionary = f.get("one_ways", {})
		total += ow.size()
		if not _edge_both_ways(f):
			all_ok = false
		for lk in ow:
			var t := Vector2i(lk.x, lk.y)
			var o: Vector2i = t + FloorGen.DIRS[0 if lk.z == 0 else 3]
			if f.doors.has(lk) or f.shortcuts.has(lk) or f.secret_cells.has(t) or f.secret_cells.has(o) or FloorGen.wall_between(f, t, 0 if lk.z == 0 else 3):
				all_ok = false
			if sample.is_empty():
				sample = {"floor": fl_i}
	check(total >= 6, "floors get one-way ledges (%d on 12 floors)" % total)
	check(all_ok, "with its ledges, every floor is still walkable both ways (from the entrance and back)")
	if sample.is_empty():
		return
	var p = make_player()
	p.name = "Slider"
	var fl := int(sample.floor)
	# find this world's ledge on the player's own floor
	var f = MapManager.layout(p, EX_LOC, fl)
	var ow: Dictionary = f.get("one_ways", {})
	if ow.is_empty():
		check(false, "the player's world has a ledge on floor %d" % fl)
		return
	var lk0: Vector3i = ow.keys()[0]
	var k := int(ow[lk0])
	var a_t := Vector2i(lk0.x, lk0.y)
	var a_d := 0 if lk0.z == 0 else 3
	var up: Vector2i = a_t if k == a_d else a_t + FloorGen.DIRS[a_d]
	var c: Vector2i = up + FloorGen.DIRS[k]   # the tile below it
	var down: Vector2i = c
	check(MapManager.can_step(p, EX_LOC, fl, up, c), "you can go down a ledge")
	check(not MapManager.can_step(p, EX_LOC, fl, c, up) and MapManager.blocked_by(p, EX_LOC, fl, c, (k + 2) % 4) == "ledge", "you can't climb back up it")
	check(MapManager.ledge_dir(p, EX_LOC, fl, up, k) == k and MapManager.ledge_dir(p, EX_LOC, fl, c, (k + 2) % 4) == k and MapManager.ledge_dir(p, EX_LOC, fl, up, (k + 1) % 4) == -1, "ledge_dir names the way down, from either side")
	check(FloorGen.ledge_near(f, up) == k, "the map's one-way icon can find it")
	check(not MapManager._elite_can_enter(f, c, up, "x"), "Elites can't climb a ledge either")
	# in the scene: walking up it bumps, walking down slides
	p.unlock_floor(EX_LOC, fl)
	DungeonStateManager.start_dungeon(p, fl, EX_LOC)
	MapManager.start_run(p, EX_LOC, fl)
	MapManager.run["elites"] = {}
	var scene = load("res://scenes/explore/ExploreScene.tscn").instantiate()
	add_child(scene)
	scene.set_player(p)
	MapManager.run["pos"] = down
	MapManager.run["facing"] = (k + 2) % 4
	MapManager.run["threshold"] = 9999
	scene._move(0)
	check(MapManager.run.pos == down, "walking up a ledge doesn't move you")
	MapManager.run["pos"] = up
	MapManager.run["facing"] = k
	scene._move(0)
	check(MapManager.run.pos == c and String(scene.message.text).contains("slide"), "walking down it does (\"%s\")" % String(scene.message.text).left(40))
	# icons: the One-way tool exists and survives a sale
	check(MapManager.ICONS.has("oneway"), "the map has a One-way icon")
	# notes in the scene: the Note tool opens the editor, Enter saves, walking onto it shows it
	scene._open_map()
	scene._pick_tool("note")
	scene.big_map._apply(up, false, true)
	check(scene.note_panel != null and scene.note_panel.visible and scene.note_cell == up, "the Note tool opens the note editor")
	scene.note_edit.text = "Slide down [b]here[/b]"
	scene._save_note()
	check(not scene.note_panel.visible and MapManager.note_at(MapManager.state(p, EX_LOC, fl), up) == "Slide down [b]here[/b]", "saving writes the note")
	scene.big_map._apply(up, true, true)
	check(MapManager.note_at(MapManager.state(p, EX_LOC, fl), up) == "", "right-click with the Note tool removes it")
	MapManager.set_note(MapManager.state(p, EX_LOC, fl), up, "Slide down [b]here[/b]")
	scene._close_map()
	MapManager.run["pos"] = up
	scene._describe_tile()
	check(String(scene.message.text).contains("Your note:") and scene.message.get_parsed_text().contains("[b]here[/b]"), "standing on a noted tile shows the note, as plain text")
	# chest text names consumables, materials and gear (display_name, not .name)
	var gear = ItemManager.create_equipment_for_floor(String(ItemManager.equipment_templates.keys()[0]), 1)
	var mat := String(ItemManager.materials.keys()[0]) if not ItemManager.materials.is_empty() else "homeward_thread"
	var txt := String(scene._loot_text({"currency": 5, "homeward_thread": 1, mat: 2, "equipment_instances": [gear]}))
	check(txt.contains("Homeward Thread") and txt.contains(String(gear.display_name)), "chest loot text names items and gear (\"%s\")" % txt.left(60))
	scene.queue_free()
	_leave_explore()

## Warp items: Homeward Thread and Waystone.
func _explore_warp_checks() -> void:
	var thread = ItemManager.get_item("homeward_thread")
	var stone = ItemManager.get_item("waystone")
	check(thread != null and stone != null, "warp items exist")
	if thread == null or stone == null:
		return
	check(thread.consumable_type == Item.ConsumableType.WARP and thread.field_use == "warp_town" and stone.field_use == "warp_camp", "they are field items (warp_town, warp_camp)")
	var drew_field := false
	for i in range(300):
		if ItemManager.get_random_consumable() in ItemManager.field_consumables:
			drew_field = true
	check(not drew_field, "warp items never drop as random battle loot")
	check(DataRegistry.get_data("shop").consumables.has("waystone"), "the shop sells them")
	check(String(thread.use(null, [])).contains("exploring"), "using one outside exploration does nothing")
	var p = make_player()
	p.name = "Wayfarer"
	var fl := 1
	p.unlock_floor(EX_LOC, fl)
	var f = MapManager.layout(p, EX_LOC, fl)
	DungeonStateManager.start_dungeon(p, fl, EX_LOC)
	MapManager.start_run(p, EX_LOC, fl)
	MapManager.run["elites"] = {}
	p.inventory.add_item(stone, 2)
	check(MapManager.field_items(p).size() == 1 and int(MapManager.field_items(p)[0].count) == 2, "the Items button lists warp items you carry")
	var camp := Vector2i(-1, -1)
	for c in f.features:
		if String(f.features[c].type) == "campfire":
			camp = c
	var m = MapManager.state(p, EX_LOC, fl)
	check(MapManager.warp_camps(p, EX_LOC, fl).is_empty(), "no marked campfire, nowhere to warp")
	MapManager.set_icon(m, f.start, "campfire")
	check(MapManager.warp_camps(p, EX_LOC, fl).is_empty(), "a campfire icon in the wrong place doesn't count")
	var scene = load("res://scenes/explore/ExploreScene.tscn").instantiate()
	add_child(scene)
	scene.set_player(p)
	check(not scene.use_field_item("waystone") and p.inventory.get_quantity("waystone") == 2, "the Waystone stays cold (and isn't used up) without a marked campfire")
	if camp.x >= 0:
		MapManager.set_icon(m, camp, "campfire")
		check(MapManager.warp_camps(p, EX_LOC, fl) == [camp], "a correctly marked campfire is a warp point")
		check(scene.use_field_item("waystone") and MapManager.run.pos == camp, "the Waystone takes you there")
		check(p.inventory.get_quantity("waystone") == 1, "and is used up")
		check(MapManager.is_seen(m, f, camp), "you can see where you landed")
	# restoratives: potions work from the Items button too
	var potion = ItemManager.get_item("health_potion")
	var ether = ItemManager.get_item("mana_potion")
	check(potion != null and ether != null, "potions exist")
	if potion != null and ether != null:
		p.inventory.add_item(potion, 2)
		p.inventory.add_item(ether, 1)
		var meds: Array = MapManager.field_consumables(p)
		check(meds.size() == 2 and meds.all(func(x): return String(x.id) in ["health_potion", "mana_potion"]), "the Items button lists restoratives (not attack items)")
		p.current_hp = p.max_hp
		check(not scene.use_consumable("health_potion", 0) and p.inventory.get_quantity("health_potion") == 2, "a potion nobody needs is not used up")
		p.current_hp = 1
		check(scene.use_consumable("health_potion", 0) and p.current_hp > 1 and p.inventory.get_quantity("health_potion") == 1, "a Health Potion heals you while exploring (HP %d)" % p.current_hp)
		p.current_mp = 0
		check(scene.use_consumable("mana_potion", 0) and p.current_mp > 0 and p.inventory.get_quantity("mana_potion") == 0, "a Mana Potion restores MP while exploring")
		var ally = make_player()
		ally.name = "Pal"
		ally.current_hp = 1
		var r: Dictionary = MapManager.use_consumable(p, [p, ally], "health_potion", 1)
		check(r.ok and ally.current_hp > 1 and String(r.reason).contains("Pal"), "a single-target potion can go to a party member")
		var fallen = make_player()
		fallen.current_hp = 0
		check(not MapManager.item_helps(potion, fallen), "a knocked-out ally can't be dosed")
	scene.queue_free()
	_leave_explore()

## The scene checks start an expedition; later battle checks must not think
## they are exploring (an explore battle skips the victory dialog).
func _leave_explore() -> void:
	DungeonStateManager.dungeon_active = false
	DungeonStateManager.exploring = false
	DungeonStateManager.current_floor = 1
	MapManager.run = {}

## The Stalker: enters after a while, hunts you from anywhere, not onto safe tiles.
func _explore_stalker_checks() -> void:
	var p = make_player()
	p.name = "Hunted"
	var fl := 3
	p.unlock_floor(EX_LOC, fl)
	check(not MapManager.stalker_floor(EX_LOC, 1) and MapManager.stalker_floor(EX_LOC, fl), "Stalkers start on floor %d" % int(FloorGen.settings(EX_LOC).get("stalker_from_floor", 0)))
	var f = MapManager.layout(p, EX_LOC, fl)
	DungeonStateManager.start_dungeon(p, fl, EX_LOC)
	MapManager.start_run(p, EX_LOC, fl)
	MapManager.run["elites"] = {}
	# stand somewhere far from the entrance (and not on a feature)
	var far := Vector2i(-1, -1)
	var best := 0
	for y in range(int(f.h)):
		for x in range(int(f.w)):
			var c := Vector2i(x, y)
			if FloorGen.is_path(f, c) and f.features.get(c, {}).is_empty() and not f.get("secret_cells", {}).has(c):
				var dd: int = abs(c.x - f.start.x) + abs(c.y - f.start.y)
				if dd > best:
					best = dd
					far = c
	var after := int(FloorGen.settings(EX_LOC).get("stalker_after_steps", 30))
	MapManager.run["steps"] = after - 5
	MapManager.move_elites(p, far)
	check(not MapManager.has_stalker(), "no Stalker before %d steps" % after)
	MapManager.run["steps"] = after - 1
	MapManager.move_elites(p, far)
	check(MapManager.has_stalker() and bool(MapManager.run.get("stalker_arrived", false)), "then it enters at the entrance")
	var d0 := MapManager.stalker_distance(p, far)
	check(d0 > 4, "and it can find you from anywhere (%d steps)" % d0)
	var caught := ""
	var steps := 0
	while caught == "" and steps < d0 * 3 + 6:
		caught = MapManager.move_elites(p, far)
		steps += 1
	check(caught == MapManager.STALKER, "it hunts you down if you stand still (%d steps)" % steps)
	check(steps >= d0, "at about half your speed (%d steps for %d tiles)" % [steps, d0])
	# a safe tile: it comes up beside you but can't step on
	var camp := Vector2i(-1, -1)
	for c in f.features:
		if String(f.features[c].type) == "campfire":
			camp = c
	if camp.x >= 0:
		var nb := Vector2i(-1, -1)
		for i in range(4):
			var dv: Vector2i = FloorGen.DIRS[i]
			if FloorGen.is_path(f, camp + dv) and f.features.get(camp + dv, {}).is_empty() and FloorGen.can_cross(f, camp + dv, (i + 2) % 4):
				nb = camp + dv
		if nb.x >= 0:
			MapManager.run.elites[MapManager.STALKER]["pos"] = nb
			var got := ""
			for i in range(4):
				got = MapManager.move_elites(p, camp)
			check(got == "" and MapManager.run.elites[MapManager.STALKER].pos != camp, "it can't reach you on a campfire")
	# the fight
	DungeonStateManager.explore_battle("stalker")
	var lead: CharacterData = DungeonStateManager.active_enemies[0]
	check(lead.has_meta("stalker") and String(lead.name) == MapManager.stalker_name(EX_LOC).capitalize(), "the fight's lead is the Stalker (%s)" % lead.name)
	MapManager.mark_stalker_beaten()
	MapManager.run["steps"] = after * 3
	MapManager.move_elites(p, far)
	check(not MapManager.has_stalker(), "beaten, it stays gone for the rest of the visit")
	MapManager.start_run(p, EX_LOC, fl)
	check(not MapManager.run.get("stalker_beaten", false), "a new visit brings it back")
	_leave_explore()

## Handmade floors (data/explore_floors.json) replace the generated ones.
func _explore_handmade_checks() -> void:
	var data = DataRegistry.get_data("explore_floors")
	check(data is Dictionary and not data.get("floors", {}).is_empty(), "handmade floors load")
	if not (data is Dictionary) or data.get("floors", {}).is_empty():
		return
	var id: String = data.floors.keys()[0]
	var fd: Dictionary = data.floors[id]
	var loc := String(fd.location)
	var fl := int(fd.floor)
	check(FloorGen.check_rows(fd.rows).is_empty(), "%s passes the floor rules" % id)
	var a := FloorGen.generate(111, loc, fl)
	var b := FloorGen.generate(999, loc, fl)
	check(String(a.get("handmade", "")) == id and a.grid == b.grid and a.start == b.start, "it replaces the generated floor, the same in every world")
	var edge_fmt := FloorGen.is_edge_rows(fd.rows)
	var dw: int = (String(fd.rows[0]).length() - 1) / 2 if edge_fmt else String(fd.rows[0]).length()
	var dh: int = (fd.rows.size() - 1) / 2 if edge_fmt else fd.rows.size()
	check(int(a.w) == dw and int(a.h) == dh, "at its drawn size (%d x %d)" % [int(a.w), int(a.h)])
	check(edge_fmt and bool(a.get("edge_maze", false)), "%s is drawn with edge walls" % id)
	var types := {}
	for c in a.features:
		types[String(a.features[c].type)] = int(types.get(String(a.features[c].type), 0)) + 1
	check(int(types.get("exit", 0)) == 1 and int(types.get("stairs", 0)) == 1, "one entrance, one stairs")
	# everything the generator promises still holds: reachable both ways
	check(_edge_both_ways(a), "every tile can be reached and left (ledges included)")
	var rows: Array = fd.rows
	var count := func(ch: String) -> int:
		var n := 0
		for r in rows:
			n += String(r).count(ch)
		return n
	check(a.doors.size() == count.call("D") and a.shortcuts.size() == count.call("T") and a.secret_doors.size() == count.call("H"), "doors, shortcuts and hidden passages come from the drawing")
	for c in a.shortcuts:
		var sc: Dictionary = a.shortcuts[c]
		check(FloorGen.is_path(a, sc.from) and FloorGen.is_path(a, sc.to), "a shortcut joins two paths")
	for c in a.features:
		if String(a.features[c].type) == "elite" and String(a.features[c].move) == "patrol":
			check(a.features[c].route.size() >= 2, "a patrolling Elite gets a route (%d tiles)" % a.features[c].route.size())
	check(FloorGen.generate(111, loc, fl + 1).get("handmade", "") == "", "the next floor is generated as usual")
	# broken rows fall back to a generated floor
	check(FloorGen.build_handmade({"id": "broken", "rows": ["###", "#S#", "###"]}, loc, fl).is_empty(), "a broken drawing is refused (the game generates instead)")
	check(FloorGen.build_handmade({"id": "broken", "rows": ["+-+-+", "|S B|", "+ + +", "|. .", "+-+-+"]}, loc, fl).is_empty(), "a broken edge drawing is refused")
	check(not FloorGen.check_rows(["+-+-+", "|S B|", "+ +-+", "|. .|", "+ +-+"]).is_empty(), "the rim of an edge floor must be walled")
	# the old tile format still loads, turned into edges
	var old := FloorGen.build_handmade({"id": "old", "rows": ["#########", "#...B...#", "#.##D##.#", "#.#...#.#", "#...S...#", "#########"]}, loc, fl)
	check(not old.is_empty() and old.doors.size() == 1 and _edge_both_ways(old) and not bool(old.get("edge_maze", false)), "an old tile-format drawing still works")
	# edge objects come from the lines
	var mini := FloorGen.build_handmade({"id": "mini", "rows": [
		"+-+-+-+",
		"|BD. .|",
		"+ +-+v+",
		"|.T.H$|",
		"+ +-+-+",
		"|S . .|",
		"+-+-+-+"]}, loc, fl)
	check(not mini.is_empty() and mini.w == 3 and mini.h == 3, "a small edge drawing builds (3 x 3)")
	if not mini.is_empty():
		check(FloorGen.door_at(mini, Vector2i(0, 0), 1) and FloorGen.ledge_at(mini, Vector2i(2, 0), 2) == 2 and FloorGen.secret_at(mini, Vector2i(1, 1), 1), "doors, ledges and hidden passages sit on the lines they're drawn on")
		var cut: Dictionary = FloorGen.shortcut_at(mini, Vector2i(0, 1), 1)
		check(not cut.is_empty() and cut.from == Vector2i(1, 1) and cut.to == Vector2i(0, 1), "a shortcut is cleared from its deeper side")
		check(mini.secret_cells.has(Vector2i(2, 1)) and String(mini.features[Vector2i(2, 1)].type) == "chest", "secret ground and hidden chests come from the tiles")
		check(FloorGen.wall_between(mini, Vector2i(0, 0), 2) == false and FloorGen.wall_between(mini, Vector2i(1, 0), 2), "walls are where the lines are drawn")
	# the guardian keeps its handmade name
	var p = make_player()
	p.unlock_floor(loc, fl)
	DungeonStateManager.start_dungeon(p, fl, loc)
	DungeonStateManager.explore_battle("boss")
	if String(fd.get("guardian_name", "")) != "":
		check(String(DungeonStateManager.active_enemies[0].name) == String(fd.guardian_name), "the guardian is %s" % fd.guardian_name)
	_leave_explore()

## Etrian-style map tools: line, box, fill, floor colours, icons, undo/redo.
func _explore_map_tool_checks() -> void:
	var line: Array = MapView.shape_cells("line", Vector2i(0, 0), Vector2i(4, 2))
	check(line.size() == 5 and line[0] == Vector2i(0, 0) and line[-1] == Vector2i(4, 2), "a line runs corner to corner (%d tiles)" % line.size())
	var box: Array = MapView.shape_cells("box", Vector2i(1, 1), Vector2i(4, 3))
	check(box.size() == 10 and not box.has(Vector2i(2, 2)), "a box draws the outline only (%d tiles)" % box.size())
	check(MapView.shape_cells("box", Vector2i(2, 2), Vector2i(2, 2)).size() == 1, "a one-tile box is one tile")
	var p = make_player()
	p.name = "Cartographer"
	var fl := 1
	DungeonStateManager.start_dungeon(p, fl, EX_LOC)
	MapManager.start_run(p, EX_LOC, fl)
	MapManager.run["elites"] = {}
	var scene = load("res://scenes/explore/ExploreScene.tscn").instantiate()
	add_child(scene)
	scene.set_player(p)
	scene._open_map()
	var mv: MapView = scene.big_map
	var f = MapManager.layout(p, EX_LOC, fl)
	var m = MapManager.state(p, EX_LOC, fl)
	check(scene.tool_buttons.size() == scene.MAP_TOOLS.size() and scene.brush_buttons.size() == MapManager.TINTS + 2 and scene.icon_buttons.size() == MapManager.ICONS.size(), "the map screen has tools, paints and every icon")
	check(not mv.can_undo(), "a new floor starts a fresh undo list")
	check(is_same(mv._undo, scene.minimap._undo), "the map screen and the minimap share one undo list")
	# a box in colour 3
	scene._pick_tool("box")
	scene._pick_brush("t3")
	mv.snapshot()
	mv.shape("box", Vector2i(1, 1), Vector2i(5, 4))
	check(MapManager.paint_at(m, f, Vector2i(1, 1)) == "f" and MapManager.tint_at(m, f, Vector2i(5, 4)) == 3, "the box is painted in the chosen colour")
	check(MapManager.paint_at(m, f, Vector2i(3, 2)) == MapManager.PAINT_BLANK, "its inside is left alone")
	# fill the inside: it needs seen tiles (it won't spread into fog)
	var seen: String = m.seen
	for y in range(1, 5):
		for x in range(1, 6):
			var i = MapManager.idx(f, Vector2i(x, y))
			seen = seen.substr(0, i) + "1" + seen.substr(i + 1)
	m["seen"] = seen
	scene._pick_tool("fill")
	scene._pick_brush("t5")
	mv.snapshot()
	var n: int = mv.fill(Vector2i(3, 2))
	check(n == 6 and MapManager.tint_at(m, f, Vector2i(3, 2)) == 5 and MapManager.tint_at(m, f, Vector2i(1, 1)) == 3, "fill floods only the box's inside (%d tiles)" % n)
	check(mv.fill(Vector2i(int(f.w) - 2, int(f.h) - 2)) == 0 or MapManager.is_seen(m, f, Vector2i(int(f.w) - 2, int(f.h) - 2)), "fill does nothing in unseen fog")
	# icons from the palette
	scene._pick_tool("star")
	check(mv.tool == "icon" and mv.icon == "star", "picking an icon arms the icon tool")
	mv.snapshot()
	mv._apply(Vector2i(3, 3), false, true)
	check(String(m.icons.get(MapManager.ck(Vector2i(3, 3)), "")) == "star", "the star is placed")
	# undo / redo
	mv.undo()
	check(not m.icons.has(MapManager.ck(Vector2i(3, 3))), "undo removes the icon")
	mv.undo()
	check(MapManager.tint_at(m, f, Vector2i(3, 2)) == 0 and MapManager.paint_at(m, f, Vector2i(3, 2)) == MapManager.PAINT_BLANK, "undo again removes the fill")
	mv.redo()
	check(MapManager.tint_at(m, f, Vector2i(3, 2)) == 5, "redo brings it back")
	scene._map_undo(false)
	scene._map_undo(false)
	check(MapManager.paint_at(m, f, Vector2i(1, 1)) == MapManager.PAINT_BLANK and mv.can_redo(), "undo walks back to before the box")
	# the old tool names still work
	scene._pick_tool("wall")
	check(mv.tool == "pen" and mv.brush == "w", "\"wall\" is the pen with the wall brush")
	mv._apply(Vector2i(2, 2), false, true)
	check(MapManager.paint_at(m, f, Vector2i(2, 2)) == "w", "the pen paints a wall")
	mv._apply(Vector2i(2, 2), true, true)
	check(MapManager.paint_at(m, f, Vector2i(2, 2)) == MapManager.PAINT_BLANK, "right button erases")
	_explore_map_tools_v18(scene, p, f, m)
	_explore_edge_map_checks(scene, f)
	scene._close_map()
	scene.queue_free()
	_leave_explore()

## v1.8: eyedropper, turnable icons, zoom, drawing on the minimap, other floors.
func _explore_map_tools_v18(scene, p: CharacterData, f: Dictionary, m: Dictionary) -> void:
	var mv: MapView = scene.big_map
	var mini: MapView = scene.minimap
	# the eyedropper takes a floor colour and goes back to the tool you had
	MapManager.set_paint(m, f, Vector2i(6, 6), "f")
	MapManager.set_tint(m, f, Vector2i(6, 6), 4)
	scene._pick_tool("line")
	scene._pick_brush("wall")
	scene._pick_tool("pick")
	mv._apply(Vector2i(6, 6), false, true)
	check(mv.tool == "line" and mv.brush == "f" and mv.tint == 4, "Pick takes the tile's colour and goes back to Line")
	check(mini.tool == "line" and mini.tint == 4, "the minimap gets the picked paint too")
	MapManager.set_icon(m, Vector2i(7, 6), "danger")
	mv.pick(Vector2i(7, 6))
	check(mv.tool == "icon" and mv.icon == "danger" and scene.minimap.icon == "danger", "picking an icon arms the icon tool with it")
	# turnable icons
	scene._pick_tool("oneway")
	scene._turn_icon()
	scene._turn_icon()
	check(mv.icon_dir == 2, "R turns the one-way you are about to place")
	mv.snapshot()
	mv._apply(Vector2i(8, 6), false, true)
	check(MapManager.icon_dir_at(m, Vector2i(8, 6)) == 2, "it is placed facing south")
	mv.snapshot()
	mv._apply(Vector2i(8, 6), false, true)
	check(String(m.icons.get(MapManager.ck(Vector2i(8, 6)), "")) == "oneway" and MapManager.icon_dir_at(m, Vector2i(8, 6)) == 3, "clicking it again turns it")
	mv.undo()
	check(MapManager.icon_dir_at(m, Vector2i(8, 6)) == 2, "undo turns it back")
	mv._apply(Vector2i(8, 6), true, true)
	check(not m.icons.has(MapManager.ck(Vector2i(8, 6))) and MapManager.icon_dir_at(m, Vector2i(8, 6)) == -1, "right-click removes it and its way")
	MapManager.set_icon(m, Vector2i(9, 6), "door", 1)
	MapManager.set_icon(m, Vector2i(9, 6), "star")
	check(MapManager.icon_dir_at(m, Vector2i(9, 6)) == -1, "only one-ways and doors keep a way")
	# the extra icons: each has a name and a colour; the route arrow turns
	var named := true
	for ic in ["arrow", "trap", "warp", "key", "event", "skull"]:
		named = named and MapManager.ICONS.has(ic) and MapManager.ICON_NAMES.has(ic) and MapView.ICON_COLORS.has(ic)
	check(named, "trap, warp, key, event, skull and arrow icons exist")
	check(scene.icon_buttons.size() == MapManager.ICONS.size(), "every icon has a palette button")
	MapManager.set_icon(m, Vector2i(9, 6), "arrow", 3)
	check(MapManager.icon_dir_at(m, Vector2i(9, 6)) == 3, "the route arrow keeps its way")
	var ht: String = scene._hover_text(Vector2i(9, 6))
	check(ht.contains("Tile 9, 6") and ht.contains("Arrow") and ht.contains("west"), "hovering names the tile and its icon (%s)" % ht)
	check(scene._hover_text(Vector2i(-1, -1)) == "", "hovering off the map shows nothing")
	# zoom keeps the tile under the mouse in place
	mv.reset_view()
	var at := Vector2(320, 320)
	var before := mv.cell_at(at)
	mv.zoom_at(at, 2.0)
	check(is_equal_approx(mv.zoom, 2.0) and mv.cell_at(at).distance_to(before) <= 1.0, "zooming keeps the tile under the mouse (%s -> %s)" % [before, mv.cell_at(at)])
	mv.zoom_at(at, 100.0)
	check(mv.zoom <= MapView.ZOOM_MAX, "zoom stops at %dx" % int(MapView.ZOOM_MAX))
	mv.reset_view()
	check(is_equal_approx(mv.zoom, 1.0) and mv.pan == Vector2.ZERO, "Whole floor resets the view")
	# drawing on the minimap while walking
	scene._close_map()
	check(mini.editable and mini.zoomable and mini.follow, "the minimap is a drawing board")
	scene._pick_brush("t2")
	check(mini.tool == "pen" and mini.badge.contains("Blue"), "the minimap names the tool (%s)" % mini.badge)
	var cell := Vector2i(10, 6)
	mini.snapshot()
	mini._apply(cell, false, true)
	check(MapManager.paint_at(m, f, cell) == "f" and MapManager.tint_at(m, f, cell) == 2, "the minimap paints in blue")
	var k := InputEventKey.new()
	k.pressed = true
	k.keycode = KEY_Z
	k.ctrl_pressed = true
	check(scene._drawing_key(k) and MapManager.paint_at(m, f, cell) == MapManager.PAINT_BLANK, "Ctrl+Z while walking undoes it")
	k.keycode = KEY_4
	k.ctrl_pressed = false
	scene._drawing_key(k)
	check(mini.tool == "box", "key 4 picks the Box while walking")
	mini.zoom_at(Vector2(100, 100), 2.0)
	var c := mini._cell()
	var mid := mini._origin() + (Vector2(mini.pos) + Vector2(0.5, 0.5)) * c
	var f2 := MapManager.layout(p, EX_LOC, 1)
	check(mid.distance_to(mini.size * 0.5) <= c * 2.5 + 1.0 or int(f2.w) * c <= mini.size.x, "the zoomed minimap keeps you near the middle")
	mini.reset_view()
	# other floors on the map screen
	MapManager.state(p, EX_LOC, 2)
	scene._open_map()
	check(scene._viewable_floors().has(1) and scene._viewable_floors().has(2), "floors with a map can be viewed")
	scene._view_floor(1)
	check(mv.floor_num == 2 and not mv.on_floor() and scene.map_title.text.contains("Floor 2"), "PgDn shows the next floor's map")
	var m2 = MapManager.state(p, EX_LOC, 2)
	scene._pick_tool("pen")
	scene._pick_brush("wall")
	mv.snapshot()
	mv._apply(Vector2i(1, 1), false, true)
	check(MapManager.paint_at(m2, MapManager.layout(p, EX_LOC, 2), Vector2i(1, 1)) == "w", "you can draw on another floor's map")
	scene._view_floor(-1)
	scene._map_undo(false)
	check(MapManager.paint_at(m2, MapManager.layout(p, EX_LOC, 2), Vector2i(1, 1)) == MapManager.PAINT_BLANK and mv.floor_num == 1, "undo finds the floor the stroke was on")
	scene._close_map()
	scene._open_map()
	check(mv.floor_num == 1, "the map opens on the floor you are on")


## Edge walls, phase 1: walls live on tile edges, and every floor (generated
## or handmade) moves, sees and blocks exactly as it did with tile walls.
func _explore_edge_wall_checks() -> void:
	var floors: Array = []
	var locs: Array = DataRegistry.get_data("exploration").get("locations", {}).keys()
	locs.sort()
	for lc in locs:
		for sd in [111, 222]:
			for fl in [1, 5, 12]:
				floors.append(FloorGen.generate(sd, String(lc), fl))
	var solid_ok := true
	var both_sides := true
	var border_ok := true
	var reach_ok := true
	var objects_ok := true
	var features_ok := true
	var bad := ""
	for f in floors:
		var w := int(f.w)
		var h := int(f.h)
		for y in range(h):
			for x in range(w):
				var a := Vector2i(x, y)
				if not FloorGen.open_tile(f, a):
					solid_ok = solid_ok and FloorGen.walls(f)[y * w + x] == FloorGen.SOLID
					continue
				for i in range(4):
					var b: Vector2i = a + FloorGen.DIRS[i]
					var wall := FloorGen.wall_between(f, a, i)
					if b.x < 0 or b.y < 0 or b.x >= w or b.y >= h:
						border_ok = border_ok and wall
					elif wall != FloorGen.wall_between(f, b, (i + 2) % 4):
						both_sides = false
		if not _edge_both_ways(f):
			reach_ok = false
			bad = "%s f%d" % [f.location, int(f.floor)]
		# doors, shortcuts, hidden passages and ledges sit on open lines between two tiles, one per line
		var used := {}
		for kind in ["doors", "shortcuts", "secret_doors", "one_ways"]:
			for k in f.get(kind, {}):
				var t := Vector2i(k.x, k.y)
				var d := 0 if k.z == 0 else 3
				if used.has(k) or not FloorGen.open_tile(f, t) or not FloorGen.open_tile(f, t + FloorGen.DIRS[d]) or FloorGen.wall_between(f, t, d):
					objects_ok = false
					bad = "%s f%d %s %s" % [f.location, int(f.floor), kind, k]
				used[k] = true
		for c in f.features:
			features_ok = features_ok and FloorGen.open_tile(f, c)
	check(solid_ok, "solid tiles have a wall on every side")
	check(both_sides, "both sides of an edge agree")
	check(border_ok, "the floor's rim is walled")
	check(reach_ok, "every tile of %d floors can be reached and left, ledges and closed shortcuts included %s" % [floors.size(), bad])
	check(objects_ok, "doors, shortcuts, hidden passages and ledges sit on open lines between two tiles %s" % bad)
	check(features_ok, "features stand on open tiles")
	check(FloorGen.wall_between(floors[0], Vector2i(-1, 0), 1) and FloorGen.wall_between(floors[0], Vector2i(0, 0), 3), "off the floor is wall")
	check(FloorGen.ekey(Vector2i(2, 3), 1) == FloorGen.ekey(Vector2i(3, 3), 3) and FloorGen.ekey(Vector2i(2, 3), 2) == FloorGen.ekey(Vector2i(2, 4), 0), "both tiles of a line give the same key")
	# obstacles: solid tiles in a thin-walled maze, never cutting it apart
	var ob := 0
	var whole := true
	for sd in range(1, 6):
		var g := FloorGen._generate_edges(sd, EX_LOC, 12)
		for i in range(g.grid.size()):
			if g.grid[i] == FloorGen.WALL:
				ob += 1
		whole = whole and _edge_both_ways(g)
	check(whole, "with obstacles, every floor is still in one piece")
	check(int(FloorGen.settings(EX_LOC).get("obstacles", 0)) == 0 or ob > 0, "places with obstacles get solid tiles (%d on 5 floors)" % ob)
	# tile-wall places still work, turned into edges
	var tf := FloorGen._generate_tiles(111, EX_LOC, 5)
	check(not bool(tf.get("edge_maze", false)) and _edge_both_ways(tf) and tf.doors.size() >= 1, "a tile-wall maze becomes edges and stays walkable")
	# the player's rules (shortcuts you cleared, hidden passages) on a real run
	var p = make_player()
	p.name = "Edgewalker"
	var fl := 1
	DungeonStateManager.start_dungeon(p, fl, EX_LOC)
	MapManager.start_run(p, EX_LOC, fl)
	var f = MapManager.layout(p, EX_LOC, fl)
	var same := true
	var view_ok := true
	for y in range(int(f.h)):
		for x in range(int(f.w)):
			var a := Vector2i(x, y)
			if not FloorGen.is_path(f, a):
				continue
			for i in range(4):
				var b: Vector2i = a + FloorGen.DIRS[i]
				same = same and MapManager.can_step(p, EX_LOC, fl, a, b) == (MapManager.blocked_by(p, EX_LOC, fl, a, i) == "")
				if FloorGen.wall_between(f, a, i):
					view_ok = view_ok and MapManager.sees_wall(p, EX_LOC, fl, a, i)
				elif not FloorGen.secret_at(f, a, i) and FloorGen.shortcut_at(f, a, i).is_empty():
					view_ok = view_ok and not MapManager.sees_wall(p, EX_LOC, fl, a, i)
	check(same, "your steps and the reason you're blocked agree")
	check(view_ok, "the view sees walls exactly on walls (plus closed shortcuts and unfound passages)")
	_leave_explore()
	# maps drawn for the old tile layouts are dropped, with a news line
	var old = make_player()
	old.name = "Old Cartographer"
	old.town_state["maps"] = {MapManager.key(EX_LOC, 1): {"paint": "f".repeat(225), "seen": "1".repeat(225)}}
	old.town_state["map_guild"] = {MapManager.key(EX_LOC, 2): {"by": "Someone", "paint": "f".repeat(225), "routes": 1.0}}
	var news_before: int = WorldClock.get_news(old, 99).size()
	check(not MapManager.has_map(old, EX_LOC, 1) and old.town_state.map_guild.is_empty(), "maps from the old layouts are dropped (yours and the Guild's)")
	check(WorldClock.get_news(old, 99).size() == news_before + 1, "and the town news says why")
	var nm = MapManager.state(old, EX_LOC, 1)
	check(int(nm.get("layout", 0)) == FloorGen.LAYOUT_VERSION and MapManager.has_map(old, EX_LOC, 1), "a new map carries the layout it was drawn for")
	MapManager.has_map(old, EX_LOC, 1)
	check(WorldClock.get_news(old, 99).size() == news_before + 1, "the check runs once")


## Edge walls, phase 3: walls on the lines between tiles on your map.
func _explore_edge_map_checks(scene, f: Dictionary) -> void:
	var mv: MapView = scene.big_map
	scene._open_map()
	var m = MapManager.state(mv.player, EX_LOC, 1)
	m["edges"] = MapManager.PAINT_BLANK.repeat(MapManager.edges_len(f))
	var t := Vector2i(3, 3)
	check(MapManager.edge_slot(f, t, 2) == MapManager.edge_slot(f, t + Vector2i(0, 1), 0) and MapManager.edge_slot(f, t, 1) == MapManager.edge_slot(f, t + Vector2i(1, 0), 3), "each line is stored once (south = the next tile's north)")
	check(MapManager.edge_slot(f, Vector2i(int(f.w) - 1, int(f.h) - 1), 2) >= 0 and MapManager.edge_slot(f, Vector2i(-1, 0), 0) == -1, "the floor's outer lines have slots, beyond them none")
	# the Edge tool: the nearest side lights up, click draws it
	scene._pick_tool("edge")
	check(mv.tool == "edge" and scene.minimap.tool == "edge" and scene.minimap.badge == "Edge: Wall", "key 2 is the Edge tool")
	var c := mv._cell()
	var o := mv._origin()
	check(mv.edge_dir_at(o + (Vector2(t) + Vector2(0.5, 0.1)) * c) == 0 and mv.edge_dir_at(o + (Vector2(t) + Vector2(0.92, 0.5)) * c) == 1, "the side nearest the mouse is picked")
	mv.snapshot()
	mv.hover_dir = 2
	mv._apply(t, false, true)
	check(MapManager.has_edge_wall(m, f, t, 2) and MapManager.has_edge_wall(m, f, t + Vector2i(0, 1), 0), "the Edge tool draws a wall on the line (both tiles see it)")
	mv.undo()
	check(not MapManager.has_edge_wall(m, f, t, 2), "undo takes the wall away")
	mv.hover_dir = 2
	mv._apply(t, false, true)
	mv._apply(t, true, true)
	check(not MapManager.has_edge_wall(m, f, t, 2), "right button erases it")
	# Box with Wall paint: a walled room
	scene._pick_tool("box")
	scene._pick_brush("wall")
	var paint_before: String = m.paint
	mv.snapshot()
	mv.shape("box", Vector2i(2, 2), Vector2i(4, 3))
	var walled := true
	for e in MapView.room_edges(Vector2i(2, 2), Vector2i(4, 3)):
		walled = walled and MapManager.has_edge_wall(m, f, e[0], int(e[1]))
	check(walled and MapView.room_edges(Vector2i(2, 2), Vector2i(4, 3)).size() == 10, "Box with Wall paint walls a room in")
	check(not MapManager.has_edge_wall(m, f, Vector2i(3, 2), 2) and String(m.paint) == paint_before, "inside the room stays open and no tiles are painted")
	mv.shape("box", Vector2i(2, 2), Vector2i(4, 3), true)
	check(not MapManager.has_edge_wall(m, f, Vector2i(2, 2), 0), "right-dragging the Box takes the room's walls away")
	# Fill stops at walls on the lines
	var seen: String = m.seen
	for x in range(1, 6):
		var cell := Vector2i(x, 8)
		MapManager.set_paint(m, f, cell, "f")
		MapManager.set_tint(m, f, cell, 0)
		var i = MapManager.idx(f, cell)
		seen = seen.substr(0, i) + "1" + seen.substr(i + 1)
	m["seen"] = seen
	MapManager.set_edge(m, f, Vector2i(3, 8), 1, "w")
	scene._pick_tool("fill")
	scene._pick_brush("t2")
	mv.fill(Vector2i(1, 8))
	check(MapManager.tint_at(m, f, Vector2i(3, 8)) == 2 and MapManager.tint_at(m, f, Vector2i(4, 8)) == 0, "Fill stops at a wall on the line")
	# the pen's eraser clears a tile's lines too
	MapManager.set_edge(m, f, Vector2i(5, 8), 0, "w")
	scene._pick_tool("pen")
	mv._apply(Vector2i(5, 8), true, true)
	check(not MapManager.has_edge_wall(m, f, Vector2i(5, 8), 0), "erasing a tile clears the walls round it")
	# auto-walls draws walls on the lines, not wall tiles
	var p: CharacterData = mv.player
	var here: Vector2i = MapManager.run.pos
	var paint_now: String = m.paint
	MapManager.reveal(p, EX_LOC, 1, here, int(MapManager.run.facing), false, true)
	var matches := true
	for i in range(4):
		matches = matches and MapManager.has_edge_wall(m, f, here, i) == MapManager.sees_wall(p, EX_LOC, 1, here, i)
	check(matches and String(m.paint) == paint_now, "auto-walls draws the walls round you on the lines")
	scene._close_map()

## Tiles reachable from `from` over open edges, with ledges, not through closed
## shortcuts (hidden passages let you through: walking in finds them).
func _edge_reach(f: Dictionary, from: Vector2i, backward := false) -> Dictionary:
	var seen := {from: true}
	var queue: Array[Vector2i] = [from]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		for i in range(4):
			var nb: Vector2i = c + FloorGen.DIRS[i]
			if seen.has(nb) or f.shortcuts.has(FloorGen.ekey(c, i)) or FloorGen.wall_between(f, c, i):
				continue
			var ok: bool = FloorGen.step_ok(f, nb, c) if backward else FloorGen.step_ok(f, c, nb)
			if ok:
				seen[nb] = true
				queue.append(nb)
	return seen

## Every open tile reachable from the entrance and able to get back to it.
func _edge_both_ways(f: Dictionary) -> bool:
	var total := 0
	for i in range(f.grid.size()):
		if f.grid[i] == FloorGen.PATH:
			total += 1
	return _edge_reach(f, f.start).size() == total and _edge_reach(f, f.start, true).size() == total
