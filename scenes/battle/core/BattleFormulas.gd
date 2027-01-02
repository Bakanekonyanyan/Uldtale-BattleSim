# res://scenes/battle/core/BattleFormulas.gd
# ALL battle math lives here. Tune the constants below; every damage, heal,
# mitigation and status-proc roll in CombatEngine and Skill goes through these.
#
# Model
# -----
#   offense   = attack_power + weapon damage   (physical)
#             = spell_power                    (magical)
#   raw hit   = offense * BASE_SCALE * (1 + skill_power * SKILL_POWER_SCALE)
#               (basic attacks have skill_power 0)
#   mitigated = raw * DEFENSE_K / (DEFENSE_K + defense)
#   defense   = toughness + armor * ARMOR_SCALE  (physical)
#             = spell_ward + armor * ARMOR_SCALE * ARMOR_VS_MAGIC  (magical)
#
# So defense 0 = full damage, defense 100 = half damage, defense 300 = quarter.
# Skills are "a basic attack, boosted by their power": power 25 -> x1.25,
# power 55 -> x1.55. Their real value comes from AoE, status and buffs, and they
# cost resources and have cooldowns, so they must not dwarf basic attacks.

class_name BattleFormulas
extends RefCounted

# --- Damage ---
const BASE_SCALE := 0.75           # fraction of offense a plain hit deals
const SKILL_POWER_SCALE := 0.01    # each point of skill power adds +1% damage
const WEAPON_DAMAGE_SCALE := 1.0   # weapon damage added to physical offense
const MIN_DAMAGE := 1

# --- Defense ---
const DEFENSE_K := 100.0           # defense needed to halve damage
const MAX_ARMOR_PENETRATION := 0.75 # physical attacks ignore at most 75% of defense
const ARMOR_SCALE := 0.5           # each point of armor = 0.5 defense
const ARMOR_VS_MAGIC := 0.5        # ...and half of that again against magic

# --- Crits ---
const CRIT_MULT_MIN := 1.5
const CRIT_MULT_MAX := 2.0

# --- Healing ---
const HEAL_SPELL_POWER_SCALE := 0.5  # heal = power + spell_power * this

# --- Status effects carried by DAMAGE skills ---
# Dedicated status/debuff skills always apply their effect; damage skills only
# have a chance per effect per target hit.
const DAMAGE_SKILL_STATUS_CHANCE := 0.35

# --- Buffs / debuffs from skills ---
# Skill power is a PERCENT of the target's base attribute (power 40 = +/-60%).
# It used to be added as flat stat points: Roar (40) took 40 Agility off a
# level-1 hero with ~6, and the boss's Royal Decree added +60 Strength.
const BUFF_PERCENT_PER_POWER := 0.015
# Durations tick at the START of the target's turn, so a "3 turn" buff used to
# boost only 2 of the caster's actions (after spending a turn to cast it). Buff/
# debuff skills add this so the number on the skill = turns actually affected.
const BUFF_DURATION_BONUS := 1
# Debuff skills also hit each target for this fraction of a basic attack, so a
# debuff is "an attack plus a debuff" rather than a turn spent not attacking.
const DEBUFF_HIT_SCALE := 0.75

# --- Basic attack resource regen ---
const ATTACK_RESOURCE_REGEN := 0.08  # basic attacks restore 8% max MP and SP

# =============================================================

## You and your party (the combat rhythm applies to heroes, not enemies).
static func is_hero_side(c: CharacterData) -> bool:
	return c != null and (c.is_player or c.has_meta("hero_side"))

static func rhythm() -> Dictionary:
	return BattleRules.cfg().get("rhythm", {})

## A skill's MP/SP cost for `c`: heavier for heroes, and rising with level so
## skills stay a budget rather than a free rotation (combat.json rhythm).
static func skill_cost(c: CharacterData, base: int) -> int:
	if base <= 0 or not is_hero_side(c):
		return base
	var r = rhythm()
	return int(ceil(base * float(r.get("skill_cost_mult", 1.0)) * (1.0 + float(r.get("cost_per_level", 0.0)) * max(0, c.level - 1))))

## Share of max MP/SP a basic attack restores.
static func attack_restore(c: CharacterData) -> float:
	return float(rhythm().get("attack_restore", ATTACK_RESOURCE_REGEN)) if is_hero_side(c) else ATTACK_RESOURCE_REGEN

static func physical_offense(c: CharacterData) -> float:
	return c.attack_power + get_weapon_damage(c) * WEAPON_DAMAGE_SCALE

static func magical_offense(c: CharacterData) -> float:
	return c.spell_power

static func physical_defense(c: CharacterData) -> float:
	return (c.toughness + get_armor(c) * ARMOR_SCALE) * c.physical_defense_mult

static func magical_defense(c: CharacterData) -> float:
	return (c.spell_ward + get_armor(c) * ARMOR_SCALE * ARMOR_VS_MAGIC) * c.magical_defense_mult

## Fraction of damage that gets through a given defense value (0..1].
static func mitigation(defense: float) -> float:
	return DEFENSE_K / (DEFENSE_K + max(0.0, defense))

## Raw (pre-crit, pre-element) damage for a hit.
## skill_power = 0 for basic attacks. damage_type: DamageTypes.Type, or
## FROM_WEAPON (-1) to use the attacker's main-hand weapon (physical hits only).
static func hit_damage(attacker: CharacterData, target: CharacterData, is_physical: bool, skill_power: float = 0.0, damage_type: int = -1, skill = null) -> float:
	var offense = physical_offense(attacker) if is_physical else magical_offense(attacker)
	var defense = physical_defense(target) if is_physical else magical_defense(target)
	if is_physical:
		defense *= 1.0 - get_armor_penetration(attacker)
	if skill is Skill and skill.special.has("stat_power"):   # Dawnbreaker Charge: power from a stat
		skill_power += stat_value(attacker, String(skill.special.stat_power.get("stat", ""))) * float(skill.special.stat_power.get("per", 0.0))
	var raw = offense * BASE_SCALE * (1.0 + skill_power * SKILL_POWER_SCALE)
	raw *= attacker.damage_multiplier  # enemy tuning (EnemyFactory), 1.0 for players
	raw *= MomentumSystem.get_damage_multiplier() if attacker.is_player else 1.0
	var weak := false
	if is_physical:
		var tm = DamageTypes.multiplier(target, DamageTypes.attack_type(attacker, damage_type))
		raw *= tm
		weak = tm > 1.05
	if not weak and skill is Skill and target.elemental_resistances:
		for el in skill.elements:
			var n = Skill.ElementType.keys()[el]
			if ElementalDamage.Element.has(n) and target.elemental_resistances.get_total_weakness(ElementalDamage.Element[n]) > 0.0:
				weak = true
				break
	if weak:   # exploiting a weakness is worth aiming for (combat.json weakness_bonus)
		raw *= 1.0 + float(BattleRules.cfg().get("weakness_bonus", 0.0))
	# Talents (data/talents.json): attacker's damage bonuses, target's damage reduction
	if attacker.talents or target.talents:
		var ctx = TalentManager.hit_context(attacker, target, is_physical, skill, damage_type)
		if attacker.talents:
			raw *= attacker.talents.damage_mult(ctx)
		if target.talents:
			raw *= target.talents.defense_mult(ctx)
	# Branded (Crusader's Brand): holy hits land harder
	if skill is Skill and target.has_status_effect(Skill.StatusEffect.BRANDED) and Skill.ElementType.HOLY in skill.elements:
		raw *= 1.0 + float(StatusEffects.get_effect_data("BRANDED").get("holy_taken", 0.15))
	# Aegis Bond: allies under a guardian's vow or ward hit harder
	raw *= protected_mult(attacker)
	# A hosted beast spirit (SpiritHost): its power, its hide, its weakness
	raw *= SpiritHost.damage_mult(attacker, is_physical) * SpiritHost.taken_mult(target, is_physical)
	# The target's armour art (ArmorArts): Iron Skin
	raw *= ArmorArts.taken_mult(target)
	# Class mechanics (ClassMechanic): stances, Grace's armour, Bloodlust...
	raw *= ClassMechanic.damage_mult(attacker, target, is_physical, skill)
	# A riposte after a Perfect Guard (combat.json rhythm)
	if attacker.get_meta("riposte", false):
		raw *= 1.0 + float(rhythm().get("riposte_bonus", 0.0))
	# A charged (telegraphed) strike hits harder
	if attacker.get_meta("charged_strike", false):
		raw *= float(BattleRules.cfg().get("intents", {}).get("charge_power_mult", 1.5))
	# Broken enemies take extra damage until their skipped turn (BattleRules)
	if target.get_meta("broken", false):
		raw *= 1.0 + float(BattleRules.cfg().get("break", {}).get("broken_damage_bonus", 0.3))
	return raw * mitigation(defense)

## A primary or secondary stat with every bonus (base + gear + talents), for
## skills whose power grows with it ("stat_power").
static func stat_value(c: CharacterData, stat: String) -> float:
	if stat == "":
		return 0.0
	var v = c.get(stat)
	var base: float = float(v) if v != null else 0.0
	if not stat in ["vitality", "strength", "dexterity", "intelligence", "faith", "mind", "endurance", "arcane", "agility", "fortitude"]:
		return base   # derived stats (toughness...) already include every bonus
	return base + float(c.get_all_flat_bonuses().get(stat, 0.0)) + float(c.equipment_bonuses.get(stat, 0))

## Aegis Bond (talent "vow" ally_damage): x for a hit by someone under a vow or ward.
static func protected_mult(attacker: CharacterData) -> float:
	var best := 0.0
	for key in ["guarded_by", "barrier_from"]:
		if key == "barrier_from" and int(attacker.get_meta("barrier", 0)) <= 0:
			continue
		var g = attacker.get_meta(key) if attacker.has_meta(key) else null
		if g is CharacterData and is_instance_valid(g) and g != attacker and g.talents:
			best = max(best, float(g.talents.fx("vow").get("ally_damage", 0.0)) * BattleBonds.vow_mult(g, attacker))
	return 1.0 + best

## Talent lifesteal after a hit landed: heals the attacker. Returns HP healed.
static func apply_lifesteal(attacker: CharacterData, target: CharacterData, dealt: float, is_physical: bool, skill = null, damage_type: int = -1) -> int:
	if attacker == null or dealt <= 0 or not attacker.is_alive():
		return 0
	var f = attacker.talents.lifesteal(TalentManager.hit_context(attacker, target, is_physical, skill, damage_type)) if attacker.talents else 0.0
	if attacker.get_meta("elite_affix", "") == "vampiric":   # elite affix (data/elites.json)
		f += float(EliteAffixes.affix("vampiric").get("lifesteal", 0.3))
	var healed := 0
	if f > 0.0:
		var want := int(round(dealt * f))
		healed = attacker.heal(want)
		after_heal_talents(attacker, attacker, want, healed)   # Blood Moon
		var pl: float = attacker.talents.sval("party_leech", "share") if attacker.talents else 0.0
		if pl > 0.0:   # Wolf's Gorge, Soul Tether
			for a in SkillSpecials.allies_of(attacker):
				if a != attacker:
					a.heal(int(round(want * pl)))
	Summons.after_drain(attacker, dealt, healed)   # Sanguine Bond, Hel's Chosen
	return healed

## Overheal talents of `healer` after `t` was healed `wanted`, `got` landed:
## a barrier and/or damage to the weakest foe. Returns a log fragment.
static func after_heal_talents(healer: CharacterData, t: CharacterData, wanted: int, got: int) -> String:
	if healer == null or healer.talents == null:
		return ""
	var over := wanted - got
	var oh: Dictionary = healer.talents.sfx("overheal")
	if over <= 0 or oh.is_empty():
		return ""
	var out := ""
	if float(oh.get("barrier", 0.0)) > 0.0:
		var cap := int(round(t.max_hp * float(oh.get("max", 0.2))))
		var cur := int(t.get_meta("barrier", 0))
		var add := mini(int(round(over * float(oh.barrier))), maxi(0, cap - cur))
		if add > 0:
			t.set_meta("barrier", cur + add)
			out += " (+%d barrier)" % add
	if float(oh.get("damage", 0.0)) > 0.0:
		var foes: Array = SkillSpecials.foes_of(healer)
		if not foes.is_empty():
			foes.sort_custom(func(a, b): return a.current_hp < b.current_hp)
			var dmg := int(round(over * float(oh.damage)))
			if dmg > 0:
				foes[0].take_damage(dmg, healer)
				out += " (the light burns %s for %d)" % [foes[0].name, dmg]
	return out

static func roll_crit(attacker: CharacterData) -> float:
	"""Returns the damage multiplier: 1.0, or 1.5-2.0 on a crit."""
	var forced: bool = attacker.get_meta("next_crit", false)   # Feint, Ambush, Ichi-no-Tachi
	if forced:
		attacker.remove_meta("next_crit")
	if forced or RandomManager.randf() < attacker.critical_hit_rate:
		attacker.set_meta("crits_pending", int(attacker.get_meta("crits_pending", 0)) + 1)   # on_crit talents (BattleRules)
		return CRIT_MULT_MIN + RandomManager.randf() * (CRIT_MULT_MAX - CRIT_MULT_MIN)
	return 1.0

static func finalize(damage: float) -> int:
	return max(MIN_DAMAGE, int(round(damage)))

static func heal_amount(caster: CharacterData, skill_power: float) -> int:
	var bonus = caster.talents.heal_bonus() if caster.talents else 0.0
	return int((skill_power + caster.spell_power * HEAL_SPELL_POWER_SCALE) * (1.0 + bonus))

static func buff_amount(target: CharacterData, attribute: Skill.AttributeTarget, skill_power: float) -> int:
	var attr_name = Skill.AttributeTarget.keys()[attribute].to_lower()
	var base = float(target.get(attr_name)) if attr_name in target else 0.0
	return max(1, int(round(base * skill_power * BUFF_PERCENT_PER_POWER)))

## Stored duration for effects applied by BUFF/DEBUFF skills (see BUFF_DURATION_BONUS).
static func effect_duration(skill_duration: int) -> int:
	return skill_duration + BUFF_DURATION_BONUS

static func status_procs(is_damage_skill: bool, user: CharacterData = null) -> bool:
	var chance = DAMAGE_SKILL_STATUS_CHANCE + (user.talents.status_chance_bonus() if user and user.talents else 0.0)
	return (not is_damage_skill) or RandomManager.randf() < chance

# --- Equipment helpers ---

## Fraction of the target's physical defense this attacker ignores (gear "armor_penetration").
static func get_armor_penetration(c: CharacterData) -> float:
	return clamp(float(c.armor_penetration), 0.0, MAX_ARMOR_PENETRATION)

static func get_armor(c: CharacterData) -> float:
	var total := 0.0
	for slot in ["head", "chest", "hands", "legs", "feet", "off_hand"]:
		var item = c.equipment.get(slot)
		if item and item is Equipment:
			total += item.armor_value
	return total

static func get_weapon_damage(c: CharacterData) -> float:
	var weapon = c.equipment.get("main_hand")
	# a double strike's second hit swings the off-hand blade
	if c.has_meta("strike_offhand") and c.equipment.get("off_hand") is Equipment:
		weapon = c.equipment.get("off_hand")
	if weapon and weapon is Equipment:
		return weapon.damage
	return fist_damage(c)

# --- Double strike (combat.json double_strike) ---

static func _ds_cfg() -> Dictionary:
	return BattleRules.cfg().get("double_strike", {})

## Fists for the classes that fight bare-handed (Monk): scale like a weapon
## of the character's level, and gloves add part of their Armor.
static func fist_damage(c: CharacterData) -> float:
	var f: Dictionary = _ds_cfg().get("fists", {})
	if not c.character_class in f.get("classes", []):
		return 0.0
	var mult: float = EquipmentScaler.new()._get_total_multiplier(maxi(1, c.level), String(f.get("rarity", "common")))
	var gloves := 0.0
	var hands = c.equipment.get("hands")
	if hands is Equipment:
		gloves = float(hands.armor_value) * float(f.get("gloves", 0.0))
	return float(f.get("base", 8)) * mult + gloves

static func is_unarmed(c: CharacterData) -> bool:
	return not (c.equipment.get("main_hand") is Equipment)

## A weapon in each hand (no shield or focus in the off hand).
static func is_dual_wielding(c: CharacterData, family := "") -> bool:
	var a = c.equipment.get("main_hand")
	var b = c.equipment.get("off_hand")
	if not (a is Equipment and b is Equipment and a.is_weapon() and b.is_weapon()):
		return false
	if family == "":
		return true
	return WeaponArts.family_of(String(a.key)) == family and WeaponArts.family_of(String(b.key)) == family

## The second hit's power for a basic attack (0 = no double strike right now).
static func double_strike_mult(c: CharacterData) -> float:
	if c == null:
		return 0.0
	if c.talents == null:
		return WeaponStyle.second_mult(c)
	var ds: Dictionary = c.talents.fx("double_strike")
	var m := 0.0
	if ds.has("unarmed") and is_unarmed(c):
		m = maxf(m, float(ds.unarmed))
	if ds.has("dual_wield") and is_dual_wielding(c):
		m = maxf(m, float(ds.dual_wield))
	if ds.has("dual_katana") and is_dual_wielding(c, "katana"):
		m = maxf(m, float(ds.dual_katana))
	return maxf(m, WeaponStyle.second_mult(c))   # every dual wielder strikes twice
