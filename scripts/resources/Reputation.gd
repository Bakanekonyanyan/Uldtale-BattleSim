# res://scripts/resources/Reputation.gd
# Your name in town (data/social.json "reputation").
#
# Deeds move four axes - word, mercy, valour, generosity - and the people
# around the adventurer you did it to hear about it: their clan-mates and a
# few others in town shift their rapport with you (friends already follow
# through RelationsManager.ripple). Scores fade each week. What people say
# shows in the Guild (Your name in town) and the Tavern.
# Effects: newcomers' first impression of you, how often you're asked
# favours, borrowers paying up when you're known to be hard on debtors, and
# clans inviting the brave.
class_name Reputation
extends RefCounted

const AXES := ["word", "mercy", "valour", "generosity"]

static func cfg() -> Dictionary:
	var d = DataRegistry.get_data("social")
	return d.get("reputation", {}) if d is Dictionary else {}

static func scores(player: CharacterData) -> Dictionary:
	if not player.town_state.has("reputation"):
		player.town_state["reputation"] = {}
	var r: Dictionary = player.town_state.reputation
	for a in AXES:
		if not r.has(a):
			r[a] = 0.0
	return r

static func score(player: CharacterData, axis: String) -> float:
	return float(scores(player).get(axis, 0.0)) if player else 0.0

## Record a deed done to `npc` (may be {}). Returns the talk line, if any.
static func deed(player: CharacterData, kind: String, npc: Dictionary = {}, place := "") -> String:
	if player == null:
		return ""
	var c := cfg()
	var dd: Dictionary = c.get("deeds", {}).get(kind, {})
	if dd.is_empty():
		return ""
	var r := scores(player)
	var cap := float(c.get("cap", 100))
	for a in AXES:
		if dd.has(a):
			r[a] = clampf(float(r[a]) + float(dd[a]), -cap, cap)
	var sp := int(dd.get("spread", 0))
	if sp != 0 and not npc.is_empty():
		for ear in hearers(player, npc):
			ear.rapport = clampi(int(ear.rapport) + sp, -100, 100)
	var talk := String(dd.get("talk", ""))
	if talk != "" and RandomManager.randf() < float(c.get("talk_chance", 0.35)):
		talk = talk.format({"you": player.name, "name": npc.get("name", "someone"), "place": place if place != "" else "the wilds"})
		TemperamentManager.add_talk(player, talk)
		return talk
	return ""

## Who hears about a deed done to `npc`: clan-mates first, then others in
## town who aren't already their friends (friends follow via the ripple).
static func hearers(player: CharacterData, npc: Dictionary) -> Array:
	var friend_ids := RelationsManager.friends(player, npc).map(func(f): return int(f.id))
	var out: Array = []
	var c := Clans.clan_of(player, npc)
	if not c.is_empty():
		for m in Clans.members(player, c):
			if m is Dictionary and int(m.id) != int(npc.id) and not int(m.id) in friend_ids:
				out.append(m)
	var town := AdventurerManager.active(player).filter(func(n): return AdventurerManager.in_town(n) and int(n.id) != int(npc.id) and not int(n.id) in friend_ids and not n in out)
	town.shuffle()
	out.append_array(town)
	return out.slice(0, int(cfg().get("spread_max", 3)))

## Weekly fade.
static func weekly(player: CharacterData) -> void:
	var f := float(cfg().get("fade_per_week", 0.9))
	var r := scores(player)
	for a in AXES:
		r[a] = float(r[a]) * f
		if absf(float(r[a])) < 0.5:
			r[a] = 0.0

## What people say about you: [{axis, text, strong}], strongest first.
static func labels(player: CharacterData) -> Array:
	var c := cfg()
	var at := float(c.get("label_at", 10))
	var out: Array = []
	for a in AXES:
		var v := score(player, a)
		if absf(v) >= at:
			var l: Array = c.get("labels", {}).get(a, ["", ""])
			out.append({"axis": a, "value": v, "text": String(l[0] if v > 0 else l[1]), "strong": absf(v) >= float(c.get("strong_at", 30))})
	out.sort_custom(func(x, y): return absf(float(x.value)) > absf(float(y.value)))
	return out

## "People say you keep your word and are generous." / "" if nobody talks of you.
static func summary(player: CharacterData) -> String:
	var ls := labels(player)
	if ls.is_empty():
		return ""
	var bits: Array = []
	for l in ls.slice(0, 3):
		bits.append(("really " if l.strong else "") + String(l.text))
	return "People say you " + _join(bits) + "."

static func _join(bits: Array) -> String:
	if bits.size() <= 1:
		return "".join(bits)
	return ", ".join(bits.slice(0, bits.size() - 1)) + " and " + String(bits[-1])

# ------------------------------------------------------------------ effects

## A newcomer's starting rapport from your name.
static func first_impression(player: CharacterData) -> int:
	var e: Dictionary = cfg().get("effects", {}).get("first_impression", {})
	var s := 0.0
	for a in AXES:
		s += score(player, a) * float(e.get(a, 0.0))
	var m := float(e.get("max", 10))
	return int(round(clampf(s, -m, m)))

## Multiplier on how often adventurers bring you favours.
static func favour_weight(player: CharacterData) -> float:
	return maxf(0.2, 1.0 + score(player, "word") * float(cfg().get("effects", {}).get("favour_weight_word", 0.02)))

## Known to hound debtors?
static func is_hard(player: CharacterData) -> bool:
	return player != null and score(player, "mercy") <= -float(cfg().get("label_at", 10))

static func press_bonus(player: CharacterData) -> float:
	return float(cfg().get("effects", {}).get("press_bonus_hard", 0.15)) if is_hard(player) else 0.0

static func repay_mult(player: CharacterData) -> float:
	return float(cfg().get("effects", {}).get("repay_mult_hard", 1.2)) if is_hard(player) else 1.0

## Extra chance a clan invites you (or accepts you) from valour.
static func invite_bonus(player: CharacterData) -> float:
	return maxf(-0.2, score(player, "valour") * float(cfg().get("effects", {}).get("invite_valour", 0.004)))

## BBCode block for the Guild: what people say about you.
static func describe(player: CharacterData) -> String:
	var s := summary(player)
	return "[b]Your name in town[/b]\n  %s\n\n" % (s if s != "" else "[color=gray]Nobody talks about you much yet.[/color]")
