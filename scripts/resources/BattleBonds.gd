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
#   Class    bonded allies (a Trusted companion and you; two friends) feel
#            each other: a bonded ally falling makes their mechanic surge
#            and their blows hit harder (vengeance); healers heal them more;
#            a Paladin's vow guards them better; being covered surges you.
#   Echo     your apprentice may follow up your attacks.
#   Banner   clan-mates fighting together hit harder and guard better, by
#            clan rank (a gang just hits harder).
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
		if BondManager.tier_reached(npcs[h]) >= int(_cb().get("bonded_tier", 1)):
			h.set_meta("bb_bonded_player", true)
		if Mentoring.is_apprentice(player, npcs[h]):
			h.set_meta("bb_apprentice", true)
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

	_raise_banner(ctx, npcs)

static func _cb() -> Dictionary:
	return cfg().get("class_bonds", {})

## Clan banner: enough of your clan fighting together.
static func _raise_banner(ctx: BattleContext, npcs: Dictionary) -> void:
	var player := ctx.player
	var pc := Clans.player_clan(player)
	if pc.is_empty():
		return
	var mates: Array = npcs.keys().filter(func(h): return int(npcs[h].get("id", -1)) in pc.members)
	if mates.size() + 1 < int(_cb().get("banner_min", 2)):
		return
	var v := float(_cb().get("banner_base", 0.02)) + float(_cb().get("banner_per_rank", 0.02)) * ClanHall.rank_index(pc)
	for h in mates + [player]:
		h.set_meta("bb_banner", v)
		if Underworld.is_gang(pc):
			h.set_meta("bb_banner_gang", true)

## Two heroes who feel each other in battle.
static func bonded(a: CharacterData, b: CharacterData) -> bool:
	var ctx = Summons.ctx()
	if a == null or b == null or a == b or ctx == null:
		return false
	if a == ctx.player:
		return b.has_meta("bb_bonded_player")
	if b == ctx.player:
		return a.has_meta("bb_bonded_player")
	for r in a.get_meta("bb_friends", []):
		if r.get_ref() == b:
			return true
	return false

static func _surge(h: CharacterData) -> String:
	var m := ClassMechanic.of(h)
	return m.surge(h, "bond") if m and h.is_alive() else ""

## A bonded ally fell: vengeance and a surge. Returns log lines.
static func on_bonded_fell(ctx: BattleContext, dead: CharacterData) -> Array:
	var lines: Array = []
	for h in ctx.get_living_heroes():
		if Summons.is_summon(h) or not bonded(h, dead):
			continue
		var cb := _cb()
		var stacks := int(h.get_meta("bb_vengeance_n", 0))
		if stacks < int(cb.get("vengeance_cap", 2)):
			var v := float(cb.get("vengeance_class", {}).get(h.character_class, cb.get("vengeance", 0.08)))
			h.set_meta("bb_vengeance", float(h.get_meta("bb_vengeance", 0.0)) + v)
			h.set_meta("bb_vengeance_n", stacks + 1)
		var sg := _surge(h)
		lines.append("[color=#ff9f6b]%s sees %s fall - vengeance (+%d%% damage)%s.[/color]" % [h.name.get_slice(" ", 0), dead.name.get_slice(" ", 0), int(round(float(h.get_meta("bb_vengeance", 0.0)) * 100)), ("; " + sg) if sg != "" else ""])
	return lines

## Heal multiplier for a healer and their target.
static func heal_mult(healer: CharacterData, t: CharacterData) -> float:
	if healer == null or t == null or healer == t or not bonded(healer, t):
		return 1.0
	var hb: Dictionary = _cb().get("heal_bonus", {})
	return 1.0 + float(hb.get(healer.character_class, hb.get("_any", 0.0)))

## A vow between bonded heroes: the share and the ward's damage, x this.
static func vow_mult(guard: CharacterData, ward: CharacterData) -> float:
	if guard == null or not bonded(guard, ward):
		return 1.0
	return 1.0 + float(_cb().get("vow_bonus", {}).get(guard.character_class, 0.0))

## A Samurai's oath parry for a bonded ally: {cut_bonus, drawn_cut} or {}.
static func oath_parry(guard: CharacterData, ward: CharacterData) -> Dictionary:
	if guard == null or ward == null or guard == ward or not bonded(guard, ward):
		return {}
	return _cb().get("oath_parry", {}).get(guard.character_class, {})

## Your apprentice may follow up your attack on `target`. Returns the line.
static func apprentice_echo(attacker: CharacterData, target: CharacterData) -> String:
	var ctx = Summons.ctx()
	if ctx == null or attacker != ctx.player or target == null or not target.is_alive():
		return ""
	for h in ctx.allies:
		if h.has_meta("bb_apprentice") and h.is_alive() and RandomManager.randf() < float(_cb().get("echo_chance", 0.3)):
			var dmg := BattleFormulas.finalize(BattleFormulas.hit_damage(h, target, true) * float(_cb().get("echo_power", 0.5)))
			target.take_damage(dmg, h)
			return "\n[color=#9ad1ff]%s follows your lead - an echo of your strike for %d.[/color]" % [h.name.get_slice(" ", 0), dmg]
	return ""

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
	if attacker and attacker.has_meta("bb_vengeance"):
		v *= 1.0 + float(attacker.get_meta("bb_vengeance"))
	if attacker and attacker.has_meta("bb_banner"):
		v *= 1.0 + float(attacker.get_meta("bb_banner")) * (float(_cb().get("gang_banner", {}).get("damage", 1.5)) if attacker.has_meta("bb_banner_gang") else 1.0)
	if target and target.has_meta("bb_banner"):
		v *= 1.0 - float(target.get_meta("bb_banner")) * (float(_cb().get("gang_banner", {}).get("guard", 0.0)) if target.has_meta("bb_banner_gang") else 1.0)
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
	if bonded(target, who):
		var sg := _surge(target)
		if sg != "":
			out.message += " [color=#ffd166]%s.[/color]" % sg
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
		if ctx.is_hero(dead):
			out.log.append_array(on_bonded_fell(ctx, dead))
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
		# one roll a battle, the first time a Breaking companion is badly hurt
		# (a roll every turn made a cold companion all but certain to run)
		if h.has_meta("bb_flee_rolled") or String(h.get_meta("bb_tier", "")) != "Breaking" \
				or float(h.current_hp) / maxf(1.0, h.max_hp) >= float(_mc().get("flee_hp", 0.4)):
			continue
		h.set_meta("bb_flee_rolled", true)
		if RandomManager.randf() < float(_mc().get("flee_chance", 0.3)):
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

# ================================================================== AFTERMATH

static func _ac() -> Dictionary:
	return cfg().get("aftermath", {})

## Adventurers beaten in this fight whom you can spare or shame.
static func beaten_npcs(ctx: BattleContext, enc_type: String) -> Array:
	var out: Array = []
	if ctx == null or ctx.player == null or not ctx.player.is_player or not enc_type in _ac().get("types", []):
		return out
	for e in ctx.enemies:
		if e.has_meta("npc_id") and not e.is_alive():
			var n := AdventurerManager.get_npc(ctx.player, int(e.get_meta("npc_id")))
			if not n.is_empty() and not out.has(n):
				out.append(n)
	return out

static func aftermath_text(npcs: Array) -> String:
	var names: Array = npcs.map(func(n): return String(n.name))
	return String(_ac().get("text", "{names} lie beaten.")).format({"names": " and ".join(names), "lie": "lies" if names.size() == 1 else "lie"})

## You beat them: "spare", "humiliate" or "leave". Returns log lines.
static func aftermath(player: CharacterData, npcs: Array, how: String) -> Array:
	var lines: Array = []
	var day := WorldClock.day(player)
	match how:
		"spare":
			var sc: Dictionary = _ac().get("spare", {})
			for n in npcs:
				var r := int(sc.get("rapport", 10)) + (int(sc.get("honourable_bonus", 6)) if "honorable" in n.get("traits", []) else 0)
				AdventurerManager._set_rapport(player, n, r)
				MemoryManager.add(n, String(sc.get("memory", "made_peace")), "you", day, null, "", player)
				AdventurerManager._history(n, day, "Was beaten by %s - and helped up." % player.name)
				Reputation.deed(player, "spared", n)
				lines.append("You offer %s a hand up. They take it (%+d rapport)." % [n.name, r])
			lines.append_array(BondManager.react(player, "spare_foe"))
		"humiliate":
			var hc: Dictionary = _ac().get("humiliate", {})
			var total := 0
			for n in npcs:
				var coin := AdventurerManager._range(hc.get("copper_per_level", [20, 50])) * maxi(1, int(n.get("level", 1)))
				total += coin
				var r := int(hc.get("rapport", -20)) + (int(hc.get("proud_extra", -10)) if n.get("traits", []).any(func(t): return t in hc.get("proud_traits", [])) else 0)
				AdventurerManager._set_rapport(player, n, r)
				MemoryManager.add(n, String(hc.get("memory", "shamed_me")), "you", day, null, "", player)
				AdventurerManager._history(n, day, "Was beaten by %s, who took their purse." % player.name)
				Reputation.deed(player, "humiliated", n)
				lines.append("You take %s's purse while they lie there (%+d rapport)." % [n.name, r])
			player.currency.add(total)
			Outlaw.add_notoriety(player, float(hc.get("notoriety", 3)))
			lines.append("You count %s." % Currency.format_copper(total))
			lines.append_array(BondManager.react(player, "humiliate_foe"))
	return lines

# ================================================================== STEAL

static func _sc() -> Dictionary:
	return cfg().get("steal", {})

static func can_steal(c: CharacterData, target: CharacterData) -> bool:
	return target != null and target.is_alive() and not target.has_meta("bb_stolen_from") and not BattleFormulas.is_hero_side(target)

static func steal_chance(c: CharacterData, target: CharacterData) -> float:
	var s := _sc()
	var v := float(s.get("base", 0.35)) + Outlaw.skill(c) + float(s.get("class_bonus", {}).get(c.character_class, 0.0))
	if target.character_class.begins_with("King") or target.get_meta("is_boss", false):
		v -= float(s.get("boss_penalty", 0.25))
	elif target.has_meta("elite_affix"):
		v -= float(s.get("elite_penalty", 0.1))
	return clampf(v, 0.05, 0.9)

## Steal from a foe (your main action). Returns the log line.
static func steal(c: CharacterData, target: CharacterData) -> String:
	var ctx = Summons.ctx()
	if not can_steal(c, target):
		return "There's nothing more to take from %s." % (target.name if target else "them")
	target.set_meta("bb_stolen_from", true)
	if RandomManager.randf() >= steal_chance(c, target):
		return "%s grabs for %s's belt - and comes away with nothing." % [c.name.get_slice(" ", 0), target.name]
	var s := _sc()
	var player: CharacterData = ctx.player if ctx else c
	if target.has_meta("npc_id") and player.is_player:
		var n := AdventurerManager.get_npc(player, int(target.get_meta("npc_id")))
		var coin := AdventurerManager._range(s.get("npc_copper_per_level", [15, 40])) * maxi(1, target.level)
		player.currency.add(coin)
		if not n.is_empty():
			MemoryManager.add(n, "robbed_me", "you", -1, null, "", player)
			Underworld._add(player, float(s.get("npc_standing", 1)))
		return "%s lifts %s's purse mid-fight: %s." % [c.name.get_slice(" ", 0), target.name, Currency.format_copper(coin)]
	if RandomManager.randf() < float(s.get("monster_coin", 0.5)):
		var coin := AdventurerManager._range(s.get("monster_copper_per_level", [4, 12])) * maxi(1, target.level)
		player.currency.add(coin)
		return "%s snatches a pouch from %s: %s." % [c.name.get_slice(" ", 0), target.name, Currency.format_copper(coin)]
	var ids: Array = s.get("monster_items", [])
	var it: Item = ItemManager.get_item(String(ids[RandomManager.randi() % ids.size()])) if not ids.is_empty() else null
	if it == null:
		return "%s finds nothing worth taking on %s." % [c.name.get_slice(" ", 0), target.name]
	player.add_to_pack(it, 1, true)
	return "%s steals a %s from %s!" % [c.name.get_slice(" ", 0), it.display_name, target.name]
