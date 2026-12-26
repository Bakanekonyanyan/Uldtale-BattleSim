# res://scripts/resources/CampfireMeet.gd
# Meeting other adventurers on an expedition (data/encounters.json "campfire").
#
# Guild adventurers really are out there: one on a job in this dungeon, within
# `floors` of your floor, may be camped at one of the floor's campfires when
# you arrive (MapManager.start_run calls place()). Standing on that campfire
# you can talk to them (ExploreScene action "meet"):
#   share  - give a health potion: rapport up, they remember you helped them
#   maps   - compare maps: if they like you well enough they mark something
#            for you (an Elite, a chest or a campfire), and rapport rises a little
#   leave  - nod and move on
# They break camp after you talk.
class_name CampfireMeet
extends RefCounted

static func cfg() -> Dictionary:
	return EncounterManager.cfg.get("campfire", {})

## Adventurers who could be camped on this floor: on a job in this dungeon,
## near this floor, not in your party.
static func candidates(player: CharacterData, location_id: String, floor_num: int) -> Array:
	var span := int(cfg().get("floors", 1))
	var out: Array = []
	for n in AdventurerManager.active(player):
		if String(n.get("status", "")) != "job" or PartyManager.is_member(player, int(n.id)):
			continue
		var job: Dictionary = n.get("job", {})
		if String(job.get("location", "")) == location_id and absi(int(job.get("floor", 0)) - floor_num) <= span:
			out.append(n)
	return out

## Maybe put someone at a campfire on this floor (into MapManager.run.meet).
## `force` skips the chance roll (tests).
static func place(player: CharacterData, location_id: String, floor_num: int, force := false) -> Dictionary:
	MapManager.run.erase("meet")
	var c := cfg()
	if c.is_empty() or not bool(c.get("enabled", true)):
		return {}
	if not force and RandomManager.randf() >= float(c.get("chance", 0.35)):
		return {}
	var pool := candidates(player, location_id, floor_num)
	if pool.is_empty():
		return {}
	var f = MapManager.layout(player, location_id, floor_num)
	var fires: Array = []
	for t in f.features:
		if String(f.features[t].type) == "campfire" and not MapManager.is_done(player, location_id, floor_num, t):
			fires.append(t)
	if fires.is_empty():
		return {}
	var npc: Dictionary = pool[RandomManager.randi() % pool.size()]
	var at: Vector2i = fires[RandomManager.randi() % fires.size()]
	MapManager.run["meet"] = {"id": int(npc.id), "pos": MapManager.ck(at)}
	return npc

## The adventurer camped on this tile, or {}.
static func at(player: CharacterData, pos: Vector2i) -> Dictionary:
	var m: Dictionary = MapManager.run.get("meet", {})
	if m.is_empty() or String(m.get("pos", "")) != MapManager.ck(pos):
		return {}
	return AdventurerManager.get_npc(player, int(m.id))

## The greeting and the choices: [[id, label], ...].
static func options(player: CharacterData, npc: Dictionary) -> Array:
	var out: Array = []
	if player.inventory.get_quantity("health_potion") > 0:
		out.append(["share", "Share a health potion"])
	out.append(["maps", "Compare maps"])
	out.append(["leave", "Nod and move on"])
	return out

static func greeting(player: CharacterData, npc: Dictionary) -> String:
	var job: Dictionary = npc.get("job", {})
	var t := "%s is camped here, %s." % [String(npc.name),
		"hunting the floor's guardian" if String(job.get("kind", "")) == "boss" else "resting between fights"]
	var said := PersonalityManager.say(npc, "chat", player)
	return t + ("\n" + said if said != "" else "")

## Apply a choice. Returns the line to show.
static func resolve(player: CharacterData, npc: Dictionary, choice: String, location_id: String, floor_num: int) -> String:
	var c := cfg()
	var who := String(npc.name)
	var day := WorldClock.day(player)
	var out := ""
	match choice:
		"share":
			if not player.inventory.remove_item("health_potion", 1):
				return "You have no potion to spare."
			var g := int(c.get("share_rapport", 5))
			AdventurerManager._set_rapport(player, npc, g)
			MemoryManager.add(npc, "helped_me", "you", day)
			out = "You press a potion into %s's hands (+%d rapport). They won't forget it." % [who, g]
		"maps":
			if int(npc.get("rapport", 0)) < int(c.get("maps_rapport", 0)):
				out = "%s keeps their map close. \"Find your own way.\"" % who
			else:
				var g := int(c.get("maps_gain", 1))
				AdventurerManager._set_rapport(player, npc, g)
				var tip := MapManager.mark_tip(player, location_id, floor_num, npc)
				out = (tip if tip != "" else "%s has nothing on this floor you haven't found." % who) + " (+%d rapport)" % g
		_:
			out = "You nod to %s and move on." % who
	MapManager.run.erase("meet")
	return out
