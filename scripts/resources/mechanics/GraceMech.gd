# res://scripts/resources/mechanics/GraceMech.gd
# Cleric: Grace. Holy blows and basic attacks store Grace; a heal spends all
# of it to land bigger (and at 3+ cleanses, at 5+ shields). Topping an ally
# to full HP gives one back. Talents: grace_max, grace_armor (less damage
# taken per pip), grace_hammer (hammer skills store more), grace_marked
# (hitting a Marked foe stores one), grace_burn (a big heal burns a foe).
# Skill "mech": {"grace": "spend", "per_pip": 0.15} spends Grace as damage;
# {"grace": "scale", "per_pip": 0.08} grows with Grace held without spending;
# {"grace_party_at": 5} reaches the whole party at that much Grace.
extends ClassMech

func top(c: CharacterData) -> int:
	return int(cfg.get("max", 5)) + int(fx(c, "grace_max"))

func grace(c: CharacterData) -> int:
	return int(get_res(c, "grace", 0))

func gain(c: CharacterData, n: int) -> int:
	return add_res(c, "grace", n, top(c))

func start(c: CharacterData) -> void:
	set_res(c, "grace", int(cfg.get("start", 1)))

func before_skill(skill, c: CharacterData, targets: Array, state: Dictionary) -> float:
	var g := grace(c)
	var mode := String(mech(skill, "grace", ""))
	if mode == "scale":
		return 1.0 + float(mech(skill, "per_pip", 0.08)) * g
	if g <= 0:
		return 1.0
	if mode == "spend":
		state["spent"] = g
		return 1.0 + float(mech(skill, "per_pip", 0.15)) * g
	if skill.type == Skill.SkillType.HEAL:
		state["spent"] = g
		var party_at := int(mech(skill, "grace_party_at", 0))
		if party_at > 0 and g >= party_at and skill.target != Skill.TargetType.ALL_ALLIES:
			state["targets"] = allies_of(c)
			state["message"] = "Grace overflows to the whole party!"
		return 1.0 + float(cfg.get("heal_per_pip", 0.12)) * g
	return 1.0

func after_skill(skill, c: CharacterData, targets: Array, r: Dictionary, state: Dictionary) -> String:
	var bits: Array = []
	var spent := int(state.get("spent", 0))
	if spent > 0:
		set_res(c, "grace", 0)
		bits.append("spends %d Grace" % spent)
	if skill.type == Skill.SkillType.HEAL:
		if spent >= int(cfg.get("cleanse_at", 3)):
			var cleansed := 0
			for t in targets:
				if t != null and t.is_alive():
					cleansed += Summons.cleanse(t)
			if cleansed > 0:
				bits.append("cleanses %d ailment%s" % [cleansed, "" if cleansed == 1 else "s"])
			if fx(c, "grace_burn") > 0.0:
				var foe := _weakest_foe(c)
				if foe:
					foe.apply_status_effect(Skill.StatusEffect.BURN, 3)
					bits.append("%s catches holy fire" % foe.name)
		if spent >= int(cfg.get("shield_at", 5)):
			ClassMechanic.peak(c, "a full-Grace heal")
			var shield := int(round(float(r.get("healing", 0)) / maxf(1.0, float(targets.size())) * float(cfg.get("shield_frac", 0.2))))
			shield = maxi(shield, int(round(BattleFormulas.heal_amount(c, skill.power) * float(cfg.get("shield_frac", 0.2)))))
			for t in targets:
				if t != null and t.is_alive():
					t.set_meta("barrier", int(t.get_meta("barrier", 0)) + shield)
			bits.append("shields for %d" % shield)
		var topped := false
		for t in targets:
			if t != null and t.is_alive() and t.current_hp >= t.max_hp:
				topped = true
		if topped:
			gain(c, int(cfg.get("top_up_build", 1)))
	elif skill.type == Skill.SkillType.DAMAGE and int(r.get("damage", 0)) > 0 and spent == 0:
		var n := 0
		if is_holy(skill):
			n += int(cfg.get("holy_build", 1))
			if "Hammer" in String(skill.name):
				n += int(fx(c, "grace_hammer"))
		for t in targets:
			if t != null and t.has_status_effect(Skill.StatusEffect.MARKED):
				n += int(fx(c, "grace_marked"))
				break
		if n > 0:
			gain(c, n)
	if bits.is_empty():
		return ""
	return " %s %s (Grace %d)." % [c.name, ", ".join(bits), grace(c)]

func on_attack_hit(c: CharacterData, target: CharacterData, _damage: int) -> String:
	var n := int(cfg.get("attack_build", 1))
	if target and target.has_status_effect(Skill.StatusEffect.MARKED):
		n += int(fx(c, "grace_marked"))
	if n <= 0:
		return ""
	gain(c, n)
	return ", Grace %d" % grace(c)

func taken_mult(c: CharacterData, _attacker: CharacterData, _physical: bool) -> float:
	return maxf(0.5, 1.0 - fx(c, "grace_armor") * grace(c))

func _weakest_foe(c: CharacterData) -> CharacterData:
	var best: CharacterData = null
	for f in foes_of(c):
		if best == null or f.current_hp < best.current_hp:
			best = f
	return best

func describe(c: CharacterData) -> String:
	return "Grace " + pips(grace(c), top(c))

## Heal when someone is low (or a little hurt and Grace is high); otherwise
## let the normal policy strike (which stores Grace).
func ai_pick(c: CharacterData, _ctx) -> String:
	var low := 1.0
	for a in allies_of(c):
		low = minf(low, float(a.current_hp) / maxf(1.0, float(a.max_hp)))
	var want_heal := low < 0.5 or (low < 0.7 and grace(c) >= 3)
	if not want_heal:
		return ""
	for sn in c.skills:
		var s: Skill = c.get_skill_instance(sn)
		if s and s.type == Skill.SkillType.HEAL and c.get_skill_cooldown(sn) <= 0 and s.can_afford(c):
			return sn
	return ""

## Break or Perfect Guard: +1 Grace.
func surge(c: CharacterData, _why: String) -> String:
	gain(c, 1)
	return "%s: Grace +1" % c.name
