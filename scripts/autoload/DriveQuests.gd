# res://scripts/autoload/DriveQuests.gd
# Drive quests (data/quests.json).
#
# Every adventurer has a drive (PersonalityManager). Once you know it and
# they trust you (rapport >= settings.rapport), they may ask for your help:
#   boss     beat the guardian of a floor with them in your party
#            (protect: the adventurer they look out for must come too)
#   find     search a spot marked on a floor's map (ExploreScene "quest")
#   deliver  hand over a material or gold (Tavern)
# Doing it fulfils their drive (PersonalityManager._fulfil: its mods end),
# and they remember it: rapport, a memory, a gift.
#
# State: npc.quest = {drive, type, status ("offered", "active", "done"),
#   location, floor, pos, item, qty, gold, protege, day}.
# StoryManager reads the "quest_done" signal to carry stories on.
extends Node

signal quest_done(player: CharacterData, npc: Dictionary)

func _ready() -> void:
	GameEvents.floor_cleared.connect(_on_floor_cleared)

func cfg() -> Dictionary:
	var d = DataRegistry.get_data("quests")
	return d if d is Dictionary else {}

func settings() -> Dictionary:
	return cfg().get("settings", {})

func def(drive: String) -> Dictionary:
	return cfg().get("drives", {}).get(drive, {})

func quest(npc: Dictionary) -> Dictionary:
	return npc.get("quest", {})

func status(npc: Dictionary) -> String:
	return String(quest(npc).get("status", ""))

func active(player: CharacterData) -> Array:
	return AdventurerManager.active(player).filter(func(n): return status(n) == "active")

# ------------------------------------------------------------------ offering

## Why they won't ask yet ("" = they will).
func why_not(player: CharacterData, npc: Dictionary) -> String:
	var s := settings()
	if not bool(s.get("enabled", true)) or not AdventurerManager.is_active(npc):
		return "-"
	var pp: Dictionary = npc.get("personality", {})
	if pp.is_empty() or bool(pp.get("drive_done", false)) or def(String(pp.get("drive", ""))).is_empty():
		return "-"
	if status(npc) in ["active", "done"]:
		return "-"
	if not PersonalityManager.drive_known(npc):
		return "Talk with them more first."
	if int(npc.get("rapport", 0)) < int(s.get("rapport", 50)):
		return "They don't trust you with this yet (rapport %d)." % int(s.get("rapport", 50))
	if active(player).size() >= int(s.get("max_active", 3)):
		return "You're already helping %d people." % int(s.get("max_active", 3))
	return ""

func can_offer(player: CharacterData, npc: Dictionary) -> bool:
	return why_not(player, npc) == ""

## The quest they'd ask for (made once and kept, so it doesn't change).
func offer(player: CharacterData, npc: Dictionary) -> Dictionary:
	if status(npc) == "offered":
		return quest(npc)
	var drive := String(npc.personality.drive)
	var d := def(drive)
	var q := {"drive": drive, "type": String(d.get("type", "boss")), "status": "offered"}
	match q.type:
		"boss", "find":
			var loc := String(npc.personality.get("place", "")) if bool(d.get("at_place", false)) else ""
			if loc == "" or not LocationManager.has_location(loc):
				loc = _deepest_location(player)
			q.location = loc
			q.floor = clampi(player.get_max_floor(loc) + int(d.get("floor_offset", 0)), 1, DungeonStateManager.max_floor)
			if bool(d.get("with_protege", false)):
				var pr := _protege(player, npc)
				if not pr.is_empty():
					q.protege = int(pr.id)
		"deliver":
			if d.has("gold_per_level"):
				q.gold = int(d.gold_per_level) * max(1, int(npc.get("level", 1)))
			else:
				q.item = ItemManager.get_random_material()
				q.qty = int(d.get("qty", 3))
	npc["quest"] = q
	return q

func _deepest_location(player: CharacterData) -> String:
	var best := "the_dungeon"
	var deep := 0
	for l in LocationManager.get_ids():
		if player.get_max_floor(String(l)) > deep:
			deep = player.get_max_floor(String(l))
			best = String(l)
	return best

## The adventurer they look out for: the lowest-level one in town who isn't them.
func _protege(player: CharacterData, npc: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	for n in AdventurerManager.active(player):
		if int(n.id) == int(npc.id) or String(n.get("status", "")) != "idle":
			continue
		if best.is_empty() or int(n.level) < int(best.level):
			best = n
	return best

func _fmt(player: CharacterData, npc: Dictionary, text: String) -> String:
	var q := quest(npc)
	var pr := AdventurerManager.get_npc(player, int(q.get("protege", -1))) if q.has("protege") else {}
	var item_name := ""
	if String(q.get("item", "")) != "":
		var it = ItemManager.get_item(String(q.item))
		item_name = it.display_name if it else String(q.item)
	return text.format({"name": npc.name, "location": LocationManager.get_display_name(String(q.get("location", ""))),
		"floor": int(q.get("floor", 1)), "item": item_name, "qty": int(q.get("qty", 0)),
		"gold": Currency.format_copper(int(q.get("gold", 0))), "protege": String(pr.get("name", "a young adventurer"))})

func offer_text(player: CharacterData, npc: Dictionary) -> String:
	offer(player, npc)
	return _fmt(player, npc, _text(npc, "offer"))

## A quest's own text (story quests carry theirs), else the drive's.
func _text(npc: Dictionary, k: String, fallback := "") -> String:
	var q := quest(npc)
	return String(q.get(k, def(String(q.get("drive", ""))).get(k, fallback)))

## One line for the Tavern and your journal: what's left to do.
func task_text(player: CharacterData, npc: Dictionary) -> String:
	var q := quest(npc)
	match String(q.get("type", "")):
		"boss":
			var t := "Beat the guardian of %s, floor %d, with %s in your party" % [LocationManager.get_display_name(String(q.location)), int(q.floor), npc.name]
			if q.has("protege"):
				t += " and %s" % String(AdventurerManager.get_npc(player, int(q.protege)).get("name", "their protege"))
			return t + "."
		"find":
			return "Search the spot marked on your map: %s, floor %d." % [LocationManager.get_display_name(String(q.location)), int(q.floor)]
		"deliver":
			if q.has("gold"):
				return "Bring %s %s." % [npc.name, Currency.format_copper(int(q.gold))]
			return _fmt(player, npc, "Bring {name} {item} x{qty}.")
	return ""

# ------------------------------------------------------------------ accepting

func accept(player: CharacterData, npc: Dictionary) -> Dictionary:
	if not can_offer(player, npc):
		return {"ok": false, "reason": why_not(player, npc)}
	var q := offer(player, npc)
	q.status = "active"
	q.day = WorldClock.day(player)
	if String(q.type) == "find":
		_mark(player, npc)
	AdventurerManager._history(npc, int(q.day), "Asked %s for help." % player.name)
	return {"ok": true, "reason": "You agree to help %s. %s" % [npc.name, task_text(player, npc)]}

## A story hands them a new quest (StoryManager): active at once.
func start_story_quest(player: CharacterData, npc: Dictionary, q: Dictionary) -> void:
	q["status"] = "active"
	q["day"] = WorldClock.day(player)
	if not q.has("drive"):
		q["drive"] = String(npc.get("personality", {}).get("drive", ""))
	npc["quest"] = q
	if String(q.get("type", "")) == "find":
		_mark(player, npc)

## Put the find spot on your map: a far open tile, no feature on it.
func _mark(player: CharacterData, npc: Dictionary) -> void:
	var q := quest(npc)
	var loc := String(q.location)
	var fl := int(q.floor)
	var f = MapManager.layout(player, loc, fl)
	var start: Vector2i = f.start
	var best := Vector2i(-1, -1)
	var far := -1
	for y in range(int(f.h)):
		for x in range(int(f.w)):
			var c := Vector2i(x, y)
			if not FloorGen.open_tile(f, c) or f.features.has(c):
				continue
			var d: int = absi(c.x - start.x) + absi(c.y - start.y) + RandomManager.randi_range(0, 3)
			if d > far:
				far = d
				best = c
	if best.x < 0:
		best = start
	q.pos = MapManager.ck(best)
	var m = MapManager.state(player, loc, fl)
	MapManager.set_icon(m, best, String(settings().get("find_icon", "star")))
	MapManager.set_note(m, best, "%s's request" % npc.name)

# ------------------------------------------------------------------ progress

func _on_floor_cleared(player: CharacterData, location_id: String, floor_num: int) -> void:
	if player == null:
		return
	for n in active(player):
		var q := quest(n)
		if String(q.type) != "boss" or String(q.location) != location_id or floor_num < int(q.floor):
			continue
		if not PartyManager.is_member(player, int(n.id)):
			continue
		if q.has("protege") and not PartyManager.is_member(player, int(q.protege)):
			continue
		complete(player, n)

## The adventurer whose find spot this is, or {}.
func find_here(player: CharacterData, location_id: String, floor_num: int, pos: Vector2i) -> Dictionary:
	for n in active(player):
		var q := quest(n)
		if String(q.type) == "find" and String(q.location) == location_id and int(q.floor) == floor_num and String(q.get("pos", "")) == MapManager.ck(pos):
			return n
	return {}

## Search the spot: returns the line to show.
func search(player: CharacterData, npc: Dictionary) -> String:
	var found := _fmt(player, npc, _text(npc, "found", "You find what they were looking for."))
	var q := quest(npc)
	var m = MapManager.state(player, String(q.location), int(q.floor))
	var c := MapManager.parse_ck(String(q.pos))
	MapManager.set_icon(m, c, "")
	MapManager.set_note(m, c, "")
	return found + "\n" + complete(player, npc)

func can_deliver(player: CharacterData, npc: Dictionary) -> bool:
	var q := quest(npc)
	if status(npc) != "active" or String(q.type) != "deliver":
		return false
	if q.has("gold"):
		return player.currency.copper >= int(q.gold)
	return player.inventory.get_quantity(String(q.item)) >= int(q.qty)

func deliver(player: CharacterData, npc: Dictionary) -> Dictionary:
	if not can_deliver(player, npc):
		return {"ok": false, "reason": "You don't have it yet. %s" % task_text(player, npc)}
	var q := quest(npc)
	if q.has("gold"):
		player.currency.subtract(int(q.gold))
	else:
		player.inventory.remove_item(String(q.item), int(q.qty))
	return {"ok": true, "reason": complete(player, npc)}

# ------------------------------------------------------------------ done

## Fulfil their drive and thank you. Returns the line to show.
func complete(player: CharacterData, npc: Dictionary) -> String:
	var q := quest(npc)
	if status(npc) == "done":
		return ""
	q.status = "done"
	var s := settings()
	var day := WorldClock.day(player)
	if not q.has("story"):
		PersonalityManager._fulfil(npc, player)
	var g := int(s.get("reward_rapport", 15))
	AdventurerManager._set_rapport(player, npc, g)
	MemoryManager.add(npc, "fulfilled_drive", "you", day)
	var line := _fmt(player, npc, _text(npc, "done", "{name} won't forget this."))
	var gift: Equipment = _gift(player, npc) if not q.has("story") else null
	var out := "%s (+%d rapport)" % [line, g]
	if gift:
		player.inventory.add_item(gift)
		out += "\n%s gives you %s." % [npc.name, gift.display_name]
	if q.has("protege"):
		var pr := AdventurerManager.get_npc(player, int(q.protege))
		if not pr.is_empty():
			AdventurerManager._set_rapport(player, pr, int(g / 2.0))
			MemoryManager.add(pr, "helped_me", "you", day)
	if not q.has("story"):
		WorldClock.add_news(player, "You helped %s: %s." % [npc.name, String(PersonalityManager.cfg().get("drives", {}).get(String(q.drive), {}).get("name", "")).to_lower()], "adventurer")
	quest_done.emit(player, npc)
	return out

func _gift(player: CharacterData, npc: Dictionary) -> Equipment:
	var id = ItemManager.get_random_weapon_biased(String(player.character_class)) if RandomManager.randf() < 0.6 else ItemManager.get_random_armor()
	if id == null or String(id) == "":
		return null
	var e: Equipment = ItemManager.create_equipment_for_floor(String(id), max(1, int(player.max_floor_unlocked)), int(settings().get("gift_rarity", 2)))
	if e:
		e.flavor_text = "A gift from %s, for helping them %s." % [npc.name, String(PersonalityManager.cfg().get("drives", {}).get(String(quest(npc).drive), {}).get("name", "")).to_lower()]
	return e
