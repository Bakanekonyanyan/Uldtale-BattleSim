# res://scripts/resources/Clans.gd
# Clans (data/social.json "clans"): bigger and longer-lived than a company.
#
# Weekly:
#   found    an adventurer with a leader's temperament and enough friends in
#            the Guild founds a clan with them
#   recruit  members bring in their friends (a whole company joins together)
#   bond     clan-mates grow closer every week
#   leave    anyone who's fallen out with the clan (or its leader) walks
#   rivals   clans whose leaders can't stand each other become rivals; their
#            members grate on each other
#   invite   a clan whose leader likes you may ask you to join
# You in a clan: cheaper hires and more approaches from clan-mates, a little
# rapport with each of them every week. Leaving costs rapport.
class_name Clans
extends RefCounted

static func cfg() -> Dictionary:
	var d = DataRegistry.get_data("social")
	return d.get("clans", {}) if d is Dictionary else {}

static func _pc() -> Dictionary:
	return cfg().get("player", {})

static func all(player: CharacterData) -> Array:
	var st = AdventurerManager.state(player)
	if not st.has("clans"):
		st["clans"] = []
	return st.clans

static func get_clan(player: CharacterData, id: int) -> Dictionary:
	for c in all(player):
		if int(c.id) == id:
			return c
	return {}

static func clan_of(player: CharacterData, npc: Dictionary) -> Dictionary:
	if npc.is_empty():
		return {}
	for c in all(player):
		if int(npc.id) in c.members:
			return c
	return {}

static func members(player: CharacterData, c: Dictionary) -> Array:
	var out: Array = []
	for id in c.get("members", []):
		var n = AdventurerManager.get_npc(player, int(id))
		if not n.is_empty():
			out.append(n)
	return out

static func player_clan(player: CharacterData) -> Dictionary:
	return get_clan(player, int(player.town_state.get("clan", -1))) if player.town_state.has("clan") else {}

static func same_clan_as_player(player: CharacterData, npc: Dictionary) -> bool:
	var pc := player_clan(player)
	return not pc.is_empty() and int(npc.get("id", -1)) in pc.members

static func leader(player: CharacterData, c: Dictionary) -> Dictionary:
	return AdventurerManager.get_npc(player, int(c.get("leader", -1)))

## Renown: members' ranks and levels.
static func renown(player: CharacterData, c: Dictionary) -> int:
	var r := 0
	for m in members(player, c):
		r += 10 * (RankManager.rank_index(String(m.rank)) + 1) + int(m.level)
	return r

static func _name(player: CharacterData) -> String:
	var nd: Dictionary = cfg().get("names", {})
	var used := all(player).map(func(c): return String(c.name))
	for i in range(20):
		var f := String(SocialLife._pick(nd.get("forms", ["The {adj} {noun}"])))
		var n := f.format({"adj": SocialLife._pick(nd.get("adj", ["Iron"])), "noun": SocialLife._pick(nd.get("noun", ["Oath"])), "thing": SocialLife._pick(nd.get("thing", ["Flame"]))})
		if not n in used:
			return n
	return "Clan %d" % (all(player).size() + 1)

static func _id(player: CharacterData) -> int:
	var st = AdventurerManager.state(player)
	st["next_clan_id"] = int(st.get("next_clan_id", 1)) + 1
	return int(st.next_clan_id) - 1

static func _join(player: CharacterData, c: Dictionary, n: Dictionary, day: int, via := "") -> void:
	if int(n.id) in c.members:
		return
	c.members.append(int(n.id))
	AdventurerManager._history(n, day, "Joined %s%s." % [c.name, (" with " + via) if via != "" else ""])

static func _leave(player: CharacterData, c: Dictionary, n: Dictionary, day: int, why := "") -> void:
	c.members.erase(int(n.id))
	if not n.is_empty() and AdventurerManager.is_active(n):
		AdventurerManager._history(n, day, "Left %s%s." % [c.name, why])

## Called by AdventurerManager.simulate_day. Weekly.
static func daily(player: CharacterData, day: int) -> void:
	if player == null or day % 7 != 0:
		return
	_tidy(player, day)
	_found(player, day)
	_recruit(player, day)
	_bond_and_leave(player, day)
	_rivals(player, day)
	if not WorldGen.is_prehistory(player):
		_player_week(player, day)

## Fallen and retired members go; a new leader steps up; tiny clans dissolve.
static func _tidy(player: CharacterData, day: int) -> void:
	for c in all(player).duplicate():
		for id in c.members.duplicate():
			var n = AdventurerManager.get_npc(player, int(id))
			if n.is_empty() or not AdventurerManager.is_active(n):
				c.members.erase(id)
		if not int(c.leader) in c.members and not c.members.is_empty():
			var ms := members(player, c)
			ms.sort_custom(func(a, b): return RankManager.rank_index(String(a.rank)) * 100 + int(a.level) > RankManager.rank_index(String(b.rank)) * 100 + int(b.level))
			c.leader = int(ms[0].id)
			AdventurerManager._history(ms[0], day, "Took up the leadership of %s." % c.name)
			WorldClock.add_news(player, "%s now leads %s." % [ms[0].name, c.name], "adventurer")
		var size: int = c.members.size() + (1 if int(player.town_state.get("clan", -1)) == int(c.id) else 0)
		if size < 2:
			for n in members(player, c):
				AdventurerManager._history(n, day, "%s broke up." % c.name)
			if int(player.town_state.get("clan", -1)) == int(c.id):
				player.town_state.erase("clan")
			all(player).erase(c)
			WorldClock.add_news(player, "%s has disbanded." % c.name, "adventurer")

static func _found(player: CharacterData, day: int) -> void:
	var cc := cfg()
	if all(player).size() >= int(cc.get("max_clans", 5)):
		return
	var cands: Array = AdventurerManager.active(player).filter(func(n):
		return clan_of(player, n).is_empty() and n.get("traits", []).any(func(t): return t in cc.get("leader_traits", [])))
	cands.shuffle()
	for founder in cands:
		var fr: Array = RelationsManager.friends(player, founder).filter(func(f): return clan_of(player, f).is_empty())
		if fr.size() < int(cc.get("found_min_friends", 3)) or RandomManager.randf() >= float(cc.get("found_chance", 0.35)):
			continue
		var c := {"id": _id(player), "name": _name(player), "motto": String(SocialLife._pick(cc.get("mottos", [""]))),
			"leader": int(founder.id), "members": [], "founded": day, "rival": -1}
		all(player).append(c)
		_join(player, c, founder, day)
		AdventurerManager._history(founder, day, "Founded %s." % c.name)
		for f in fr.slice(0, int(cc.get("max_members", 8)) - 1):
			_join(player, c, f, day, founder.name)
		WorldClock.add_news(player, "%s founded a clan: %s. \"%s\"" % [founder.name, c.name, c.motto], "adventurer")
		ChronicleManager.record(player, "%s founded the clan %s." % [founder.name, c.name], "chronicle", 4, day)
		return   # one a week

static func _recruit(player: CharacterData, day: int) -> void:
	var cc := cfg()
	for c in all(player):
		if RandomManager.randf() >= float(cc.get("recruit_chance", 0.6)):
			continue
		var room: int = int(cc.get("max_members", 8)) - c.members.size()
		if room <= 0:
			continue
		var ms := members(player, c)
		var cands: Array = []
		for m in ms:
			for f in RelationsManager.friends(player, m):
				if clan_of(player, f).is_empty() and not f in cands and RelationsManager.affinity(player, m, f) >= int(cc.get("recruit_min_aff", 30)):
					cands.append(f)
		cands = cands.filter(func(f): return _avg_aff(player, f, ms) >= int(cc.get("recruit_min_avg", 0)))
		if cands.is_empty():
			continue
		var n: Dictionary = SocialLife._pick(cands)
		var group: Array = [n]
		var co := DramaManager.company_of(player, n)
		if not co.is_empty():
			group = DramaManager.company_members(player, co).filter(func(x): return clan_of(player, x).is_empty())
		if group.size() > room:
			group = [n]
		for g in group:
			_join(player, c, g, day)
		WorldClock.add_news(player, "%s joined %s." % [" and ".join(group.map(func(g): return g.name)), c.name], "adventurer")

static func _avg_aff(player: CharacterData, n: Dictionary, ms: Array) -> float:
	if ms.is_empty():
		return 0.0
	var s := 0.0
	for m in ms:
		s += RelationsManager.affinity(player, n, m)
	return s / ms.size()

static func _bond_and_leave(player: CharacterData, day: int) -> void:
	var cc := cfg()
	for c in all(player):
		var ms := members(player, c)
		var b := int(cc.get("bond_per_week", 2))
		for i in range(ms.size()):
			for j in range(i + 1, ms.size()):
				RelationsManager.change(player, ms[i], ms[j], b, day)
		var lead := leader(player, c)
		for m in ms:
			if m == lead:
				continue
			if _avg_aff(player, m, ms.filter(func(x): return x != m)) <= float(cc.get("leave_below", -25)) \
					or RelationsManager.status(player, m, lead) in ["rivals", "feud"]:
				_leave(player, c, m, day, " after falling out with them")
				WorldClock.add_news(player, "%s walked out on %s." % [m.name, c.name], "adventurer")

static func _rivals(player: CharacterData, day: int) -> void:
	var cs := all(player)
	for i in range(cs.size()):
		for j in range(i + 1, cs.size()):
			var a: Dictionary = cs[i]
			var b: Dictionary = cs[j]
			var la := leader(player, a)
			var lb := leader(player, b)
			var rival := RelationsManager.status(player, la, lb) in ["rivals", "feud"] or RelationsManager.chemistry(la, lb) < 0
			if rival and int(a.rival) != int(b.id):
				a.rival = int(b.id)
				b.rival = int(a.id)
				WorldClock.add_news(player, "Bad blood between clans: %s and %s." % [a.name, b.name], "rival")
			if int(a.rival) == int(b.id):
				var d := int(cfg().get("rival_aff", -1))
				var ma := members(player, a)
				var mb := members(player, b)
				if not ma.is_empty() and not mb.is_empty():
					RelationsManager.change(player, SocialLife._pick(ma), SocialLife._pick(mb), d * 3, day)

# ================================================================== YOU

static func _player_week(player: CharacterData, day: int) -> void:
	var pc := player_clan(player)
	if not pc.is_empty():
		for m in members(player, pc):
			AdventurerManager._set_rapport(player, m, int(_pc().get("weekly_rapport", 1)))
		return
	if player.town_state.get("approaches", []).any(func(e): return String(e.kind) == "clan_invite"):
		return
	for c in all(player):
		if day < int(c.get("declined_until", -1)) or c.members.size() >= int(cfg().get("max_members", 8)):
			continue
		var lead := leader(player, c)
		if lead.is_empty() or not AdventurerManager.in_town(lead) or int(lead.rapport) < int(_pc().get("invite_leader_rapport", 45)):
			continue
		var ms := members(player, c)
		var avg := 0.0
		for m in ms:
			avg += int(m.rapport)
		if avg / maxf(1.0, ms.size()) < float(_pc().get("invite_avg_rapport", 10)) or RandomManager.randf() >= float(_pc().get("invite_chance", 0.5)):
			continue
		SocialLife.add_approach(player, lead, "clan_invite", day, {"clan": int(c.id)})
		WorldClock.add_news(player, "%s of %s wants a word with you. (Tavern)" % [lead.name, c.name], "party")
		return

static func invite_scene(player: CharacterData, e: Dictionary) -> Dictionary:
	var c := get_clan(player, int(e.get("clan", -1)))
	var lead := AdventurerManager.get_npc(player, int(e.npc))
	if c.is_empty() or lead.is_empty():
		return {}
	var names := members(player, c).map(func(m): return "%s (%s %s)" % [m.name, m.rank, m.cls])
	var t := "%s sits down across from you, serious for once. \"%s is looking for one more. We've watched you work. Join us.\"\n\n[i]\"%s\"[/i]\n\nMembers: %s\n\n[color=gray]Clan-mates hire for %d%% less, seek you out more, and warm to you every week.[/color]" % [
		lead.name, c.name, c.motto, ", ".join(names), int(round(float(_pc().get("hire_discount", 0.5)) * 100))]
	return {"title": c.name, "text": t, "choices": [["join", "Join %s" % c.name], ["decline", "Decline"]]}

static func answer_invite(player: CharacterData, e: Dictionary, choice: String) -> String:
	var c := get_clan(player, int(e.get("clan", -1)))
	if c.is_empty():
		return ""
	var day := WorldClock.day(player)
	if choice == "join":
		return join(player, c)
	c["declined_until"] = day + int(_pc().get("decline_cooldown_days", 21))
	return "You turn %s down. They won't ask again for a while." % c.name

static func join(player: CharacterData, c: Dictionary) -> String:
	if not player_clan(player).is_empty():
		return "You're already in a clan."
	player.town_state["clan"] = int(c.id)
	var day := WorldClock.day(player)
	for m in members(player, c):
		AdventurerManager._history(m, day, "Welcomed %s into %s." % [player.name, c.name])
	WorldClock.add_news(player, "You joined %s." % c.name, "party")
	return "You join %s. Your new clan-mates raise their cups." % c.name

static func leave(player: CharacterData) -> String:
	var c := player_clan(player)
	if c.is_empty():
		return ""
	player.town_state.erase("clan")
	var d := int(_pc().get("leave_rapport", -10))
	for m in members(player, c):
		AdventurerManager._set_rapport(player, m, d)
	WorldClock.add_news(player, "You left %s." % c.name, "party")
	return "You leave %s (%d rapport with its members)." % [c.name, d]

## Hire-fee discount for a clan-mate (0 if not).
static func hire_discount(player: CharacterData, npc: Dictionary) -> float:
	return float(_pc().get("hire_discount", 0.5)) if same_clan_as_player(player, npc) else 0.0

## Tavern line for an adventurer.
static func describe(player: CharacterData, npc: Dictionary) -> String:
	var c := clan_of(player, npc)
	if c.is_empty():
		return ""
	var role := "leader of" if int(c.leader) == int(npc.id) else "member of"
	return "[b]Clan:[/b] [color=#9ad1ff]%s %s[/color]%s\n" % [role, c.name, "  (your clan)" if same_clan_as_player(player, npc) else ""]

## BBCode overview of one clan.
static func overview(player: CharacterData, c: Dictionary) -> String:
	var lead := leader(player, c)
	var t := "[b][font_size=22]%s[/font_size][/b]\n[i]\"%s\"[/i]\n\n" % [c.name, c.motto]
	t += "[b]Leader:[/b] %s\n[b]Founded:[/b] day %d\n[b]Renown:[/b] %d\n" % [lead.get("name", "-"), int(c.founded), renown(player, c)]
	var rv := get_clan(player, int(c.get("rival", -1)))
	if not rv.is_empty():
		t += "[b]Rivals:[/b] [color=#ff9f6b]%s[/color]\n" % rv.name
	if int(player.town_state.get("clan", -1)) == int(c.id):
		t += "[color=#7bd389]You are a member.[/color]\n"
	t += "\n[b]Members[/b]\n"
	for m in members(player, c):
		t += "  %s%s  %s-%s, Lv %d   rapport %d\n" % ["★ " if int(m.id) == int(c.leader) else "", m.name, m.rank, m.cls, int(m.level), int(m.rapport)]
	return t
