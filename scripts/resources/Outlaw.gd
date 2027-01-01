# res://scripts/resources/Outlaw.gd
# Crime and the law (data/social.json "outlaw").
#
# Notoriety: how much the law knows of your crimes. It is not town standing
# (TownStanding) - you can be loved in town and still be wanted.
# Crimes: pickpocket and extort adventurers (Tavern -> Get involved...),
# shoplift (shop -> Pocket it). Each rolls success and is watched by a few
# others in town: the honourable report you, the cruel and greedy approve,
# the victim's friends resent you. Caught red-handed: notoriety, and maybe
# the watch: pay the fine, bribe the guard, or serve days in the cells.
# The fence (Tavern -> Town..., once you've stolen) buys hot goods and quiets
# the watch for a price. Wanted: bounty hunters come for you on expeditions
# (EncounterManager "bounty_hunter"). Nobody is murdered.
# State: player.town_state.outlaw = {notoriety, crimes, hot: {item: qty}, bans: {vendor: day}, arrest: {...}}
class_name Outlaw
extends RefCounted

static func cfg() -> Dictionary:
	var d = DataRegistry.get_data("social")
	return d.get("outlaw", {}) if d is Dictionary else {}

static func _cr(kind: String) -> Dictionary:
	return cfg().get("crimes", {}).get(kind, {})

static func st(player: CharacterData) -> Dictionary:
	if not player.town_state.has("outlaw"):
		player.town_state["outlaw"] = {"notoriety": 0.0, "crimes": 0, "hot": {}, "bans": {}}
	return player.town_state.outlaw

static func notoriety(player: CharacterData) -> float:
	return float(st(player).get("notoriety", 0.0)) if player else 0.0

static func add_notoriety(player: CharacterData, v: float) -> void:
	st(player).notoriety = clampf(notoriety(player) + v, 0.0, float(cfg().get("cap", 100)))
	if v > 0.0:
		Underworld.check_guild(player)

static func tier_name(player: CharacterData) -> String:
	var best := "Clean"
	for t in cfg().get("tiers", []):
		if notoriety(player) >= float(t.get("at", 0)):
			best = String(t.get("name", best))
	return best

static func is_wanted(player: CharacterData) -> bool:
	return player != null and notoriety(player) >= float(cfg().get("wanted_at", 30))

static func has_criminal_past(player: CharacterData) -> bool:
	return int(st(player).get("crimes", 0)) > 0

# ------------------------------------------------------------------ odds

static func _dex(player: CharacterData) -> int:
	return int(player.get_attribute_breakdown("dexterity").get("total", player.dexterity))

static func skill(player: CharacterData) -> float:
	var c := cfg()
	return (_dex(player) - 10) * float(c.get("dex_per_point", 0.015)) + float(c.get("class_bonus", {}).get(String(player.character_class), 0.0))

static func alertness(npc: Dictionary) -> float:
	var a := 0.0
	for t in npc.get("traits", []):
		a += float(cfg().get("alert_traits", {}).get(t, 0.0))
	return a

static func pickpocket_chance(player: CharacterData, npc: Dictionary) -> float:
	var k := _cr("pickpocket")
	return clampf(float(k.get("base", 0.5)) + skill(player) - alertness(npc) + (player.level - int(npc.get("level", 1))) * float(k.get("per_level_gap", 0.02)), 0.05, 0.95)

static func shoplift_chance(player: CharacterData, gear: bool) -> float:
	var k := _cr("shoplift")
	# a keeper who likes you watches you less
	return clampf(float(k.get("base", 0.45)) + skill(player) + TownStanding.standing(player) * float(k.get("standing_bonus", 0.003)) - (float(k.get("gear_penalty", 0.25)) if gear else 0.0), 0.05, 0.95)

static func extort_chance(player: CharacterData, npc: Dictionary) -> float:
	var k := _cr("extort")
	var ch := float(k.get("base", 0.5)) + (RankManager.get_rank_index(player) - RankManager.rank_index(String(npc.get("rank", "F")))) * float(k.get("per_rank", 0.12))
	for t in npc.get("traits", []):
		ch += float(k.get("traits", {}).get(t, 0.0))
	if npc.has("loan_owed"):
		ch += 0.1   # they know they owe you
	return clampf(ch, 0.05, 0.95)

# ------------------------------------------------------------------ witnesses

## Others in town see what you did. Returns lines.
static func _witnessed(player: CharacterData, victim: Dictionary, kind: String, caught: bool) -> Array:
	var c := cfg()
	var k := _cr(kind)
	var lines: Array = []
	var town := AdventurerManager.active(player).filter(func(n): return AdventurerManager.in_town(n) and (victim.is_empty() or int(n.id) != int(victim.id)))
	town.shuffle()
	var friends: Array = [] if victim.is_empty() else RelationsManager.friends(player, victim).map(func(f): return int(f.id))
	for w in town.slice(0, int(c.get("witnesses", 3))):
		if not caught and RandomManager.randf() >= float(c.get("see_chance", 0.35)):
			continue
		if int(w.id) in friends:
			AdventurerManager._set_rapport(player, w, int(c.get("friend_rapport", -4)))
			lines.append("%s saw, and won't forget it." % w.name)
		elif w.get("traits", []).any(func(t): return t in c.get("approve_traits", [])):
			w.rapport = clampi(int(w.rapport) + int(c.get("approve_rapport", 3)), -100, 100)
			lines.append("%s caught your eye and smirked." % w.name)
		elif w.get("traits", []).any(func(t): return t in c.get("report_traits", [])):
			add_notoriety(player, float(k.get("notoriety_reported", 3)))
			lines.append("%s went to the watch about it." % w.name)
	return lines

## Caught red-handed: the watch may come. Returns true if you're arrested.
static func _maybe_arrest(player: CharacterData, why: String) -> bool:
	if RandomManager.randf() >= float(cfg().get("arrest_chance", {}).get(tier_name(player), 0.3)):
		return false
	st(player)["arrest"] = arrest_terms(player, why)
	return true

static func _crime(player: CharacterData) -> void:
	st(player).crimes = int(st(player).get("crimes", 0)) + 1

# ------------------------------------------------------------------ crimes

## "" if you can try to pick `npc`'s pocket now, else why not.
static func why_not_pickpocket(player: CharacterData, npc: Dictionary) -> String:
	if not AdventurerManager.in_town(npc):
		return "They aren't in town."
	if WorldClock.day(player) - int(npc.get("picked_day", -99)) < int(_cr("pickpocket").get("cooldown_days", 5)):
		return "They're keeping a hand on their purse lately."
	return ""

## {ok, reason, arrested}
static func pickpocket(player: CharacterData, npc: Dictionary) -> Dictionary:
	var why := why_not_pickpocket(player, npc)
	if why != "":
		return {"ok": false, "reason": why, "arrested": false}
	var k := _cr("pickpocket")
	var day := WorldClock.day(player)
	npc["picked_day"] = day
	_crime(player)
	if RandomManager.randf() < pickpocket_chance(player, npc):
		var coin := AdventurerManager._range(k.get("copper_per_level", [15, 40])) * maxi(1, int(npc.level))
		player.currency.add(coin)
		var got := Currency.format_copper(coin)
		if RandomManager.randf() < float(k.get("item_chance", 0.25)):
			var id := String(SocialLife._gift_for(player, npc).get("item", ""))
			var it := ItemManager.get_item(id)
			if it and not it is Equipment:
				player.add_to_pack(it, 1)
				_hot(player, id)
				got += " and a %s" % it.display_name
		var seen := _witnessed(player, npc, "pickpocket", false)
		var job := Underworld.on_crime(player, "pickpocket", npc)
		return {"ok": true, "reason": "Your fingers find %s's purse: %s.%s%s" % [npc.name, got, (" " + " ".join(seen)) if not seen.is_empty() else "", job], "arrested": false}
	AdventurerManager._set_rapport(player, npc, int(k.get("victim_rapport", -12)))
	MemoryManager.add(npc, "robbed_me", "you", day, null, "", player)
	add_notoriety(player, float(k.get("notoriety_caught", 6)))
	AdventurerManager._history(npc, day, "Caught %s with a hand in their purse." % player.name)
	var seen := _witnessed(player, npc, "pickpocket", true)
	var arrested := _maybe_arrest(player, "picking %s's pocket" % npc.name)
	return {"ok": true, "reason": "%s grabs your wrist. \"Thief!\" (%d rapport)%s" % [npc.name, int(k.get("victim_rapport", -12)), (" " + " ".join(seen)) if not seen.is_empty() else ""], "arrested": arrested}

static func why_not_extort(player: CharacterData, npc: Dictionary) -> String:
	if not AdventurerManager.in_town(npc):
		return "They aren't in town."
	if not npc.has("loan_owed") and RankManager.rank_index(String(npc.get("rank", "F"))) >= RankManager.get_rank_index(player):
		return "They don't owe you, and they aren't afraid of you."
	if WorldClock.day(player) - int(npc.get("extorted_day", -99)) < int(_cr("extort").get("cooldown_days", 7)):
		return "You leaned on them only recently."
	return ""

static func extort(player: CharacterData, npc: Dictionary) -> Dictionary:
	var why := why_not_extort(player, npc)
	if why != "":
		return {"ok": false, "reason": why, "arrested": false}
	var k := _cr("extort")
	var day := WorldClock.day(player)
	npc["extorted_day"] = day
	_crime(player)
	AdventurerManager._set_rapport(player, npc, int(k.get("victim_rapport", -20)))
	if RandomManager.randf() < extort_chance(player, npc):
		var amt := AdventurerManager._range(k.get("copper_per_level", [30, 60])) * maxi(1, int(npc.level))
		var extra := ""
		if npc.has("loan_owed"):
			amt = int(round(int(npc.loan_owed.amount) * float(k.get("debt_mult", 1.3))))
			npc.erase("loan_owed")
			extra = " The debt is settled - with interest of your own choosing."
		player.currency.add(amt)
		MemoryManager.add(npc, "bullied_me", "you", day, null, "", player)
		AdventurerManager._history(npc, day, "Was shaken down by %s." % player.name)
		var seen := _witnessed(player, npc, "extort", false)
		var job := Underworld.on_crime(player, "extort", npc)
		return {"ok": true, "reason": "%s goes pale and hands over %s.%s%s%s" % [npc.name, Currency.format_copper(amt), extra, (" " + " ".join(seen)) if not seen.is_empty() else "", job], "arrested": false}
	add_notoriety(player, float(k.get("notoriety_caught", 10)))
	MemoryManager.add(npc, "bullied_me", "you", day, null, "", player)
	TownStanding.disturb(player, "hounded")
	var seen := _witnessed(player, npc, "extort", true)
	var arrested := _maybe_arrest(player, "threatening %s" % npc.name)
	return {"ok": true, "reason": "%s squares up. \"Try it.\" The whole room heard you.%s" % [npc.name, (" " + " ".join(seen)) if not seen.is_empty() else ""], "arrested": arrested}

static func banned(player: CharacterData, vendor: String) -> bool:
	return WorldClock.day(player) < int(st(player).get("bans", {}).get(vendor, -1))

## Pocket one of a vendor's goods. gear: it's a piece of equipment (index).
static func shoplift(player: CharacterData, vendor: String, item_id: String, gear_index := -1) -> Dictionary:
	if banned(player, vendor):
		return {"ok": false, "reason": "You're not welcome in here until day %d." % int(st(player).bans[vendor]), "arrested": false}
	var k := _cr("shoplift")
	var keeper := String(TownStanding.keeper("shop").get("name", "The keeper")) if vendor == "shop" else "The bazaar trader"
	_crime(player)
	if RandomManager.randf() < shoplift_chance(player, gear_index >= 0):
		var name := ""
		if gear_index >= 0:
			var gear: Array = ShopManager.vendor(player, vendor).get("gear", [])
			if gear_index >= gear.size():
				return {"ok": false, "reason": "That's already gone.", "arrested": false}
			var e = SaveManager.equipment_from_save(gear[gear_index].save)
			gear.remove_at(gear_index)
			player.inventory.add_item(e, 1)
			name = e.display_name
		else:
			var v := ShopManager.vendor(player, vendor)
			var left := int(v.get("left", {}).get(item_id, 0))
			var it := ItemManager.get_item(item_id)
			if it == null or left <= 0:
				return {"ok": false, "reason": "There's none left to take.", "arrested": false}
			v.left[item_id] = left - 1
			player.add_to_pack(it, 1)
			_hot(player, item_id)
			name = it.display_name
		var seen := _witnessed(player, {}, "shoplift", false)
		var job := Underworld.on_crime(player, "shoplift", {})
		return {"ok": true, "reason": "A %s slips into your coat. %s doesn't notice.%s%s" % [name, keeper, (" " + " ".join(seen)) if not seen.is_empty() else "", job], "arrested": false}
	add_notoriety(player, float(k.get("notoriety_caught", 8)))
	st(player).bans[vendor] = WorldClock.day(player) + int(k.get("ban_days", 7))
	var arrested := _maybe_arrest(player, "stealing from %s" % keeper)
	return {"ok": true, "reason": "\"Put that back!\" %s throws you out - you're banned until day %d." % [keeper, int(st(player).bans[vendor])], "arrested": arrested}

static func _hot(player: CharacterData, id: String) -> void:
	st(player).hot[id] = int(st(player).hot.get(id, 0)) + 1

# ------------------------------------------------------------------ jail

static func arrest_terms(player: CharacterData, why: String) -> Dictionary:
	var j: Dictionary = cfg().get("jail", {})
	var fine := int(j.get("fine_per_level", 30)) * maxi(1, player.level) + int(round(notoriety(player) * float(j.get("fine_per_notoriety", 6))))
	return {"why": why, "fine": fine, "bribe": int(round(fine * float(j.get("bribe_mult", 0.5)))), "days": AdventurerManager._range(j.get("days", [2, 4]))}

static func pending_arrest(player: CharacterData) -> Dictionary:
	return st(player).get("arrest", {})

## Resolve an arrest: "pay", "bribe" or "serve". Returns the line.
static func resolve_arrest(player: CharacterData, how: String) -> String:
	var a := pending_arrest(player)
	if a.is_empty():
		return ""
	var j: Dictionary = cfg().get("jail", {})
	st(player).erase("arrest")
	match how:
		"pay":
			if player.currency.copper >= int(a.fine):
				player.currency.subtract(int(a.fine))
				st(player).notoriety = notoriety(player) * (1.0 - float(j.get("pay_clears", 0.4)))
				return "You pay the fine (%s). The watch lets you go with a warning." % Currency.format_copper(int(a.fine))
			return _serve(player, int(a.days), "You can't pay. ")
		"bribe":
			if player.currency.copper >= int(a.bribe) and RandomManager.randf() < float(j.get("bribe_chance", 0.6)):
				player.currency.subtract(int(a.bribe))
				return "%s changes hands. The guard looks the other way - this never happened." % Currency.format_copper(int(a.bribe))
			add_notoriety(player, 3)
			return _serve(player, int(a.days) + int(j.get("failed_bribe_days", 1)), "The guard pockets nothing and adds a charge. ")
	return _serve(player, int(a.days), "")

static func _serve(player: CharacterData, days: int, pre: String) -> String:
	st(player).notoriety = notoriety(player) * (1.0 - float(cfg().get("jail", {}).get("serve_clears", 0.7)))
	WorldClock.advance(player, days, "spent in the town cells")
	return "%sYou spend %d day%s in the cells. It is now %s." % [pre, days, "" if days == 1 else "s", WorldClock.date_text(player)]

## Show the arrest choice (EncounterManager.choice) and resolve it.
static func show_arrest(parent: Node, player: CharacterData) -> String:
	var a := pending_arrest(player)
	if a.is_empty():
		return ""
	var opts: Array = []
	if player.currency.copper >= int(a.fine):
		opts.append(["pay", "Pay the fine (%s)" % Currency.format_short(int(a.fine))])
	if player.currency.copper >= int(a.bribe):
		opts.append(["bribe", "Bribe the guard (%s, risky)" % Currency.format_short(int(a.bribe))])
	opts.append(["serve", "Serve %d days" % int(a.days)])
	var pick: String = await EncounterManager.choice(parent, "The watch!", "Two guards take you by the arms for %s.\n\nFine: %s. Or %d days in the cells." % [a.why, Currency.format_copper(int(a.fine)), int(a.days)], opts)
	var line := resolve_arrest(player, pick)
	SaveManager.save_game(player)
	return line

# ------------------------------------------------------------------ fence

static func hot_value(player: CharacterData) -> int:
	var v := 0
	for id in st(player).hot:
		var it := ItemManager.get_item(String(id))
		v += int(round((it.value if it else 0) * float(cfg().get("fence", {}).get("hot_rate", 0.7)))) * mini(int(st(player).hot[id]), player.inventory.get_quantity(String(id)))
	return v

## Sell everything hot you still carry.
static func fence_all(player: CharacterData) -> Dictionary:
	var rate := minf(0.95, float(cfg().get("fence", {}).get("hot_rate", 0.7)) + Underworld.fence_bonus(player))
	var total := 0
	var n := 0
	for id in st(player).hot.keys():
		var q := mini(int(st(player).hot[id]), player.inventory.get_quantity(String(id)))
		var it := ItemManager.get_item(String(id))
		if q > 0 and it:
			player.inventory.remove_item(String(id), q)
			total += int(round(it.value * rate)) * q
			n += q
		st(player).hot.erase(id)
	if n == 0:
		return {"ok": false, "reason": "\"You've nothing I want.\""}
	player.currency.add(total)
	Underworld.gain(player, "fence")
	return {"ok": true, "reason": "The fence counts out %s for %d item%s. \"Pleasure.\"" % [Currency.format_copper(total), n, "" if n == 1 else "s"]}

static func quiet_cost(player: CharacterData) -> int:
	var f: Dictionary = cfg().get("fence", {})
	return int(int(f.get("quiet_cost_per_point", 40)) * int(f.get("quiet_points", 10)) * maxi(1, player.level / 5 + 1) * Underworld.quiet_mult(player))

## Pay the fence to make some of your record go away.
static func quiet(player: CharacterData) -> Dictionary:
	var cost := quiet_cost(player)
	if notoriety(player) <= 0.0:
		return {"ok": false, "reason": "\"Your name's clean. Keep it that way.\""}
	if player.currency.copper < cost:
		return {"ok": false, "reason": "\"Words in the right ears cost %s.\"" % Currency.format_copper(cost)}
	player.currency.subtract(cost)
	add_notoriety(player, -float(cfg().get("fence", {}).get("quiet_points", 10)))
	return {"ok": true, "reason": "Coin goes into the right pockets. The watch has other things on its mind now."}

# ------------------------------------------------------------------ hunters

## Adventurers who'd come for the bounty on you.
static func hunters(player: CharacterData) -> Array:
	if not is_wanted(player) or Underworld.lying_low(player):
		return []
	var h: Dictionary = cfg().get("hunters", {})
	return AdventurerManager.active(player).filter(func(n): return String(n.status) in ["idle", "job"] and not PartyManager.is_member(player, int(n.id)) \
		and int(n.level) >= player.level + int(h.get("min_level_gap", -3)) and int(n.rapport) <= int(h.get("max_rapport", 30)) \
		and n.get("traits", []).any(func(t): return t in h.get("traits", [])))

## The hunt ended: "won", "lost" or "surrender".
static func on_hunt(player: CharacterData, outcome: String, group: Array) -> String:
	var h: Dictionary = cfg().get("hunters", {})
	var day := WorldClock.day(player)
	if outcome == "won":
		add_notoriety(player, float(h.get("resist_notoriety", 4)))
		for g in group:
			g.status = "injured"
			g.injured_until = day + AdventurerManager._range([2, 4])
			AdventurerManager._history(g, day, "Went after the bounty on %s and lost." % player.name)
		WorldClock.add_news(player, String(h.get("win_news", "Bounty hunters came for {you} and failed.")).format({"you": player.name, "place": LocationManager.get_display_name(String(DungeonStateManager.current_location))}), "rival")
		return "The hunters fall back, bloodied. The bounty on you just went up."
	var terms := arrest_terms(player, "the bounty on your head")
	var fine := mini(int(round(int(terms.fine) * float(h.get("fine_mult", 1.0)))), player.currency.copper)
	player.currency.subtract(fine)
	var banked: Dictionary = MomentumSystem.momentum_loot_accumulated
	var lost := int(int(banked.get("currency", 0)) * float(h.get("confiscate", 1.0)))
	banked.currency = int(banked.get("currency", 0)) - lost
	st(player).notoriety = notoriety(player) * (1.0 - float(cfg().get("jail", {}).get("pay_clears", 0.4)))
	for g in group:
		g.points = int(g.get("points", 0)) + 10
		AdventurerManager._history(g, day, "Brought %s in for the Guild's bounty." % player.name)
	var who := ", ".join(group.map(func(g): return String(g.name)))
	WorldClock.add_news(player, "%s brought you in for the bounty on your head." % who, "rival")
	return "%s takes you in. The fine (%s) is paid from your purse and %s of your banked loot is confiscated.%s" % [who, Currency.format_copper(fine), Currency.format_copper(lost), Underworld.lose_packages(player)]

## Weekly fade.
static func weekly(player: CharacterData) -> void:
	st(player).notoriety = notoriety(player) * Underworld.fade(player, float(cfg().get("fade_per_week", 0.85)))
	if notoriety(player) < 0.5:
		st(player).notoriety = 0.0

## BBCode block for the Guild.
static func describe(player: CharacterData) -> String:
	if notoriety(player) <= 0.0:
		return ""
	var col := "#ff6b6b" if is_wanted(player) else "#ffd166"
	return "[b]Notoriety:[/b] [color=%s]%s (%d)[/color]%s\n\n" % [col, tier_name(player), int(round(notoriety(player))), "  bounty hunters are looking for you" if is_wanted(player) else ""]

# ================================================================== NPC OUTLAWS
# Crooked adventurers rob others, lift your purse, raid your clan stash.
# Noticed crimes earn them notoriety; at warrant_at the Guild posts a
# warrant. You bring them in (expedition encounter "outlaw", or turning them
# in to the watch), or an honourable adventurer does. Brought in: the cells.

static func _nc() -> Dictionary:
	return cfg().get("npcs", {})

## Could turn crook (by temperament): greedy or cruel, never honourable.
static func is_crook_type(npc: Dictionary) -> bool:
	var t: Array = npc.get("traits", [])
	return t.any(func(x): return x in _nc().get("crook_traits", [])) and not t.any(func(x): return x in _nc().get("never_traits", []))

## Actually crooked: of those who could, only crook_share are (decided once, kept).
static func is_crook(npc: Dictionary) -> bool:
	if not is_crook_type(npc):
		return false
	if not npc.has("crook"):
		npc["crook"] = RandomManager.randf() < float(_nc().get("crook_share", 0.5))
	return bool(npc.crook)

static func npc_notoriety(npc: Dictionary) -> float:
	return float(npc.get("outlaw_notoriety", 0.0))

static func warrants(player: CharacterData) -> Array:
	if not st(player).has("warrants"):
		st(player)["warrants"] = []
	return st(player).warrants

static func warrant_for(player: CharacterData, npc: Dictionary) -> Dictionary:
	for w in warrants(player):
		if int(w.npc) == int(npc.get("id", -1)):
			return w
	return {}

static func _reward(npc: Dictionary) -> int:
	var c := _nc()
	return int(c.get("reward_per_level", 60)) * maxi(1, int(npc.level)) + int(round(npc_notoriety(npc) * float(c.get("reward_per_notoriety", 10))))

## Running counts of NPC crime in this world (for the sim and the curious).
static func _count(player: CharacterData, key: String) -> void:
	if not st(player).has("stats"):
		st(player)["stats"] = {}
	st(player).stats[key] = int(st(player).stats.get(key, 0)) + 1

static func _npc_crime(player: CharacterData, npc: Dictionary, noticed: bool, day: int) -> void:
	_count(player, "npc_crimes")
	if not noticed:
		return
	npc["outlaw_notoriety"] = npc_notoriety(npc) + float(_nc().get("notoriety_per_crime", 8))
	if warrant_for(player, npc).is_empty() and npc_notoriety(npc) >= float(_nc().get("warrant_at", 20)):
		var w := {"npc": int(npc.id), "posted": day, "reward": _reward(npc)}
		warrants(player).append(w)
		_count(player, "warrants")
		AdventurerManager._history(npc, day, "The Guild posted a warrant for them.")
		WorldClock.add_news(player, "The Guild has posted a warrant for %s: %s to whoever brings them in." % [npc.name, Currency.format_copper(int(w.reward))], "guild")
	elif not warrant_for(player, npc).is_empty():
		warrant_for(player, npc).reward = _reward(npc)

## Daily: crooks in town may strike.
static func npc_daily(player: CharacterData, day: int) -> void:
	var c := _nc()
	var town := AdventurerManager.active(player).filter(func(n): return AdventurerManager.in_town(n) and String(n.status) != "party")
	for crook in town:
		if not (is_crook(crook) or (Underworld.in_gang(player, crook) and not Underworld.is_lawful(crook))) or RandomManager.randf() >= float(c.get("crime_chance", 0.03)) * Underworld.crime_mult(player, crook):
			continue
		var kinds: Dictionary = c.get("kinds", {}).duplicate()
		var pc := Clans.player_clan(player)
		if player.has_meta("away_on_expedition") or WorldGen.is_prehistory(player) or Clans.same_clan_as_player(player, crook):
			kinds.erase("rob_you")
		if pc.is_empty() or not ClanHall.has_hall(pc) or ClanHall.stash(pc).is_empty() or Clans.same_clan_as_player(player, crook):
			kinds.erase("stash")
		if kinds.is_empty():
			continue
		var k := String(SocialLife._weighted(kinds.keys(), func(x): return float(kinds[x])))
		var noticed := RandomManager.randf() < float(c.get("notice_chance", 0.5))
		match k:
			"rob_npc":
				var marks := town.filter(func(n): return n != crook)
				if marks.is_empty():
					continue
				var mark: Dictionary = marks[RandomManager.randi() % marks.size()]
				if noticed:
					RelationsManager.change(player, mark, crook, -15, day)
					MemoryManager.add(mark, "robbed_me", MemoryManager.key_npc(crook), day)
					TemperamentManager.add_talk(player, "%s's purse went missing, and %s was seen nearby." % [TemperamentManager._first(mark), TemperamentManager._first(crook)])
				else:
					TemperamentManager.add_talk(player, "Someone lifted %s's purse last night. Nobody saw who." % TemperamentManager._first(mark))
				_npc_crime(player, crook, noticed, day)
			"rob_you":
				var take := mini(AdventurerManager._range(c.get("rob_copper_per_level", [10, 30])) * maxi(1, int(crook.level)), int(player.currency.copper * float(c.get("rob_you_max_frac", 0.1))))
				if take <= 0:
					continue
				player.currency.subtract(take)
				var see := clampf(float(c.get("you_notice_base", 0.4)) + (player.level - int(crook.level)) * float(c.get("you_notice_per_level", 0.04)), 0.05, 0.95)
				if RandomManager.randf() < see:
					MemoryManager.add(player, "robbed_me", MemoryManager.key_npc(crook), day)
					AdventurerManager._set_rapport(player, crook, -10)
					WorldClock.add_news(player, "%s lifted your purse in the Tavern (%s). You saw their face." % [crook.name, Currency.format_copper(take)], "rival")
					noticed = true
				else:
					WorldClock.add_news(player, "Your purse is %s lighter. You never felt a thing." % Currency.format_copper(take), "rival")
				_npc_crime(player, crook, noticed, day)
			"stash":
				var ids: Array = ClanHall.stash(pc).keys()
				var id := String(ids[RandomManager.randi() % ids.size()])
				ClanHall.stash(pc)[id] = int(ClanHall.stash(pc)[id]) - 1
				if int(ClanHall.stash(pc)[id]) <= 0:
					ClanHall.stash(pc).erase(id)
				Clans._log(player, pc, ("%s was seen leaving the hall with a %s from the stash." % [crook.name, Favours._item_name(id)]) if noticed else "A %s went missing from the stash." % Favours._item_name(id))
				_npc_crime(player, crook, noticed, day)

## Weekly: notoriety fades, warrants lift, honourable adventurers hunt.
static func npc_weekly(player: CharacterData, day: int) -> void:
	var c := _nc()
	for npc in AdventurerManager.active(player):
		if npc.has("outlaw_notoriety"):
			npc.outlaw_notoriety = npc_notoriety(npc) * float(c.get("fade_per_week", 0.9))
	for w in warrants(player).duplicate():
		var o := AdventurerManager.get_npc(player, int(w.npc))
		if o.is_empty() or not AdventurerManager.is_active(o):
			warrants(player).erase(w)
			continue
		if npc_notoriety(o) < float(c.get("warrant_at", 20)) / 2.0:
			warrants(player).erase(w)
			WorldClock.add_news(player, "The Guild has lifted its warrant for %s." % o.name, "guild")
			continue
		if String(o.status) == "jailed" or RandomManager.randf() >= float(c.get("npc_hunt_chance", 0.25)):
			continue
		var hunters := AdventurerManager.active(player).filter(func(h): return h != o and AdventurerManager.in_town(h) and String(h.status) == "idle" \
			and int(h.level) >= int(o.level) - 2 and h.get("traits", []).any(func(t): return t in c.get("hunter_traits", [])))
		if hunters.is_empty():
			continue
		var h: Dictionary = hunters[RandomManager.randi() % hunters.size()]
		h.points = int(h.get("points", 0)) + int(c.get("points", 15))
		RelationsManager.change(player, o, h, -20, day)
		AdventurerManager._history(h, day, "Brought in %s for the Guild's warrant." % o.name)
		_jail_npc(player, o, day, "%s brought %s in for the Guild's warrant." % [h.name, o.name])

static func _jail_npc(player: CharacterData, o: Dictionary, day: int, news: String) -> void:
	var w := warrant_for(player, o)
	warrants(player).erase(w)
	_count(player, "jailed")
	if PartyManager.is_member(player, int(o.id)):
		PartyManager.party_ids(player).erase(int(o.id))
		CompanionKit.return_all(player, o)   # your lent gear comes home
	o.status = "jailed"
	o.job = {}
	o["jailed_until"] = day + AdventurerManager._range(_nc().get("jail_days", [5, 9]))
	o.outlaw_notoriety = 0.0
	AdventurerManager._history(o, day, "Was locked in the town cells.")
	WorldClock.add_news(player, news, "guild")

## You bring them in (won the fight). Returns the line.
static func bring_in(player: CharacterData, o: Dictionary) -> String:
	var w := warrant_for(player, o)
	var reward := int(w.get("reward", _reward(o)))
	var day := WorldClock.day(player)
	player.currency.add(reward)
	GuildManager.state(player).points = int(GuildManager.state(player).points) + int(_nc().get("points", 15))
	TownStanding.st(player).help = float(TownStanding.st(player).get("help", 0.0)) + float(_nc().get("standing_help", 5))
	MemoryManager.add(o, "beat_me", "you", day)
	Reputation.deed(player, "brought_in", o)
	Underworld.lose(player, "brought_in")
	_jail_npc(player, o, day, "%s brought %s in for the Guild's warrant." % [player.name, o.name])
	return "You haul %s back to town in irons. The Guild pays %s and %d Guild Points." % [o.name, Currency.format_copper(reward), int(_nc().get("points", 15))]

## Let a wanted adventurer go (free, or for their bribe). Returns the line.
static func let_go(player: CharacterData, o: Dictionary, bribe: bool) -> String:
	var c := _nc()
	var day := WorldClock.day(player)
	if bribe:
		var amt := int(round(int(warrant_for(player, o).get("reward", _reward(o))) * float(c.get("bribe_mult", 0.7))))
		player.currency.add(amt)
		add_notoriety(player, float(c.get("bribe_notoriety", 5)))
		Reputation.deed(player, "took_bribe", o)
		Underworld.gain(player, "bribe")
		o.rapport = clampi(int(o.rapport) + 5, -100, 100)
		return "You pocket %s and look the other way. %s melts into the trees." % [Currency.format_copper(amt), o.name]
	AdventurerManager._set_rapport(player, o, int(c.get("let_go_rapport", 12)))
	MemoryManager.add(o, "helped_me", "you", day)
	Underworld.gain(player, "let_go")
	return "You let %s go. They won't forget it (+%d rapport)." % [o.name, int(c.get("let_go_rapport", 12))]

static func bribe_amount(player: CharacterData, o: Dictionary) -> int:
	return int(round(int(warrant_for(player, o).get("reward", _reward(o))) * float(_nc().get("bribe_mult", 0.7))))

## Wanted adventurers you could meet out here.
static func outlaw_candidates(player: CharacterData) -> Array:
	var out: Array = []
	for w in warrants(player):
		var o := AdventurerManager.get_npc(player, int(w.npc))
		if not o.is_empty() and String(o.status) in ["idle", "job"] and not PartyManager.is_member(player, int(o.id)):
			out.append(o)
	return out

static func turn_in_chance(player: CharacterData, o: Dictionary) -> float:
	var c := _nc()
	return clampf(float(c.get("turn_in_base", 0.55)) + (RankManager.get_rank_index(player) - RankManager.rank_index(String(o.get("rank", "F")))) * float(c.get("turn_in_per_rank", 0.08)), 0.1, 0.95)

## Tavern: point the watch at a wanted adventurer in town.
static func turn_in(player: CharacterData, o: Dictionary) -> Dictionary:
	if warrant_for(player, o).is_empty():
		return {"ok": false, "reason": "There's no warrant out for them."}
	if not AdventurerManager.in_town(o):
		return {"ok": false, "reason": "They aren't in town."}
	var c := _nc()
	var day := WorldClock.day(player)
	var friend := int(o.rapport) >= 40
	if RandomManager.randf() < turn_in_chance(player, o):
		var half := int(int(warrant_for(player, o).reward) / 2)
		player.currency.add(half)
		TownStanding.st(player).help = float(TownStanding.st(player).get("help", 0.0)) + float(c.get("standing_help", 5)) / 2.0
		AdventurerManager._set_rapport(player, o, int(c.get("betrayed_rapport", -30)) if friend else -15)
		MemoryManager.add(o, "betrayed_me" if friend else "sided_against_me", "you", day, null, "", player)
		Underworld.lose(player, "turned_in")
		Reputation.deed(player, "snitched", o)
		_jail_npc(player, o, day, "The watch dragged %s off to the cells - %s pointed them out." % [o.name, player.name])
		return {"ok": true, "reason": "You point %s out to the watch. They're dragged off to the cells; the Guild pays you half the warrant (%s).%s" % [o.name, Currency.format_copper(half), " They saw it was you." if friend else ""]}
	AdventurerManager._set_rapport(player, o, int(c.get("turn_in_fail_rapport", -15)))
	return {"ok": true, "reason": "%s spots the guards coming and is out the back door before they reach the table. They know who sent them (%d rapport)." % [o.name, int(c.get("turn_in_fail_rapport", -15))]}

## Tavern detail line.
static func describe_npc(player: CharacterData, npc: Dictionary) -> String:
	var w := warrant_for(player, npc)
	if not w.is_empty():
		return "[color=#ff6b6b][b]WANTED by the Guild[/b] - %s reward[/color]\n" % Currency.format_copper(int(w.reward))
	if String(npc.get("status", "")) == "jailed":
		return "[color=#ff9f6b]In the town cells until day %d.[/color]\n" % int(npc.get("jailed_until", 0))
	return ""

## BBCode list of warrants for the Guild.
static func describe_warrants(player: CharacterData) -> String:
	if warrants(player).is_empty():
		return ""
	var t := "[b]Guild warrants[/b]\n"
	for w in warrants(player):
		var o := AdventurerManager.get_npc(player, int(w.npc))
		t += "  [color=#ff6b6b]%s[/color] (%s-%s, Lv %d) - %s\n" % [o.get("name", "?"), o.get("rank", "?"), o.get("cls", "?"), int(o.get("level", 1)), Currency.format_copper(int(w.reward))]
	return t + "\n"
