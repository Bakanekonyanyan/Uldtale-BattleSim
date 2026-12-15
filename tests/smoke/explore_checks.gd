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
	# every path tile reachable from the entrance; features on paths
	var seen := {a.start: true}
	var queue: Array[Vector2i] = [a.start]
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		for d in FloorGen.DIRS:
			var nb: Vector2i = cur + d
			if FloorGen.is_path(a, nb) and not seen.has(nb):
				seen[nb] = true
				queue.append(nb)
	check(seen.size() == int(a.walkable), "every path tile can be reached from the entrance")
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
	var wall_cell := Vector2i(0, 0)
	MapManager.set_paint(m, f, wall_cell, "f")
	check(is_equal_approx(float(MapManager.completion(p, EX_LOC, 1).routes), r0), "drawing a path where there's a wall doesn't count")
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
	check(float(comp.total) > 0.55 and float(comp.total) < 0.65, "routes + landmarks alone are 60% of the map (weights)")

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
