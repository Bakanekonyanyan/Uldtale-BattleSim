# res://scripts/resources/ArmorArts.gd
# Armour arts (data/armor_arts.json): passive bonuses from armour proficiency,
# for the weight most of your armour is. Tiers unlock at proficiency levels;
# NPC heroes get them by character level, enemies never.
#   damage_reduction - BattleFormulas.hit_damage (taken_mult)
#   dodge            - CharacterData.get_all_flat_bonuses (flat)
#   sp_regen/mp_regen - CombatEngine turn start (on_turn_start)
class_name ArmorArts
extends RefCounted

const WEIGHTS := ["plate", "mail", "leather", "cloth"]   # heaviest first (ties)
const SLOTS := ["head", "chest", "hands", "legs", "feet"]

static func cfg() -> Dictionary:
	var d = DataRegistry.get_data("armor_arts")
	return d if d is Dictionary else {}

static func art(weight: String) -> Dictionary:
	return cfg().get("arts", {}).get(weight, {})

## The weight most of c's armour pieces are ("" if under min_pieces of any).
static func worn_weight(c: CharacterData) -> String:
	if c == null:
		return ""
	var n := {}
	for s in SLOTS:
		var it = c.equipment.get(s)
		if it is Equipment and String(it.type) in WEIGHTS:
			n[it.type] = int(n.get(it.type, 0)) + 1
	var best := ""
	for w in WEIGHTS:
		if int(n.get(w, 0)) > int(n.get(best, 0)):
			best = w
	return best if int(n.get(best, 0)) >= int(cfg().get("settings", {}).get("min_pieces", 2)) else ""

## Proficiency level in a weight: the player's own; NPC heroes by level.
static func prof_level(c: CharacterData, weight: String) -> int:
	if c == null or not c.is_player:
		return 0
	if c.has_meta("npc_hero"):
		var lv := 1
		var tiers: Array = art(weight).get("tiers", [])
		var at: Array = cfg().get("npc_levels", [])
		for i in range(min(tiers.size(), at.size())):
			if c.level >= int(at[i]):
				lv = int(tiers[i].level)
		return lv
	return c.proficiency_manager.get_armor_proficiency_level(weight) if c.proficiency_manager else 0

## Index of the highest tier reached in `weight` at proficiency `lv` (-1 none).
static func tier_index(weight: String, lv: int) -> int:
	var idx := -1
	var tiers: Array = art(weight).get("tiers", [])
	for i in range(tiers.size()):
		if lv >= int(tiers[i].get("level", 99)):
			idx = i
	return idx

## {weight, name, tier (index), tier_name, damage_reduction, dodge, sp_regen, mp_regen} or {}.
static func active(c: CharacterData) -> Dictionary:
	if not bool(cfg().get("settings", {}).get("enabled", true)):
		return {}
	var w := worn_weight(c)
	if w == "":
		return {}
	var i := tier_index(w, prof_level(c, w))
	if i < 0:
		return {}
	var t: Dictionary = art(w).tiers[i]
	var names: Array = cfg().get("settings", {}).get("tier_names", [])
	return {"weight": w, "name": String(art(w).get("name", w)), "tier": i,
		"tier_name": String(names[i]) if i < names.size() else str(i + 1),
		"damage_reduction": float(t.get("damage_reduction", 0.0)), "dodge": float(t.get("dodge", 0.0)),
		"sp_regen": float(t.get("sp_regen", 0.0)), "mp_regen": float(t.get("mp_regen", 0.0))}

static func flat(c: CharacterData) -> Dictionary:
	var a := active(c)
	return {"dodge": a.dodge} if not a.is_empty() and a.dodge > 0.0 else {}

static func taken_mult(c: CharacterData) -> float:
	var a := active(c)
	return 1.0 - a.damage_reduction if not a.is_empty() else 1.0

## Start of c's turn: regen. Returns a log line or "".
static func on_turn_start(c: CharacterData) -> String:
	var a := active(c)
	if a.is_empty():
		return ""
	var parts: Array = []
	var sp := int(round(c.max_sp * a.sp_regen))
	var mp := int(round(c.max_mp * a.mp_regen))
	if sp > 0 and c.current_sp < c.max_sp:
		parts.append("%d SP" % c.restore_sp(sp))
	if mp > 0 and c.current_mp < c.max_mp:
		parts.append("%d MP" % c.restore_mp(mp))
	return ("%s's %s restores %s\n" % [c.name, a.name, ", ".join(parts)]) if not parts.is_empty() else ""

## What one tier does, in words ("-7% damage taken").
static func effect_text(t: Dictionary) -> String:
	var parts: Array = []
	if float(t.get("damage_reduction", 0)) > 0: parts.append("-%d%% damage taken" % int(round(float(t.damage_reduction) * 100)))
	if float(t.get("dodge", 0)) > 0: parts.append("+%d%% dodge" % int(round(float(t.dodge) * 100)))
	if float(t.get("sp_regen", 0)) > 0: parts.append("+%d%% max SP each turn" % int(round(float(t.sp_regen) * 100)))
	if float(t.get("mp_regen", 0)) > 0: parts.append("+%d%% max MP each turn" % int(round(float(t.mp_regen) * 100)))
	return ", ".join(parts)

## A proficiency level-up that reaches a tier: the news line, else "".
static func unlock_line(c: CharacterData, weight: String, new_level: int) -> String:
	var tiers: Array = art(weight).get("tiers", [])
	var names: Array = cfg().get("settings", {}).get("tier_names", [])
	for i in range(tiers.size()):
		if int(tiers[i].get("level", 0)) == new_level:
			return "%s's %s armour art %s reached %s: %s." % [c.name, weight, String(art(weight).get("name", weight)),
				String(names[i]) if i < names.size() else str(i + 1), effect_text(tiers[i])]
	return ""
