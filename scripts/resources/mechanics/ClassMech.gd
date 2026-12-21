# res://scripts/resources/mechanics/ClassMech.gd
# Base for a class's signature mechanic (data/class_mechanics.json,
# docs/design/CLASS_SIGNATURES.md). ClassMechanic picks the one for a
# character's class and calls these hooks from the battle code; every hook
# here does nothing, so a mechanic only overrides what it needs.
#
# Mechanics hold no state of their own: everything lives in metas on the
# character, named "cm_*", cleared when a battle starts (ClassMechanic.start).
class_name ClassMech
extends RefCounted

var kind: String = ""
var cfg: Dictionary = {}    # the class's "rules" numbers
var conf: Dictionary = {}   # the whole data/class_mechanics.json entry

# ------------------------------------------------------------------ helpers

func get_res(c: CharacterData, key: String, default: Variant = 0) -> Variant:
	return c.get_meta("cm_" + key, default) if c else default

func set_res(c: CharacterData, key: String, v: Variant) -> void:
	c.set_meta("cm_" + key, v)

## Add `n` to a counter, kept within 0..`top`. Returns the new value.
func add_res(c: CharacterData, key: String, n: int, top: int) -> int:
	var v: int = clampi(int(get_res(c, key, 0)) + n, 0, top)
	set_res(c, key, v)
	return v

## A talent "mechanic" total (TalentManager), 0 when untrained.
func fx(c: CharacterData, key: String) -> float:
	return float(c.talents.mechanic_fx(key)) if c and c.talents else 0.0

## A skill's "mech" block value.
static func mech(skill, key: String, default: Variant = null) -> Variant:
	if skill == null or not "mech" in skill:
		return default
	return skill.mech.get(key, default)

static func pips(n: int, top: int) -> String:
	var s := ""
	for i in top:
		s += "●" if i < n else "○"
	return s

static func allies_of(c: CharacterData) -> Array:
	var b = Summons.ctx()
	if b == null:
		return [c]
	return b.get_living_heroes() if BattleFormulas.is_hero_side(c) else b.get_living_enemies()

static func foes_of(c: CharacterData) -> Array:
	var b = Summons.ctx()
	if b == null:
		return []
	return b.get_living_enemies() if BattleFormulas.is_hero_side(c) else b.get_living_side()

static func is_holy(skill) -> bool:
	return skill != null and Skill.ElementType.HOLY in skill.elements

# ------------------------------------------------------------------ hooks

## A battle starts: set the opening state.
func start(_c: CharacterData) -> void:
	pass

## Start of the character's turn (after status ticks).
func on_turn_start(_c: CharacterData) -> String:
	return ""

## Why `skill` can't be used now ("" = it can).
func blocks_skill(_skill, _c: CharacterData) -> String:
	return ""

## Before a skill resolves: a power multiplier. May set state.targets (new
## targets) and state.message, and anything after_skill needs.
func before_skill(_skill, _c: CharacterData, _targets: Array, _state: Dictionary) -> float:
	return 1.0

## After a skill resolved (r = its result dictionary). Returns log text.
func after_skill(_skill, _c: CharacterData, _targets: Array, _r: Dictionary, _state: Dictionary) -> String:
	return ""

## A basic attack landed for `damage`. Returns log text.
func on_attack_hit(_c: CharacterData, _target: CharacterData, _damage: int) -> String:
	return ""

## The character lost `amount` HP to `attacker` (null for ticks).
func on_damaged(_c: CharacterData, _amount: int, _attacker: CharacterData) -> void:
	pass

## Something happened to an ally of the character (hit, fell).
func on_ally_event(_c: CharacterData, _ally: CharacterData, _event: String) -> void:
	pass

## Damage dealt multiplier.
func damage_mult(_c: CharacterData, _target: CharacterData, _physical: bool, _skill) -> float:
	return 1.0

## Damage taken multiplier.
func taken_mult(_c: CharacterData, _attacker: CharacterData, _physical: bool) -> float:
	return 1.0

## Flat stat bonuses (crit, dodge, speed...), for get_all_flat_bonuses.
func flat(_c: CharacterData) -> Dictionary:
	return {}

## Whether the mechanic forbids an action type right now.
func forbids(_c: CharacterData, _action_type: int) -> bool:
	return false

## Basic attacks allowed per turn beyond the first.
func extra_attacks(_c: CharacterData) -> int:
	return 0

## Free actions offered this turn: [{id, label, tip}].
func free_actions(_c: CharacterData) -> Array:
	return []

## Take a free action. Returns log text.
func do_free_action(_c: CharacterData, _id: String) -> String:
	return ""

## How strongly foes are drawn to attack this character (0 = no pull,
## 0.75 = 75% of single-target attacks).
func draw_fire(_c: CharacterData) -> float:
	return 0.0

## A foe is about to hit `ally` (one of the character's side) with a single
## target blow: return a damage multiplier for it (1.0 = untouched) and
## optionally a counter (state.counter = true). Samurai parry.
func intercept(_c: CharacterData, _ally: CharacterData, _attacker: CharacterData, _state: Dictionary) -> float:
	return 1.0

## The character dodged a blow from `attacker`. Returns log text.
func on_dodged(_c: CharacterData, _attacker: CharacterData) -> String:
	return ""

## Party auras: a multiplier on damage `ally` deals / takes because the
## character is on its side (Samurai Bushido).
func aura_damage(_c: CharacterData, _ally: CharacterData) -> float:
	return 1.0

func aura_taken(_c: CharacterData, _ally: CharacterData) -> float:
	return 1.0

## A surge: a foe was Broken (why = "break") or the character made a
## Perfect Guard ("guard"). The mechanic gains a little. Returns log text.
func surge(_c: CharacterData, _why: String) -> String:
	return ""

## HUD line ("" = none).
func describe(_c: CharacterData) -> String:
	return ""

## AutoBattler: a skill name this mechanic wants used now, or "" to let the
## normal policy decide. `ctx` is the BattleContext.
func ai_pick(_c: CharacterData, _ctx) -> String:
	return ""

## AutoBattler: free actions to take before acting (ids).
func ai_free(_c: CharacterData, _ctx) -> Array:
	return []
