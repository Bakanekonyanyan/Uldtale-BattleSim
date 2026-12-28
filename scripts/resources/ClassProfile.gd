# res://scripts/resources/ClassProfile.gd
# What a class's category (Warden, Martialist, Sorcerer, Mender: data/creation.json)
# does to its derived stats: its dodge ceiling, warden toughness, caster spell
# power, MP and spell ward, and the small HP bonus from a non-strength main stat.
# Numbers live in data/combat.json "class_profiles" (categories, then per-class
# overrides). Characters with no category (monsters) get {}: neutral.
class_name ClassProfile
extends RefCounted

## Merged profile for a class name: the category's numbers, then the class's own.
static func of(cls: String) -> Dictionary:
	var cfg = DataRegistry.section("combat", "class_profiles")
	if cfg.is_empty():
		return {}
	var cat := category(cls)
	var out: Dictionary = {}
	if cat != "":
		out.merge(cfg.get("categories", {}).get(cat, {}), true)
	out.merge(cfg.get("classes", {}).get(cls, {}), true)
	return out

## A character's profile: its class's, then its main tree's ("Class:branch" in
## class_profiles.trees, e.g. "Berserker:war_wolf"), which tunes one tree
## without touching the class's other two.
static func of_character(c) -> Dictionary:
	var out := of(String(c.character_class))
	var t = c.talents
	if t != null and String(t.main_branch) != "":
		var tr = DataRegistry.section("combat", "class_profiles").get("trees", {}).get("%s:%s" % [c.character_class, t.main_branch], {})
		if tr is Dictionary:
			out.merge(tr, true)
	return out

## Power multiplier from a profile's level slope: 1 + power_per_level x
## (level - level_pivot), never below 0.5. level_pivot is class_profiles' own.
static func level_mult(prof: Dictionary, level: int) -> float:
	var slope := float(prof.get("power_per_level", 0.0))
	if slope == 0.0:
		return 1.0
	var pivot := float(DataRegistry.section("combat", "class_profiles").get("level_pivot", 45))
	return maxf(0.5, 1.0 + slope * (float(level) - pivot))

## "Warden", "Martialist", "Sorcerer", "Mender", or "" (not a hero class).
static func category(cls: String) -> String:
	var c = DataRegistry.section("creation", "classes").get(cls, {})
	return String(c.get("category", "")) if c is Dictionary else ""

## Dodge after the class ceiling: unchanged up to half the ceiling, then it
## bends toward the ceiling and never reaches it (more agility still helps,
## less and less). cap <= 0: no ceiling.
static func curve_dodge(raw: float, cap: float) -> float:
	if cap <= 0.0:
		return raw
	var knee := cap * 0.5
	if raw <= knee:
		return raw
	return knee + (cap - knee) * (1.0 - exp(-(raw - knee) / (cap - knee)))

## The stat a class casts with ("balanced" counts as intelligence).
static func spell_stat(spell_power_type: String) -> String:
	return spell_power_type if spell_power_type in ["intelligence", "faith", "arcane"] else "intelligence"

## The stat a class's main identity rests on: its spell stat for casters,
## its attack stat otherwise.
static func main_stat(p: Dictionary, attack_power_type: String, spell_power_type: String) -> String:
	return spell_stat(spell_power_type) if String(p.get("main_stat", "attack")) == "spell" else attack_power_type
