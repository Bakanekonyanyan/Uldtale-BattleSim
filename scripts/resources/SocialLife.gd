# res://scripts/resources/SocialLife.gd
# Adventurers' own social moves (data/social.json "life").
#
#   approaches  they come up to YOU: buy you a drink, give you something,
#               introduce themselves, toast your latest boss. Queued daily,
#               played as Tavern scenes when you walk in; you answer each one.
#   acts        they do the same with each other: rounds, gifts, meals.
#               The lonely seek company more; favours want returning.
#
# Favours: a drink or a gift leaves the receiver owing the giver. NPCs who
# owe you come looking for you; if you owe one and return the favour within
# return_days (a drink or a gift), it counts double.
class_name SocialLife
extends RefCounted

static func cfg() -> Dictionary:
	var d = DataRegistry.get_data("social")
	return d.get("life", {}) if d is Dictionary else {}

static func _ap() -> Dictionary:
	return cfg().get("approaches", {})

static func _kind(k: String) -> Dictionary:
	return _ap().get("kinds", {}).get(k, {})

static func _pick(a: Array):
	return a[RandomManager.randi() % a.size()] if not a.is_empty() else null

static func _traits(n: Dictionary) -> Array:
	return n.get("traits", [])

## Called by AdventurerManager.simulate_day after the relations tick.
static func daily(player: CharacterData, day: int) -> void:
	if player == null:
		return
	_npc_acts(player, day)
	Favours.daily(player, day)
	Outlaw.npc_daily(player, day)
	if day % WorldClock.days_per_week() == 0:
		Reputation.weekly(player)
		TownStanding.weekly(player, day)
		Outlaw.weekly(player)
		Outlaw.npc_weekly(player, day)
		Underworld.weekly(player, day)
		var lesson := Mentoring.weekly(player, day)
		if lesson != "":
			WorldClock.add_news(player, lesson, "adventurer")
	if not WorldGen.is_prehistory(player):
		_queue_approaches(player, day)

# ================================================================== APPROACHES

static func _queue(player: CharacterData) -> Array:
	if not player.town_state.has("approaches"):
		player.town_state["approaches"] = []
	return player.town_state.approaches

## How likely `npc` is to come over today (0..1).
static func approach_chance(player: CharacterData, npc: Dictionary) -> float:
	var a := _ap()
	var r := int(npc.get("rapport", 0))
	if r < -10 or not MemoryManager.grudge(npc).is_empty():
		return 0.0
	var c := float(a.get("base_chance", 0.02)) + maxi(0, r) * float(a.get("per_rapport", 0.0012))
	if int(npc.get("owes_you", 0)) > 0:
		c += float(a.get("owed_bonus", 0.12))
	if RankManager.get_rank_index(player) >= RankManager.rank_index(String(npc.get("rank", "F"))):
		c += float(a.get("fame_bonus", 0.02))
	for t in _traits(npc):
		c *= float(a.get("trait_mult", {}).get(t, 1.0))
	if Clans.same_clan_as_player(player, npc):
		c *= float(a.get("clan_mult", 1.5))
	return clampf(c, 0.0, 0.9)

## Which kind of approach `npc` would make now ("" = none fits).
static func pick_kind(player: CharacterData, npc: Dictionary, day: int) -> String:
	var r := int(npc.get("rapport", 0))
	var opts: Array = []
	var intro := _kind("introduce")
	if r <= int(intro.get("max_rapport", 9)) and int(npc.get("chats", 0)) == 0:
		opts.append(["introduce", float(intro.get("weight", 3))])
	var dk := _kind("drink")
	if r >= int(dk.get("min_rapport", -5)):
		opts.append(["drink", float(dk.get("weight", 5)) * (2.0 if int(npc.get("owes_you", 0)) > 0 else 1.0)])
	var gk := _kind("gift")
	var generous: bool = _traits(npc).any(func(t): return t in gk.get("generous", []))
	if r >= int(gk.get("min_rapport", 20)) or (generous and r >= int(gk.get("generous_min", 8))) or int(npc.get("owes_you", 0)) > 0:
		opts.append(["gift", float(gk.get("weight", 3))])
	var tk := _kind("toast")
	var lc: Dictionary = player.town_state.get("last_clear", {})
	if not lc.is_empty() and day - int(lc.get("day", -99)) <= int(tk.get("days_after_clear", 3)) and r >= int(tk.get("min_rapport", 0)) \
			and not _queue(player).any(func(q): return String(q.kind) == "toast"):
		opts.append(["toast", float(tk.get("weight", 4))])
	if Favours.can_ask(player, npc) and not _queue(player).any(func(q): return String(q.kind) == "favour"):
		opts.append(["favour", float(Favours.cfg().get("approach_weight", 3)) * Reputation.favour_weight(player)])
	if opts.is_empty():
		return ""
	var total := 0.0
	for o in opts:
		total += float(o[1])
	var roll := RandomManager.randf() * total
	for o in opts:
		roll -= float(o[1])
		if roll <= 0.0:
			return String(o[0])
	return String(opts[-1][0])

static func _queue_approaches(player: CharacterData, day: int) -> void:
	var q := _queue(player)
	var a := _ap()
	# stale ones lapse
	for e in q.duplicate():
		if day - int(e.day) > int(a.get("expire_days", 3)) or not AdventurerManager.in_town(AdventurerManager.get_npc(player, int(e.npc))):
			q.erase(e)
	var room := mini(int(a.get("per_day", 2)), int(a.get("max_pending", 3)) - q.size())
	if room <= 0:
		return
	var town: Array = AdventurerManager.active(player).filter(func(n): return AdventurerManager.in_town(n) and not q.any(func(e): return int(e.npc) == int(n.id)))
	town.shuffle()
	var first := q.is_empty()
	for n in town:
		if room <= 0:
			break
		if RandomManager.randf() >= approach_chance(player, n):
			continue
		var k := pick_kind(player, n, day)
		if k == "":
			continue
		add_approach(player, n, k, day)
		room -= 1
	if first and not q.is_empty():
		var n0 := AdventurerManager.get_npc(player, int(q[0].npc))
		WorldClock.add_news(player, "%s is looking for you at the Tavern." % n0.get("name", "Someone"), "adventurer")

## Queue an approach (also used by Clans for invitations).
static func add_approach(player: CharacterData, npc: Dictionary, kind: String, day: int, extra := {}) -> Dictionary:
	var e := {"npc": int(npc.id), "kind": kind, "day": day}
	e.merge(extra)
	if kind == "gift" and not e.has("item"):
		e.merge(_gift_for(player, npc))
	if kind == "toast":
		e["place"] = String(player.town_state.get("last_clear", {}).get("place", "the depths"))
	if kind == "favour" and not e.has("favour") and not Favours.prepare(player, npc, e):
		return {}
	_queue(player).append(e)
	return e

## What `npc` would give you: {"item": id} or {"item": id, "gear": floor}.
static func _gift_for(player: CharacterData, npc: Dictionary) -> Dictionary:
	var gk := _kind("gift")
	var lvl := int(npc.get("level", 1))
	if int(npc.get("rapport", 0)) >= int(gk.get("gear_at", 60)) and RandomManager.randf() < float(gk.get("gear_chance", 0.25)):
		var gid := ItemManager.get_random_equipment_biased(player.character_class)
		if gid != "":
			return {"item": gid, "gear": maxi(1, int(ceil(lvl / 3.0)))}
	for pool in _ap().get("gift_pools", []):
		if lvl <= int(pool.get("max_level", 999)):
			var ids: Array = pool.get("items", []).filter(func(i): return ItemManager.get_item(String(i)) != null)
			if not ids.is_empty():
				return {"item": String(_pick(ids))}
	return {"item": "health_potion"}

static func _make_item(e: Dictionary) -> Item:
	if e.has("gear"):
		return ItemManager.create_equipment_for_floor(String(e.item), int(e.gear))
	return ItemManager.get_item(String(e.item))

## Approaches waiting for you (the NPC still in town).
static func pending(player: CharacterData) -> Array:
	if player == null:
		return []
	return _queue(player).filter(func(e): return AdventurerManager.in_town(AdventurerManager.get_npc(player, int(e.npc))))

static func _line(kind: String, npc: Dictionary, player: CharacterData, e: Dictionary) -> String:
	var lines: Array = _ap().get("lines", {}).get(kind, [])
	var item_name := ""
	if e.has("item"):
		var it := ItemManager.get_item(String(e.item)) if not e.has("gear") else null
		item_name = it.display_name if it else String(e.item).capitalize()
	var t := String(_pick(lines)) if not lines.is_empty() else "{name} comes over."
	return t.format({"name": npc.name, "cls": npc.get("cls", ""), "you": player.name, "item": item_name, "place": e.get("place", "the depths")})

## {title, text, choices: [[id, label], ...]} for one approach.
static func scene(player: CharacterData, e: Dictionary) -> Dictionary:
	var npc := AdventurerManager.get_npc(player, int(e.npc))
	if npc.is_empty():
		return {}
	if String(e.kind).begins_with("clan_"):
		return Clans.invite_scene(player, e)
	if String(e.kind) == "favour":
		return Favours.scene(player, e)
	if not e.has("text"):
		e["text"] = _line(String(e.kind), npc, player, e)
	var said := PersonalityManager.say(npc, "greeting", player)
	var text := String(e.text) + (("\n\n[i]%s[/i]" % said) if said != "" and String(e.kind) == "introduce" else "")
	var ch: Array = []
	match String(e.kind):
		"introduce":
			ch = [["welcome", "Pull up a chair"], ["brush_off", "Not now"]]
		"drink":
			ch = [["cheers", "Cheers!"]]
			if player.currency.copper >= AdventurerManager.drink_price(player):
				ch.append(["return", "Next round's on me (%s)" % Currency.format_short(AdventurerManager.drink_price(player))])
			ch.append(["snub", "Not tonight"])
		"gift":
			ch = [["thank", "Thank them"], ["give_back", "Give something back..."], ["refuse", "I can't accept this"]]
		"toast":
			ch = [["raise", "Raise your glass"]]
			if player.currency.copper >= _house_cost(player):
				ch.append(["house", "Buy the house a round (%s)" % Currency.format_short(_house_cost(player))])
	return {"title": String(npc.name), "text": text, "choices": ch}

static func _house_cost(player: CharacterData) -> int:
	var here := AdventurerManager.active(player).filter(func(n): return AdventurerManager.in_town(n)).size()
	return AdventurerManager.drink_price(player) * maxi(2, int(ceil(here / 2.0)))

static func _gain(npc: Dictionary, v, key := "drink") -> int:
	return AdventurerManager._gain(npc, AdventurerManager._rangef(v), key)

## Answer an approach. Returns {"text": String, "gift_to": npc id or -1}.
static func respond(player: CharacterData, e: Dictionary, choice: String) -> Dictionary:
	_queue(player).erase(e)
	var npc := AdventurerManager.get_npc(player, int(e.npc))
	var out := {"text": "", "gift_to": -1}
	if npc.is_empty():
		return out
	if String(e.kind).begins_with("clan_"):
		out.text = Clans.answer_invite(player, e, choice)
		return out
	if String(e.kind) == "favour":
		out.text = Favours.respond(player, e, choice)
		return out
	var day := WorldClock.day(player)
	var k := _kind(String(e.kind))
	var g := 0
	match choice:
		"welcome":
			g = _gain(npc, k.get("rapport", [2, 4]), "chat")
			var t = AdventurerManager._reveal(npc)
			out.text = "You talk until the candles gutter (+%d rapport).%s" % [g, (" %s turns out to be %s." % [npc.name, t]) if t != "" else ""]
		"brush_off":
			out.text = "%s nods and goes back to their table." % npc.name
		"cheers":
			g = _gain(npc, k.get("rapport", [3, 6]))
			out.text = "You drink with %s (+%d rapport)." % [npc.name, g]
		"return":
			player.currency.subtract(AdventurerManager.drink_price(player))
			npc.drank_day = day
			g = _gain(npc, k.get("return_rapport", [5, 9]))
			out.text = "You buy the next round. %s laughs and settles in for the night (+%d rapport)." % [npc.name, g]
		"snub":
			if _traits(npc).any(func(t): return t in k.get("proud", [])):
				g = int(k.get("snub_rapport", -3))
				out.text = "%s takes the mug back, stiffly (%d rapport)." % [npc.name, g]
			else:
				out.text = "%s shrugs. \"Another time, then.\"" % npc.name
		"thank", "give_back":
			var it := _make_item(e)
			if it:
				player.inventory.add_item(it, 1)
			g = _gain(npc, k.get("thank_rapport", [2, 4]), "gift")
			out.text = "You receive %s (+%d rapport)." % [it.display_name if it else "a gift", g]
			player.town_state["you_owe_" + str(int(npc.id))] = day
			MemoryManager.add(player, "gifted_me", MemoryManager.key_npc(npc), day)
			if choice == "give_back":
				out.gift_to = int(npc.id)
		"refuse":
			if _traits(npc).any(func(t): return t in k.get("respect", [])):
				g = int(k.get("refuse_respect", 1))
				out.text = "%s smiles and tucks it away. \"Fair enough.\" (+%d rapport)" % [npc.name, g]
			else:
				g = int(k.get("refuse_hurt", -4))
				out.text = "%s looks stung (%d rapport)." % [npc.name, g]
		"raise":
			g = _gain(npc, k.get("rapport", [2, 4]))
			out.text = "The room drinks to you. %s claps you on the back (+%d rapport)." % [npc.name, g]
		"house":
			player.currency.subtract(_house_cost(player))
			var hr := int(k.get("house_rapport", 2))
			for n in AdventurerManager.active(player).filter(func(x): return AdventurerManager.in_town(x)):
				AdventurerManager._set_rapport(player, n, hr)
			g = _gain(npc, k.get("rapport", [2, 4]))
			out.text = "You buy the whole house a round. Cheers fill the Tavern (+%d with everyone here, +%d more with %s)." % [hr, g, npc.name]
	if g != 0:
		AdventurerManager._set_rapport(player, npc, g)
	if String(e.kind) in ["drink", "gift"] and int(npc.get("owes_you", 0)) > 0:
		npc.owes_you = int(npc.owes_you) - 1
	AdventurerManager._history(npc, day, {"introduce": "Introduced themselves to %s.", "drink": "Bought %s a drink.", "gift": "Gave %s a gift.", "toast": "Toasted %s in the Tavern."}.get(String(e.kind), "Talked with %s.") % player.name)
	return out

## You bought `npc` a drink or gave them something: they owe you one; if you
## owed them, that's the favour returned.
static func on_player_favour(player: CharacterData, npc: Dictionary) -> String:
	npc["owes_you"] = mini(3, int(npc.get("owes_you", 0)) + 1)
	var key := "you_owe_" + str(int(npc.id))
	if player.town_state.has(key):
		var since := int(player.town_state[key])
		player.town_state.erase(key)
		if WorldClock.day(player) - since <= int(_ap().get("return_days", 7)):
			var b := int(_ap().get("return_bonus", 3))
			AdventurerManager._set_rapport(player, npc, b)
			return " You returned the favour (+%d)." % b
	return ""

# ================================================================== NPC ACTS

static func _acts() -> Dictionary:
	return cfg().get("acts", {})

static func _sociability(player: CharacterData, n: Dictionary) -> float:
	var w := 1.0
	for t in _traits(n):
		w *= float(_ap().get("trait_mult", {}).get(t, 1.0))
	if RelationsManager.friends(player, n).size() < int(_acts().get("want_friends", 2)):
		w *= float(_acts().get("lonely_mult", 1.5))
	return w

static func _weighted(arr: Array, weight: Callable):
	var total := 0.0
	for x in arr:
		total += float(weight.call(x))
	var roll := RandomManager.randf() * total
	for x in arr:
		roll -= float(weight.call(x))
		if roll <= 0.0:
			return x
	return arr[-1] if not arr.is_empty() else null

## Who `a` seeks out: someone they owe, a friend, a friend's friend, or a
## stranger they might get on with.
static func _target(player: CharacterData, a: Dictionary, town: Array) -> Dictionary:
	var others := town.filter(func(n): return n != a)
	if others.is_empty():
		return {}
	var owed := others.filter(func(n): return RelationsManager.owes(player, a, n))
	if not owed.is_empty():
		return owed[0]
	var roll := RandomManager.randf()
	if roll < 0.5:
		var known := others.filter(func(n): return RelationsManager.affinity(player, a, n) >= -10 and RelationsManager.affinity(player, a, n) != 0)
		if not known.is_empty():
			return _pick(known)
	if roll < 0.75:
		var fof: Array = []
		for f in RelationsManager.friends(player, a):
			for ff in RelationsManager.friends(player, f):
				if ff != a and ff in others and RelationsManager.affinity(player, a, ff) == 0:
					fof.append(ff)
		if not fof.is_empty():
			return _pick(fof)
	var best: Dictionary = _pick(others)
	for i in range(2):
		var c: Dictionary = _pick(others)
		if RelationsManager.chemistry(a, c) > RelationsManager.chemistry(a, best):
			best = c
	return best

static func _npc_acts(player: CharacterData, day: int) -> void:
	var town: Array = AdventurerManager.active(player).filter(func(n): return String(n.status) in ["idle", "injured"])
	if town.size() < 2:
		return
	var ac := _acts()
	var kinds: Dictionary = ac.get("kinds", {})
	for i in range(int(ac.get("per_day", 4))):
		var a: Dictionary = _weighted(town, func(n): return _sociability(player, n))
		var b := _target(player, a, town)
		if b.is_empty():
			continue
		var aff := RelationsManager.affinity(player, a, b)
		var chem := RelationsManager.chemistry(a, b)
		var kind := ""
		if RelationsManager.owes(player, a, b):
			kind = "repay"
		elif chem < 0 and RandomManager.randf() < float(ac.get("snub_on_clash", 0.5)):
			kind = "snub"
		else:
			var opts: Array = kinds.keys().filter(func(k): return not k in ["repay", "snub"] and aff >= int(kinds[k].get("min_aff", -100)))
			if opts.is_empty():
				continue
			kind = String(_weighted(opts, func(k): return float(kinds[k].get("weight", 1))))
		var kd: Dictionary = kinds.get(kind, {})
		var d := AdventurerManager._range(kd.get("aff", [2, 4]))
		if chem > 0 and d > 0:
			d = int(round(d * 1.3))
		RelationsManager.change(player, a, b, d, day)
		var gift := ""
		if kind == "gift":
			gift = String(_pick(ac.get("gift_names", ["a small gift"])))
			AdventurerManager._history(b, day, "Received %s from %s." % [gift, a.name])
			MemoryManager.add(b, "gifted_me", MemoryManager.key_npc(a), day)
		if kind == "repay":
			RelationsManager.set_owes(player, a, b, false)
		elif bool(kd.get("owes", false)):
			RelationsManager.set_owes(player, b, a, true)
		var ln = kd.get("line", "{a} and {b} talked.")
		var was_friend := RelationsManager.status_of(aff) in ["friends", "sworn"]
		TemperamentManager.add_talk(player, String(_pick(ln) if ln is Array else ln).format({"a": TemperamentManager._first(a), "b": TemperamentManager._first(b), "gift": gift}))
		if not was_friend and RelationsManager.status(player, a, b) in ["friends", "sworn"]:
			TemperamentManager.add_talk(player, String(ac.get("friends_line", "{a} and {b} have become fast friends.")).format({"a": TemperamentManager._first(a), "b": TemperamentManager._first(b)}))
