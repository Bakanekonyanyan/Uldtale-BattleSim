# res://scripts/resources/mechanics/TalismanMech.gd
# Kannagi: Talismans and Kotodama (docs/design/CLASS_SIGNATURES.md).
#
# Talismans: every heal, buff or revive the Kannagi casts on allies leaves a
# talisman on them (one each; a new one replaces the old) that fires once:
#   Struck     the bearer's next hit heals it (a share of its max HP).
#   Faltering  the bearer dropping below 40% HP heals it more.
#   Fouled     at the start of the Kannagi's turn a bearer with a harmful
#              status is cleansed.
# Which kind the next cast leaves is chosen with a free action ("ink", once
# a turn; Struck by default). Damage the Kannagi deals leaves Spite on the
# foes it hits: their next blow is blunted and burns them
# (ClassMechanic.resolve_hit).
# Kotodama: words of power (skills with mech {"word": true}) are spoken now
# and land at the start of the Kannagi's next turn at +40%.
extends ClassMech

const INKS := ["struck", "faltering", "fouled"]

func ink(c: CharacterData) -> String:
	return String(get_res(c, "ink", "struck"))

func start(c: CharacterData) -> void:
	set_res(c, "ink", "struck")

func _tconf(kind: String) -> Dictionary:
	return conf.get("talismans", {}).get(kind, {})

func _power(c: CharacterData) -> float:
	return 1.0 + fx(c, "talisman_power")

# ------------------------------------------------------------------ ink

func free_actions(c: CharacterData) -> Array:
	var out: Array = []
	for k in INKS:
		if k != ink(c):
			out.append({"id": "ink_" + k, "label": "%s Talisman" % k.capitalize(),
				"tip": String(_tconf(k).get("tip", ""))})
	return out

func do_free_action(c: CharacterData, id: String) -> String:
	var k := id.trim_prefix("ink_")
	if not k in INKS:
		return ""
	var used: Array = c.get_meta("cm_free_used", []).duplicate()
	for x in INKS:
		if not ("ink_" + x) in used:
			used.append("ink_" + x)
	c.set_meta("cm_free_used", used)
	set_res(c, "ink", k)
	return "%s inks %s talismans." % [c.name, k.capitalize()]

# ------------------------------------------------------------------ placing

func _place(c: CharacterData, ally: CharacterData) -> void:
	if ally == null or not ally.is_alive():
		return
	ally.set_meta("cm_talisman", {"kind": ink(c), "from": c.name})
	ally.set_meta("cm_talisman_by", weakref(c))

func _spite(c: CharacterData, foe: CharacterData) -> void:
	if foe == null or not foe.is_alive():
		return
	# rules.spite_cut_max caps the stack (talents add to the base cut)
	foe.set_meta("cm_spite", {"cut": minf(float(cfg.get("spite_cut_max", 0.9)), float(cfg.get("spite_cut", 0.4)) + fx(c, "spite_cut")),
		"recoil": float(cfg.get("spite_recoil", 0.5)) * _power(c)})

func before_skill(skill, c: CharacterData, targets: Array, state: Dictionary) -> float:
	if not bool(mech(skill, "word", false)):
		return 1.0
	# spoken now, lands next turn
	set_res(c, "word", {"skill": String(skill.name), "targets": targets.map(func(t): return weakref(t))})
	state["cancel"] = true
	state["message"] = "%s speaks %s; the word will land next turn." % [c.name, skill.name]
	return 1.0

func after_skill(skill, c: CharacterData, targets: Array, r: Dictionary, state: Dictionary) -> String:
	if state.get("cancel", false) or skill == null:
		return ""
	var t := int(skill.type)
	if t in [Skill.SkillType.HEAL, Skill.SkillType.BUFF, Skill.SkillType.REVIVE]:
		var n := 0
		for a in targets:
			if a is CharacterData and BattleFormulas.is_hero_side(a) == BattleFormulas.is_hero_side(c):
				_place(c, a)
				n += 1
		if n > 0:
			return " (%s talisman%s placed)" % [ink(c).capitalize(), "s" if n > 1 else ""]
	elif t in [Skill.SkillType.DAMAGE, Skill.SkillType.DRAIN] and int(r.get("damage", 0)) > 0:
		for f in targets:
			if f is CharacterData and BattleFormulas.is_hero_side(f) != BattleFormulas.is_hero_side(c):
				_spite(c, f)
	return ""

# ------------------------------------------------------------------ firing

func _fire(c: CharacterData, bearer: CharacterData, event: String) -> void:
	if not bearer.has_meta("cm_talisman") or not bearer.is_alive():
		return
	var tal: Dictionary = bearer.get_meta("cm_talisman")
	var kind := String(tal.get("kind", ""))
	var heal := 0
	match kind:
		"struck":
			if event != "hit":
				return
			heal = int(round(bearer.max_hp * float(_tconf(kind).get("heal", 0.08)) * _power(c)))
		"faltering":
			var at := float(_tconf(kind).get("at", 0.4)) + fx(c, "faltering_at")
			if float(bearer.current_hp) / maxf(1.0, float(bearer.max_hp)) >= at:
				return
			heal = int(round(bearer.max_hp * float(_tconf(kind).get("heal", 0.15)) * _power(c)))
		_:
			return
	bearer.remove_meta("cm_talisman")
	var got: int = bearer.heal(heal)
	ClassMechanic.note("%s's %s talisman burns: +%d HP." % [bearer.name, kind.capitalize(), got])

func on_ally_event(c: CharacterData, ally: CharacterData, event: String) -> void:
	if event == "hit":
		_fire(c, ally, "hit")

func on_damaged(c: CharacterData, _amount: int, _attacker: CharacterData) -> void:
	_fire(c, c, "hit")

func on_turn_start(c: CharacterData) -> String:
	var lines: Array = []
	# Fouled talismans cleanse
	for a in ClassMech.allies_of(c):
		if a.has_meta("cm_talisman") and String(a.get_meta("cm_talisman").get("kind", "")) == "fouled":
			if Summons.cleanse(a) > 0:
				a.remove_meta("cm_talisman")
				lines.append("%s's Fouled talisman burns the affliction away." % a.name)
	# a word spoken last turn lands now
	var w = get_res(c, "word", {})
	if w is Dictionary and not w.is_empty():
		c.remove_meta("cm_word")
		var msg := _land(c, w)
		if msg != "":
			lines.append(msg)
	return "\n".join(PackedStringArray(lines))

func _land(c: CharacterData, w: Dictionary) -> String:
	var s: Skill = c.get_skill_instance(String(w.get("skill", "")))
	if s == null or not c.is_alive():
		return ""
	var tgts: Array = []
	for ref in w.get("targets", []):
		var t = ref.get_ref() if ref is WeakRef else null
		if t is CharacterData and t.is_alive():
			tgts.append(t)
	if s.target == Skill.TargetType.ALL_ENEMIES:
		tgts = ClassMech.foes_of(c)
	elif tgts.is_empty():
		var foes := ClassMech.foes_of(c)
		if not foes.is_empty():
			tgts = [foes[0]]
	if tgts.is_empty():
		return "%s's word finds no one to hear it." % c.name
	var old := s.power
	s.power = int(round(s.power * (1.0 + float(cfg.get("word_bonus", 0.4)) + fx(c, "word_power"))))
	var r: Dictionary = s._use(c, tgts)
	s.power = old
	ClassMechanic.peak(c, "a word of power")
	if int(r.get("damage", 0)) > 0:
		for f in tgts:
			_spite(c, f)
	return ("The word lands: %s %s" % [s.name, String(r.get("message", ""))]).strip_edges()

func describe(c: CharacterData) -> String:
	var s := "Ink: %s" % ink(c).capitalize()
	if c.has_meta("cm_word"):
		s += " · Word pending"
	return s

# ------------------------------------------------------------------ AI

## Faltering ink while someone is low, Fouled while someone is afflicted,
## otherwise Struck.
func ai_free(c: CharacterData, _ctx) -> Array:
	var want := "struck"
	for a in ClassMech.allies_of(c):
		if float(a.current_hp) / maxf(1.0, float(a.max_hp)) < 0.5:
			want = "faltering"
	if want == "struck":
		for a in ClassMech.allies_of(c):
			for e in Summons.HARMFUL:
				if a.status_manager and a.status_manager.has_effect(e):
					want = "fouled"
	return [] if want == ink(c) else ["ink_" + want]

## Break or Perfect Guard: a Struck talisman on the most wounded ally.
func surge(c: CharacterData, _why: String) -> String:
	var low: CharacterData = null
	for a in ClassMech.allies_of(c):
		if low == null or float(a.current_hp) / maxf(1.0, float(a.max_hp)) < float(low.current_hp) / maxf(1.0, float(low.max_hp)):
			low = a
	if low == null:
		return ""
	low.set_meta("cm_talisman", {"kind": "struck", "from": c.name})
	return "%s: a Struck talisman on %s" % [c.name, low.name]
