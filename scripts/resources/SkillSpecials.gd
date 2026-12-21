# res://scripts/resources/SkillSpecials.gd
# Skill effects that are more than damage, healing or a status: a skill's
# "special" block in data/skills.json. Talent mutations can add to it
# ({"type": "mutate", "skill": "Sacred Ward", "special": {"burn": true}}).
#
#   "special": {"kind": "ward"}        a barrier on each target: power% of the
#                                      caster's max HP. "burn": the attacker that
#                                      breaks it catches fire.
#   "special": {"kind": "vow", "share": 0.5}
#                                      the caster takes `share` of the damage
#                                      the target takes, for `duration` of the
#                                      caster's turns.
#   "special": {"kind": "summon", "id": "treant", "count": 1}
#                                      call creatures from data/summons.json
#                                      (Summons.gd).
#   "special": {"kind": "cleanse"}     remove harmful statuses from the targets.
#   "special": {"kind": "sanctuary"}   targets can't drop below 1 HP for
#                                      `duration` of their own turns. "stagger":
#                                      enemies that strike them are Staggered.
#
# State lives in metas on the characters and is cleared when a battle ends
# (clear) or when the effect runs out (on_turn_start).
class_name SkillSpecials
extends RefCounted

const METAS := ["barrier", "ward_burn", "guarded_by", "guard_share", "vow_target", "vow_turns",
		"sanctuary_turns", "sanctuary_stagger"]

static func apply(skill, user: CharacterData, targets: Array) -> String:
	var sp: Dictionary = skill.special
	match String(sp.get("kind", "")):
		"summon":
			return Summons.summon(user, String(sp.get("id", "")), int(sp.get("count", 1)))
		"cleanse":
			var names: Array = []
			for t in targets:
				if t != null and t.is_alive() and Summons.cleanse(t) > 0:
					names.append(t.name)
			if names.is_empty():
				return ""
			return "%s washes %s clean." % [skill.name, ", ".join(names)]
		"ward":
			var amount := int(round(user.max_hp * float(skill.power) / 100.0))
			var names: Array = []
			for t in targets:
				if t == null or not t.is_alive():
					continue
				t.set_meta("barrier", int(t.get_meta("barrier", 0)) + amount)
				if bool(sp.get("burn", false)):
					t.set_meta("ward_burn", true)
				names.append(t.name)
			if names.is_empty():
				return ""
			return "%s wards %s (%d)." % [skill.name, ", ".join(names), amount]
		"vow":
			var t: CharacterData = null
			for x in targets:
				if x != null and x != user and x.is_alive():
					t = x
					break
			if t == null:
				return "%s finds no one to protect." % skill.name
			end_vow(user)
			t.set_meta("guarded_by", user)
			t.set_meta("guard_share", float(sp.get("share", 0.5)))
			user.set_meta("vow_target", t)
			user.set_meta("vow_turns", max(1, int(skill.duration)))
			return "%s swears to shield %s: %d%% of the blows meant for them are taken instead." % [user.name, t.name, int(float(sp.get("share", 0.5)) * 100)]
		"sanctuary":
			var names: Array = []
			for t in targets:
				if t == null or not t.is_alive():
					continue
				t.set_meta("sanctuary_turns", max(1, int(skill.duration)))
				if bool(sp.get("stagger", false)):
					t.set_meta("sanctuary_stagger", true)
				names.append(t.name)
			if names.is_empty():
				return ""
			return "Holy ground: %s can't fall for %d turns." % [", ".join(names), int(skill.duration)]
	return ""

## A skill whose whole effect is its special (no damage, heal, buff or status).
static func is_pure(skill) -> bool:
	return not skill.special.is_empty() and skill.type == Skill.SkillType.BUFF \
		and skill.attribute_targets.is_empty() and skill.status_effects.filter(func(e): return e != Skill.StatusEffect.NONE).is_empty()

## A character stored in a meta, or null (get_meta errors on a missing key
## when the default is null).
static func _ref(c: CharacterData, key: String):
	return c.get_meta(key) if c.has_meta(key) else null

static func is_guarding(c: CharacterData) -> bool:
	return c != null and int(c.get_meta("vow_turns", 0)) > 0 and _ref(c, "vow_target") != null

static func end_vow(guardian: CharacterData) -> void:
	var t = _ref(guardian, "vow_target")
	if t is CharacterData and _ref(t, "guarded_by") == guardian:
		t.remove_meta("guarded_by")
		t.remove_meta("guard_share")
	for m in ["vow_target", "vow_turns"]:
		if guardian.has_meta(m):
			guardian.remove_meta(m)

## Part of a hit on `c` that its guardian takes instead. Returns what is left.
static func redirect(c: CharacterData, amount: float, attacker: CharacterData) -> float:
	var g = _ref(c, "guarded_by")
	if not (g is CharacterData) or g == c or not g.is_alive() or not is_guarding(g) or amount <= 0:
		return amount
	var share := amount * float(c.get_meta("guard_share", 0.5))
	var mult := 1.0
	if g.talents:
		mult = g.talents.defense_mult({"attacker": attacker, "physical": true, "elements": []})
	g.take_damage(share * mult, null)
	return amount - share

## After a hit has landed on `c`: wards that broke, holy ground that held.
static func after_hit(c: CharacterData, barrier_before: int, attacker: CharacterData) -> void:
	if barrier_before > 0 and int(c.get_meta("barrier", 0)) <= 0:
		if c.get_meta("ward_burn", false) and attacker and attacker != c and attacker.is_alive():
			attacker.apply_status_effect(Skill.StatusEffect.BURN, 2)
		if c.has_meta("ward_burn"):
			c.remove_meta("ward_burn")
	if int(c.get_meta("sanctuary_turns", 0)) > 0:
		if c.current_hp < 1:
			c.current_hp = 1
		if c.get_meta("sanctuary_stagger", false) and attacker and attacker != c and attacker.is_alive():
			attacker.apply_status_effect(Skill.StatusEffect.STAGGERED, 1)

## At the start of `c`'s turn: count down vows and holy ground. Returns a log line.
static func on_turn_start(c: CharacterData) -> String:
	var out := ""
	if c.has_meta("vow_turns"):
		var n := int(c.get_meta("vow_turns")) - 1
		var t = _ref(c, "vow_target")
		if n <= 0 or not (t is CharacterData) or not t.is_alive():
			if t is CharacterData:
				out += "%s's vow over %s ends.\n" % [c.name, t.name]
			end_vow(c)
		else:
			c.set_meta("vow_turns", n)
	if c.has_meta("sanctuary_turns"):
		var s := int(c.get_meta("sanctuary_turns")) - 1
		if s <= 0:
			c.remove_meta("sanctuary_turns")
			if c.has_meta("sanctuary_stagger"):
				c.remove_meta("sanctuary_stagger")
			out += "The holy ground under %s fades.\n" % c.name
		else:
			c.set_meta("sanctuary_turns", s)
	return out

## Battle over: drop every special state on `c`.
static func clear(c: CharacterData) -> void:
	if c == null:
		return
	for m in METAS:
		if c.has_meta(m):
			c.remove_meta(m)
