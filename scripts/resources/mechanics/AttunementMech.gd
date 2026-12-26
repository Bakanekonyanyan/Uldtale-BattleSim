# res://scripts/resources/mechanics/AttunementMech.gd
# Elementalist: Attunement (docs/design/CLASS_SIGNATURES.md).
#
# One-element spells (mech {"attune": "FIRE"}: Firebolt, Frost Shard, Spark,
# Glacial Prison, Tidal Wave) attune their element into two slots; a third
# pushes the oldest out. Fusion spells (mech {"fusion": ["FIRE", "ICE"]},
# or ["ANY"] for two different elements) need both elements attuned, deal
# +20% and clear the slots. The same element in both slots is Overcharge:
# the next spell of that element deals +30% and clears the slots.
extends ClassMech

func slots(c: CharacterData) -> Array:
	return get_res(c, "slots", [])

func overcharged(c: CharacterData) -> String:
	var s := slots(c)
	return String(s[0]) if s.size() == 2 and s[0] == s[1] else ""

func start(c: CharacterData) -> void:
	set_res(c, "slots", [])

static func fusion_of(skill) -> Variant:
	return mech(skill, "fusion", null)

## Whether the slots hold what a fusion needs.
func fusion_ready(c: CharacterData, skill) -> bool:
	var need = fusion_of(skill)
	var s := slots(c)
	if s.size() < 2 or s[0] == s[1]:
		return false
	if need is Array and "ANY" in need:
		return true
	if need is Array:
		for e in need:
			if not String(e) in s:
				return false
		return true
	return false

func blocks_skill(skill, c: CharacterData) -> String:
	var need = fusion_of(skill)
	if need == null or fusion_ready(c, skill):
		return ""
	if need is Array and not "ANY" in need:
		return "Attune %s first." % " and ".join(PackedStringArray(need.map(func(e): return String(e).capitalize())))
	return "Attune two different elements first."

func before_skill(skill, c: CharacterData, _targets: Array, state: Dictionary) -> float:
	if fusion_of(skill) != null:
		ClassMechanic.peak(c, "a fusion")
		state["message"] = "Fusion: %s!" % " + ".join(PackedStringArray(slots(c).map(func(e): return String(e).capitalize())))
		set_res(c, "slots", [])
		var refund := int(round(skill.mp_cost_for(c) * fx(c, "fusion_refund")))
		if refund > 0:
			c.restore_mp(refund)
		return 1.0 + float(cfg.get("fusion_bonus", 0.2)) + fx(c, "fusion_power") + _take_surge(c)
	var el := String(mech(skill, "attune", ""))
	if el == "":
		return 1.0
	if overcharged(c) == el:
		state["overcharge"] = true
		state["message"] = "Overcharge!"
		set_res(c, "slots", [])
		return 1.0 + float(cfg.get("overcharge", 0.3)) + fx(c, "overcharge") + _take_surge(c)
	return 1.0

func after_skill(skill, c: CharacterData, _targets: Array, _r: Dictionary, state: Dictionary) -> String:
	var el := String(mech(skill, "attune", ""))
	if el == "" or state.get("overcharge", false):
		return ""
	var s := slots(c).duplicate()
	s.append(el)
	while s.size() > int(cfg.get("slots", 2)):
		s.pop_front()
	set_res(c, "slots", s)
	return " (Attuned: %s)" % describe(c).trim_prefix("Attuned: ")

func _take_surge(c: CharacterData) -> float:
	if not get_res(c, "surge", false):
		return 0.0
	c.remove_meta("cm_surge")
	return float(cfg.get("surge", 0.15))

func describe(c: CharacterData) -> String:
	var s := slots(c)
	if s.is_empty():
		return "Attuned: -"
	var t := "Attuned: " + "·".join(PackedStringArray(s.map(func(e): return String(e).capitalize())))
	if overcharged(c) != "":
		t += " (Overcharge)"
	return t

# ------------------------------------------------------------------ AI

func _ready_skills(c: CharacterData) -> Array:
	var out: Array = []
	for n in c.get_battle_skills() if c.has_method("get_battle_skills") else c.skills:
		var s: Skill = c.get_skill_instance(n)
		if s and c.get_skill_cooldown(n) <= 0 and s.can_afford(c):
			out.append(s)
	return out

## A fusion when one is ready; an Overcharged spell; otherwise attune the
## element the best fusion still lacks.
func ai_pick(c: CharacterData, _ctx) -> String:
	var ready := _ready_skills(c)
	var oc := overcharged(c)
	var best: Skill = null
	for s in ready:
		if fusion_of(s) != null and (best == null or s.power > best.power):
			best = s
	if best:
		return String(best.name)
	if oc != "":
		for s in ready:
			if String(mech(s, "attune", "")) == oc and int(s.type) == Skill.SkillType.DAMAGE:
				return String(s.name)
	# work toward the strongest fusion known (cooldowns permitting)
	var want: Array = []
	var top := -1
	for n in c.get_battle_skills() if c.has_method("get_battle_skills") else c.skills:
		var s: Skill = c.get_skill_instance(n)
		var need = fusion_of(s) if s else null
		if need is Array and not "ANY" in need and c.get_skill_cooldown(n) <= 1 and s.power > top:
			top = s.power
			want = need
	var have := slots(c)
	for e in want:
		if String(e) in have:
			continue
		for s in ready:
			if String(mech(s, "attune", "")) == String(e):
				return String(s.name)
	return ""

## Break or Perfect Guard: the next fusion or Overcharge is +15% stronger.
func surge(c: CharacterData, _why: String) -> String:
	set_res(c, "surge", true)
	return "%s: the next fusion surges" % c.name
