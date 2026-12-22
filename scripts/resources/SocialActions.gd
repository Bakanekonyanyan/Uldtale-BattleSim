# res://scripts/resources/SocialActions.gd
# Your social actions at the Tavern (data/social.json "actions").
#
# One per adventurer per day, with both of them in town:
#   introduce  two adventurers who barely know each other meet; their traits
#              decide whether they hit it off (RelationsManager.meeting)
#   peace      try to end a rivalry or feud; a chance, from your rapport with
#              both and peacemaker traits
#   side       take their side against a rival: they love you for it, the
#              rival holds a grudge (and grudges come back on expeditions,
#              EncounterManager saboteurs)
#   defend     call out someone who bullied them
# Every action is remembered (MemoryManager) and can start a story
# (StoryManager.on_social).
class_name SocialActions
extends RefCounted

static func cfg(k: String) -> Dictionary:
	var d = DataRegistry.get_data("social")
	return d.get("actions", {}).get(k, {}) if d is Dictionary else {}

static func _here(n: Dictionary) -> bool:
	return not n.is_empty() and AdventurerManager.is_active(n) and AdventurerManager.in_town(n) and String(n.get("status", "")) != "party"

## "" when you can act with them today, else why not.
static func why_not(player: CharacterData, npc: Dictionary) -> String:
	if not _here(npc):
		return "They aren't in town."
	if int(npc.get("social_day", -1)) == WorldClock.day(player):
		return "You've already stepped into %s's business today." % npc.name
	return ""

## Who each action can involve: {id: [npc, ...]} (only actions with someone).
static func options(player: CharacterData, npc: Dictionary) -> Dictionary:
	var out := {}
	if why_not(player, npc) != "":
		return out
	var others: Array = AdventurerManager.active(player).filter(func(n): return n != npc and _here(n))
	var know := int(cfg("introduce").get("know_below", 20))
	var intro: Array = others.filter(func(n): return absi(RelationsManager.affinity(player, npc, n)) < know)
	intro.sort_custom(func(a, b): return int(a.rapport) > int(b.rapport))
	if not intro.is_empty():
		out["introduce"] = intro.slice(0, 8)
	var rivals: Array = RelationsManager.rivals(player, npc).filter(func(n): return _here(n))
	if not rivals.is_empty():
		out["peace"] = rivals
		out["side"] = rivals
	var bullies := bullies_of(player, npc)
	if not bullies.is_empty():
		out["defend"] = bullies
	return out

static func label(id: String, other: Dictionary) -> String:
	match id:
		"introduce": return "Introduce them to %s" % other.name
		"peace": return "Make peace with %s" % other.name
		"side": return "Take their side against %s" % other.name
		"defend": return "Call out %s (bullied them)" % other.name
	return id

## Who bullied them lately (bullied_me memories within `days`), still around.
static func bullies_of(player: CharacterData, npc: Dictionary) -> Array:
	var out: Array = []
	var since := WorldClock.day(player) - int(cfg("defend").get("days", 30))
	for m in MemoryManager.list(npc):
		if String(m.kind) != "bullied_me" or int(m.day) < since or m.get("answered", false):
			continue
		var b := AdventurerManager.get_npc(player, int(String(m.about).trim_prefix("npc:")))
		if _here(b) and not b in out:
			out.append(b)
	return out

static func peace_chance(player: CharacterData, x: Dictionary, y: Dictionary) -> float:
	var c := cfg("peace")
	var ch := float(c.get("base", 0.3)) + float(int(x.rapport) + int(y.rapport)) / float(c.get("rapport_div", 400))
	for n in [x, y]:
		if n.traits.any(func(t): return t in c.get("peacemaker_traits", [])):
			ch += float(c.get("trait_bonus", 0.15))
	return clampf(ch, 0.05, 0.95)

## Do it. Returns {ok, reason}.
static func act(player: CharacterData, npc: Dictionary, id: String, other: Dictionary) -> Dictionary:
	var why := why_not(player, npc)
	if why != "":
		return {"ok": false, "reason": why}
	if not _here(other):
		return {"ok": false, "reason": "%s isn't in town." % String(other.get("name", "They"))}
	var day := WorldClock.day(player)
	npc["social_day"] = day
	var out := ""
	match id:
		"introduce":
			var c := cfg("introduce")
			var chem := RelationsManager.meeting(npc, other)
			var delta := int(c.get("base", 8)) + chem * int(c.get("chem_mult", 6)) if chem >= 0 else chem * int(c.get("chem_mult", 6))
			RelationsManager.change(player, npc, other, delta, day)
			if delta > 0:
				for n in [npc, other]:
					AdventurerManager._set_rapport(player, n, int(c.get("rapport", 1)))
					MemoryManager.add(n, "introduced_us", "you", day)
				out = "You introduce %s to %s. %s" % [npc.name, other.name, "They hit it off at once." if chem > 0 else "They get on well enough."]
			else:
				out = "You introduce %s to %s. It does not go well." % [npc.name, other.name]
		"peace":
			var c := cfg("peace")
			if RandomManager.randf() < peace_chance(player, npc, other):
				RelationsManager.change(player, npc, other, int(c.get("affinity", 35)), day)
				for n in [npc, other]:
					AdventurerManager._set_rapport(player, n, int(c.get("rapport", 4)))
					MemoryManager.add(n, "made_peace", "you", day)
				out = "You sit %s and %s down with a drink. By the end of the night they're talking, if not friends." % [npc.name, other.name]
				StoryManager.on_social(player, "peace", npc, other)
			else:
				for n in [npc, other]:
					AdventurerManager._set_rapport(player, n, int(c.get("fail_rapport", -3)))
				out = "%s and %s both tell you to stay out of it." % [npc.name, other.name]
		"side":
			var c := cfg("side")
			RelationsManager.change(player, npc, other, int(c.get("affinity", -10)), day)
			AdventurerManager._set_rapport(player, npc, int(c.get("rapport", 8)))
			AdventurerManager._set_rapport(player, other, int(c.get("rival_rapport", -10)))
			MemoryManager.add(npc, "stood_up_for_me", "you", day)
			MemoryManager.add(other, "sided_against_me", "you", day, null, "", player)
			out = "You back %s, loudly. %s won't forget it." % [npc.name, other.name]
			StoryManager.on_social(player, "side", npc, other)
		"defend":
			var c := cfg("defend")
			AdventurerManager._set_rapport(player, npc, int(c.get("rapport", 8)))
			AdventurerManager._set_rapport(player, other, int(c.get("bully_rapport", -6)))
			MemoryManager.add(npc, "stood_up_for_me", "you", day)
			for m in MemoryManager.list(npc):
				if String(m.kind) == "bullied_me" and String(m.about) == MemoryManager.key_npc(other):
					m["answered"] = true
			var backs_down: bool = "cowardly" in other.traits or int(other.level) < int(player.level)
			if backs_down:
				other["bully_cowed"] = day
				out = "You call %s out in front of the whole Tavern. They mutter an apology to %s and leave." % [other.name, npc.name]
			else:
				MemoryManager.add(other, "shamed_me", "you", day, null, "", player)
				out = "You call %s out in front of the whole Tavern. They laugh it off, but they'll remember who did it." % other.name
			StoryManager.on_social(player, "defend", npc, other)
		_:
			return {"ok": false, "reason": "?"}
	AdventurerManager._history(npc, day, out.left(80))
	return {"ok": true, "reason": out}
