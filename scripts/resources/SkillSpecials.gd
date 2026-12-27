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
#                                      (Summons.gd). "corpse": a fallen foe's
#                                      body pays instead (the HP cost comes back).
#                                      "per_corpse": one per unused corpse
#                                      ("min".."max"). "no_limit", "turns",
#                                      "explode" (Grand Danse).
#   "special": {"kind": "bind", "below": 0.3}
#                                      a foe at or below 30% HP fights for the
#                                      caster for the rest of the battle
#                                      ("weaken": its stats x, "harvest": MP share
#                                      back to the caster when it falls).
#   "special": {"kind": "command"}     every summon of the caster strikes the
#                                      target next. "sacrifice": 3.0 - give up a
#                                      summon for x power (before_use).
#   "special": {"kind": "host", "spirit": "fenrisulfr"} / "drum" / "great_hunt"
#                                      Spirit Hosting (SpiritHost.gd).
#   "special": {"kind": "curse_rise", "turns": 2}
#                                      a target that dies while cursed rises as
#                                      the caster's summon for `turns` turns.
#   "special": {"kind": "cleanse"}     remove harmful statuses from the targets.
#   "special": {"kind": "mechanic"}    nothing here: the class mechanic does the
#                                      work (Shinobi Release, ClassMechanic.gd).
#   "special": {"kind": "sanctuary"}   targets can't drop below 1 HP for
#                                      `duration` of their own turns. "stagger":
#                                      enemies that strike them are Staggered.
#   "special": {"kind": "shelter", "reduce": 0.2}
#                                      targets take `reduce` less damage for
#                                      `duration` of their turns. "thorns": 0.15
#                                      - attackers take that share back.
#   "special": {"kind": "ground", "reduce": 0.05}
#                                      hallowed ground for `duration` turns: the
#                                      caster's foes take a holy hit (skill power,
#                                      x "damage_mult") at each of their turns,
#                                      "blind" may blind them; the caster's allies
#                                      take `reduce` less and "heal" back a share
#                                      of max HP each turn.
#   vow extras: "targets": 2 binds a second ally (the most hurt), "all": true
#                                      binds every ally.
#   Modifiers any special may carry (talent mutations add them too):
#     "taunt": true      the caster draws single-target attacks for `duration`
#     "self_reduce": 0.2 the caster takes 20% less until their next turn
#     "defend": true     the caster counts as Defending until their next turn
#     "brand_jump": true a target that dies Branded passes the brand on
#     "brand_truth": true Branded targets can't dodge and lose a buff
#
# State lives in metas on the characters and is cleared when a battle ends
# (clear) or when the effect runs out (on_turn_start).
class_name SkillSpecials
extends RefCounted

const METAS := ["barrier", "ward_burn", "guarded_by", "guard_share", "vow_target", "vow_turns",
		"sanctuary_turns", "sanctuary_stagger", "vow_extra", "taunt_turns", "shelter_reduce", "shelter_turns",
		"shelter_thorns", "ground_turns", "ground_dmg", "ground_reduce", "ground_heal", "ground_blind",
		"saves_used", "block_bonus", "ally_low_turns", "brand_jump", "no_dodge", "barrier_from"]

## Combat-log lines from effects that fire inside take_damage (saves,
## intercepts, thorns); BattleRules.after_action hands them to the log.
static var notes: Array[String] = []
static var _intercepting := false

static func note(t: String) -> void:
	notes.append(t)

static func take_notes() -> Array[String]:
	var out: Array[String] = notes.duplicate()
	notes.clear()
	return out

## Living characters on `c`'s side / the other side of the current battle.
static func allies_of(c: CharacterData) -> Array:
	var ctx = Summons.ctx()
	if ctx == null or c == null:
		return []
	var side: Array = ctx.get_heroes() if BattleFormulas.is_hero_side(c) else ctx.enemies
	return side.filter(func(x): return x != null and x.is_alive())

static func foes_of(c: CharacterData) -> Array:
	var ctx = Summons.ctx()
	if ctx == null or c == null:
		return []
	var side: Array = ctx.enemies if BattleFormulas.is_hero_side(c) else ctx.get_heroes()
	return side.filter(func(x): return x != null and x.is_alive())

static func apply(skill, user: CharacterData, targets: Array) -> String:
	var out := _apply_kind(skill, user, targets)
	var extra := _modifiers(skill, user, targets)
	return (out + " " + extra).strip_edges() if extra != "" else out

static func _apply_kind(skill, user: CharacterData, targets: Array) -> String:
	var sp: Dictionary = skill.special
	match String(sp.get("kind", "")):
		"summon":
			return _summon(skill, user, sp)
		"host", "drum", "great_hunt":
			return SpiritHost.apply(skill, user, sp)
		"bind":
			var foe: CharacterData = null
			for t in targets:
				if t != null and t.is_alive() and not BattleFormulas.is_hero_side(t):
					foe = t
					break
			if foe == null:
				return ""
			var below := float(sp.get("below", 0.3))
			if float(foe.current_hp) / max(1, foe.max_hp) > below:
				return "%s resists: it must be below %d%% HP to be bound." % [foe.name, int(round(below * 100))]
			var s = Summons.bind_foe(user, foe, float(sp.get("weaken", 1.0)), float(sp.get("harvest", 0.0)))
			return "%s binds %s's soul: %s fights for you now!" % [user.name, foe.name, s.name]
		"command":
			for t in targets:
				if t != null and t.is_alive() and Summons.command(user, t) > 0:
					return "Your summons turn on %s." % t.name
			return ""
		"curse_rise":
			for t in targets:
				if t != null and t.is_alive() and not BattleFormulas.is_hero_side(t):
					t.set_meta("rise_for", weakref(user))
					t.set_meta("rise_turns", int(sp.get("turns", 2)))
			return ""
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
				t.set_meta("barrier_from", user)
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
			var others: Array = allies_of(user).filter(func(x): return x != user and not Summons.is_summon(x))
			if t == null and bool(sp.get("all", false)) and not others.is_empty():
				t = others[0]
			if t == null:
				return "%s finds no one to protect." % skill.name
			end_vow(user)
			var share := float(sp.get("share", 0.5))
			var bound: Array = [t]
			if bool(sp.get("all", false)):
				bound = [t] + others.filter(func(x): return x != t)
			elif int(sp.get("targets", 1)) > 1:   # Oath of Two: the most hurt besides
				others.sort_custom(func(a, b): return float(a.current_hp) / max(1, a.max_hp) < float(b.current_hp) / max(1, b.max_hp))
				for x in others:
					if bound.size() >= int(sp.targets):
						break
					if x != t:
						bound.append(x)
			for x in bound:
				x.set_meta("guarded_by", user)
				x.set_meta("guard_share", share)
			user.set_meta("vow_target", t)
			if bound.size() > 1:
				user.set_meta("vow_extra", bound.slice(1))
			user.set_meta("vow_turns", max(1, int(skill.duration)))
			return "%s swears to shield %s: %d%% of the blows meant for them are taken instead." % [user.name, ", ".join(bound.map(func(x): return x.name)), int(share * 100)]
		"shelter":
			var names: Array = []
			for x in targets:
				if x == null or not x.is_alive():
					continue
				x.set_meta("shelter_reduce", float(sp.get("reduce", 0.2)))
				x.set_meta("shelter_turns", max(1, int(skill.duration)))
				if float(sp.get("thorns", 0.0)) > 0.0:
					x.set_meta("shelter_thorns", float(sp.thorns))
				elif x.has_meta("shelter_thorns"):
					x.remove_meta("shelter_thorns")
				names.append(x.name)
			if names.is_empty():
				return ""
			return "%s: %s take %d%% less damage." % [skill.name, ", ".join(names), int(round(float(sp.get("reduce", 0.2)) * 100))]
		"ground":
			var turns: int = maxi(1, int(skill.duration))
			var hit_foes: Array = []
			for f in foes_of(user):
				var dmg := 0
				if skill.power > 0:
					dmg = int(round(BattleFormulas.hit_damage(user, f, false, skill.power, -1, skill) * float(sp.get("damage_mult", 1.0))))
				f.set_meta("ground_turns", turns)
				f.set_meta("ground_dmg", dmg)
				if bool(sp.get("blind", false)):
					f.set_meta("ground_blind", true)
				hit_foes.append(f.name)
			for a in allies_of(user):
				a.set_meta("ground_turns", turns)
				a.set_meta("ground_reduce", float(sp.get("reduce", 0.0)))
				a.set_meta("ground_heal", float(sp.get("heal", 0.0)))
			return "%s hallows the ground for %d turns." % [skill.name, turns]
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

## Modifiers any special may carry (see the header). Returns a log line.
static func _modifiers(skill, user: CharacterData, targets: Array) -> String:
	var sp: Dictionary = skill.special
	var out: Array = []
	if bool(sp.get("taunt", false)):
		user.set_meta("taunt", true)
		user.set_meta("taunt_turns", max(1, int(skill.duration)))
		out.append("%s draws the foes' attention." % user.name)
	if float(sp.get("self_reduce", 0.0)) > 0.0:
		user.set_meta("shelter_reduce", float(sp.self_reduce))
		user.set_meta("shelter_turns", 1)
	if bool(sp.get("defend", false)):
		user.is_defending = true
	for t in targets:
		if t == null or not t.is_alive() or BattleFormulas.is_hero_side(t) == BattleFormulas.is_hero_side(user):
			continue
		if not t.has_status_effect(Skill.StatusEffect.BRANDED):
			continue
		if bool(sp.get("brand_jump", false)):
			t.set_meta("brand_jump", true)
		if bool(sp.get("brand_truth", false)):
			t.set_meta("no_dodge", true)
			for b in [Skill.StatusEffect.REGENERATION, Skill.StatusEffect.ENRAGED, Skill.StatusEffect.REFLECT, Skill.StatusEffect.EVASIVE]:
				if t.has_status_effect(b):
					t.remove_status_effect(b)
					out.append("The brand burns away %s's %s." % [t.name, Skill.StatusEffect.keys()[b].capitalize()])
					break
	return " ".join(out)

static func _summon(skill, user: CharacterData, sp: Dictionary) -> String:
	var id := String(sp.get("id", ""))
	var opts := {"no_limit": bool(sp.get("no_limit", false))}
	if sp.has("turns"):
		opts["turns"] = int(sp.turns)
	if float(sp.get("explode", 0.0)) > 0.0:
		opts["explode"] = float(sp.explode)
	if bool(sp.get("per_corpse", false)):   # Danse Macabre: every body rises
		var n := 0
		while n < int(sp.get("max", 4)) and Summons.take_corpse() != null:
			n += 1
		return Summons.summon(user, id, clampi(max(n, int(sp.get("min", 1))), 1, int(sp.get("max", 4))), opts)
	var note := ""
	if bool(sp.get("corpse", false)):        # Raise Dead: a body pays instead of blood
		var body = Summons.take_corpse()
		if body:
			var refund := int(round(user.max_hp * float(skill.hp_cost)))
			user.current_hp = min(user.max_hp, user.current_hp + refund)
			note = " (from %s's corpse)" % body.name
	return Summons.summon(user, id, int(sp.get("count", 1)), opts) + note

## Before a skill resolves: Marrow Lance gives up a summon for more power.
## Returns the power multiplier (1.0 = none) and a log line.
static func before_use(skill, user: CharacterData) -> Dictionary:
	var x := float(skill.special.get("sacrifice", 0.0))
	if x <= 1.0:
		return {"mult": 1.0, "message": ""}
	var mine := Summons.living(user)
	if mine.is_empty():
		return {"mult": 1.0, "message": ""}
	var gone = mine[0]
	Summons.dismiss(gone)
	return {"mult": x, "message": "%s gives up %s to the spear." % [user.name, gone.name]}

## A skill whose whole effect is its special (no damage, heal, buff or status).
static func is_pure(skill) -> bool:
	return not skill.special.is_empty() and skill.type == Skill.SkillType.BUFF \
		and skill.attribute_targets.is_empty() and skill.status_effects.filter(func(e): return e != Skill.StatusEffect.NONE).is_empty()

## A character stored in a meta, or null (get_meta errors on a missing key
## when the default is null).
static func _ref(c: CharacterData, key: String):
	return c.get_meta(key) if c.has_meta(key) else null

static func is_guarding(c: CharacterData) -> bool:
	return c != null and int(c.get_meta("vow_turns", 0)) > 0 and (_ref(c, "vow_target") != null or not c.get_meta("vow_extra", []).is_empty())

## Everyone `guardian` is sworn to.
static func vow_targets(guardian: CharacterData) -> Array:
	var out: Array = []
	var t = _ref(guardian, "vow_target")
	if t is CharacterData:
		out.append(t)
	for x in guardian.get_meta("vow_extra", []):
		if x is CharacterData and is_instance_valid(x):
			out.append(x)
	return out

static func end_vow(guardian: CharacterData) -> void:
	for t in vow_targets(guardian):
		if _ref(t, "guarded_by") == guardian:
			t.remove_meta("guarded_by")
			t.remove_meta("guard_share")
	for m in ["vow_target", "vow_turns", "vow_extra"]:
		if guardian.has_meta(m):
			guardian.remove_meta(m)

## Part of a hit on `c` that its guardian takes instead. Returns what is left.
static func redirect(c: CharacterData, amount: float, attacker: CharacterData) -> float:
	var g = _ref(c, "guarded_by")
	if not (g is CharacterData) or g == c or not g.is_alive() or not is_guarding(g) or amount <= 0:
		return amount
	var vt: Dictionary = g.talents.fx("vow") if g.talents else {}
	var share := amount * clampf(float(c.get_meta("guard_share", 0.5)) + float(vt.get("share", 0.0)), 0.0, 0.9)
	var mult := 1.0
	if g.talents:
		mult = g.talents.defense_mult({"attacker": attacker, "physical": true, "elements": []})
	mult *= max(0.1, 1.0 + float(vt.get("taken", 0.0)))   # Devoted
	g.take_damage(share * mult, null)
	if float(vt.get("mp_on_taken", 0.0)) > 0.0 and g.is_alive():   # Radiant Bond
		g.restore_mp(int(round(g.max_mp * float(vt.mp_on_taken))))
	return amount - share

## Shelter and holy ground: what is left of a blow (1.0 = all of it).
static func taken_mult(c: CharacterData) -> float:
	var reduce := 0.0
	if int(c.get_meta("shelter_turns", 0)) > 0:
		reduce += float(c.get_meta("shelter_reduce", 0.0))
	if int(c.get_meta("ground_turns", 0)) > 0:
		reduce += float(c.get_meta("ground_reduce", 0.0))
	return max(0.3, 1.0 - reduce)

## Last Wall: an ally with the "intercept" talent takes part of a blow that
## would drop `c` below their threshold. Returns what is left.
static func intercept(c: CharacterData, amount: float, attacker: CharacterData) -> float:
	if _intercepting or amount <= 0 or c.current_hp <= 0:
		return amount
	for h in allies_of(c):
		if h == c or h.talents == null:
			continue
		var ic: Dictionary = h.talents.fx("intercept")
		if float(ic.get("share", 0.0)) <= 0.0 or c.current_hp - amount >= float(ic.get("below", 0.25)) * c.max_hp:
			continue
		var part: float = amount * min(0.9, float(ic.share))
		_intercepting = true
		h.take_damage(part * h.talents.defense_mult({"attacker": attacker, "physical": true, "elements": []}), null)
		_intercepting = false
		note("%s steps in and takes part of the blow meant for %s." % [h.name, c.name])
		return amount - part
	return amount

## After a hit has landed on `c`: wards that broke, holy ground that held.
static func after_hit(c: CharacterData, barrier_before: int, attacker: CharacterData, dealt := 0) -> void:
	if dealt > 0 and int(c.get_meta("shelter_turns", 0)) > 0 and float(c.get_meta("shelter_thorns", 0.0)) > 0.0 \
			and attacker and attacker != c and attacker.is_alive():   # Wall of Thorns
		var back := int(round(dealt * float(c.get_meta("shelter_thorns"))))
		if back > 0:
			attacker.take_damage(back, null)
			note("Thorns of light: %s takes %d back." % [attacker.name, back])
	if c.current_hp <= 0 and int(c.get_meta("sanctuary_turns", 0)) <= 0:
		for h in allies_of(c):   # Unfailing: once per battle, an ally who would fall holds
			if h == c or h.talents == null or not h.is_alive():
				continue
			var sv: Dictionary = h.talents.fx("save")
			if int(sv.get("count", 0)) > int(h.get_meta("saves_used", 0)):
				h.set_meta("saves_used", int(h.get_meta("saves_used", 0)) + 1)
				c.current_hp = max(1, int(round(c.max_hp * float(sv.get("hp", 0.0)))))
				note("[color=#ffd166]%s refuses to let %s fall![/color]" % [h.name, c.name])
				break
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
		var bound := vow_targets(c)
		if n <= 0 or not bound.any(func(x): return x.is_alive()):
			if not bound.is_empty():
				out += "%s's vow over %s ends.\n" % [c.name, ", ".join(bound.map(func(x): return x.name))]
			end_vow(c)
		else:
			c.set_meta("vow_turns", n)
	if c.has_meta("taunt_turns"):
		var tt := int(c.get_meta("taunt_turns")) - 1
		if tt <= 0:
			c.remove_meta("taunt_turns")
			c.remove_meta("taunt")
		else:
			c.set_meta("taunt_turns", tt)
	if c.has_meta("shelter_turns"):
		var st := int(c.get_meta("shelter_turns")) - 1
		if st <= 0:
			for m in ["shelter_turns", "shelter_reduce", "shelter_thorns"]:
				if c.has_meta(m):
					c.remove_meta(m)
		else:
			c.set_meta("shelter_turns", st)
	if c.has_meta("ground_turns"):
		var dmg := int(c.get_meta("ground_dmg", 0))
		if dmg > 0 and c.is_alive():
			c.take_damage(dmg, null)
			out += "The hallowed ground sears %s for %d.\n" % [c.name, dmg]
			if c.get_meta("ground_blind", false) and RandomManager.randf() < 0.3:
				c.apply_status_effect(Skill.StatusEffect.BLIND, 1)
		var gh := float(c.get_meta("ground_heal", 0.0))
		if gh > 0.0 and c.is_alive() and c.current_hp < c.max_hp:
			out += "The hallowed ground mends %s (%d HP).\n" % [c.name, c.heal(int(round(c.max_hp * gh)))]
		var g := int(c.get_meta("ground_turns")) - 1
		if g <= 0:
			for m in ["ground_turns", "ground_dmg", "ground_reduce", "ground_heal", "ground_blind"]:
				if c.has_meta(m):
					c.remove_meta(m)
		else:
			c.set_meta("ground_turns", g)
	if c.has_meta("no_dodge") and not c.has_status_effect(Skill.StatusEffect.BRANDED):
		c.remove_meta("no_dodge")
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
	if c.has_meta("taunt_turns") and c.has_meta("taunt"):
		c.remove_meta("taunt")
	for m in METAS:
		if c.has_meta(m):
			c.remove_meta(m)
