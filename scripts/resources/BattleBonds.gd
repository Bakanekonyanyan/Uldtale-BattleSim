# res://scripts/resources/BattleBonds.gd
# Relationships felt in battle (data/bonds.json "battle"):
#   Cover    a companion whose rapport with you reached the cover tier
#            (Trusted) may step in front of a blow that would leave you low,
#            once a battle, taking part of it. Companions who are friends
#            cover each other the same way. Each cover is remembered:
#            rapport for you, affinity and a "saved_me" memory between them.
#   Friends  two companions who are friends (or sworn) take less damage
#            while both stand.
#   Rivals   two rivals (or feuding) hit harder trying to outdo each other.
#   Morale   each companion brings morale (rapport, temperament, grudges and
#            debts toward you, clan, apprenticeship) into the fight. It moves
#            as people fall; it changes their damage and whether they'll
#            cover you, and a Breaking companion may run for town.
#   Lines    companions and foes speak from what they remember of you.
# Only the player's own battles: headless NPC fights have no party.
# State: metas "bb_*" on the heroes, set by setup() when a battle starts.
class_name BattleBonds
extends RefCounted

static func cfg() -> Dictionary:
	var d = DataRegistry.get_data("bonds")
	return d.get("battle", {}) if d is Dictionary else {}

static func clear(c: CharacterData) -> void:
	for k in c.get_meta_list():
		if String(k).begins_with("bb_"):
			c.remove_meta(k)

## Read the party's bonds into metas. Called by BattleRules when a battle starts.
static func setup(ctx: BattleContext) -> void:
	for h in ctx.get_heroes():
		clear(h)
	var player := ctx.player
	if player == null or not player.is_player or not bool(cfg().get("enabled", true)):
		return
	var npcs := {}
	for h in ctx.get_heroes():
		if h == player:
			continue
		var n: Dictionary = PartyManager.npc_of(h, player)
		if not n.is_empty():
			npcs[h] = n
	var cover_tier := int(cfg().get("cover", {}).get("tier", 1))
	for h in npcs:
		if BondManager.tier_reached(npcs[h]) >= cover_tier:
			h.set_meta("bb_covers_player", true)
		h.set_meta("bb_morale", base_morale(player, npcs[h], ctx.is_boss_battle))
		h.set_meta("bb_tier", morale_tier(h).get("name", ""))
	var hs: Array = npcs.keys()
	for i in hs.size():
		for j in range(i + 1, hs.size()):
			var st := RelationsManager.status(player, npcs[hs[i]], npcs[hs[j]])
			var key := "bb_friends" if st in ["friends", "sworn"] else ("bb_rivals" if st in ["rivals", "feud"] else "")
			if key == "":
				continue
			for pair in [[hs[i], hs[j]], [hs[j], hs[i]]]:
				var list: Array = pair[0].get_meta(key, [])
				list.append(weakref(pair[1]))
				pair[0].set_meta(key, list)

static func _standing(c: CharacterData, key: String) -> Array:
	var out: Array = []
	for r in c.get_meta(key, []):
		var p = r.get_ref() if r is WeakRef else null
		if p is CharacterData and p.is_alive():
			out.append(p)
	return out

## Damage multiplier from bonds (BattleFormulas, via ClassMechanic.damage_mult).
static func damage_mult(attacker: CharacterData, target: CharacterData) -> float:
	var v := 1.0
	if attacker and attacker.has_meta("bb_morale"):
		v *= 1.0 + float(morale_tier(attacker).get("damage", 0.0))
	if attacker and attacker.has_meta("bb_rivals") and not _standing(attacker, "bb_rivals").is_empty():
		v *= 1.0 + float(cfg().get("rival_damage", 0.06))
	if target and target.has_meta("bb_friends") and not _standing(target, "bb_friends").is_empty():
		v *= 1.0 - float(cfg().get("friend_guard", 0.06))
	return v

## A single blow is about to land on `target`: a companion may cover it.
## Returns {"damage", "message"}.
static func cover(attacker: CharacterData, target: CharacterData, damage: int) -> Dictionary:
	var out := {"damage": damage, "message": ""}
	var b = Summons.ctx()
	if b == null or target == null or damage <= 0 or not BattleFormulas.is_hero_side(target):
		return out
	var cc: Dictionary = cfg().get("cover", {})
	var left := float(target.current_hp - damage) / maxf(1.0, float(target.max_hp))
	if left >= float(cc.get("below", 0.35)):
		return out
	var who: CharacterData = null
	for h in b.get_living_heroes():
		if h == target or h.has_meta("bb_covered") or Summons.is_summon(h):
			continue
		var for_player: bool = target == b.player and h.has_meta("bb_covers_player")
		var for_friend: bool = target in _standing(h, "bb_friends")
		if (for_player or for_friend) and h.current_hp > damage and morale(h) >= float(cc.get("cover_min", 30)):
			who = h
			break
	if who == null or RandomManager.randf() >= cover_chance(who):
		return out
	who.set_meta("bb_covered", true)   # once a battle
	var taken := int(round(damage * float(cc.get("share", 0.7))))
	who.take_damage(taken, attacker)
	out.damage = 0
	out.message = "[color=#7bd389]%s throws themself in front of the blow meant for %s (takes %d)![/color]" % [who.name, target.name, taken]
	_remember(b.player, who, target)
	if target.has_meta("bb_morale"):
		shift(target, float(_mc().get("events", {}).get("covered", 10)))
	ClassMechanic.peak(who, "cover")   # a sacrifice fills the Link gauge too
	return out

## The cover is remembered: rapport (you were saved), or affinity and a
## memory between two companions.
static func _remember(player: CharacterData, who: CharacterData, saved: CharacterData) -> void:
	if player == null or not player.is_player:
		return
	var n: Dictionary = PartyManager.npc_of(who, player)
	if n.is_empty():
		return
	var cc: Dictionary = cfg().get("cover", {})
	var day := WorldClock.day(player)
	if saved == player:
		AdventurerManager._set_rapport(player, n, int(cc.get("rapport", 3)))
		MemoryManager.add(player, "saved_me", MemoryManager.key_npc(n), day)
		TemperamentManager.add_talk(player, "%s took a blow meant for %s down in the dungeon." % [TemperamentManager._first(n), player.name.get_slice(" ", 0)])
	else:
		var m: Dictionary = PartyManager.npc_of(saved, player)
		if not m.is_empty():
			RelationsManager.change(player, m, n, int(cc.get("affinity", 6)), day)
			MemoryManager.add(m, "saved_me", MemoryManager.key_npc(n), day)

# ================================================================== MORALE

static func _mc() -> Dictionary:
	return cfg().get("morale", {})

## The morale (0-100) a companion brings into a battle.
static func base_morale(player: CharacterData, n: Dictionary, boss := false) -> float:
	var m := _mc()
	var v: float
	if PartyManager.is_hired(n):
		v = float(m.get("hired", 55))   # paid to be here: rapport matters less
	else:
		v = float(m.get("base", 50)) + int(n.get("rapport", 0)) * float(m.get("per_rapport", 0.4))
	for t in n.get("traits", []):
		v += float(m.get("traits", {}).get(t, 0))
		if boss:
			v += float(m.get("boss_traits", {}).get(t, 0))
	var grudge := 0.0
	var seen := {}
	for mem in MemoryManager.about_of(n, "you"):
		var k := String(mem.get("kind", ""))
		if seen.has(k) or mem.has("heard_from"):
			continue
		seen[k] = true
		if k in m.get("grudges", []):
			grudge += float(m.get("grudge", -20))
		elif k in m.get("debts", []):
			v += float(m.get("debt", 8))
	v += maxf(grudge, float(m.get("grudge_cap", -40)))
	if Clans.same_clan_as_player(player, n):
		v += float(m.get("clan", 10))
	if Mentoring.is_apprentice(player, n):
		v += float(m.get("apprentice", 10))
	return clampf(v, 0.0, 100.0)

static func morale(h: CharacterData) -> float:
	return float(h.get_meta("bb_morale", 50.0)) if h else 50.0

static func morale_tier(h: CharacterData) -> Dictionary:
	var best := {}
	for t in _mc().get("tiers", []):
		if morale(h) >= float(t.get("at", 0)):
			best = t
	return best

static func cover_chance(h: CharacterData) -> float:
	var cc: Dictionary = cfg().get("cover", {})
	var c := float(cc.get("chance", 0.5)) + (morale(h) - 50.0) * float(cc.get("cover_per_point", 0.005))
	if String(h.get_meta("order", "")) == "protect":
		c += float(cc.get("protect_bonus", 0.25))
	return clampf(c, 0.0, 1.0)

## Move a companion's morale. Returns a log line if their tier changed.
static func shift(h: CharacterData, d: float) -> String:
	if h == null or not h.has_meta("bb_morale") or d == 0.0:
		return ""
	var before := String(h.get_meta("bb_tier", ""))
	h.set_meta("bb_morale", clampf(morale(h) + d, 0.0, 100.0))
	var now := String(morale_tier(h).get("name", ""))
	h.set_meta("bb_tier", now)
	if now == before:
		return ""
	var ln: Dictionary = cfg().get("lines", {})
	var key: String = {"Inspired": "tier_inspired", "Shaken": "tier_shaken", "Breaking": "tier_breaking"}.get(now, "tier_up")
	if now == "Shaken" and d > 0.0:
		key = "tier_up"
	return String(ln.get(key, "{name}: " + now)).format({"name": h.name})

static func _companions(ctx: BattleContext) -> Array:
	return ctx.allies.filter(func(h): return h.has_meta("bb_morale") and h.is_alive())

## After each turn: who fell (morale moves), and who breaks and runs.
## Returns {"log": [lines], "fled": [heroes]}.
static func after_turn(ctx: BattleContext) -> Dictionary:
	var out := {"log": [], "fled": []}
	if ctx == null or ctx.player == null or not ctx.player.is_player:
		return out
	var ev: Dictionary = _mc().get("events", {})
	for dead in ctx.get_heroes() + ctx.enemies:
		if dead.is_alive() or dead.has_meta("bb_down_seen"):
			continue
		dead.set_meta("bb_down_seen", true)
		for h in _companions(ctx):
			if h == dead:
				continue
			var d := 0.0
			if dead == ctx.player:
				d = float(ev.get("you_down", -25))
			elif ctx.is_hero(dead):
				d = float(ev.get("ally_down", -10))
				if dead in h.get_meta("bb_friends", []).map(func(r): return r.get_ref()):
					d += float(ev.get("friend_down", -10))
				elif dead in h.get_meta("bb_rivals", []).map(func(r): return r.get_ref()):
					d = float(ev.get("rival_down", 3))
			else:
				d = float(ev.get("boss_down", 15)) if dead.character_class.begins_with("King") else float(ev.get("enemy_down", 4))
			var line := shift(h, d)
			if line != "":
				out.log.append(line)
	if ctx.get_living_enemies().is_empty():
		return out
	for h in _companions(ctx):
		if String(h.get_meta("bb_tier", "")) == "Breaking" and float(h.current_hp) / maxf(1.0, h.max_hp) < float(_mc().get("flee_hp", 0.4)) \
				and RandomManager.randf() < float(_mc().get("flee_chance", 0.4)):
			h.set_meta("bb_fled", true)
			out.fled.append(h)
			out.log.append(String(cfg().get("lines", {}).get("flee", "{name} runs!")).format({"name": h.name}))
			var ids: Array = ctx.get_meta("bb_fled_ids", [])
			if h.has_meta("npc_id"):
				ids.append(int(h.get_meta("npc_id")))
			ctx.set_meta("bb_fled_ids", ids)
	return out

## The battle is over: fleeing is remembered.
static func finish(ctx: BattleContext) -> Array:
	var lines: Array = []
	if ctx == null or ctx.player == null or not ctx.player.is_player:
		return lines
	var player := ctx.player
	var day := WorldClock.day(player)
	for id in ctx.get_meta("bb_fled_ids", []):
		var n := AdventurerManager.get_npc(player, int(id))
		if n.is_empty():
			continue
		MemoryManager.add(player, "abandoned_me", MemoryManager.key_npc(n), day)
		AdventurerManager._history(n, day, "Ran from a fight beside %s." % player.name)
		TemperamentManager.add_talk(player, "%s ran from a fight and left %s to it." % [TemperamentManager._first(n), player.name.get_slice(" ", 0)])
		var line := String(_mc().get("fled_news", "{name} ran.")).format({"name": n.name})
		WorldClock.add_news(player, line, "party")
		lines.append(line)
	ctx.set_meta("bb_fled_ids", [])
	return lines

## Short marker for a companion's battle card: "▲ Inspired", "▼ Shaken"...
static func morale_marker(h: CharacterData) -> String:
	var t := String(h.get_meta("bb_tier", ""))
	return {"Inspired": "▲ Inspired", "Steady": "Steady", "Shaken": "▼ Shaken", "Breaking": "▼▼ Breaking"}.get(t, t)

static func morale_tooltip(h: CharacterData) -> String:
	var d := float(morale_tier(h).get("damage", 0.0))
	return "Morale %d (%s)%s. It rises as foes fall and falls as friends do.%s" % [int(round(morale(h))), String(h.get_meta("bb_tier", "")),
		(", %+d%% damage" % int(round(d * 100))) if d != 0.0 else "", " Breaking: may run at low HP." if String(h.get_meta("bb_tier", "")) == "Breaking" else ""]

## "Mira Steady, Bram Shaken" for the log at the start.
static func morale_summary(ctx: BattleContext) -> String:
	var parts: Array = []
	for h in _companions(ctx):
		parts.append("%s %s" % [h.name.get_slice(" ", 0), String(h.get_meta("bb_tier", ""))])
	return ("Morale: " + ", ".join(parts)) if not parts.is_empty() else ""

# ================================================================== LINES

static func _pick(arr: Array, you: String) -> String:
	return String(arr[RandomManager.randi() % arr.size()]).format({"you": you}) if not arr.is_empty() else ""

## What a companion says as the fight starts ("" for nothing notable).
static func companion_line(player: CharacterData, h: CharacterData) -> String:
	var n: Dictionary = PartyManager.npc_of(h, player)
	if n.is_empty():
		return ""
	var ln: Dictionary = cfg().get("lines", {}).get("companion", {})
	var you := player.name.get_slice(" ", 0)
	var kinds: Array = MemoryManager.about_of(n, "you").filter(func(m): return not m.has("heard_from")).map(func(m): return String(m.kind))
	if kinds.any(func(k): return k in _mc().get("grudges", [])):
		return _pick(ln.get("grudge", []), you)
	if kinds.any(func(k): return k in ["saved_me", "avenged_me"]):
		return _pick(ln.get("debt", []), you)
	match String(h.get_meta("bb_tier", "")):
		"Inspired":
			return _pick(ln.get("inspired", []), you)
		"Shaken", "Breaking":
			return _pick(ln.get("shaken", []), you)
	return ""

## What an adventurer facing you says, from what they remember.
static func foe_line(player: CharacterData, c: CharacterData) -> String:
	if player == null or not player.is_player or not c.has_meta("npc_id"):
		return ""
	var n := AdventurerManager.get_npc(player, int(c.get_meta("npc_id")))
	if n.is_empty():
		return ""
	var ln: Dictionary = cfg().get("lines", {})
	var kinds: Array = MemoryManager.about_of(n, "you").map(func(m): return String(m.kind))
	for k in ln.get("foe_order", []):
		if k in kinds:
			return _pick(ln.get("foe", {}).get(k, []), player.name.get_slice(" ", 0))
	return ""
