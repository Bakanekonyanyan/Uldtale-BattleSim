# res://scripts/resources/WeaponStyle.gd
# How you hold your weapons changes a basic Attack (combat.json weapon_styles):
#   dual wield  - a weapon in each hand: two hits, each a little weaker
#   two-handed  - one big weapon: hits harder, may Stagger
#   focus       - a tome, talisman or fetish in the off hand: MP each turn
class_name WeaponStyle
extends RefCounted

static func cfg() -> Dictionary:
	return DataRegistry.get_data("combat").get("weapon_styles", {})

static func is_two_handed(c: CharacterData) -> bool:
	var w = c.equipment.get("main_hand") if c else null
	return w is Equipment and w.is_weapon() and bool(w.blocks_offhand)

static func has_focus(c: CharacterData) -> bool:
	var o = c.equipment.get("off_hand") if c else null
	return o is Equipment and WeaponArts.family_of(String(o.key)) == "focus"

## "dual_wield", "two_handed", "focus" or "".
static func of(c: CharacterData) -> String:
	if c == null:
		return ""
	if BattleFormulas.is_dual_wielding(c):
		return "dual_wield"
	if is_two_handed(c):
		return "two_handed"
	if has_focus(c):
		return "focus"
	return ""

static func _talent_second(c: CharacterData) -> float:
	if c.talents == null:
		return 0.0
	var ds: Dictionary = c.talents.fx("double_strike")
	var m := 0.0
	if ds.has("dual_wield"):
		m = maxf(m, float(ds.dual_wield))
	if ds.has("dual_katana") and BattleFormulas.is_dual_wielding(c, "katana"):
		m = maxf(m, float(ds.dual_katana))
	return m

## The first hit of a basic Attack.
static func attack_mult(c: CharacterData) -> float:
	match of(c):
		"dual_wield":
			return 1.0 if _talent_second(c) > 0.0 else float(cfg().get("dual_wield", {}).get("first_mult", 0.85))
		"two_handed":
			return float(cfg().get("two_handed", {}).get("damage_mult", 1.2))
	return 1.0

## The off-hand hit every dual wielder gets (0 when not dual wielding).
static func second_mult(c: CharacterData) -> float:
	if of(c) != "dual_wield":
		return 0.0
	return float(cfg().get("dual_wield", {}).get("second_mult", 0.55))

## After a basic Attack lands: a two-handed blow may Stagger.
static func on_attack_hit(attacker: CharacterData, target: CharacterData) -> String:
	if of(attacker) != "two_handed" or target == null or not target.is_alive():
		return ""
	var t: Dictionary = cfg().get("two_handed", {})
	if RandomManager.randf() < float(t.get("stagger_chance", 0.15)):
		target.apply_status_effect(Skill.StatusEffect.STAGGERED, int(t.get("stagger_turns", 2)))
		return " - the heavy blow staggers %s" % target.name
	return ""

## Turn start: a focus restores MP.
static func on_turn_start(c: CharacterData) -> String:
	if not has_focus(c) or c.current_mp >= c.max_mp:
		return ""
	var mp := maxi(1, int(round(c.max_mp * float(cfg().get("focus", {}).get("mp_regen", 0.04)))))
	c.restore_mp(mp)
	return "%s's focus restores %d MP\n" % [c.name, mp]

## One line for cards: what this loadout does.
static func describe(c: CharacterData) -> String:
	var s := cfg()
	match of(c):
		"dual_wield":
			return "Dual wield: each Attack strikes twice (%d%% then %d%%)." % [int(round(attack_mult(c) * 100)), int(round(maxf(second_mult(c), _talent_second(c)) * 100))]
		"two_handed":
			var t: Dictionary = s.get("two_handed", {})
			return "Two-handed: Attacks hit %d%% harder, %d%% chance to Stagger." % [int(round((float(t.get("damage_mult", 1.2)) - 1.0) * 100)), int(round(float(t.get("stagger_chance", 0.15)) * 100))]
		"focus":
			return "Focus: +%d%% max MP at the start of each turn." % int(round(float(s.get("focus", {}).get("mp_regen", 0.04)) * 100))
	return ""
