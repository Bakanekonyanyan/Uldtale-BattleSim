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
		if (for_player or for_friend) and h.current_hp > damage:
			who = h
			break
	if who == null or RandomManager.randf() >= float(cc.get("chance", 0.5)):
		return out
	who.set_meta("bb_covered", true)   # once a battle
	var taken := int(round(damage * float(cc.get("share", 0.7))))
	who.take_damage(taken, attacker)
	out.damage = 0
	out.message = "[color=#7bd389]%s throws themself in front of the blow meant for %s (takes %d)![/color]" % [who.name, target.name, taken]
	_remember(b.player, who, target)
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
	else:
		var m: Dictionary = PartyManager.npc_of(saved, player)
		if not m.is_empty():
			RelationsManager.change(player, m, n, int(cc.get("affinity", 6)), day)
			MemoryManager.add(m, "saved_me", MemoryManager.key_npc(n), day)
