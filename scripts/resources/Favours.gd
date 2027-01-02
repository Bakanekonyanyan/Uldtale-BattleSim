# res://scripts/resources/Favours.gd
# Adventurers asking YOU for help (data/social.json "favours").
#
# Once they trust you a little (rapport), an adventurer may come to you in
# the Tavern with a favour (a SocialLife approach). Accepting is a promise:
#   loan    lend them coin now; they repay by the due day with a little extra
#           - or late, or never, depending on temperament
#   item    they need something for their next job; hand it over by the due
#           day (Get involved...) and they pay you back above its value
#   word    have a word with their rival: a chance (your rapport with the
#           rival); success softens the feud, failure sours the rival on you
#   search  a friend of theirs is out on a job; look in on them when an
#           expedition takes you there before the due day
# Kept promises earn rapport (and a memory); broken ones cost it.
class_name Favours
extends RefCounted

static func cfg() -> Dictionary:
	var d = DataRegistry.get_data("social")
	return d.get("favours", {}) if d is Dictionary else {}

static func _k(kind: String) -> Dictionary:
	return cfg().get("kinds", {}).get(kind, {})

static func active(player: CharacterData) -> Array:
	if not player.town_state.has("favours"):
		player.town_state["favours"] = []
	return player.town_state.favours

static func of_npc(player: CharacterData, npc: Dictionary) -> Dictionary:
	for f in active(player):
		if int(f.npc) == int(npc.get("id", -1)):
			return f
	return {}

## Would `npc` ask you a favour now?
static func can_ask(player: CharacterData, npc: Dictionary) -> bool:
	return int(npc.get("rapport", 0)) >= int(cfg().get("min_rapport", 10)) and of_npc(player, npc).is_empty() \
		and active(player).size() < int(cfg().get("max_active", 3)) and not npc.has("loan_owed")

## Fill in an approach with a favour `npc` could ask. False if none fits.
static func prepare(player: CharacterData, npc: Dictionary, e: Dictionary) -> bool:
	var day := WorldClock.day(player)
	var opts: Array = []
	for k in cfg().get("kinds", {}):
		if _fits(player, npc, k):
			opts.append(k)
	if opts.is_empty():
		return false
	var k: String = SocialLife._weighted(opts, func(x): return float(_k(x).get("weight", 1)))
	var kd := _k(k)
	e["favour"] = k
	e["due"] = day + AdventurerManager._range(kd.get("days", [5, 8]))
	match k:
		"loan":
			e["amount"] = AdventurerManager._range(kd.get("copper_per_level", [15, 30])) * maxi(1, int(npc.get("level", 1)))
		"item":
			e["item"] = String(SocialLife._gift_for(player, npc).get("item", "health_potion"))
			if ItemManager.get_item(String(e.item)) == null or ItemManager.get_item(String(e.item)) is Equipment:
				e["item"] = "health_potion"
		"word":
			var rv: Array = RelationsManager.rivals(player, npc).filter(func(r): return AdventurerManager.in_town(r))
			e["rival"] = int(rv[0].id)
		"search":
			var fr: Array = RelationsManager.friends(player, npc).filter(func(f): return String(f.status) == "job" and String(f.get("job", {}).get("location", "")) != "")
			e["friend"] = int(fr[0].id)
			e["location"] = String(fr[0].job.location)
	return true

static func _fits(player: CharacterData, npc: Dictionary, k: String) -> bool:
	match k:
		"word":
			return RelationsManager.rivals(player, npc).any(func(r): return AdventurerManager.in_town(r))
		"search":
			return RelationsManager.friends(player, npc).any(func(f): return String(f.status) == "job" and String(f.get("job", {}).get("location", "")) != "")
		"loan":
			return player.currency.copper > 0
	return true

static func _item_name(id: String) -> String:
	var it := ItemManager.get_item(id)
	return it.display_name if it else id.capitalize()

static func _fmt(player: CharacterData, npc: Dictionary, e: Dictionary, text: String) -> String:
	return text.format({"name": npc.get("name", "?"), "amount": Currency.format_copper(int(e.get("amount", 0))), "due": int(e.get("due", 0)),
		"item": _item_name(String(e.get("item", ""))), "rival": AdventurerManager.get_npc(player, int(e.get("rival", -1))).get("name", "?"),
		"friend": AdventurerManager.get_npc(player, int(e.get("friend", -1))).get("name", "?"),
		"location": LocationManager.get_display_name(String(e.get("location", ""))) if String(e.get("location", "")) != "" else "the wilds"})

static func scene(player: CharacterData, e: Dictionary) -> Dictionary:
	var npc := AdventurerManager.get_npc(player, int(e.npc))
	if npc.is_empty() or not e.has("favour"):
		return {}
	var lines: Array = cfg().get("lines", {}).get(String(e.favour), ["{name} needs a favour."])
	if not e.has("text"):
		e["text"] = _fmt(player, npc, e, String(SocialLife._pick(lines)))
	var ch: Array = []
	match String(e.favour):
		"loan":
			if player.currency.copper >= int(e.amount):
				ch.append(["accept", "Lend %s" % Currency.format_short(int(e.amount))])
		"item":
			if player.inventory.get_quantity(String(e.item)) > 0:
				ch.append(["give_now", "Here, take mine"])
			ch.append(["accept", "I'll find one"])
		"word":
			ch.append(["accept", "I'll talk to them (about %d%%)" % int(round(word_chance(player, e) * 100))])
		"search":
			ch.append(["accept", "I'll look for them"])
	ch.append(["decline", "Sorry, I can't"])
	return {"title": "%s asks a favour" % npc.name, "text": String(e.text), "choices": ch}

static func word_chance(player: CharacterData, e: Dictionary) -> float:
	var rival := AdventurerManager.get_npc(player, int(e.get("rival", -1)))
	var kd := _k("word")
	return clampf(float(kd.get("base", 0.35)) + int(rival.get("rapport", 0)) / float(kd.get("rapport_div", 200)), 0.05, 0.95)

## Answer a favour approach. Returns the line to show.
static func respond(player: CharacterData, e: Dictionary, choice: String) -> String:
	var npc := AdventurerManager.get_npc(player, int(e.npc))
	if npc.is_empty():
		return ""
	var day := WorldClock.day(player)
	var c := cfg()
	if choice == "decline":
		var d := int(c.get("proud_decline", -3)) if npc.get("traits", []).any(func(t): return t in c.get("proud", [])) else int(c.get("decline_rapport", -1))
		AdventurerManager._set_rapport(player, npc, d)
		return "%s nods stiffly. \"Right. Forget I asked.\" (%d rapport)" % [npc.name, d]
	AdventurerManager._set_rapport(player, npc, int(c.get("accept_rapport", 2)))
	var f := {"npc": int(npc.id), "kind": String(e.favour), "due": int(e.due), "since": day}
	for k in ["amount", "item", "rival", "friend", "location"]:
		if e.has(k):
			f[k] = e[k]
	match String(e.favour):
		"loan":
			player.currency.subtract(int(e.amount))
			npc["loan_owed"] = {"amount": int(round(int(e.amount) * (1.0 + float(_k("loan").get("interest", 0.2))))), "due": int(e.due), "tries": 0}
			AdventurerManager._history(npc, day, "Borrowed %s from %s." % [Currency.format_copper(int(e.amount)), player.name])
			Reputation.deed(player, "lent", npc)
			return "You count out %s. %s clasps your hand. \"Day %d. You have my word.\"" % [Currency.format_copper(int(e.amount)), npc.name, int(e.due)]
		"item":
			if choice == "give_now":
				player.inventory.remove_item(String(e.item), 1)
				return _kept(player, npc, f)
			active(player).append(f)
			return "\"Thank you. Day %d - don't forget.\" (Hand it over through Get involved...)" % int(e.due)
		"word":
			return _word(player, npc, f)
		"search":
			active(player).append(f)
			return "\"Thank you. Truly.\" Your next expedition to %s will find them, if you go before day %d." % [LocationManager.get_display_name(String(f.location)), int(f.due)]
	return ""

static func _word(player: CharacterData, npc: Dictionary, f: Dictionary) -> String:
	var rival := AdventurerManager.get_npc(player, int(f.rival))
	var kd := _k("word")
	var day := WorldClock.day(player)
	if RandomManager.randf() < word_chance(player, f):
		RelationsManager.change(player, npc, rival, int(kd.get("success_aff", 15)), day)
		AdventurerManager._set_rapport(player, npc, int(kd.get("success_rapport", 6)))
		MemoryManager.add(npc, "helped_me", "you", day)
		AdventurerManager._history(npc, day, "%s talked %s round." % [player.name, rival.name])
		TemperamentManager.add_talk(player, "%s and %s shared a table tonight, stiffly, after %s had a word." % [TemperamentManager._first(npc), TemperamentManager._first(rival), player.name])
		return "You sit down with %s. It takes a while, but they agree to let it rest. %s is grateful (+%d rapport)." % [rival.name, npc.name, int(kd.get("success_rapport", 6))]
	AdventurerManager._set_rapport(player, rival, int(kd.get("rival_fail_rapport", -4)))
	return "%s hears you out, then tells you to mind your own business (%d rapport with them). %s thanks you for trying." % [rival.name, int(kd.get("rival_fail_rapport", -4)), npc.name]

## A promise kept: thanks, payment, memory.
static func _kept(player: CharacterData, npc: Dictionary, f: Dictionary) -> String:
	active(player).erase(f)
	var day := WorldClock.day(player)
	var kd := _k(String(f.kind))
	var g := int(kd.get("rapport", 6))
	AdventurerManager._set_rapport(player, npc, g)
	MemoryManager.add(npc, "helped_me", "you", day)
	if String(f.kind) == "search":
		Reputation.deed(player, "rescued", npc, LocationManager.get_display_name(String(f.get("location", ""))))
	else:
		Reputation.deed(player, "kept_promise", npc)
	var extra := ""
	if String(f.kind) == "item":
		var it := ItemManager.get_item(String(f.item))
		var pay := int(round((it.value if it else 50) * float(kd.get("pay_mult", 1.5))))
		player.currency.add(pay)
		extra = " They press %s into your hand." % Currency.format_copper(pay)
		AdventurerManager._history(npc, day, "%s found them a %s." % [player.name, _item_name(String(f.item))])
	return "%s beams. \"You came through.\" (+%d rapport)%s" % [npc.name, g, extra]

static func _broken(player: CharacterData, npc: Dictionary, f: Dictionary, why: String) -> void:
	active(player).erase(f)
	var d := int(cfg().get("fail_rapport", -8))
	AdventurerManager._set_rapport(player, npc, d)
	AdventurerManager._history(npc, WorldClock.day(player), "%s let them down." % player.name)
	Reputation.deed(player, "broke_promise", npc)
	WorldClock.add_news(player, "%s %s (%d rapport)." % [npc.name, why, d], "adventurer")

# ------------------------------------------------------------------ hand-ins

static func can_hand_over(player: CharacterData, npc: Dictionary) -> bool:
	var f := of_npc(player, npc)
	return not f.is_empty() and String(f.kind) == "item" and player.inventory.get_quantity(String(f.item)) > 0

static func hand_over(player: CharacterData, npc: Dictionary) -> Dictionary:
	if not can_hand_over(player, npc):
		return {"ok": false, "reason": "You don't have it."}
	var f := of_npc(player, npc)
	player.inventory.remove_item(String(f.item), 1)
	return {"ok": true, "reason": _kept(player, npc, f)}

## An expedition to `location` ended: any friend you promised to look for is found.
static func on_expedition(player: CharacterData, location: String) -> Array:
	var lines: Array = []
	for f in active(player).duplicate():
		if String(f.kind) != "search" or String(f.location) != location:
			continue
		var npc := AdventurerManager.get_npc(player, int(f.npc))
		var friend := AdventurerManager.get_npc(player, int(f.friend))
		if npc.is_empty():
			active(player).erase(f)
			continue
		var day := WorldClock.day(player)
		if not friend.is_empty():
			AdventurerManager._set_rapport(player, friend, int(_k("search").get("friend_rapport", 8)))
			MemoryManager.add(friend, "helped_me", "you", day)
			AdventurerManager._history(friend, day, "%s found them in %s, at %s's asking." % [player.name, LocationManager.get_display_name(location), npc.name])
		var t := _kept(player, npc, f)
		WorldClock.add_news(player, "You found %s in %s and sent word to %s." % [friend.get("name", "them"), LocationManager.get_display_name(location), npc.name], "adventurer")
		lines.append(t)
	return lines

# ------------------------------------------------------------------ daily

## Loans fall due; promises run out.
static func daily(player: CharacterData, day: int) -> void:
	for f in active(player).duplicate():
		var npc := AdventurerManager.get_npc(player, int(f.npc))
		if npc.is_empty() or not AdventurerManager.is_active(npc):
			active(player).erase(f)
		elif day > int(f.due) and not (String(f.kind) == "search" and player.has_meta("away_on_expedition")):
			_broken(player, npc, f, "is disappointed: you never came through on your promise" if String(f.kind) == "item" else "heard nothing from you about their friend")
	var kd := _k("loan")
	for npc in AdventurerManager.active(player):
		if not npc.has("loan_owed") or day < int(npc.loan_owed.due) or not AdventurerManager.in_town(npc):
			continue
		var lo: Dictionary = npc.loan_owed
		var ch := float(kd.get("repay_chance", 0.75)) * (0.5 if int(lo.tries) > 0 else 1.0) * Reputation.repay_mult(player)
		for t in npc.get("traits", []):
			ch *= float(kd.get("trait_repay", {}).get(t, 1.0))
		if RandomManager.randf() < ch:
			player.currency.add(int(lo.amount))
			npc.erase("loan_owed")
			AdventurerManager._set_rapport(player, npc, int(kd.get("repaid_rapport", 6)))
			AdventurerManager._history(npc, day, "Paid %s back." % player.name)
			WorldClock.add_news(player, "%s paid back your loan: %s%s." % [npc.name, Currency.format_copper(int(lo.amount)), " (late)" if int(lo.tries) > 0 else ""], "adventurer")
			continue
		lo.tries = int(lo.tries) + 1
		lo.due = day + 7
		if int(lo.tries) > int(kd.get("late_tries", 3)):
			npc.erase("loan_owed")
			MemoryManager.add(player, "robbed_me", MemoryManager.key_npc(npc), day)
			WorldClock.add_news(player, "%s never paid you back. That money is gone." % npc.name, "rival")
		elif int(lo.tries) == 1:
			WorldClock.add_news(player, "%s missed the day they promised to pay you back." % npc.name, "adventurer")

# ------------------------------------------------------------------ late debts

static func _press() -> Dictionary:
	return cfg().get("press", {})

## "" if you can press `npc` for your money now, else why not ("-": no debt).
static func why_not_press(player: CharacterData, npc: Dictionary) -> String:
	if not npc.has("loan_owed"):
		return "-"
	if int(npc.loan_owed.get("tries", 0)) < 1:
		return "They aren't late yet (due day %d)." % int(npc.loan_owed.due)
	if WorldClock.day(player) - int(npc.loan_owed.get("pressed", -99)) < int(_press().get("cooldown_days", 3)):
		return "You pressed them only recently."
	return ""

static func press_chance(player: CharacterData, npc: Dictionary) -> float:
	var pr := _press()
	var ch := float(pr.get("base", 0.5))
	for t in npc.get("traits", []):
		ch *= float(pr.get("trait_mult", {}).get(t, 1.0))
	if RankManager.get_rank_index(player) > RankManager.rank_index(String(npc.get("rank", "F"))):
		ch += float(pr.get("rank_bonus", 0.1))
	ch += Reputation.press_bonus(player)   # known to be hard on debtors
	return clampf(ch, 0.05, 0.95)

## Press a late borrower: they pay, pay half, or resent you.
static func press(player: CharacterData, npc: Dictionary) -> Dictionary:
	var why := why_not_press(player, npc)
	if why != "":
		return {"ok": false, "reason": why if why != "-" else "They don't owe you anything."}
	var pr := _press()
	var lo: Dictionary = npc.loan_owed
	var day := WorldClock.day(player)
	lo.pressed = day
	var amt := int(lo.amount)
	Reputation.deed(player, "hounded" if int(lo.get("pressed_n", 0)) >= 1 else "pressed", npc)
	lo["pressed_n"] = int(lo.get("pressed_n", 0)) + 1
	if RandomManager.randf() < press_chance(player, npc):
		player.currency.add(amt)
		npc.erase("loan_owed")
		AdventurerManager._set_rapport(player, npc, int(pr.get("paid_rapport", -2)))
		AdventurerManager._history(npc, day, "Paid %s back, after being pressed." % player.name)
		return {"ok": true, "reason": "%s winces and counts out %s. \"Fine. We're square.\" (%d rapport)" % [npc.name, Currency.format_copper(amt), int(pr.get("paid_rapport", -2))]}
	if RandomManager.randf() < float(pr.get("partial", 0.4)):
		var half := amt / 2
		player.currency.add(half)
		lo.amount = amt - half
		AdventurerManager._set_rapport(player, npc, int(pr.get("partial_rapport", -3)))
		return {"ok": true, "reason": "%s scrapes together %s. \"That's all I've got. The rest soon.\" (%d rapport)" % [npc.name, Currency.format_copper(half), int(pr.get("partial_rapport", -3))]}
	var angry: bool = npc.get("traits", []).any(func(t): return t in pr.get("angry", []))
	var d := int(pr.get("angry_rapport", -10)) if angry else int(pr.get("fail_rapport", -5))
	AdventurerManager._set_rapport(player, npc, d)
	if angry:
		TownStanding.disturb(player, "hounded")   # a scene in the Tavern
		AdventurerManager._history(npc, day, "Was hounded by %s over a debt." % player.name)
		TemperamentManager.add_talk(player, "%s was overheard cursing %s's name over a debt." % [TemperamentManager._first(npc), player.name])
		return {"ok": true, "reason": "%s's face darkens. \"You'll get it when I have it. Back off.\" (%d rapport)" % [npc.name, d]}
	return {"ok": true, "reason": "%s spreads empty hands. \"I don't have it. I'm sorry.\" (%d rapport)" % [npc.name, d]}

## Let the debt go: they're grateful.
static func forgive(player: CharacterData, npc: Dictionary) -> Dictionary:
	if not npc.has("loan_owed"):
		return {"ok": false, "reason": "They don't owe you anything."}
	var amt := int(npc.loan_owed.amount)
	npc.erase("loan_owed")
	var day := WorldClock.day(player)
	var g := int(_press().get("forgive_rapport", 8))
	AdventurerManager._set_rapport(player, npc, g)
	MemoryManager.add(npc, "helped_me", "you", day)
	AdventurerManager._history(npc, day, "%s forgave them a debt of %s." % [player.name, Currency.format_copper(amt)])
	Reputation.deed(player, "forgave", npc)
	return {"ok": true, "reason": "You tell %s to forget the %s. They're speechless, then grateful (+%d rapport)." % [npc.name, Currency.format_copper(amt), g]}

## BBCode for the Tavern details.
static func describe(player: CharacterData, npc: Dictionary) -> String:
	var t := ""
	var f := of_npc(player, npc)
	if not f.is_empty():
		var what := ""
		match String(f.kind):
			"item": what = "find them a %s" % _item_name(String(f.item))
			"search": what = "look for %s in %s" % [AdventurerManager.get_npc(player, int(f.friend)).get("name", "their friend"), LocationManager.get_display_name(String(f.location))]
		t += "[b]You promised:[/b] [color=#ffd166]%s by day %d[/color]\n" % [what, int(f.due)]
	if npc.has("loan_owed"):
		t += "[b]Owes you:[/b] %s (%s day %d)\n" % [Currency.format_copper(int(npc.loan_owed.amount)), "late - next chance" if int(npc.loan_owed.get("tries", 0)) > 0 else "due", int(npc.loan_owed.due)]
	return t
