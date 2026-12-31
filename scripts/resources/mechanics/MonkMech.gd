# res://scripts/resources/mechanics/MonkMech.gd
# Monk: Stances and Chi (docs/design/CLASS_SIGNATURES.md).
#
# Three stances, switched as a free action once per turn (conf "stances"):
# Tiger (damage, crit), Crane (dodge; dodges counter), Verdant (mends at the
# start of each turn, takes less). Battles start in Tiger.
# Chi (0-5): a strike that differs from the last one (a basic attack, or a
# damage or debuff skill other than the last used) builds 1. Finishers
# (skills with mech {"chi": "spend"}) spend it all: more power per Chi, and a
# stance rider (Crane: Evasive at 3+; Verdant: heal per Chi).
# Empty Hand (Tiger T2) makes a bare-handed Attack strike twice (talent double_strike, CombatEngine).
extends ClassMech

const STANCES := ["tiger", "crane", "verdant"]

func stance(c: CharacterData) -> String:
	return String(get_res(c, "stance", "tiger"))

func sconf(c: CharacterData) -> Dictionary:
	return conf.get("stances", {}).get(stance(c), {})

func top(c: CharacterData) -> int:
	return int(cfg.get("max", 5)) + int(fx(c, "chi_max"))

func chi(c: CharacterData) -> int:
	return int(get_res(c, "chi", 0))

func start(c: CharacterData) -> void:
	set_res(c, "stance", "tiger")
	set_res(c, "chi", 0)
	set_res(c, "last", "")
	c.calculate_secondary_attributes()

func on_turn_start(c: CharacterData) -> String:
	if stance(c) == "verdant" and c.current_hp < c.max_hp:
		var got: int = c.heal(int(c.max_hp * (float(sconf(c).get("mend", 0.03)) + fx(c, "verdant_heal"))))
		if got > 0:
			return "%s breathes with the land (+%d HP)." % [c.name, got]
	return ""

func _set_stance(c: CharacterData, s: String) -> void:
	if s == stance(c) or not s in STANCES:
		return
	set_res(c, "stance", s)
	c.calculate_secondary_attributes()

func free_actions(c: CharacterData) -> Array:
	var out: Array = []
	for s in STANCES:
		if s != stance(c):
			var sc: Dictionary = conf.get("stances", {}).get(s, {})
			out.append({"id": "stance_" + s, "label": String(sc.get("name", s.capitalize())),
				"tip": String(sc.get("tip", ""))})
	return out

## One stance change a turn (all three buttons share it).
func do_free_action(c: CharacterData, id: String) -> String:
	if not id.begins_with("stance_"):
		return ""
	var used: Array = c.get_meta("cm_free_used", []).duplicate()
	for s in STANCES:
		if not ("stance_" + s) in used:
			used.append("stance_" + s)
	c.set_meta("cm_free_used", used)
	_set_stance(c, id.trim_prefix("stance_"))
	return "%s takes the %s." % [c.name, String(sconf(c).get("name", stance(c)))]

# ------------------------------------------------------------------ Chi

func _strike(c: CharacterData, what: String) -> String:
	var last := String(get_res(c, "last", ""))
	set_res(c, "last", what)
	if what == last:
		return ""
	var before := chi(c)
	var now := add_res(c, "chi", 1, top(c))
	return " (Chi %d)" % now if now > before else ""

func on_attack_hit(c: CharacterData, _target: CharacterData, _damage: int) -> String:
	return _strike(c, "@attack")

func before_skill(skill, c: CharacterData, _targets: Array, state: Dictionary) -> float:
	var st := String(mech(skill, "stance", ""))
	if st != "":
		_set_stance(c, st)
	if String(mech(skill, "chi", "")) != "spend":
		return 1.0
	var n := chi(c)
	state["chi"] = n
	set_res(c, "chi", 0)
	set_res(c, "last", String(skill.name))
	if n > 0:
		state["message"] = "Chi %d released!" % n
	return 1.0 + float(mech(skill, "per_chi", 0.12)) * n

func after_skill(skill, c: CharacterData, _targets: Array, _r: Dictionary, state: Dictionary) -> String:
	if state.has("chi"):
		var n := int(state.chi)
		if n >= 4:
			ClassMechanic.peak(c, "a %d-Chi release" % n)
		match stance(c):
			"crane":
				if n >= int(sconf(c).get("evasive_at", 3)):
					c.apply_status_effect(Skill.StatusEffect.EVASIVE, 2)
					return "%s drifts out of reach." % c.name
			"verdant":
				var got: int = c.heal(int(c.max_hp * float(sconf(c).get("heal_per_chi", 0.03)) * n))
				if got > 0:
					return "%s mends %d HP." % [c.name, got]
		return ""
	if skill != null and int(skill.type) in [Skill.SkillType.DAMAGE, Skill.SkillType.DEBUFF]:
		return _strike(c, String(skill.name)).strip_edges()
	return ""

# ------------------------------------------------------------------ stats

func flat(c: CharacterData) -> Dictionary:
	var sc := sconf(c)
	var out := {}
	if sc.has("crit"):
		out["critical_hit_rate"] = float(sc.crit)
	if sc.has("dodge"):
		out["dodge"] = float(sc.dodge)
	return out

func damage_mult(c: CharacterData, _target: CharacterData, physical: bool, skill) -> float:
	var v := 1.0
	if physical and stance(c) == "tiger":
		v *= 1.0 + float(sconf(c).get("damage", 0.1)) + fx(c, "tiger_bonus")
	# a second basic attack action in a turn (talent extra_attacks; none at present)
	if skill == null and int(c.get_meta("cm_attacks_made", 0)) >= 1:
		v *= float(cfg.get("second_attack", 0.8))
	return v

func taken_mult(c: CharacterData, _attacker: CharacterData, _physical: bool) -> float:
	return 1.0 - float(sconf(c).get("taken_cut", 0.0))

func extra_attacks(c: CharacterData) -> int:
	return mini(1, int(fx(c, "extra_attacks")))

func on_dodged(c: CharacterData, attacker: CharacterData) -> String:
	if stance(c) != "crane" or attacker == null or not attacker.is_alive() or c.has_meta("cm_countering"):
		return ""
	c.set_meta("cm_countering", true)
	var power := float(sconf(c).get("counter", 0.5)) + fx(c, "crane_counter")
	var dmg := BattleFormulas.finalize(BattleFormulas.hit_damage(c, attacker, true) * power)
	attacker.take_damage(dmg, c)
	c.remove_meta("cm_countering")
	return "%s turns the blow back on %s for %d!" % [c.name, attacker.name, dmg]

func describe(c: CharacterData) -> String:
	return "%s · Chi %s" % [String(sconf(c).get("name", stance(c))), pips(chi(c), top(c))]

# ------------------------------------------------------------------ AI

## Verdant when hurt, Crane when the side is under pressure, otherwise Tiger.
func ai_free(c: CharacterData, _ctx) -> Array:
	var want := "tiger"
	var hp := float(c.current_hp) / maxf(1.0, float(c.max_hp))
	if hp < 0.4:
		want = "verdant"
	elif hp < 0.65:
		want = "crane"
	return [] if want == stance(c) else ["stance_" + want]

## Spend full Chi on a finisher; otherwise alternate strikes to build it.
func ai_pick(c: CharacterData, _ctx) -> String:
	var finisher := ""
	var builder := ""
	var last := String(get_res(c, "last", ""))
	for n in c.get_battle_skills() if c.has_method("get_battle_skills") else c.skills:
		var s: Skill = c.get_skill_instance(n)
		if s == null or c.get_skill_cooldown(n) > 0 or not s.can_afford(c):
			continue
		if String(mech(s, "chi", "")) == "spend":
			if finisher == "" or s.category == "ULTIMATE":
				finisher = String(n)
		elif int(s.type) in [Skill.SkillType.DAMAGE, Skill.SkillType.DEBUFF] and String(n) != last and builder == "":
			builder = String(n)
	if chi(c) >= mini(4, top(c)) and finisher != "":
		return finisher
	if last == "@attack" and builder != "":
		return builder
	return "@attack"

## Break or Perfect Guard: +1 Chi.
func surge(c: CharacterData, _why: String) -> String:
	add_res(c, "chi", 1, top(c))
	return "%s: Chi +1" % c.name
