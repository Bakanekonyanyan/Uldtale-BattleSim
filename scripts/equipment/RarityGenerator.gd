# RarityGenerator.gd
# Handles all rarity-related logic
# Responsibility: Rarity rolls, stat modifier generation, status effects

class_name RarityGenerator
extends RefCounted


const RARITY_CHANCES = {
	"common": 0.50,
	"uncommon": 0.75,
	"magic": 0.87,
	"rare": 0.94,
	"epic": 0.98,
	"legendary": 1.00
}

const RARITY_ILVL_BONUS = {
	"common": 0,
	"uncommon": 1,
	"magic": 2,
	"rare": 3,
	"epic": 5,
	"legendary": 8
}

const RARITY_COLORS = {
	"common": "white",
	"uncommon": "blue",
	"magic": "yellow",
	"rare": "yellow",
	"epic": "purple",
	"legendary": "orange"
}

# NEW: Map tier numbers to rarity names
const RARITY_TIERS = {
	"common": 0,
	"uncommon": 1,
	"magic": 2,
	"rare": 3,
	"epic": 4,
	"legendary": 5
}

# The 10 attributes an affix can raise (data/affixes.json "stats" picks which roll).
const PRIMARY_STATS = [
	Skill.AttributeTarget.VITALITY,
	Skill.AttributeTarget.STRENGTH,
	Skill.AttributeTarget.DEXTERITY,
	Skill.AttributeTarget.INTELLIGENCE,
	Skill.AttributeTarget.FAITH,
	Skill.AttributeTarget.MIND,
	Skill.AttributeTarget.ENDURANCE,
	Skill.AttributeTarget.ARCANE,
	Skill.AttributeTarget.AGILITY,
	Skill.AttributeTarget.FORTITUDE
]

# === RARITY ROLLING ===

func roll_rarity(min_rarity_tier: int = 0) -> String:
	"""
	Roll random rarity tier with optional minimum
	
	Parameters:
	- min_rarity_tier: Minimum rarity tier (0-5, where 0=common, 5=legendary)
	"""
	var roll = RandomManager.randf()
	var rarity = ""
	
	if roll < 0.50: rarity = "common"
	elif roll < 0.75: rarity = "uncommon"
	elif roll < 0.87: rarity = "magic"
	elif roll < 0.94: rarity = "rare"
	elif roll < 0.98: rarity = "epic"
	else: rarity = "legendary"
	
	# Enforce minimum rarity tier
	if min_rarity_tier > 0:
		var rolled_tier = RARITY_TIERS.get(rarity, 0)
		if rolled_tier < min_rarity_tier:
			# Upgrade to minimum tier
			rarity = _get_rarity_by_tier(min_rarity_tier)
			Log.debug("items", "RarityGenerator: Upgraded to minimum tier %d (%s)" % [min_rarity_tier, rarity])
	
	return rarity

func _get_rarity_by_tier(tier: int) -> String:
	"""Get rarity name by tier number"""
	match tier:
		0: return "common"
		1: return "uncommon"
		2: return "magic"
		3: return "rare"
		4: return "epic"
		5: return "legendary"
		_: return "common"

func get_ilvl_bonus(rarity: String) -> int:
	"""Get item level bonus for rarity"""
	return RARITY_ILVL_BONUS.get(rarity, 0)

func get_color(rarity: String) -> String:
	"""Get display color for rarity"""
	return RARITY_COLORS.get(rarity, "white")

# === MODIFIER GENERATION ===
# Rules and pools come from data/affixes.json (Content Manager: Affixes).

func _cfg() -> Dictionary:
	var d = DataRegistry.get_data("affixes")
	return d if d is Dictionary else {}

## The attributes / statuses that can roll, in file order.
func _pool(kind: String, enum_dict: Dictionary) -> Array:
	var out: Array = []
	var entries: Dictionary = _cfg().get(kind, {})
	for key in entries:
		if String(key).begins_with("_") or not entries[key].get("rolls", true):
			continue
		if enum_dict.has(String(key)):
			out.append(enum_dict[String(key)])
	return out

func generate_modifiers(rarity: String, ilvl: int) -> Dictionary:
	"""Generate all modifiers for a rarity tier"""
	var result = {
		"stat_modifiers": {},
		"secondary_modifiers": {},
		"status_effect": Skill.StatusEffect.NONE,
		"status_chance": 0.0,
		"bonus_damage": 0
	}
	var cfg = _cfg()
	var r: Dictionary = cfg.get("rarities", {}).get(rarity, {})
	if r.is_empty():
		return result
	var unique = bool(r.get("unique", false))
	var status_roll = float(r.get("status_roll", 0.0))
	# a roll is only made when the chance is between 0 and 1 (keeps rolls stable)
	var gets_status = status_roll >= 1.0 or (status_roll > 0.0 and RandomManager.randf() < status_roll)
	var count = int(r.get("stats_with_status", r.get("stats", 0))) if gets_status else int(r.get("stats", 0))
	if count > 0:
		result.stat_modifiers = _roll_stat_modifiers(count, ilvl, unique)
	if gets_status:
		result.status_effect = _roll_status_effect()
		result.status_chance = _calculate_status_chance(rarity, ilvl)
	if r.get("bonus_damage", false):
		var bd: Dictionary = cfg.get("bonus_damage", {})
		result.bonus_damage = int((float(bd.get("base", 5)) + ilvl * float(bd.get("per_ilvl", 0.5))) * (1 + RandomManager.randf() * float(bd.get("spread", 0.5))))
	result.secondary_modifiers = _roll_secondary(r, ilvl)
	return result

# === SECONDARY AFFIXES (crit chance, dodge...) ===

## {stat: fraction} - at most one secondary affix, with the rarity's secondary_chance.
## No roll is made when the chance is 0, so rarities without one stay unchanged.
func _roll_secondary(r: Dictionary, ilvl: int) -> Dictionary:
	var chance = float(r.get("secondary_chance", 0.0))
	if chance <= 0.0 or (chance < 1.0 and RandomManager.randf() >= chance):
		return {}
	var entries: Dictionary = _cfg().get("secondary", {})
	var pool: Array = []
	for key in entries:
		if not String(key).begins_with("_") and entries[key].get("rolls", true):
			pool.append(String(key))
	if pool.is_empty():
		return {}
	var stat: String = pool[RandomManager.randi() % pool.size()]
	var v: Dictionary = entries[stat].get("value", {})
	var lo = float(v.get("min_base", 0.01)) + ilvl * float(v.get("min_per_ilvl", 0.0))
	var hi = max(lo, float(v.get("max_base", 0.03)) + ilvl * float(v.get("max_per_ilvl", 0.0)))
	if v.has("cap"):
		hi = min(hi, float(v.cap))
		lo = min(lo, hi)
	return {stat: snappedf(lo + RandomManager.randf() * (hi - lo), 0.001)}

## Display label for a secondary stat ("Crit chance").
func secondary_label(stat: String) -> String:
	return String(_cfg().get("secondary", {}).get(stat, {}).get("label", stat.replace("_", " ").capitalize()))

# === STAT MODIFIERS ===

func _roll_stat_modifiers(count: int, ilvl: int, unique: bool) -> Dictionary:
	"""Roll random stat modifiers scaled by ilvl"""
	var modifiers = {}
	var available = _pool("stats", Skill.AttributeTarget)
	var sv: Dictionary = _cfg().get("stat_value", {})
	var min_base = int(sv.get("min_base", 1))
	var max_base = int(sv.get("max_base", 3))
	var min_val = max(min_base, int(min_base + ilvl * float(sv.get("min_per_ilvl", 0.15))))
	var max_val = max(max_base, int(max_base + ilvl * float(sv.get("max_per_ilvl", 0.25))))
	
	for i in range(count):
		if available.is_empty():
			break
		
		var stat_idx = RandomManager.randi() % available.size()
		var stat = available[stat_idx]
		var value = randi_range(min_val, max_val)
		
		if unique:
			available.remove_at(stat_idx)
		
		if modifiers.has(stat):
			modifiers[stat] += value
		else:
			modifiers[stat] = value
	
	return modifiers

# === STATUS EFFECTS ===

func _roll_status_effect() -> Skill.StatusEffect:
	"""Roll random status effect"""
	var effects = _pool("statuses", Skill.StatusEffect)
	if effects.is_empty():
		return Skill.StatusEffect.NONE
	return effects[RandomManager.randi() % effects.size()]

func _calculate_status_chance(rarity: String, ilvl: int) -> float:
	"""Calculate status proc chance based on rarity and ilvl"""
	var cfg = _cfg()
	var r: Dictionary = cfg.get("rarities", {}).get(rarity, {})
	var bonus: Array = r.get("status_bonus", [])
	if bonus.size() < 2:
		return 0.0
	var base = float(cfg.get("status_base", 0.10)) + ilvl * float(cfg.get("status_per_ilvl", 0.005))
	return min(float(r.get("status_cap", 1.0)), base + randf_range(float(bonus[0]), float(bonus[1])))
