# res://scripts/resources/Clans.gd
# Clans (data/social.json "clans"): bigger and longer-lived than a company.
#
# Roles: a Leader and a Sub Leader. Clan business (taking in members,
# settling quarrels) is the leader's; while the leader is away on a Guild
# request (an NPC on a job, you on an expedition) the Sub Leader handles it.
# If both are away, it waits. A fallen leader is succeeded by the Sub Leader.
#
# Weekly:
#   found    an adventurer with a leader's temperament and friends founds one
#   recruit  members' friends join (a company joins together)
#   bond     clan-mates grow closer; the acting head settles quarrels
#   leave    whoever falls out with the clan or its leader walks
#   rivals   clans whose leaders can't stand each other become rivals
#   battles  rival clans clash in the field - never in town (Guild rules and
#            town law). Against your clan: a challenge, fought on your next
#            expedition (EncounterManager "clan_battle").
#   invite   a clan whose leader likes you may ask you to join
# You: found your own (rank D+, a fee, friends to found it with), invite
# adventurers, appoint a Sub Leader, challenge rival clans, hand over or
# disband. Clan-mates hire cheaper, approach you more and warm to you weekly.
class_name Clans
extends RefCounted

const YOU := -1   # the leader id of a clan you lead

static func cfg() -> Dictionary:
	var d = DataRegistry.get_data("social")
	return d.get("clans", {}) if d is Dictionary else {}

static func _pc() -> Dictionary:
	return cfg().get("player", {})

static func _bc() -> Dictionary:
	return cfg().get("battles", {})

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

static func is_player_led(c: Dictionary) -> bool:
	return bool(c.get("player_led", false))

static func you_lead(player: CharacterData) -> bool:
	return is_player_led(player_clan(player))

static func leader(player: CharacterData, c: Dictionary) -> Dictionary:
	return {} if is_player_led(c) else AdventurerManager.get_npc(player, int(c.get("leader", -1)))

static func sub_leader(player: CharacterData, c: Dictionary) -> Dictionary:
	return AdventurerManager.get_npc(player, int(c.get("sub", -1))) if int(c.get("sub", -1)) in c.get("members", []) else {}

static func leader_name(player: CharacterData, c: Dictionary) -> String:
	return player.name if is_player_led(c) else String(leader(player, c).get("name", "-"))

## Away on a Guild request: an adventurer on a job (or out with you), or you
## on an expedition.
static func _present(player: CharacterData, who: Variant) -> bool:
	if who is int and who == YOU:
		return not player.has_meta("away_on_expedition")
	var n: Dictionary = who
	return not n.is_empty() and String(n.get("status", "")) in ["idle", "injured"]

## Who handles clan business this week: "leader", "sub" or "" (both away).
static func acting(player: CharacterData, c: Dictionary) -> String:
	if _present(player, YOU if is_player_led(c) else leader(player, c)):
		return "leader"
	if _present(player, sub_leader(player, c)):
		return "sub"
	return ""

static func acting_name(player: CharacterData, c: Dictionary) -> String:
	match acting(player, c):
		"leader": return leader_name(player, c)
		"sub": return String(sub_leader(player, c).name)
	return ""

## Renown: members' ranks and levels, plus glory from clan battles.
static func renown(player: CharacterData, c: Dictionary) -> int:
	var r := int(c.get("glory", 0))
	for m in members(player, c):
		r += 10 * (RankManager.rank_index(String(m.rank)) + 1) + int(m.level)
	if is_player_led(c) or int(player.town_state.get("clan", -1)) == int(c.id):
		r += 10 * (RankManager.get_rank_index(player) + 1) + player.level
	return maxi(0, r)

static func _log(player: CharacterData, c: Dictionary, text: String) -> void:
	if not c.has("log"):
		c["log"] = []
	c.log.append({"day": WorldClock.day(player), "text": text})
	while c.log.size() > int(cfg().get("log_keep", 12)):
		c.log.pop_front()

static func gen_name(player: CharacterData) -> String:
	var nd: Dictionary = cfg().get("names", {})
	var used := all(player).map(func(c): return String(c.name))
	for i in range(20):
		var f := String(SocialLife._pick(nd.get("forms", ["The {adj} {noun}"])))
		var n := f.format({"adj": SocialLife._pick(nd.get("adj", ["Iron"])), "noun": SocialLife._pick(nd.get("noun", ["Oath"])), "thing": SocialLife._pick(nd.get("thing", ["Flame"]))})
		if not n in used:
			return n
	return "Clan %d" % (all(player).size() + 1)

static func gen_motto() -> String:
	return String(SocialLife._pick(cfg().get("mottos", ["Together."])))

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
	if int(c.get("sub", -1)) == int(n.id):
		c.sub = -1
	if not n.is_empty() and AdventurerManager.is_active(n):
		AdventurerManager._history(n, day, "Left %s%s." % [c.name, why])

## The best Sub Leader: closest to the leader (you: highest rapport), then rank.
static func _pick_sub(player: CharacterData, c: Dictionary) -> Dictionary:
	var lead := leader(player, c)
	var ms := members(player, c).filter(func(m): return int(m.id) != int(c.get("leader", -2)))
	if ms.is_empty():
		return {}
	var score := func(m: Dictionary) -> int:
		var bond := int(m.rapport) + Mentoring.sub_bonus(m) if is_player_led(c) else RelationsManager.affinity(player, lead, m)
		return bond * 10 + RankManager.rank_index(String(m.rank))
	ms.sort_custom(func(a, b): return score.call(a) > score.call(b))
	return ms[0]

static func _set_sub(player: CharacterData, c: Dictionary, n: Dictionary, day: int, announce := true) -> void:
	if n.is_empty():
		c.sub = -1
		return
	c.sub = int(n.id)
	AdventurerManager._history(n, day, "Became Sub Leader of %s." % c.name)
	if announce:
		_log(player, c, "%s is now Sub Leader." % n.name)

# ================================================================== WEEKLY

## Called by AdventurerManager.simulate_day. Weekly.
static func daily(player: CharacterData, day: int) -> void:
	if player == null:
		return
	ClanHall.daily(player, day)   # notice boards
	if day % WorldClock.days_per_week() != 0:
		return
	_tidy(player, day)
	_found(player, day)
	_recruit(player, day)
	_bond_and_leave(player, day)
	_rivals(player, day)
	_battles(player, day)
	ClanHall.weekly(player, day)   # clan jobs
	if not WorldGen.is_prehistory(player):
		_player_week(player, day)

## Fallen and retired members go; the Sub Leader steps up; tiny clans dissolve.
static func _tidy(player: CharacterData, day: int) -> void:
	for c in all(player).duplicate():
		for id in c.members.duplicate():
			var n = AdventurerManager.get_npc(player, int(id))
			if n.is_empty() or not AdventurerManager.is_active(n):
				c.members.erase(id)
		if not is_player_led(c) and not int(c.leader) in c.members and not c.members.is_empty():
			var heir := sub_leader(player, c)
			if heir.is_empty():
				var ms := members(player, c)
				ms.sort_custom(func(a, b): return RankManager.rank_index(String(a.rank)) * 100 + int(a.level) > RankManager.rank_index(String(b.rank)) * 100 + int(b.level))
				heir = ms[0]
			c.leader = int(heir.id)
			c.sub = -1
			AdventurerManager._history(heir, day, "Took up the leadership of %s." % c.name)
			WorldClock.add_news(player, "%s now leads %s." % [heir.name, c.name], "adventurer")
			_log(player, c, "%s took up the leadership." % heir.name)
		if sub_leader(player, c).is_empty() or int(c.get("sub", -1)) == int(c.get("leader", -2)):
			_set_sub(player, c, _pick_sub(player, c), day)
		var size: int = c.members.size() + (1 if int(player.town_state.get("clan", -1)) == int(c.id) else 0)
		if size < 2:
			_dissolve(player, c, day)

static func _dissolve(player: CharacterData, c: Dictionary, day: int) -> void:
	for n in members(player, c):
		AdventurerManager._history(n, day, "%s broke up." % c.name)
	if int(player.town_state.get("clan", -1)) == int(c.id):
		player.town_state.erase("clan")
	if int(player.town_state.get("clan_challenge", {}).get("clan", -1)) == int(c.id):
		player.town_state.erase("clan_challenge")
	for o in all(player):
		if int(o.get("rival", -1)) == int(c.id):
			o.rival = -1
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
		if fr.size() < int(cc.get("found_min_friends", 2)) or RandomManager.randf() >= float(cc.get("found_chance", 0.3)):
			continue
		var c := {"id": _id(player), "name": gen_name(player), "motto": gen_motto(),
			"leader": int(founder.id), "sub": -1, "members": [], "founded": day, "rival": -1, "glory": 0}
		all(player).append(c)
		_join(player, c, founder, day)
		AdventurerManager._history(founder, day, "Founded %s." % c.name)
		for f in fr.slice(0, int(cc.get("max_members", 6)) - 1):
			_join(player, c, f, day, founder.name)
		_set_sub(player, c, _pick_sub(player, c), day, false)
		_log(player, c, "%s founded the clan." % founder.name)
		WorldClock.add_news(player, "%s founded a clan: %s. \"%s\"" % [founder.name, c.name, c.motto], "adventurer")
		ChronicleManager.record(player, "%s founded the clan %s." % [founder.name, c.name], "chronicle", 4, day)
		return   # one a week

static func _recruit(player: CharacterData, day: int) -> void:
	var cc := cfg()
	for c in all(player):
		if RandomManager.randf() >= float(cc.get("recruit_chance", 0.6)):
			continue
		var room: int = int(cc.get("max_members", 6)) - c.members.size() - (1 if is_player_led(c) else 0)
		if room <= 0:
			continue
		var head := acting(player, c)
		if head == "":
			continue   # leader and Sub Leader both away: it waits
		var ms := members(player, c)
		var cands: Array = []
		for m in ms:
			for f in RelationsManager.friends(player, m):
				if clan_of(player, f).is_empty() and not f in cands and RelationsManager.affinity(player, m, f) >= int(cc.get("recruit_min_aff", 30)):
					cands.append(f)
		cands = cands.filter(func(f): return _avg_aff(player, f, ms) >= int(cc.get("recruit_min_avg", 0)))
		if is_player_led(c):
			cands = cands.filter(func(f): return int(f.rapport) >= int(_pc().get("join_min_rapport", 0)))
		if cands.is_empty():
			continue
		var n: Dictionary = SocialLife._pick(cands)
		if is_player_led(c):
			if head == "leader":   # you're in town: they ask you themselves
				if not player.town_state.get("approaches", []).any(func(e): return String(e.kind) == "clan_join"):
					SocialLife.add_approach(player, n, "clan_join", day, {"clan": int(c.id)})
				continue
			var sub := sub_leader(player, c)
			_join(player, c, n, day, sub.name)
			_log(player, c, "While you were away, %s welcomed %s into the clan." % [sub.name, n.name])
			WorldClock.add_news(player, "While you were away, your Sub Leader %s welcomed %s into %s." % [sub.name, n.name, c.name], "party")
			continue
		var group: Array = [n]
		var co := DramaManager.company_of(player, n)
		if not co.is_empty():
			group = DramaManager.company_members(player, co).filter(func(x): return clan_of(player, x).is_empty())
		if group.size() > room:
			group = [n]
		for g in group:
			_join(player, c, g, day)
		var names := " and ".join(group.map(func(g): return g.name))
		_log(player, c, "%s welcomed %s." % [acting_name(player, c), names])
		WorldClock.add_news(player, "%s joined %s." % [names, c.name], "adventurer")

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
		var b := int(cc.get("bond_per_week", 1))
		for i in range(ms.size()):
			for j in range(i + 1, ms.size()):
				RelationsManager.change(player, ms[i], ms[j], b, day)
		# the acting head settles one quarrel a week
		var head := acting_name(player, c)
		if head != "":
			for i in range(ms.size()):
				var settled := false
				for j in range(i + 1, ms.size()):
					if RelationsManager.status(player, ms[i], ms[j]) in ["rivals", "feud"]:
						RelationsManager.change(player, ms[i], ms[j], int(cc.get("mediate_aff", 8)), day)
						_log(player, c, "%s settled a quarrel between %s and %s." % [head, ms[i].name, ms[j].name])
						settled = true
						break
				if settled:
					break
		var lead := leader(player, c)
		for m in ms:
			if not lead.is_empty() and m == lead:
				continue
			var fell_out: bool = int(m.rapport) <= int(_pc().get("leave_rapport_player", -20)) if is_player_led(c) \
				else RelationsManager.status(player, m, lead) in ["rivals", "feud"]
			if _avg_aff(player, m, ms.filter(func(x): return x != m)) <= float(cc.get("leave_below", -25)) or fell_out:
				_leave(player, c, m, day, " after falling out with them")
				_log(player, c, "%s walked out." % m.name)
				WorldClock.add_news(player, "%s walked out on %s." % [m.name, c.name], "adventurer")

## Two clans' leaders at odds? (you: their leader's rapport with you)
static func _at_odds(player: CharacterData, a: Dictionary, b: Dictionary) -> bool:
	if is_player_led(a) or is_player_led(b):
		var other := leader(player, b if is_player_led(a) else a)
		return not other.is_empty() and (int(other.rapport) <= int(_pc().get("rival_rapport", -20)) or not MemoryManager.grudge(other).is_empty())
	var la := leader(player, a)
	var lb := leader(player, b)
	return RelationsManager.status(player, la, lb) in ["rivals", "feud"] or RelationsManager.chemistry(la, lb) < 0

static func set_rivals(player: CharacterData, a: Dictionary, b: Dictionary) -> void:
	if int(a.get("rival", -1)) == int(b.id):
		return
	a.rival = int(b.id)
	b.rival = int(a.id)
	_log(player, a, "Bad blood with %s." % b.name)
	_log(player, b, "Bad blood with %s." % a.name)
	WorldClock.add_news(player, "Bad blood between clans: %s and %s." % [a.name, b.name], "rival")

static func _rivals(player: CharacterData, day: int) -> void:
	var cs := all(player)
	for i in range(cs.size()):
		for j in range(i + 1, cs.size()):
			var a: Dictionary = cs[i]
			var b: Dictionary = cs[j]
			if int(a.get("rival", -1)) != int(b.id) and _at_odds(player, a, b):
				set_rivals(player, a, b)
			if int(a.get("rival", -1)) == int(b.id):
				var ma := members(player, a)
				var mb := members(player, b)
				if not ma.is_empty() and not mb.is_empty():
					RelationsManager.change(player, SocialLife._pick(ma), SocialLife._pick(mb), int(cfg().get("rival_aff", -1)) * 3, day)

# ================================================================== BATTLES (never in town)

## A fighter's weight in a clan clash.
static func _power(n: Dictionary) -> float:
	return float(n.get("level", 1)) + 3.0 * RankManager.rank_index(String(n.get("rank", "F")))

static func _fighters(player: CharacterData, c: Dictionary, k: int) -> Array:
	var ms := members(player, c).filter(func(m): return String(m.status) in ["idle", "job"])
	ms.shuffle()
	return ms.slice(0, k)

static func _field(player: CharacterData) -> String:
	var ids: Array = LocationManager.get_ids()
	return LocationManager.get_display_name(String(SocialLife._pick(ids))) if not ids.is_empty() else "the wilds"

## Rival clans meet outside town. Against your clan, they send a challenge.
static func _battles(player: CharacterData, day: int) -> void:
	var bc := _bc()
	var done: Array = []
	for a in all(player):
		var b := get_clan(player, int(a.get("rival", -1)))
		if b.is_empty() or int(a.id) in done or int(b.id) in done:
			continue
		done.append_array([int(a.id), int(b.id)])
		var mine := int(player.town_state.get("clan", -1))
		if int(a.id) == mine or int(b.id) == mine:
			if WorldGen.is_prehistory(player) or player.town_state.has("clan_challenge"):
				continue
			if RandomManager.randf() < float(bc.get("challenge_chance", 0.25)):
				var them: Dictionary = b if int(a.id) == mine else a
				player.town_state["clan_challenge"] = {"clan": int(them.id), "expires": day + int(bc.get("challenge_days", 14)), "by": "them"}
				_log(player, player_clan(player), "%s challenged the clan." % them.name)
				WorldClock.add_news(player, "%s have challenged your clan. Guild law keeps blades sheathed in town - they'll meet you on your next expedition." % them.name, "rival")
			continue
		if RandomManager.randf() >= float(bc.get("npc_chance", 0.3)):
			continue
		var k := AdventurerManager._range(bc.get("group", [2, 3]))
		var fa := _fighters(player, a, k)
		var fb := _fighters(player, b, k)
		if fa.is_empty() or fb.is_empty():
			continue
		var pa := 0.0
		var pb := 0.0
		for f in fa: pa += _power(f)
		for f in fb: pb += _power(f)
		var a_wins := RandomManager.randf() < pa / maxf(1.0, pa + pb)
		var win: Dictionary = a if a_wins else b
		var lose: Dictionary = b if a_wins else a
		var where := _field(player)
		_clash_result(player, win, lose, fb if a_wins else fa, day)
		_log(player, win, "Beat %s in %s." % [lose.name, where])
		_log(player, lose, "Lost to %s in %s." % [win.name, where])
		WorldClock.add_news(player, "%s and %s clashed in %s, beyond the reach of town law. %s carried the day." % [a.name, b.name, where, win.name], "rival")

static func _clash_result(player: CharacterData, win: Dictionary, lose: Dictionary, losers: Array, day: int) -> void:
	var bc := _bc()
	win.glory = int(win.get("glory", 0)) + int(bc.get("glory_win", 10))
	lose.glory = maxi(0, int(lose.get("glory", 0)) + int(bc.get("glory_loss", -3)))
	for f in losers:
		if String(f.status) in ["idle", "job"]:
			f.status = "injured"
			f.job = {}
			f.injured_until = day + AdventurerManager._range(bc.get("injury_days", [2, 5]))
			AdventurerManager._history(f, day, "Was hurt in a clan battle against %s." % win.name)

## Your clan's pending battle: {"clan": id, "expires": day, "by": "you"/"them"} or {}.
static func challenge_pending(player: CharacterData) -> Dictionary:
	var ch: Dictionary = player.town_state.get("clan_challenge", {})
	if ch.is_empty():
		return {}
	if WorldClock.day(player) > int(ch.get("expires", 0)) or get_clan(player, int(ch.clan)).is_empty() or player_clan(player).is_empty():
		player.town_state.erase("clan_challenge")
		return {}
	return ch

## Who'd meet you in the field: members of your clan's rival (or challenger).
static func battle_candidates(player: CharacterData) -> Array:
	var pc := player_clan(player)
	if pc.is_empty():
		return []
	var ch := challenge_pending(player)
	var foe := get_clan(player, int(ch.clan)) if not ch.is_empty() else get_clan(player, int(pc.get("rival", -1)))
	if foe.is_empty():
		return []
	return members(player, foe).filter(func(m): return String(m.status) in ["idle", "job"] and not PartyManager.is_member(player, int(m.id)))

## You challenge a clan. Fought on your next expedition, never in town.
static func challenge(player: CharacterData, c: Dictionary) -> Dictionary:
	var pc := player_clan(player)
	if not you_lead(player):
		return {"ok": false, "reason": "Only a clan's leader can issue a challenge."}
	if c.is_empty() or int(c.id) == int(pc.id):
		return {"ok": false, "reason": "Challenge whom?"}
	if not challenge_pending(player).is_empty():
		return {"ok": false, "reason": "A clan battle is already set."}
	set_rivals(player, pc, c)
	player.town_state["clan_challenge"] = {"clan": int(c.id), "expires": WorldClock.day(player) + int(_bc().get("challenge_days", 14)), "by": "you"}
	_log(player, pc, "You challenged %s." % c.name)
	WorldClock.add_news(player, "You challenged %s. No blades in town - you'll meet them on your next expedition." % c.name, "rival")
	TownStanding.disturb(player, "challenge")
	return {"ok": true, "reason": "You send word to %s. Town law forbids fighting here; they'll be waiting for you out on your next expedition." % c.name}

## A field battle against your clan ended (EncounterManager).
static func on_field_battle(player: CharacterData, foe_id: int, outcome: String, foes: Array) -> String:
	var pc := player_clan(player)
	var foe := get_clan(player, foe_id)
	player.town_state.erase("clan_challenge")
	if pc.is_empty() or foe.is_empty():
		return ""
	if outcome != "withdraw":
		TownStanding.disturb(player, "clan_battle")   # outside town - but the town hears
	var day := WorldClock.day(player)
	var bc := _bc()
	match outcome:
		"won":
			_clash_result(player, pc, foe, foes, day)
			_log(player, pc, "Beat %s in the field." % foe.name)
			Reputation.deed(player, "clan_win")
			_log(player, foe, "Lost to %s in the field." % pc.name)
			WorldClock.add_news(player, "%s beat %s in the field." % [pc.name, foe.name], "rival")
			return "%s fall back. Glory to %s (+%d)." % [foe.name, pc.name, int(bc.get("glory_win", 10))]
		"lost":
			foe.glory = int(foe.get("glory", 0)) + int(bc.get("glory_win", 10))
			pc.glory = maxi(0, int(pc.get("glory", 0)) + int(bc.get("glory_loss", -3)))
			_log(player, pc, "Lost to %s in the field." % foe.name)
			WorldClock.add_news(player, "%s got the better of %s in the field." % [foe.name, pc.name], "rival")
			return "%s carry the day." % foe.name
		_:
			pc.glory = maxi(0, int(pc.get("glory", 0)) + int(bc.get("withdraw_glory", -5)))
			foe.glory = int(foe.get("glory", 0)) + int(bc.get("glory_win", 10)) / 2
			_log(player, pc, "Withdrew from %s." % foe.name)
			Reputation.deed(player, "withdrew")
			return "You withdraw. %s jeer as you go (-%d glory)." % [foe.name, -int(bc.get("withdraw_glory", -5))]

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
		if is_player_led(c) or day < int(c.get("declined_until", -1)) or c.members.size() >= int(cfg().get("max_members", 6)):
			continue
		var lead := leader(player, c)
		if lead.is_empty() or not AdventurerManager.in_town(lead) or int(lead.rapport) < int(_pc().get("invite_leader_rapport", 45)):
			continue
		var ms := members(player, c)
		var avg := 0.0
		for m in ms:
			avg += int(m.rapport)
		if avg / maxf(1.0, ms.size()) < float(_pc().get("invite_avg_rapport", 10)) or RandomManager.randf() >= float(_pc().get("invite_chance", 0.5)) + Reputation.invite_bonus(player):
			continue
		SocialLife.add_approach(player, lead, "clan_invite", day, {"clan": int(c.id)})
		WorldClock.add_news(player, "%s of %s wants a word with you. (Tavern)" % [lead.name, c.name], "party")
		return

## Approach scenes: a clan inviting you, or someone asking to join yours.
static func invite_scene(player: CharacterData, e: Dictionary) -> Dictionary:
	var c := get_clan(player, int(e.get("clan", -1)))
	var n := AdventurerManager.get_npc(player, int(e.npc))
	if c.is_empty() or n.is_empty():
		return {}
	if String(e.kind) == "clan_join":
		return {"title": c.name, "text": "%s (%s %s, Lv %d) finds you at your usual table. \"I hear %s is a good lot. I'd like to stand with you, if you'll have me.\"" % [n.name, n.rank, n.cls, int(n.level), c.name],
			"choices": [["accept", "Welcome them"], ["decline", "Not now"]]}
	var names := members(player, c).map(func(m): return "%s (%s %s)" % [m.name, m.rank, m.cls])
	var t := "%s sits down across from you, serious for once. \"%s is looking for one more. We've watched you work. Join us.\"\n\n[i]\"%s\"[/i]\n\nMembers: %s\n\n[color=gray]Clan-mates hire for %d%% less, seek you out more, and warm to you every week.[/color]" % [
		n.name, c.name, c.motto, ", ".join(names), int(round(float(_pc().get("hire_discount", 0.5)) * 100))]
	return {"title": c.name, "text": t, "choices": [["join", "Join %s" % c.name], ["decline", "Decline"]]}

static func answer_invite(player: CharacterData, e: Dictionary, choice: String) -> String:
	var c := get_clan(player, int(e.get("clan", -1)))
	var n := AdventurerManager.get_npc(player, int(e.npc))
	if c.is_empty():
		return ""
	var day := WorldClock.day(player)
	if String(e.kind) == "clan_join":
		if choice == "accept" and clan_of(player, n).is_empty() and c.members.size() + 1 < int(cfg().get("max_members", 6)):
			_join(player, c, n, day, player.name)
			_log(player, c, "You welcomed %s." % n.name)
			AdventurerManager._set_rapport(player, n, int(_pc().get("welcome_rapport", 5)))
			return "%s grins and takes the clan's token. Welcome to %s." % [n.name, c.name]
		return "%s nods. \"Maybe another time.\"" % n.name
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
	_log(player, c, "%s joined." % player.name)
	WorldClock.add_news(player, "You joined %s." % c.name, "party")
	return "You join %s. Your new clan-mates raise their cups." % c.name

## Leave (a member). A leader hands over or disbands instead.
static func leave(player: CharacterData) -> String:
	var c := player_clan(player)
	if c.is_empty():
		return ""
	if is_player_led(c):
		return hand_over(player)
	player.town_state.erase("clan")
	var d := int(_pc().get("leave_rapport", -10))
	for m in members(player, c):
		AdventurerManager._set_rapport(player, m, d)
	_log(player, c, "%s left." % player.name)
	WorldClock.add_news(player, "You left %s." % c.name, "party")
	return "You leave %s (%d rapport with its members)." % [c.name, d]

## "" if you can found a clan now, else why not.
static func why_not_found(player: CharacterData) -> String:
	var pc := _pc()
	if not player_clan(player).is_empty():
		return "You're already in a clan."
	var need := String(pc.get("found_min_rank", "D"))
	if RankManager.get_rank_index(player) < RankManager.rank_index(need):
		return "The Guild only charters clans for %s-Rank adventurers and above." % need
	if player.currency.copper < int(pc.get("found_cost", 5000)):
		return "The Guild charter costs %s." % Currency.format_copper(int(pc.get("found_cost", 5000)))
	if founding_friends(player).size() < int(pc.get("found_with", 2)):
		return "You need %d friends outside any clan (rapport %d+) to found one with." % [int(pc.get("found_with", 2)), int(pc.get("found_friend_rapport", 40))]
	return ""

## Friends who'd found a clan with you.
static func founding_friends(player: CharacterData) -> Array:
	var r := int(_pc().get("found_friend_rapport", 40))
	var out: Array = AdventurerManager.active(player).filter(func(n): return int(n.rapport) >= r and clan_of(player, n).is_empty())
	out.sort_custom(func(a, b): return int(a.rapport) > int(b.rapport))
	return out.slice(0, int(cfg().get("max_members", 6)) - 1)

## Found your own clan with your friends. You lead it.
static func found(player: CharacterData, clan_name: String, motto: String) -> Dictionary:
	var why := why_not_found(player)
	if why != "":
		return {"ok": false, "reason": why}
	clan_name = clan_name.strip_edges()
	if clan_name == "" or all(player).any(func(c): return String(c.name).to_lower() == clan_name.to_lower()):
		return {"ok": false, "reason": "Pick a name no other clan uses."}
	var day := WorldClock.day(player)
	var cost := int(_pc().get("found_cost", 5000))
	player.currency.subtract(cost)
	var c := {"id": _id(player), "name": clan_name, "motto": motto.strip_edges() if motto.strip_edges() != "" else gen_motto(),
		"leader": YOU, "player_led": true, "sub": -1, "members": [], "founded": day, "rival": -1, "glory": 0}
	all(player).append(c)
	player.town_state["clan"] = int(c.id)
	var fr := founding_friends(player)
	for f in fr:
		_join(player, c, f, day, player.name)
	_set_sub(player, c, _pick_sub(player, c), day, false)
	_log(player, c, "%s founded the clan with %s." % [player.name, ", ".join(fr.map(func(f): return f.name))])
	WorldClock.add_news(player, "You founded %s. \"%s\"" % [c.name, c.motto], "party")
	ChronicleManager.record(player, "%s founded the clan %s." % [player.name, c.name], "chronicle", 6, day)
	return {"ok": true, "reason": "The Guild stamps your charter (%s). %s is born, with %s beside you. %s will be your Sub Leader." % [
		Currency.format_copper(cost), c.name, ", ".join(fr.map(func(f): return f.name)), sub_leader(player, c).get("name", "no one")]}

## "" if you can invite `npc` into your clan today, else why not.
static func why_not_invite(player: CharacterData, npc: Dictionary) -> String:
	var c := player_clan(player)
	if not is_player_led(c):
		return "-"
	if not clan_of(player, npc).is_empty():
		return "%s already belongs to %s." % [npc.name, clan_of(player, npc).name]
	if c.members.size() + 1 >= int(cfg().get("max_members", 6)):
		return "Your clan is full."
	if WorldClock.day(player) - int(npc.get("clan_asked", -99)) < int(_pc().get("invite_cooldown_days", 7)):
		return "You asked %s recently." % npc.name
	return ""

static func invite_chance(npc: Dictionary) -> float:
	var r := int(npc.get("rapport", 0))
	var ch := 0.0
	for row in _pc().get("invite_accept", [[40, 0.9], [20, 0.5], [5, 0.15]]):
		if r >= int(row[0]):
			ch = float(row[1])
			break
	if "loyal" in npc.get("traits", []):
		ch += 0.1
	if "aloof" in npc.get("traits", []):
		ch -= 0.2
	ch += Mentoring.invite_bonus(npc)   # your former apprentice
	return clampf(ch, 0.0, 1.0)

## Ask `npc` to join your clan.
static func invite(player: CharacterData, npc: Dictionary) -> Dictionary:
	var why := why_not_invite(player, npc)
	if why != "":
		return {"ok": false, "reason": why if why != "-" else "You don't lead a clan."}
	var c := player_clan(player)
	var day := WorldClock.day(player)
	npc["clan_asked"] = day
	if RandomManager.randf() < invite_chance(npc):
		_join(player, c, npc, day, player.name)
		_log(player, c, "You welcomed %s." % npc.name)
		return {"ok": true, "reason": "%s accepts the clan's token. Welcome to %s." % [npc.name, c.name]}
	return {"ok": true, "reason": "%s isn't ready to swear to a clan. Maybe once they know you better." % npc.name}

static func appoint_sub(player: CharacterData, npc: Dictionary) -> String:
	var c := player_clan(player)
	if not is_player_led(c) or not int(npc.get("id", -1)) in c.members:
		return ""
	_set_sub(player, c, npc, WorldClock.day(player))
	AdventurerManager._set_rapport(player, npc, int(_pc().get("appoint_rapport", 5)))
	return "%s is now Sub Leader of %s. They'll run things while you're away." % [npc.name, c.name]

## You step down: the Sub Leader leads; you stay a member.
static func hand_over(player: CharacterData) -> String:
	var c := player_clan(player)
	var heir := sub_leader(player, c)
	if not is_player_led(c) or heir.is_empty():
		return "You need a Sub Leader to hand the clan to."
	c.player_led = false
	c.leader = int(heir.id)
	c.sub = -1
	var day := WorldClock.day(player)
	_set_sub(player, c, _pick_sub(player, c), day, false)
	AdventurerManager._history(heir, day, "Took up the leadership of %s from %s." % [c.name, player.name])
	_log(player, c, "%s handed the clan to %s." % [player.name, heir.name])
	WorldClock.add_news(player, "You handed %s to %s." % [c.name, heir.name], "party")
	return "You hand %s to %s. You stay on as a member." % [c.name, heir.name]

static func disband(player: CharacterData) -> String:
	var c := player_clan(player)
	if not is_player_led(c):
		return ""
	var d := int(_pc().get("disband_rapport", -5))
	for m in members(player, c):
		AdventurerManager._set_rapport(player, m, d)
	_dissolve(player, c, WorldClock.day(player))
	return "You disband %s (%d rapport with its members)." % [c.name, d]

## Hire-fee discount for a clan-mate (0 if not).
static func hire_discount(player: CharacterData, npc: Dictionary) -> float:
	return minf(0.9, float(_pc().get("hire_discount", 0.5)) + ClanHall.perk(player_clan(player), "hire_bonus")) if same_clan_as_player(player, npc) else 0.0

## Tavern line for an adventurer.
static func describe(player: CharacterData, npc: Dictionary) -> String:
	var c := clan_of(player, npc)
	if c.is_empty():
		return ""
	var role := "Leader of" if int(c.get("leader", -2)) == int(npc.id) else ("Sub Leader of" if int(c.get("sub", -1)) == int(npc.id) else "Member of")
	return "[b]Clan:[/b] [color=#9ad1ff]%s %s[/color]%s\n" % [role, c.name, "  (your clan)" if same_clan_as_player(player, npc) else ""]

## BBCode overview of one clan.
static func overview(player: CharacterData, c: Dictionary) -> String:
	var t := "[b][font_size=22]%s[/font_size][/b]\n[i]\"%s\"[/i]\n\n" % [c.name, c.motto]
	t += Underworld.describe_clan(c)
	var sub := sub_leader(player, c)
	t += "[b]Leader:[/b] %s%s\n[b]Sub Leader:[/b] %s\n" % [leader_name(player, c), "  (you)" if is_player_led(c) else "", sub.get("name", "-")]
	var head := acting(player, c)
	if head == "sub":
		t += "[color=#ffd166]The leader is away on a Guild request; %s is handling clan business.[/color]\n" % sub.name
	elif head == "":
		t += "[color=gray]Leader and Sub Leader are both away; clan business waits.[/color]\n"
	t += "[b]Founded:[/b] day %d   [b]Renown:[/b] %d   [b]Glory:[/b] %d\n" % [int(c.founded), renown(player, c), int(c.get("glory", 0))]
	t += ClanHall.describe(player, c)
	var rv := get_clan(player, int(c.get("rival", -1)))
	if not rv.is_empty():
		t += "[b]Rivals:[/b] [color=#ff9f6b]%s[/color]\n" % rv.name
	var mine := int(player.town_state.get("clan", -1)) == int(c.id)
	if mine:
		var ch := challenge_pending(player)
		if not ch.is_empty():
			t += "[color=#ff6b6b]Clan battle set with %s: they'll meet you on your next expedition (until day %d). Never in town - Guild law.[/color]\n" % [get_clan(player, int(ch.clan)).name, int(ch.expires)]
		elif not is_player_led(c):
			t += "[color=#7bd389]You are a member.[/color]\n"
	t += "\n[b]Members[/b]\n"
	for m in members(player, c):
		var role := "★ " if int(m.id) == int(c.get("leader", -2)) else ("☆ " if int(m.id) == int(c.get("sub", -1)) else "")
		var away := "" if String(m.status) in ["idle", "injured"] else ("  (in the cells)" if String(m.status) == "jailed" else "  (away)")
		t += "  %s%s  %s-%s, Lv %d   rapport %d%s\n" % [role, m.name, m.rank, m.cls, int(m.level), int(m.rapport), away]
	if mine and not c.get("log", []).is_empty():
		t += "\n[b]Clan business[/b]\n"
		var lg: Array = c.log.duplicate()
		lg.reverse()
		for e in lg.slice(0, 6):
			t += "[color=gray]Day %d[/color]  %s\n" % [int(e.day), e.text]
	return t
