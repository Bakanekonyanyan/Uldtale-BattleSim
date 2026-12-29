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
		return {"ok": true, "reason": "Your fingers find %s's purse: %s.%s" % [npc.name, got, (" " + " ".join(seen)) if not seen.is_empty() else ""], "arrested": false}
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
		return {"ok": true, "reason": "%s goes pale and hands over %s.%s%s" % [npc.name, Currency.format_copper(amt), extra, (" " + " ".join(seen)) if not seen.is_empty() else ""], "arrested": false}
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
		return {"ok": true, "reason": "A %s slips into your coat. %s doesn't notice.%s" % [name, keeper, (" " + " ".join(seen)) if not seen.is_empty() else ""], "arrested": false}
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
	var rate := float(cfg().get("fence", {}).get("hot_rate", 0.7))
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
	return {"ok": true, "reason": "The fence counts out %s for %d item%s. \"Pleasure.\"" % [Currency.format_copper(total), n, "" if n == 1 else "s"]}

static func quiet_cost(player: CharacterData) -> int:
	var f: Dictionary = cfg().get("fence", {})
	return int(f.get("quiet_cost_per_point", 40)) * int(f.get("quiet_points", 10)) * maxi(1, player.level / 5 + 1)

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
	if not is_wanted(player):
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
	return "%s takes you in. The fine (%s) is paid from your purse and %s of your banked loot is confiscated." % [who, Currency.format_copper(fine), Currency.format_copper(lost)]

## Weekly fade.
static func weekly(player: CharacterData) -> void:
	st(player).notoriety = notoriety(player) * float(cfg().get("fade_per_week", 0.85))
	if notoriety(player) < 0.5:
		st(player).notoriety = 0.0

## BBCode block for the Guild.
static func describe(player: CharacterData) -> String:
	if notoriety(player) <= 0.0:
		return ""
	var col := "#ff6b6b" if is_wanted(player) else "#ffd166"
	return "[b]Notoriety:[/b] [color=%s]%s (%d)[/color]%s\n\n" % [col, tier_name(player), int(round(notoriety(player))), "  bounty hunters are looking for you" if is_wanted(player) else ""]
