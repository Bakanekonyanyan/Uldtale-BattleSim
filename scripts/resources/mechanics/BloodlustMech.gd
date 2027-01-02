# res://scripts/resources/mechanics/BloodlustMech.gd
# Berserker: Bloodlust (docs/design/CLASS_SIGNATURES.md).
#
# Bloodlust 0-100 builds from HP lost, allies hit or falling, basic attacks
# and damage skills; it drains at the start of a turn when nobody touched the
# Berserker since the last one. It raises physical damage, and every basic
# attack heals with it. Skills with mech {"bloodlust": "spend"} spend it all
# for power. At 100: Frenzy (Enraged). Above 50 the Berserker is Dominant and
# draws foes' attacks; War Howl provokes (draws them harder for a while).
extends ClassMech

const TOP := 100

func lust(c: CharacterData) -> int:
	return int(get_res(c, "lust", 0))

func gain(c: CharacterData, n: int) -> String:
	if n <= 0:
		return ""
	var v := add_res(c, "lust", n, TOP)
	if v < int(cfg.get("dominance_at", 50)):
		set_res(c, "frenzied", false)
	if v >= TOP and not get_res(c, "frenzied", false):
		set_res(c, "frenzied", true)
		c.apply_status_effect(Skill.StatusEffect.ENRAGED, int(cfg.get("frenzy_turns", 2)))
		ClassMechanic.peak(c, "Frenzy")
		return " %s falls into a Frenzy!" % c.name
	return ""

func start(c: CharacterData) -> void:
	set_res(c, "lust", int(cfg.get("start", 0)))

func on_turn_start(c: CharacterData) -> String:
	if not get_res(c, "touched", false) and lust(c) > 0:
		add_res(c, "lust", -int(cfg.get("decay", 10)), TOP)
	set_res(c, "touched", false)
	var p := int(get_res(c, "provoke", 0))
	if p > 0:
		set_res(c, "provoke", p - 1)
	return ""

# ------------------------------------------------------------------ building

func on_damaged(c: CharacterData, amount: int, _attacker: CharacterData) -> void:
	if not c.is_alive():
		return
	set_res(c, "touched", true)
	var pct := 100.0 * float(amount) / maxf(1.0, float(c.max_hp))
	gain(c, int(round(pct * float(cfg.get("hp_build", 1.0)) * (1.0 + fx(c, "lust_build")))))

func on_ally_event(c: CharacterData, _ally: CharacterData, event: String) -> void:
	if not c.is_alive():
		return
	gain(c, int(cfg.get("ally_fell" if event == "fell" else "ally_hit", 3)))

func on_attack_hit(c: CharacterData, _target: CharacterData, _damage: int) -> String:
	set_res(c, "touched", true)
	var msg := gain(c, int(round(float(cfg.get("attack_build", 8)) * (1.0 + fx(c, "lust_build")))))
	# the attack heals with the Bloodlust held
	var heal := int(c.max_hp * (float(cfg.get("heal_per", 0.05)) + fx(c, "lust_heal")) * lust(c) / float(TOP))
	if heal > 0 and c.current_hp < c.max_hp:
		var got: int = c.heal(heal)
		if got > 0:
			msg += " (Bloodlust heals %d)" % got
	return msg

# ------------------------------------------------------------------ skills

func before_skill(skill, c: CharacterData, _targets: Array, state: Dictionary) -> float:
	if String(mech(skill, "bloodlust", "")) != "spend":
		return 1.0
	var bl := lust(c)
	state["spent"] = bl
	set_res(c, "lust", 0)
	set_res(c, "frenzied", false)
	if bl > 0:
		state["message"] = "Bloodlust %d spent!" % bl
	return 1.0 + float(mech(skill, "per_point", 0.005)) * bl

func after_skill(skill, c: CharacterData, targets: Array, r: Dictionary, state: Dictionary) -> String:
	var msg := ""
	var g := int(mech(skill, "bloodlust_gain", 0))
	var p := int(mech(skill, "provoke", 0))
	if p > 0:
		set_res(c, "provoke", p)
		msg += " %s provokes the foes!" % c.name
	if g > 0:
		msg += gain(c, g)
	# damage skills that don't spend still feed it, per foe struck
	if not state.has("spent") and skill != null and int(skill.type) in [Skill.SkillType.DAMAGE, Skill.SkillType.DRAIN] and int(r.get("damage", 0)) > 0:
		set_res(c, "touched", true)
		msg += gain(c, int(cfg.get("skill_build", 5)) * maxi(1, targets.size()))
	return msg.strip_edges()

# ------------------------------------------------------------------ effects

func damage_mult(c: CharacterData, _target: CharacterData, physical: bool, _skill) -> float:
	if not physical:
		return 1.0
	return 1.0 + (float(cfg.get("damage_at_max", 0.2)) + fx(c, "lust_damage")) * lust(c) / float(TOP)

func taken_mult(c: CharacterData, _attacker: CharacterData, _physical: bool) -> float:
	return maxf(0.5, 1.0 - fx(c, "dominance_guard")) if dominant(c) else 1.0

func dominant(c: CharacterData) -> bool:
	return lust(c) >= int(cfg.get("dominance_at", 50))

func draw_fire(c: CharacterData) -> float:
	if int(get_res(c, "provoke", 0)) > 0:
		return float(cfg.get("provoke_pull", 0.75))
	if not dominant(c):
		return 0.0
	var at := float(cfg.get("dominance_at", 50))
	return clampf(0.25 + 0.5 * (lust(c) - at) / maxf(1.0, TOP - at), 0.0, 0.75)

func describe(c: CharacterData) -> String:
	var s := "Bloodlust %d" % lust(c)
	if int(get_res(c, "provoke", 0)) > 0:
		s += " · Provoking"
	elif dominant(c):
		s += " · Dominant"
	return s

# ------------------------------------------------------------------ AI

## Spend a full Bloodlust; build it when it's low; attack to heal when hurt.
func ai_pick(c: CharacterData, _ctx) -> String:
	var bl := lust(c)
	var hurt := float(c.current_hp) / maxf(1.0, float(c.max_hp)) < 0.5
	if hurt and bl >= 40:
		return "@attack"
	var spender := ""
	var builder := ""
	for n in c.get_battle_skills() if c.has_method("get_battle_skills") else c.skills:
		var s: Skill = c.get_skill_instance(n)
		if s == null or c.get_skill_cooldown(n) > 0 or not s.can_afford(c):
			continue
		if String(mech(s, "bloodlust", "")) == "spend" and spender == "":
			spender = String(n)
		elif int(mech(s, "bloodlust_gain", 0)) > 0 and builder == "":
			builder = String(n)
	if bl >= 70 and spender != "":
		return spender
	if bl < 30 and builder != "":
		return builder
	return ""

## Break or Perfect Guard: Bloodlust +15.
func surge(c: CharacterData, _why: String) -> String:
	var f := gain(c, int(cfg.get("surge", 15)))
	return ("%s: Bloodlust +%d%s" % [c.name, int(cfg.get("surge", 15)), f]).strip_edges()
