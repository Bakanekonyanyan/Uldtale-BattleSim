# res://scripts/resources/Mentoring.gd
# Taking an apprentice (data/social.json "mentoring").
#
# At rank C or better you can take one adventurer at least a rank below you
# under your wing (Get involved... -> Take as apprentice). Weekly lessons
# while you're both in town give XP from your level; they learn faster on
# their own jobs and in your party. After a few lessons a same-class
# apprentice takes up your main talent branch as their playstyle (others
# gain a small edge on jobs). After graduate_weeks lessons - or once they
# reach your rank - they graduate: a core memory of you, rapport, a better
# chance to be your Sub Leader or join your clan. The ambitious may set out
# to surpass you: they come first when challengers for your title rise.
# State: player.town_state.apprentice = {id, since, weeks};
#        npc.mentor = "you" (current), npc.student = true (graduated).
class_name Mentoring
extends RefCounted

static func cfg() -> Dictionary:
	var d = DataRegistry.get_data("social")
	return d.get("mentoring", {}) if d is Dictionary else {}

static func current(player: CharacterData) -> Dictionary:
	var a: Dictionary = player.town_state.get("apprentice", {})
	if a.is_empty():
		return {}
	var n := AdventurerManager.get_npc(player, int(a.id))
	if n.is_empty() or not AdventurerManager.is_active(n):
		player.town_state.erase("apprentice")
		if not n.is_empty():
			n.erase("mentor")
		return {}
	return n

static func is_apprentice(player: CharacterData, npc: Dictionary) -> bool:
	return not npc.is_empty() and int(player.town_state.get("apprentice", {}).get("id", -1)) == int(npc.get("id", -2))

static func is_student(npc: Dictionary) -> bool:
	return bool(npc.get("student", false))

## "" if `npc` could become your apprentice, else why not.
static func why_not(player: CharacterData, npc: Dictionary) -> String:
	var c := cfg()
	if RankManager.get_rank_index(player) < RankManager.rank_index(String(c.get("min_rank", "C"))):
		return "You need rank %s to take an apprentice." % c.get("min_rank", "C")
	if not current(player).is_empty():
		return "You already have an apprentice."
	if is_student(npc):
		return "They've already learned what you can teach."
	if RankManager.rank_index(String(npc.get("rank", "F"))) > RankManager.get_rank_index(player) - int(c.get("ranks_below", 1)):
		return "They're too close to your rank to need a teacher."
	if int(npc.get("rapport", 0)) < int(c.get("min_rapport", 20)):
		return "They don't know you well enough (rapport %d+)." % int(c.get("min_rapport", 20))
	if not AdventurerManager.in_town(npc):
		return "They aren't in town."
	return ""

static func take(player: CharacterData, npc: Dictionary) -> Dictionary:
	var why := why_not(player, npc)
	if why != "":
		return {"ok": false, "reason": why}
	var c := cfg()
	var day := WorldClock.day(player)
	if npc.get("traits", []).any(func(t): return t in c.get("proud", [])) and RandomManager.randf() < float(c.get("proud_refuse", 0.5)):
		npc["mentor_refused"] = day
		AdventurerManager._set_rapport(player, npc, -2)
		return {"ok": true, "reason": "%s bristles. \"I don't need a teacher.\" (-2 rapport)" % npc.name}
	player.town_state["apprentice"] = {"id": int(npc.id), "since": day, "weeks": 0}
	npc["mentor"] = "you"
	AdventurerManager._history(npc, day, "Became %s's apprentice." % player.name)
	WorldClock.add_news(player, "%s is now your apprentice." % npc.name, "adventurer")
	return {"ok": true, "reason": "%s grins. \"When do we start?\" They're your apprentice now." % npc.name}

static func release(player: CharacterData) -> Dictionary:
	var n := current(player)
	if n.is_empty():
		return {"ok": false, "reason": "You have no apprentice."}
	player.town_state.erase("apprentice")
	n.erase("mentor")
	var d := int(cfg().get("release_rapport", -6))
	AdventurerManager._set_rapport(player, n, d)
	AdventurerManager._history(n, WorldClock.day(player), "Was let go as %s's apprentice." % player.name)
	return {"ok": true, "reason": "You tell %s they'll have to find their own way from here. They take it hard (%d rapport)." % [n.name, d]}

# ------------------------------------------------------------------ learning

static func xp_mult(player: CharacterData, npc: Dictionary) -> float:
	return float(cfg().get("job_xp_mult", 1.5)) if player and is_apprentice(player, npc) else 1.0

## Job success edge for a non-matching-class apprentice who learned from you.
static func edge(npc: Dictionary) -> float:
	return float(npc.get("mentor_edge", 0.0))

## Weekly: a lesson if you're both in town.
static func weekly(player: CharacterData, day: int) -> String:
	var n := current(player)
	if n.is_empty() or not AdventurerManager.in_town(n) or player.has_meta("away_on_expedition"):
		return ""
	var c := cfg()
	var a: Dictionary = player.town_state.apprentice
	a.weeks = int(a.weeks) + 1
	AdventurerManager._gain_xp(n, int(c.get("lesson_xp_per_level", 60)) * maxi(1, player.level))
	AdventurerManager._set_rapport(player, n, int(c.get("lesson_rapport", 2)))
	var out := "You spent a morning teaching %s." % n.name
	if int(a.weeks) == int(c.get("style_weeks", 4)):
		out += " " + _learn_style(player, n, day)
	if int(a.weeks) >= int(c.get("graduate_weeks", 10)) or RankManager.rank_index(String(n.rank)) >= RankManager.get_rank_index(player):
		out += " " + graduate(player, n, day)
	return out

static func _learn_style(player: CharacterData, n: Dictionary, day: int) -> String:
	var mine := String(player.talents.main_branch) if player.talents else ""
	if String(n.cls) == String(player.character_class) and mine != "":
		for sid in NpcBuilds.styles(String(n.cls)):
			if String(NpcBuilds.styles(String(n.cls))[sid].get("branch", "")) == mine:
				n["style"] = sid
				AdventurerManager._history(n, day, "Took up %s's way of fighting (%s)." % [player.name, NpcBuilds.style_name(n)])
				return "%s has started fighting the way you do (%s)." % [n.name, NpcBuilds.style_name(n)]
	n["mentor_edge"] = float(cfg().get("edge", 0.05))
	AdventurerManager._history(n, day, "Picked up a few of %s's tricks." % player.name)
	return "%s has picked up a few of your tricks." % n.name

static func graduate(player: CharacterData, n: Dictionary, day: int) -> String:
	var c := cfg()
	player.town_state.erase("apprentice")
	n.erase("mentor")
	n["student"] = true
	AdventurerManager._set_rapport(player, n, int(c.get("graduate_rapport", 10)))
	MemoryManager.add(n, "taught_me", "you", day, null, "", player)
	var core := MemoryManager.about_of(n, "you").filter(func(m): return m.kind == "taught_me")
	for m in core:
		m.core = true
	Reputation.deed(player, "graduated", n)
	AdventurerManager._history(n, day, "Finished their apprenticeship under %s." % player.name)
	var t := "%s has learned all you can teach. They graduate." % n.name
	if n.get("traits", []).any(func(x): return x in c.get("rival_traits", [])) and RandomManager.randf() < float(c.get("rival_chance", 0.6)):
		n["surpass"] = true
		t += " \"One day I'll beat you,\" they say, and mean it."
		WorldClock.add_news(player, "%s, your former apprentice, has sworn to surpass you one day." % n.name, "rival")
	else:
		WorldClock.add_news(player, "%s finished their apprenticeship under you." % n.name, "adventurer")
	return t

## Their own clan's Sub Leader pick / your invite: former students lean your way.
static func sub_bonus(npc: Dictionary) -> int:
	return int(cfg().get("sub_bonus", 30)) if is_student(npc) or npc.get("mentor", "") == "you" else 0

static func invite_bonus(npc: Dictionary) -> float:
	return float(cfg().get("invite_bonus", 0.2)) if is_student(npc) or npc.get("mentor", "") == "you" else 0.0

## After an expedition with them in your party.
static func on_expedition(player: CharacterData, npc: Dictionary) -> void:
	if not is_apprentice(player, npc):
		return
	AdventurerManager._gain_xp(npc, int(cfg().get("party_xp_per_level", 40)) * maxi(1, player.level))
	npc.rapport = clampi(int(npc.rapport) + int(cfg().get("party_rapport", 2)), -100, 100)

## BBCode line for the Tavern details.
static func describe(player: CharacterData, npc: Dictionary) -> String:
	if is_apprentice(player, npc):
		var a: Dictionary = player.town_state.apprentice
		return "[b]Your apprentice:[/b] [color=#7bd389]%d of %d lessons[/color]\n" % [int(a.weeks), int(cfg().get("graduate_weeks", 10))]
	if is_student(npc):
		return "[b]Your former apprentice[/b]%s\n" % (" [color=#ff9f6b]- sworn to surpass you[/color]" if npc.get("surpass", false) else "")
	return ""
