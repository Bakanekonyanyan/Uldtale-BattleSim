# res://scripts/resources/mechanics/SamuraiMech.gd
# Samurai: Draw and Parry (docs/design/CLASS_SIGNATURES.md).
#
# Sheathed (the battle starts so): extra dodge, a dodge answers with a
# counter, and one single-target blow aimed at the Samurai or an ally is
# parried each round (cut, then countered).
# Drawn: extra speed. The first damage skill used from Sheathed is an Iai
# strike (more damage and crit) and leaves the Samurai Drawn. Basic attacks
# keep the state. Sheathing is a free action, but not on the turn the blade
# was drawn: Iai every turn means facing the foe Drawn, holding the guard
# means basic attacks.
# Bushido buffs reach the party: Way of the Blade (allies hit harder while
# you're Drawn), Code of Honor (allies take less while you're Sheathed).
# The Samurai never heals.
# Oath parry (BattleBonds, bonds.json battle.class_bonds.oath_parry): for a
# bonded ally the parry cuts deeper, and even Drawn the Samurai breaks
# stance once a round to turn a blow from them (a lesser cut, no counter).
extends ClassMech

func drawn(c: CharacterData) -> bool:
	return bool(get_res(c, "drawn", false))

func _set_drawn(c: CharacterData, v: bool) -> void:
	if drawn(c) == v:
		return
	set_res(c, "drawn", v)
	if v:
		set_res(c, "sheathed_rounds", 0)
	c.calculate_secondary_attributes()

func parries(c: CharacterData) -> int:
	return int(cfg.get("parries", 1)) + int(floor(fx(c, "parries")))

func start(c: CharacterData) -> void:
	set_res(c, "drawn", false)
	set_res(c, "parries_left", parries(c))
	set_res(c, "sheathed_rounds", 0)
	set_res(c, "oath_used", false)
	c.calculate_secondary_attributes()

func on_turn_start(c: CharacterData) -> String:
	set_res(c, "parries_left", parries(c))
	set_res(c, "drew_now", false)
	set_res(c, "oath_used", false)
	if not drawn(c):
		set_res(c, "sheathed_rounds", int(get_res(c, "sheathed_rounds", 0)) + 1)
	return ""

func free_actions(c: CharacterData) -> Array:
	if not drawn(c) or bool(get_res(c, "drew_now", false)):
		return []
	return [{"id": "sheathe", "label": "Sheathe",
		"tip": "Sheathe the blade (free): +%d%% dodge, dodges and parries counter, and your next damage skill is an Iai strike." % int(float(cfg.get("sheathed_dodge", 0.15)) * 100)}]

func do_free_action(c: CharacterData, id: String) -> String:
	if id != "sheathe" or free_actions(c).is_empty():
		return ""
	_set_drawn(c, false)
	return "%s sheathes the blade." % c.name

# ------------------------------------------------------------------ Iai

func _is_strike(skill) -> bool:
	return skill != null and int(skill.type) == Skill.SkillType.DAMAGE

func before_skill(skill, c: CharacterData, _targets: Array, state: Dictionary) -> float:
	if not _is_strike(skill) or drawn(c):
		return 1.0
	state["iai"] = true
	set_res(c, "iai", true)            # the crit bonus, via flat()
	c.calculate_secondary_attributes()
	state["message"] = "Iai!"
	return 1.0 + float(cfg.get("iai_damage", 0.35)) + fx(c, "iai")

func after_skill(skill, c: CharacterData, targets: Array, _r: Dictionary, state: Dictionary) -> String:
	if not state.get("iai", false):
		return ""
	c.remove_meta("cm_iai")
	set_res(c, "drawn", false)         # so _set_drawn recalculates once
	_set_drawn(c, true)
	set_res(c, "drew_now", true)       # no sheathing again this turn
	# Zanshin: an Iai strike that kills is followed by a free re-sheathe
	if fx(c, "zanshin") > 0.0:
		for t in targets:
			if t is CharacterData and not t.is_alive():
				_set_drawn(c, false)
				ClassMechanic.peak(c, "Zanshin")
				return "%s sheathes again (Zanshin)." % c.name
	return ""

# ------------------------------------------------------------------ stats

func flat(c: CharacterData) -> Dictionary:
	var out := {}
	if drawn(c):
		out["agility"] = float(cfg.get("drawn_agility", 10)) + fx(c, "drawn_agility")
	else:
		out["dodge"] = float(cfg.get("sheathed_dodge", 0.15))
	if c.has_meta("cm_iai"):
		out["critical_hit_rate"] = float(cfg.get("iai_crit", 0.15))
	return out

## Bushido auras: allies hit harder while the Samurai is Drawn...
func aura_damage(c: CharacterData, _ally: CharacterData) -> float:
	return 1.0 + fx(c, "party_damage") if drawn(c) else 1.0

## ...and take less while it is Sheathed.
func aura_taken(c: CharacterData, _ally: CharacterData) -> float:
	return maxf(0.5, 1.0 - fx(c, "honor")) if not drawn(c) else 1.0

# ------------------------------------------------------------------ counters

func _counter(c: CharacterData, foe: CharacterData, power: float, what: String) -> String:
	if foe == null or not foe.is_alive() or not c.is_alive() or c.has_meta("cm_countering"):
		return ""
	power *= 1.0 + fx(c, "patient") * mini(3, int(get_res(c, "sheathed_rounds", 0)))
	c.set_meta("cm_countering", true)
	var dmg := BattleFormulas.finalize(BattleFormulas.hit_damage(c, foe, true) * power)
	foe.take_damage(dmg, c)
	c.remove_meta("cm_countering")
	return "%s %s and counters %s for %d!" % [c.name, what, foe.name, dmg]

func on_dodged(c: CharacterData, attacker: CharacterData) -> String:
	if drawn(c) or attacker == null or attacker == c:
		return ""
	return _counter(c, attacker, float(cfg.get("dodge_counter", 0.6)), "slips the blow")

func intercept(c: CharacterData, ally: CharacterData, attacker: CharacterData, state: Dictionary) -> float:
	if not c.is_alive() or attacker == null or BattleFormulas.is_hero_side(attacker) == BattleFormulas.is_hero_side(c):
		return 1.0
	var oath := BattleBonds.oath_parry(c, ally)
	if drawn(c):
		# Drawn: only an oath parry, once a round
		if oath.is_empty() or bool(get_res(c, "oath_used", false)):
			return 1.0
		set_res(c, "oath_used", true)
		state["message"] = "%s breaks stance to turn the blow from %s." % [c.name, ally.name]
		return 1.0 - clampf(float(oath.get("drawn_cut", 0.45)), 0.0, 0.9)
	var left := int(get_res(c, "parries_left", 0))
	if left <= 0:
		return 1.0
	set_res(c, "parries_left", left - 1)
	var cut := minf(0.9, float(cfg.get("parry_cut", 0.6)) + fx(c, "parry_cut") + float(oath.get("cut_bonus", 0.0)))
	var who := "parries" if ally == c else "parries the blow at %s" % ally.name
	state["message"] = _counter(c, attacker, float(cfg.get("parry_counter", 0.8)), who)
	if state["message"] == "":
		state["message"] = "%s %s." % [c.name, who]
	return 1.0 - cut

# ------------------------------------------------------------------ HUD / AI

func describe(c: CharacterData) -> String:
	if drawn(c):
		return "Drawn"
	return "Sheathed (parry %d)" % int(get_res(c, "parries_left", 0))

func ai_free(c: CharacterData, _ctx) -> Array:
	return ["sheathe"] if not free_actions(c).is_empty() else []

func ai_pick(c: CharacterData, _ctx) -> String:
	if drawn(c):
		return ""
	# hold the guard while someone on the side is in danger
	for a in ClassMech.allies_of(c):
		if a.current_hp < a.max_hp * 0.35:
			return "@attack"
	# otherwise open with the strongest Iai strike ready
	var best := ""
	var best_power := -1.0
	for n in c.get_battle_skills() if c.has_method("get_battle_skills") else c.skills:
		var s: Skill = c.get_skill_instance(n)
		if s == null or c.get_skill_cooldown(n) > 0 or not s.can_afford(c):
			continue
		if _is_strike(s) and float(s.power) > best_power:
			best = String(n)
			best_power = float(s.power)
	return best

## Break or Perfect Guard: one more parry this round.
func surge(c: CharacterData, _why: String) -> String:
	set_res(c, "parries_left", int(get_res(c, "parries_left", 0)) + 1)
	return "%s: +1 parry" % c.name
