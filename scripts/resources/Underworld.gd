class_name Underworld
extends RefCounted
## The underworld, slice 3 of crime (social.json -> underworld):
##   - standing among thieves (0-100), separate from notoriety and town standing
##   - the contracts board (Tavern -> Town...): lift, lean, pocket, run
##   - Guild suspension (Infamous) and expulsion (a second suspension), petition
##   - gangs (a clan turned to crime) and hideouts (a gang's hall)
## State: town_state.outlaw.underworld.

static func cfg() -> Dictionary:
	var d = DataRegistry.get_data("social")
	return d.get("underworld", {}) if d is Dictionary else {}

static func st(player: CharacterData) -> Dictionary:
	var o := Outlaw.st(player)
	if not o.has("underworld"):
		o["underworld"] = {"standing": 0.0, "contracts": [], "active": [], "board_week": -1, "suspended_until": -1, "suspended_on": -999, "expelled": false}
	return o.underworld

static func standing(player: CharacterData) -> float:
	return float(st(player).get("standing", 0.0))

static func _add(player: CharacterData, v: float) -> void:
	st(player).standing = clampf(standing(player) + v, 0.0, 100.0)

static func gain(player: CharacterData, why: String) -> void:
	_add(player, float(cfg().get("gain", {}).get(why, 0)))

static func lose(player: CharacterData, why: String) -> void:
	_add(player, -float(cfg().get("loss", {}).get(why, 0)))

static func tier_name(player: CharacterData) -> String:
	var best := "Nobody"
	for t in cfg().get("tiers", []):
		if standing(player) >= float(t.get("at", 0)):
			best = String(t.get("name", best))
	return best

static func is_made(player: CharacterData) -> bool:
	return tier_name(player) == "Made"

## Extra fence rate (standing, and a hideout).
static func fence_bonus(player: CharacterData) -> float:
	return standing(player) * float(cfg().get("fence_bonus_per_point", 0.002)) + (float(cfg().get("gang", {}).get("hideout_fence_bonus", 0.1)) if has_hideout(player) else 0.0)

static func quiet_mult(player: CharacterData) -> float:
	return float(cfg().get("quiet_discount_made", 0.5)) if is_made(player) else 1.0

# ================================================================== CONTRACTS

static func board_open(player: CharacterData) -> bool:
	return standing(player) >= float(cfg().get("board_at", 10))

static func board(player: CharacterData) -> Array:
	_refresh(player)
	return st(player).contracts

static func active(player: CharacterData) -> Array:
	return st(player).active

static func _refresh(player: CharacterData) -> void:
	var wk := int(WorldClock.day(player) / 7)
	if int(st(player).get("board_week", -1)) == wk:
		return
	st(player).board_week = wk
	for c in active(player).duplicate():   # a week's work: unfinished jobs lapse
		active(player).erase(c)
		lose(player, "contract_failed")
		WorldClock.add_news(player, "Your contract lapsed: %s. The back room remembers." % c.title, "rival")
	st(player).contracts = []
	var kinds: Dictionary = cfg().get("contracts", {})
	for i in range(int(cfg().get("board_size", 3))):
		var c := _make(player, kinds)
		if not c.is_empty():
			st(player).contracts.append(c)

static func _make(player: CharacterData, kinds: Dictionary) -> Dictionary:
	var k := String(SocialLife._weighted(kinds.keys(), func(x): return float(kinds[x].get("weight", 1))))
	var kc: Dictionary = kinds[k]
	var c := {"kind": k, "uid": RandomManager.randi() % 1000000, "pay": int(kc.get("pay_per_level", 40)) * maxi(1, player.level)}
	var vars := {}
	match k:
		"lift", "lean":
			var pool := AdventurerManager.active(player).filter(func(n): return String(n.status) in ["idle", "job", "injured"] and not PartyManager.is_member(player, int(n.id)) and not Clans.same_clan_as_player(player, n))
			if k == "lean":
				pool = pool.filter(func(n): return RankManager.rank_index(String(n.get("rank", "F"))) < RankManager.get_rank_index(player))
			if pool.is_empty():
				return {}
			var t: Dictionary = pool[RandomManager.randi() % pool.size()]
			c.target = int(t.id)
			vars.target = t.name
		"run":
			var locs: Array = LocationManager.get_ids()
			c.place = String(locs[RandomManager.randi() % locs.size()])
			vars.place = LocationManager.get_display_name(c.place)
	c.title = String(kc.get("title", k)).format(vars)
	return c

static func why_not_take(player: CharacterData, c: Dictionary) -> String:
	if not board_open(player):
		return "The back room doesn't know you yet."
	if active(player).size() >= int(cfg().get("max_active", 2)):
		return "You've got enough on (%d contracts)." % active(player).size()
	return ""

static func take(player: CharacterData, c: Dictionary) -> Dictionary:
	var why := why_not_take(player, c)
	if why != "":
		return {"ok": false, "reason": why}
	st(player).contracts.erase(c)
	active(player).append(c)
	if String(c.kind) == "run":
		Outlaw.add_notoriety(player, float(cfg().get("contracts", {}).get("run", {}).get("notoriety", 3)))
		return {"ok": true, "reason": "A wrapped package, heavier than it looks. \"Don't open it. Don't lose it.\" Take it to %s." % LocationManager.get_display_name(String(c.place))}
	return {"ok": true, "reason": "\"%s. Pays %s.\"" % [c.title, Currency.format_copper(int(c.pay))]}

static func _pay(player: CharacterData) -> float:
	var pc := Clans.player_clan(player)
	return float(cfg().get("gang_pay_mult", 1.25)) if not pc.is_empty() and is_gang(pc) else 1.0

static func _complete(player: CharacterData, c: Dictionary) -> String:
	active(player).erase(c)
	var pay := int(round(int(c.pay) * _pay(player)))
	player.currency.add(pay)
	gain(player, "contract")
	var line := "Contract done: %s. %s, waiting for you in the back room." % [c.title, Currency.format_copper(pay)]
	WorldClock.add_news(player, line, "rival")
	return line

## Called by Outlaw after a crime that worked. kind: pickpocket / extort / shoplift.
static func on_crime(player: CharacterData, kind: String, npc: Dictionary) -> String:
	gain(player, "crime")
	var want: String = {"pickpocket": "lift", "extort": "lean", "shoplift": "pocket"}.get(kind, "")
	for c in active(player).duplicate():
		if String(c.kind) == want and (want == "pocket" or int(c.get("target", -1)) == int(npc.get("id", -2))):
			return " " + _complete(player, c)
	return ""

## Called when you clear a floor (GuildManager._on_floor_cleared).
static func on_floor_cleared(player: CharacterData, location_id: String) -> void:
	for c in active(player).duplicate():
		if String(c.kind) == "run" and String(c.place) == location_id:
			_complete(player, c)

## Bounty hunters took your goods: any package goes with them.
static func lose_packages(player: CharacterData) -> String:
	var lost := active(player).filter(func(c): return String(c.kind) == "run")
	for c in lost:
		active(player).erase(c)
		lose(player, "contract_failed")
	return " They take the package too." if not lost.is_empty() else ""

# ================================================================== THE GUILD

static func _gc() -> Dictionary:
	return cfg().get("guild", {})

static func suspended(player: CharacterData) -> bool:
	return WorldClock.day(player) < int(st(player).get("suspended_until", -1))

static func expelled(player: CharacterData) -> bool:
	return bool(st(player).get("expelled", false))

## "" if the Guild will deal with you, else why not.
static func guild_block(player: CharacterData) -> String:
	if expelled(player):
		return "You've been expelled from the Guild. Petition for reinstatement (Rank tab)."
	if suspended(player):
		return "The Guild has suspended you until day %d." % int(st(player).suspended_until)
	return ""

## Called whenever your notoriety rises (Outlaw.add_notoriety).
static func check_guild(player: CharacterData) -> void:
	if player == null or expelled(player) or suspended(player) or Outlaw.notoriety(player) < float(_gc().get("suspend_at", 60)):
		return
	var day := WorldClock.day(player)
	var v := {"you": player.name}
	if day - int(st(player).get("suspended_on", -999)) <= int(_gc().get("expel_memory_days", 90)):
		st(player).expelled = true
		var gs := GuildManager.state(player)
		gs.active = gs.active.filter(func(b): return b.get("trial", false))
		WorldClock.add_news(player, String(_gc().get("news_expel", "")).format(v), "guild")
		return
	st(player).suspended_on = day
	st(player).suspended_until = day + int(_gc().get("suspend_days", 14))
	WorldClock.add_news(player, String(_gc().get("news_suspend", "")).format(v), "guild")

## Weekly: a suspension runs on while you're still Infamous.
static func _guild_week(player: CharacterData) -> void:
	if suspended(player) and Outlaw.notoriety(player) >= float(_gc().get("suspend_at", 60)):
		st(player).suspended_until = int(st(player).suspended_until) + 7

static func petition_cost(player: CharacterData) -> int:
	return int(_gc().get("petition_per_level", 400)) * maxi(1, player.level)

static func petition(player: CharacterData) -> Dictionary:
	if not expelled(player):
		return {"ok": false, "reason": "You're in good standing with the Guild."}
	if Outlaw.notoriety(player) > float(_gc().get("petition_max_notoriety", 5)):
		return {"ok": false, "reason": "\"Come back when the watch has forgotten your name.\" (Notoriety must be %d or less.)" % int(_gc().get("petition_max_notoriety", 5))}
	var cost := petition_cost(player)
	if player.currency.copper < cost:
		return {"ok": false, "reason": "Reinstatement costs %s in restitution." % Currency.format_copper(cost)}
	player.currency.subtract(cost)
	st(player).expelled = false
	st(player).suspended_on = WorldClock.day(player)   # on probation: another slip is expulsion again
	GuildManager.state(player).demerits = int(GuildManager.state(player).demerits) + 1
	return {"ok": true, "reason": "The Guild Master signs your reinstatement without looking up. \"You're on probation. One more and you're gone for good.\" (A demerit.)"}

# ================================================================== GANGS

static func _gg() -> Dictionary:
	return cfg().get("gang", {})

static func is_gang(c: Dictionary) -> bool:
	return bool(c.get("gang", false))

static func has_hideout(player: CharacterData) -> bool:
	var pc := Clans.player_clan(player)
	return not pc.is_empty() and is_gang(pc) and ClanHall.has_hall(pc)

static func is_lawful(n: Dictionary) -> bool:
	return n.get("traits", []).any(func(t): return t in _gg().get("lawful_traits", []))

## A member of a gang behaves like a crook (unless lawful, and they'd have left).
static func in_gang(player: CharacterData, n: Dictionary) -> bool:
	var c := Clans.clan_of(player, n)
	return not c.is_empty() and is_gang(c)

static func why_not_turn(player: CharacterData) -> String:
	var pc := Clans.player_clan(player)
	if pc.is_empty() or not Clans.you_lead(player):
		return "Only a clan Leader can do that."
	if is_gang(pc):
		return ""
	if standing(player) < float(_gg().get("need_standing", 15)):
		return "The back room doesn't know you well enough (needs %s)." % "Known"
	return ""

## Turn your clan to crime, or take it straight again.
static func turn_gang(player: CharacterData) -> String:
	var why := why_not_turn(player)
	if why != "":
		return why
	var pc := Clans.player_clan(player)
	var day := WorldClock.day(player)
	if is_gang(pc):
		pc.gang = false
		Clans._log(player, pc, "%s took the clan straight." % player.name)
		return "%s goes straight. The back room shrugs; there are other crews." % pc.name
	pc.gang = true
	var gone: Array = []
	for m in Clans.members(player, pc):
		if is_lawful(m) or (not Outlaw.is_crook_type(m) and RandomManager.randf() >= float(_gg().get("stay_chance", 0.5))):
			Clans._leave(player, pc, m, day, " when it turned to crime")
			AdventurerManager._set_rapport(player, m, -10)
			gone.append(m.name)
	Clans._log(player, pc, "%s turned the clan to crime." % player.name)
	return "%s is a crew now.%s" % [pc.name, (" %s walked out." % ", ".join(gone)) if not gone.is_empty() else " Nobody walked out."]

## Weekly: crooked NPC leaders may turn their clans.
static func _npc_gangs(player: CharacterData, day: int) -> void:
	for c in Clans.all(player):
		if is_gang(c) or Clans.is_player_led(c):
			continue
		var lead := Clans.leader(player, c)
		if lead.is_empty() or not Outlaw.is_crook(lead) or RandomManager.randf() >= float(_gg().get("npc_turn_chance", 0.1)):
			continue
		c.gang = true
		for m in Clans.members(player, c):
			if is_lawful(m):
				Clans._leave(player, c, m, day, " when it turned to crime")
		for o in Clans.all(player):
			if o != c and not is_gang(o):
				Clans.set_rivals(player, c, o)
				break
		WorldClock.add_news(player, "Word is %s has gone crooked - %s runs a crew now." % [c.name, lead.name], "clan")

## Crime chance for an NPC (gang members strike more often).
static func crime_mult(player: CharacterData, n: Dictionary) -> float:
	return float(_gg().get("crime_mult", 2.0)) if in_gang(player, n) else 1.0

## Hideout: lie low for a few days. Returns the line.
static func lie_low(player: CharacterData) -> String:
	if not has_hideout(player):
		return "You have no hideout."
	var days := int(_gg().get("lie_low_days", 3))
	st(player)["lying_low"] = true
	WorldClock.advance(player, days)
	st(player).erase("lying_low")
	Outlaw.st(player).notoriety = Outlaw.notoriety(player) * float(_gg().get("lie_low_keep", 0.6))
	return "You spend %d days behind shuttered windows at the hideout. Out on the street, they're asking about someone else now. (Notoriety: %s)" % [days, Outlaw.tier_name(player)]

static func lying_low(player: CharacterData) -> bool:
	return bool(st(player).get("lying_low", false))

# ================================================================== WEEKLY / TEXT

static func weekly(player: CharacterData, day: int) -> void:
	st(player).standing = standing(player) * float(cfg().get("fade_per_week", 0.97))
	_guild_week(player)
	_npc_gangs(player, day)

## Weekly notoriety fade with a hideout.
static func fade(player: CharacterData, base: float) -> float:
	return minf(base, float(_gg().get("hideout_fade", 0.7))) if has_hideout(player) else base

static func describe(player: CharacterData) -> String:
	var t := ""
	var gb := guild_block(player)
	if gb != "":
		t += "[color=#ff6b6b][b]%s[/b][/color]\n" % gb
	if standing(player) >= 1.0:
		t += "[b]In the back rooms:[/b] %s (%d)\n" % [tier_name(player), int(round(standing(player)))]
	return t + ("\n" if t != "" else "")

static func describe_clan(c: Dictionary) -> String:
	return "[color=#ff9f6b]A crew: this clan has turned to crime.%s[/color]\n" % (" Its hall is a hideout." if ClanHall.has_hall(c) else "") if is_gang(c) else ""
