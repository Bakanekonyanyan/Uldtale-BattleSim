class_name Underworld
extends RefCounted
## The underworld, slice 3 of crime (social.json -> underworld):
##   - standing among thieves (0-100), separate from notoriety and town standing
##   - the contracts board (Tavern -> Town...): lift, lean, pocket, run
##   - Guild suspension (Infamous) and expulsion (a second suspension, for good)
##   - clearing your name: high, dangerous Guild requests that wipe your record
##   - shadow ranks (marks + a shadow job) and forged papers past the floor cap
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
	var v := float(cfg().get("gain", {}).get(why, 0))
	_add(player, v)
	st(player).marks = marks(player) + v   # marks never fade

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
	var wk := int(WorldClock.day(player) / WorldClock.days_per_week())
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
static func on_floor_cleared(player: CharacterData, location_id: String, floor_num := 0) -> void:
	if floor_num > 0:
		papers_check(player, floor_num)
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
		return "You've been expelled from the Guild. Only clearing your name will change that (Rank tab)."
	if suspended(player):
		return "The Guild has suspended you until day %d." % int(st(player).suspended_until)
	return ""

## Called whenever your notoriety rises (Outlaw.add_notoriety).
static func check_guild(player: CharacterData) -> void:
	if player != null and expelled(player):
		_void_redemption(player)   # any new crime: the Guild hears of it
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

# ------------------------------------------------------------------ clearing your name

static func _rc() -> Dictionary:
	return cfg().get("redemption", {})

static func redemption(player: CharacterData) -> Dictionary:
	if not st(player).has("redemption"):
		st(player)["redemption"] = {"done": 0}
	return st(player).redemption

## The open request (a Guild bounty with redemption = true), or {}.
static func redemption_request(player: CharacterData) -> Dictionary:
	for b in GuildManager.get_active(player):
		if b.get("redemption", false):
			return b
	return {}

## "" if the Guild will give you the next request, else why not.
static func why_not_redeem(player: CharacterData) -> String:
	if not expelled(player):
		return "You're in good standing with the Guild."
	if not redemption_request(player).is_empty():
		return "You already have the Guild's request. Finish it."
	if player.level < int(_rc().get("min_level", 15)):
		return "\"You? Come back when you're someone the Guild needs.\" (Level %d.)" % int(_rc().get("min_level", 15))
	return ""

## Take the next request. Returns {ok, reason}.
static func take_redemption(player: CharacterData) -> Dictionary:
	var why := why_not_redeem(player)
	if why != "":
		return {"ok": false, "reason": why}
	var reqs: Array = _rc().get("requests", [])
	var i := clampi(int(redemption(player).done), 0, reqs.size() - 1)
	var r: Dictionary = reqs[i]
	var gs := GuildManager.state(player)
	gs.next_uid = int(gs.next_uid) + 1
	gs.active.append({"uid": int(gs.next_uid), "template": "redemption_%d" % i, "trial": true, "redemption": true, "rank": "",
		"title": "%s (clearing your name, %d of %d)" % [r.get("title", "A request"), i + 1, reqs.size()],
		"type": "KILL_BOSS", "target": {"min_floor": int(r.get("min_floor", 14))}, "count": 1, "progress": 0,
		"floor": 0, "item": "", "deadline": 0, "description": String(r.get("description", "")),
		"rewards": {"gold": 0, "points": 0, "materials": {}, "chance": {}, "recipe": ""}})
	return {"ok": true, "reason": "The Guild Master doesn't look up. \"%s Do it, and keep your hands clean while you do.\" (A pass to floor %d is written for you.)" % [String(r.get("description", "")), int(r.get("min_floor", 14))]}

## The Guild's pass: while a request is open you may go as deep as it needs.
static func pass_floor(player: CharacterData) -> int:
	var b := redemption_request(player)
	return int(b.get("target", {}).get("min_floor", 0)) if not b.is_empty() else 0

## Called by GuildManager.turn_in for a finished request.
static func redeemed(player: CharacterData) -> String:
	var r := redemption(player)
	r.done = int(r.done) + 1
	var total: int = _rc().get("requests", []).size()
	if int(r.done) < total:
		return "\"One down.\" (%d of %d. The next request is yours when you want it.)" % [int(r.done), total]
	_wipe_record(player)
	return "The Guild Master stamps a fresh page and slides it across. \"Your name is clean. Don't make me regret it.\" (Reinstated; record wiped.)"

static func _wipe_record(player: CharacterData) -> void:
	var u := st(player)
	u.expelled = false
	u.suspended_until = -1
	u.suspended_on = -999
	u.redemption = {"done": 0}
	Outlaw.st(player).notoriety = 0.0
	GuildManager.state(player).demerits = 0
	WorldClock.add_news(player, String(_rc().get("news_cleared", "")).format({"you": player.name}), "guild")

static func _void_redemption(player: CharacterData) -> void:
	if not bool(_rc().get("crime_voids", true)):
		return
	var b := redemption_request(player)
	if b.is_empty() and int(redemption(player).done) <= 0:
		return
	if not b.is_empty():
		GuildManager.get_active(player).erase(b)
	redemption(player).done = 0
	WorldClock.add_news(player, String(_rc().get("news_void", "")).format({"you": player.name}), "guild")

# ================================================================== SHADOW RANKS

static func _sh() -> Dictionary:
	return cfg().get("shadow", {})

static func marks(player: CharacterData) -> float:
	return float(st(player).get("marks", 0.0))

## -1 = no shadow rank yet.
static func shadow_index(player: CharacterData) -> int:
	return int(st(player).get("shadow_rank", -1))

static func shadow_rank(player: CharacterData) -> String:
	var i := shadow_index(player)
	var ranks: Array = _sh().get("ranks", [])
	return String(ranks[i].get("name", "")) if i >= 0 and i < ranks.size() else ""

static func next_shadow(player: CharacterData) -> Dictionary:
	var ranks: Array = _sh().get("ranks", [])
	var i := shadow_index(player) + 1
	return ranks[i] if i < ranks.size() else {}

static func shadow_job(player: CharacterData) -> Dictionary:
	return st(player).get("job", {})

## "" if the back room will give you a shadow job, else why not.
static func why_not_job(player: CharacterData) -> String:
	var nx := next_shadow(player)
	if nx.is_empty():
		return "There's no one above you. You are the Kingpin."
	if not shadow_job(player).is_empty():
		return "Your job is waiting: a crew, floor %d or deeper." % int(shadow_job(player).min_floor)
	var wait := int(st(player).get("job_retry_day", 0)) - WorldClock.day(player)
	if wait > 0:
		return "\"You had your chance.\" (%d day%s.)" % [wait, "" if wait == 1 else "s"]
	if marks(player) < float(nx.get("marks", 0)):
		return "You need %d marks to be a %s (you have %d)." % [int(nx.get("marks", 0)), String(nx.get("name", "")), int(marks(player))]
	return ""

static func take_job(player: CharacterData) -> Dictionary:
	var why := why_not_job(player)
	if why != "":
		return {"ok": false, "reason": why}
	var nx := next_shadow(player)
	st(player).job = {"rank": shadow_index(player) + 1, "min_floor": int(nx.get("min_floor", 1)), "day": WorldClock.day(player)}
	return {"ok": true, "reason": "\"You want to be a %s? Then a crew will come looking for you, floor %d or deeper. Be better than them.\"" % [String(nx.get("name", "")), int(nx.get("min_floor", 1))]}

## The crew that comes for you: crooks and gang members first, else anyone
## out there who isn't your friend.
static func job_crew(player: CharacterData, floor_num: int) -> Array:
	var job := shadow_job(player)
	if job.is_empty() or floor_num < int(job.get("min_floor", 1)):
		return []
	var pool: Array = []
	var rest: Array = []
	for n in AdventurerManager.active(player):
		if String(n.status) in ["party", "jailed", "injured"] or PartyManager.is_member(player, int(n.id)):
			continue
		if Outlaw.is_crook(n) or in_gang(player, n):
			pool.append(n)
		elif int(n.rapport) < 40:
			rest.append(n)
	return pool if pool.size() >= 2 else pool + rest

## The job's fight ended. Returns the line.
static func on_job(player: CharacterData, won: bool) -> String:
	var job := shadow_job(player)
	if job.is_empty():
		return ""
	st(player).erase("job")
	if not won:
		lose(player, "shadow_job_lost")
		st(player).job_retry_day = WorldClock.day(player) + int(_sh().get("retry_days", 7))
		return "The crew leaves you in the dirt. The back room will hear of it."
	gain(player, "shadow_job")
	st(player).shadow_rank = int(job.rank)
	WorldClock.add_news(player, String(_sh().get("news_rank", "")).format({"you": player.name, "rank": shadow_rank(player)}), "rival")
	return "The crew is beaten. In the back rooms you're a [b]%s[/b] now." % shadow_rank(player)

# ------------------------------------------------------------------ forged papers

static func _pp() -> Dictionary:
	return _sh().get("papers", {})

static func papers_cost(player: CharacterData) -> int:
	return int(_pp().get("copper_per_level", 60)) * maxi(1, player.level)

static func has_papers(player: CharacterData) -> bool:
	return WorldClock.day(player) < int(st(player).get("papers_until", -1))

## The floor cap your papers give (0 = no cap), or -1 when they don't count:
## no papers, no shadow rank, or the Guild still vouches for you.
static func papers_cap(player: CharacterData) -> int:
	var i := shadow_index(player)
	if i < 0 or not has_papers(player) or guild_block(player) == "":
		return -1
	return int(_sh().get("ranks", [])[i].get("floor_cap", 0))

static func why_not_papers(player: CharacterData) -> String:
	if guild_block(player) == "":
		return "The Guild still vouches for you; you don't need papers."
	if shadow_index(player) < 0:
		return "The forger doesn't know you. (A shadow rank first.)"
	if player.currency.copper < papers_cost(player):
		return "Papers cost %s a week." % Currency.format_copper(papers_cost(player))
	return ""

static func buy_papers(player: CharacterData) -> Dictionary:
	var why := why_not_papers(player)
	if why != "":
		return {"ok": false, "reason": why}
	player.currency.subtract(papers_cost(player))
	st(player).papers_until = maxi(WorldClock.day(player), int(st(player).get("papers_until", -1))) + int(_pp().get("days", 7))
	var cap := papers_cap(player)
	return {"ok": true, "reason": "A Guild seal, nearly right. Good to day %d: %s." % [int(st(player).papers_until), "any floor" if cap == 0 else "floor %d" % cap]}

## Each floor you clear past the Guild's cap on forged papers, the watch may check.
static func papers_check(player: CharacterData, floor_num: int) -> String:
	var gcap := int(RankManager.perk(player, "floor_cap", 0))
	if papers_cap(player) < 0 or gcap == 0 or floor_num <= maxi(gcap, pass_floor(player)):
		return ""
	if RandomManager.randf() >= float(_pp().get("check_chance", 0.08)):
		return ""
	st(player).papers_until = -1
	Outlaw.add_notoriety(player, float(_pp().get("caught_notoriety", 6)))
	var line := String(_pp().get("caught_news", "")).format({"you": player.name})
	WorldClock.add_news(player, line, "rival")
	return line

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
	if standing(player) >= 1.0 or marks(player) >= 1.0:
		t += "[b]In the back rooms:[/b] %s (%d)%s, %d marks\n" % [tier_name(player), int(round(standing(player))), (" - a " + shadow_rank(player)) if shadow_rank(player) != "" else "", int(marks(player))]
	if not shadow_job(player).is_empty():
		t += "Your shadow job: a crew, floor %d or deeper.\n" % int(shadow_job(player).min_floor)
	if has_papers(player) and guild_block(player) != "":
		var cap := papers_cap(player)
		t += "Forged papers to day %d (%s).\n" % [int(st(player).papers_until), "any floor" if cap == 0 else "floor %d" % cap]
	if expelled(player) and int(redemption(player).get("done", 0)) > 0:
		t += "Clearing your name: %d of %d done.\n" % [int(redemption(player).done), _rc().get("requests", []).size()]
	return t + ("\n" if t != "" else "")

static func describe_clan(c: Dictionary) -> String:
	return "[color=#ff9f6b]A crew: this clan has turned to crime.%s[/color]\n" % (" Its hall is a hideout." if ClanHall.has_hall(c) else "") if is_gang(c) else ""
