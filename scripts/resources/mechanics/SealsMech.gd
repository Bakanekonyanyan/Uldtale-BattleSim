# res://scripts/resources/mechanics/SealsMech.gd
# Shinobi: Hand Seals (docs/design/CLASS_SIGNATURES.md).
#
# Tiger, Dragon, Bird and Rat seals are free actions (two a turn, more with
# talents) that fill a row of three; a fourth pushes the oldest out. The
# Release skill fires the jutsu the row's order spells (conf "jutsu": the
# whole row first, then its last two seals), paying part of the jutsu's MP
# cost, and clears the row. An order nobody taught fizzles.
# A new Shinobi knows the orders marked "known"; the rest are found by
# releasing them and kept in town_state["seal_orders"] (Compendium list).
# Twin Fangs (Kage T4) makes a dual-wielding Attack strike twice (talent double_strike, CombatEngine).
extends ClassMech

const SEALS := ["tiger", "dragon", "bird", "rat"]

func row(c: CharacterData) -> Array:
	return get_res(c, "row", [])

static func key_of(seals: Array) -> String:
	return "-".join(PackedStringArray(seals))

func table() -> Dictionary:
	return conf.get("jutsu", {})

## Orders this character knows: the taught ones plus its discoveries.
func known(c: CharacterData) -> Array:
	var out: Array = []
	for k in table():
		if bool(table()[k].get("known", false)):
			out.append(k)
	if c and "town_state" in c:
		for k in c.town_state.get("seal_orders", []):
			if not k in out:
				out.append(k)
	return out

## The order the row spells: {"key", "jutsu"} or {} when it spells nothing.
func spelled(c: CharacterData) -> Dictionary:
	var r := row(c)
	for n in [3, 2]:
		if r.size() >= n:
			var k := key_of(r.slice(r.size() - n))
			if table().has(k):
				return {"key": k, "jutsu": table()[k]}
	return {}

func per_turn(c: CharacterData) -> int:
	return int(cfg.get("seals_per_turn", 2)) + int(fx(c, "seal_speed"))

func start(c: CharacterData) -> void:
	set_res(c, "row", [])
	set_res(c, "woven", 0)

func on_turn_start(c: CharacterData) -> String:
	set_res(c, "woven", 0)
	return ""

func free_actions(c: CharacterData) -> Array:
	if int(get_res(c, "woven", 0)) >= per_turn(c):
		return []
	var out: Array = []
	for s in SEALS:
		out.append({"id": "seal_" + s, "label": "%s Seal" % s.capitalize(),
			"tip": "Weave the %s seal (free, %d a turn). Release fires the jutsu the seals spell." % [s.capitalize(), per_turn(c)]})
	return out

func do_free_action(c: CharacterData, id: String) -> String:
	var s := id.trim_prefix("seal_")
	if not s in SEALS:
		return ""
	# the same seal may be woven twice in a turn: only the count limits it
	var used: Array = c.get_meta("cm_free_used", []).duplicate()
	used.erase(id)
	c.set_meta("cm_free_used", used)
	var r := row(c).duplicate()
	r.append(s)
	while r.size() > int(cfg.get("row", 3)):
		r.pop_front()
	set_res(c, "row", r)
	set_res(c, "woven", int(get_res(c, "woven", 0)) + 1)
	return "%s weaves the %s seal." % [c.name, s.capitalize()]

# ------------------------------------------------------------------ Release

func _is_release(skill) -> bool:
	return bool(mech(skill, "release", false))

func _jutsu_skill(j: Dictionary) -> Skill:
	var d = DataRegistry.get_data("skills")
	var sd = d.get("skills", {}).get(String(j.get("skill", "")), null) if d is Dictionary else null
	return Skill.create_from_dict(sd) if sd is Dictionary else null

func _cost(c: CharacterData, j: Dictionary) -> int:
	var s := _jutsu_skill(j)
	if s == null:
		return 0
	return int(round(s.mp_cost_for(c) * float(cfg.get("release_cost", 0.5))))

func blocks_skill(skill, c: CharacterData) -> String:
	if not _is_release(skill):
		return ""
	if row(c).size() < 2:
		return "Weave at least two seals first."
	var sp := spelled(c)
	if not sp.is_empty() and not get_res(c, "free_release", false) and c.current_mp < _cost(c, sp.jutsu):
		return "Not enough MP for the jutsu."
	return ""

func before_skill(skill, c: CharacterData, targets: Array, state: Dictionary) -> float:
	if not _is_release(skill):
		return 1.0
	var sp := spelled(c)
	var order := " - ".join(PackedStringArray(row(c).map(func(x): return String(x).capitalize())))
	set_res(c, "row", [])
	if sp.is_empty():
		state["message"] = "The seals (%s) spell nothing; the chakra fizzles." % order
		return 1.0
	var j: Dictionary = sp.jutsu
	var js := _jutsu_skill(j)
	if js == null:
		return 1.0
	if get_res(c, "free_release", false):
		c.remove_meta("cm_free_release")
	else:
		c.current_mp = maxi(0, c.current_mp - _cost(c, j))
	js.power = int(round(js.power * (float(j.get("power", 1.0)) + fx(c, "jutsu_power"))))
	var tgts := targets
	match js.target:
		Skill.TargetType.ALL_ENEMIES:
			tgts = ClassMech.foes_of(c)
		Skill.TargetType.SELF:
			tgts = [c]
		Skill.TargetType.ALL_ALLIES:
			tgts = ClassMech.allies_of(c)
		Skill.TargetType.ALLY:
			tgts = [c]
	var label := String(j.get("name", js.name))
	var head := "%s: %s!" % [order, label]
	# a new discovery is kept for good
	if not String(sp.key) in known(c) and "town_state" in c:
		var found: Array = c.town_state.get("seal_orders", []).duplicate()
		found.append(String(sp.key))
		c.town_state["seal_orders"] = found
		head += " (New jutsu discovered!)"
	if String(sp.key).split("-").size() >= 3:
		ClassMechanic.peak(c, "a three-seal jutsu")
	var r: Dictionary = js._use(c, tgts)
	state["jutsu_damage"] = int(r.get("damage", 0))
	state["jutsu_healing"] = int(r.get("healing", 0))
	state["message"] = (head + " " + String(r.get("message", ""))).strip_edges()
	return 1.0

func after_skill(skill, _c: CharacterData, _targets: Array, r: Dictionary, state: Dictionary) -> String:
	if _is_release(skill):
		r["damage"] = int(state.get("jutsu_damage", 0))
		r["healing"] = int(state.get("jutsu_healing", 0))
	return ""

# ------------------------------------------------------------------ attacks

func extra_attacks(c: CharacterData) -> int:
	return mini(1, int(fx(c, "extra_attacks")))

func damage_mult(c: CharacterData, _target: CharacterData, _physical: bool, skill) -> float:
	if skill == null and int(c.get_meta("cm_attacks_made", 0)) >= 1:
		return float(cfg.get("second_attack", 0.8))
	return 1.0

func describe(c: CharacterData) -> String:
	var r := row(c)
	if r.is_empty():
		return "Seals: -"
	return "Seals: " + "·".join(PackedStringArray(r.map(func(x): return String(x).capitalize())))

# ------------------------------------------------------------------ AI

## Weave toward the strongest known order the MP allows, then release.
func _ai_order(c: CharacterData) -> String:
	var best := ""
	var best_len := 0
	for k in known(c):
		var j: Dictionary = table().get(k, {})
		if c.current_mp < _cost(c, j) + 5:
			continue
		var js := _jutsu_skill(j)
		if js == null or int(js.type) != Skill.SkillType.DAMAGE:
			continue
		var n := String(k).split("-").size()
		if n > best_len:
			best = k
			best_len = n
	return best

func ai_free(c: CharacterData, _ctx) -> Array:
	var order := String(get_res(c, "ai_order", ""))
	var r := row(c)
	if order == "" or not key_of(r).is_empty() and not order.begins_with(key_of(r)):
		set_res(c, "row", [])
		r = []
		order = _ai_order(c)
		set_res(c, "ai_order", order)
	if order == "":
		return []
	var want := order.split("-")
	var out: Array = []
	var room := per_turn(c) - int(get_res(c, "woven", 0))
	for i in range(r.size(), want.size()):
		if out.size() >= room:
			break
		out.append("seal_" + want[i])
	return out

func ai_pick(c: CharacterData, _ctx) -> String:
	var order := String(get_res(c, "ai_order", ""))
	if order != "" and key_of(row(c)) == order:
		set_res(c, "ai_order", "")
		for n in c.get_battle_skills() if c.has_method("get_battle_skills") else c.skills:
			var s: Skill = c.get_skill_instance(n)
			if s and _is_release(s) and s.can_afford(c):
				return String(n)
	return ""

## Break or Perfect Guard: the next Release costs no MP.
func surge(c: CharacterData, _why: String) -> String:
	set_res(c, "free_release", true)
	return "%s: the next Release is free" % c.name
