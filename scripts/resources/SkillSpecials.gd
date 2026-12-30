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
#     "no_dodge": true   foe targets can't dodge for `duration` turns
#     "act_first": true  the caster acts first next round (TurnQueue)
#     "counter_turns": 1, "counter_power": 0.6
#                        until then, every blow at the caster is countered
#     "dodge_counter_turns": 2  until then, the caster's dodges counter
#     "next_crit": true  the caster's next hit is a critical
#     "grant_immune": ["STAGGERED"]  ally targets can't get those for `duration`
#     "resist": 0.5      ally targets resist harmful statuses (50%) for `duration`
#     "act_punish": 0.4  foe targets take 40% of the skill's hit each time they act
#     "thorns_status": "SLOW"  (with shelter) attackers get that status
#     "untargetable": true  the caster can't be singled out until their next turn
#     "redirect": true   the next blow aimed at the caster lands on another foe
#     "puppet": true     a foe target's next attack lands on one of its allies
#     "block_next": 1    ally targets fully stop the next blow(s)
#     "pre_revive": {"turns": 4, "hp": 0.3}  ally targets who fall in time rise
#     "mana_shield": 0.5, "mana_cost": 1.0  for `duration`, half the damage the
#                        caster takes comes from MP (1 MP per point)
#     "hp_balance": true, "self_bonus": 0.15, "heal": 0.1  the party's HP% evens out
#     "link": 0.3        the caster's partner (first summon, else the caster)
#                        passes 30% of the damage it takes on to the foe target
#     "best_element": true  the caster's next damage skill uses the element the
#                        foe resists least, +20%
#     "dispel": 2, "dispel_power": 1.0, "steal": true  strip buffs from foe
#                        targets (damage per buff; stolen buffs go to the caster)
#     "detonate": "BURN", "bonus": 0.2   every foe's Burn flares at once
#     "growing": 0.25    statuses this skill applies tick 25% harder each turn
#     "ally_damage": 0.1 (with ground) allies deal +10% while it lasts
#   Handled in Skill.use: "consume": "BURN", "consume_mult": 0.6 (a target's
#     status is used up for +60%), "needs_corpse": true, "delayed": {"turns": 1,
#     "splash": 0.3, "share": 0.3} (the hit lands later, plus a share of damage
#     taken meanwhile), "random_hits": 3, "to_barrier": 0.5 (damage dealt becomes
#     the caster's barrier), "echo_last": 0.7 (repeat the caster's last skill).
#   Extra reach (handled in Skill.use, any skill type):
#     "extra_targets": 1, "extra_mult": 0.7   a single-target skill also takes
#                        the next foe (the most hurt ally for heals and buffs)
#     "bounce": 3, "falloff": 0.2   it then leaps to new targets, 20% weaker each jump
#     "hits": 3, "hit_mult": 0.4    it strikes 3 times at 40% power each
#
# State lives in metas on the characters and is cleared when a battle ends
# (clear) or when the effect runs out (on_turn_start).
class_name SkillSpecials
extends RefCounted

const METAS := ["barrier", "ward_burn", "guarded_by", "guard_share", "vow_target", "vow_turns",
		"sanctuary_turns", "sanctuary_stagger", "vow_extra", "taunt_turns", "shelter_reduce", "shelter_turns",
		"shelter_thorns", "ground_turns", "ground_dmg", "ground_reduce", "ground_heal", "ground_blind",
		"saves_used", "block_bonus", "ally_low_turns", "brand_jump", "no_dodge", "barrier_from",
		"act_first", "extra_turn", "extra_turn_round", "counter_turns", "counter_power", "dodge_counter_turns",
		"next_crit", "no_dodge_turns", "actions_taken", "hit_by", "focus_id", "focus_count", "crits_pending",
		"self_saves_used", "immune_turns", "resist", "resist_turns", "act_punish_dmg", "act_punish_turns",
		"shelter_tstatus", "untargetable_turns", "redirect_next", "puppet", "block_count", "seed_turns", "seed_hp",
		"mana_shield", "mana_shield_turns", "mana_cost", "linked_foe", "link_share", "link_turns", "best_element",
		"delayed", "lich_turns", "last_stand_used", "reformed", "barrier_max", "heal_buff", "heal_buff_turns",
		"kill_stacks", "overkill", "ground_ally_dmg"]
const BUFF_STATUSES := ["REGENERATION", "ENRAGED", "REFLECT", "EVASIVE"]

static func is_buff_status(e: int) -> bool:
	return Skill.StatusEffect.keys()[e] in BUFF_STATUSES

static func is_boss(c: CharacterData) -> bool:
	return c.character_class.begins_with("King") or c.has_meta("boss_signature")

## Strip up to `n` buff statuses from `t`. Returns the ones removed.
static func strip_buffs(t: CharacterData, n: int) -> Array:
	var out: Array = []
	if t.status_manager == null:
		return out
	for e in t.status_manager.active_effects.keys():
		if out.size() >= n:
			break
		if is_buff_status(e):
			t.remove_status_effect(e)
			out.append(e)
	return out
static var _countering := false

## Combat-log lines from effects that fire inside take_damage (saves,
## intercepts, thorns); BattleRules.after_action hands them to the log.
static var notes: Array[String] = []
static var _redirecting := false   # two guardians vowed to each other: pass a blow on once, not back and forth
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
				if t != null and t.is_alive():
					var before: Array = t.status_manager.active_effects.keys().filter(func(e): return not is_buff_status(e)) if t.status_manager else []
					if Summons.cleanse(t) > 0:
						names.append(t.name)
						after_cleanse(user, t, before.filter(func(e): return not t.has_status_effect(e)))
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
				t.set_meta("barrier_max", amount)
				if t.has_meta("reformed"):
					t.remove_meta("reformed")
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
	if bool(sp.get("act_first", false)):
		user.set_meta("act_first", true)
		out.append("%s will move first next round." % user.name)
	if int(sp.get("counter_turns", 0)) > 0:
		user.set_meta("counter_turns", int(sp.counter_turns))
		user.set_meta("counter_power", float(sp.get("counter_power", 0.6)))
		out.append("%s takes a counter stance." % user.name)
	if int(sp.get("dodge_counter_turns", 0)) > 0:
		user.set_meta("dodge_counter_turns", int(sp.dodge_counter_turns))
	if bool(sp.get("next_crit", false)):
		user.set_meta("next_crit", true)
	var allies_t: Array = targets.filter(func(t): return t != null and t.is_alive() and BattleFormulas.is_hero_side(t) == BattleFormulas.is_hero_side(user))
	var foes_t: Array = targets.filter(func(t): return t != null and t.is_alive() and BattleFormulas.is_hero_side(t) != BattleFormulas.is_hero_side(user))
	var dur := maxi(1, int(skill.duration))
	if sp.has("grant_immune"):
		for t in allies_t:
			var im: Dictionary = t.get_meta("immune_turns", {})
			for st in sp.grant_immune:
				im[String(st)] = dur
			t.set_meta("immune_turns", im)
	if float(sp.get("resist", 0.0)) > 0.0:
		for t in allies_t:
			t.set_meta("resist", float(sp.resist))
			t.set_meta("resist_turns", dur)
	if float(sp.get("act_punish", 0.0)) > 0.0:
		for t in foes_t:
			t.set_meta("act_punish_dmg", int(round(BattleFormulas.hit_damage(user, t, false, skill.power, -1, skill) * float(sp.act_punish))))
			t.set_meta("act_punish_turns", dur)
		out.append("Briars close around %s." % ", ".join(foes_t.map(func(x): return x.name)))
	if sp.has("thorns_status"):
		for t in allies_t:
			t.set_meta("shelter_tstatus", String(sp.thorns_status))
	if bool(sp.get("untargetable", false)):
		user.set_meta("untargetable_turns", 1)
		out.append("%s vanishes." % user.name)
	if bool(sp.get("redirect", false)):
		user.set_meta("redirect_next", true)
	if bool(sp.get("puppet", false)):
		for t in foes_t:
			t.set_meta("puppet", true)
	if int(sp.get("block_next", 0)) > 0:
		for t in allies_t:
			t.set_meta("block_count", int(t.get_meta("block_count", 0)) + int(sp.block_next))
	if sp.has("pre_revive"):
		for t in allies_t:
			t.set_meta("seed_turns", int(sp.pre_revive.get("turns", 4)))
			t.set_meta("seed_hp", float(sp.pre_revive.get("hp", 0.3)))
	if float(sp.get("mana_shield", 0.0)) > 0.0:
		user.set_meta("mana_shield", float(sp.mana_shield))
		user.set_meta("mana_cost", float(sp.get("mana_cost", 1.0)))
		user.set_meta("mana_shield_turns", dur)
	if bool(sp.get("hp_balance", false)):
		out.append(_balance(user, float(sp.get("self_bonus", 0.0)), float(sp.get("heal", 0.0))))
	if float(sp.get("link", 0.0)) > 0.0 and not foes_t.is_empty():
		var partners: Array = Summons.living(user)
		var partner: CharacterData = partners[0] if not partners.is_empty() else user
		partner.set_meta("linked_foe", foes_t[0])
		partner.set_meta("link_share", float(sp.link))
		partner.set_meta("link_turns", dur)
		out.append("%s's pain is chained to %s." % [partner.name, foes_t[0].name])
	if bool(sp.get("best_element", false)):
		user.set_meta("best_element", true)
	if int(sp.get("dispel", 0)) > 0:
		for t in foes_t:
			var gone := strip_buffs(t, int(sp.dispel))
			if gone.is_empty():
				continue
			var dmg := int(round(BattleFormulas.hit_damage(user, t, false, skill.power, -1, skill) * float(sp.get("dispel_power", 1.0)) * gone.size()))
			if dmg > 0:
				t.take_damage(dmg, user)
			out.append("%s strips %s from %s%s." % [skill.name, "/".join(gone.map(func(e): return Skill.StatusEffect.keys()[e].capitalize())), t.name, (" (%d)" % dmg) if dmg > 0 else ""])
			if bool(sp.get("steal", false)):
				for e in gone:
					user.apply_status_effect(e, 2)
	if sp.has("detonate"):
		var st_name := String(sp.detonate)
		if Skill.StatusEffect.has(st_name):
			var e2: int = Skill.StatusEffect[st_name]
			for f in foes_of(user):
				if not f.has_status_effect(e2):
					continue
				var dmg2 := int(round(f.status_manager.estimate_tick(e2) * max(1, int(f.status_manager.active_effects.get(e2, 1))) * (1.0 + float(sp.get("bonus", 0.0)))))
				f.remove_status_effect(e2)
				if dmg2 > 0:
					f.take_damage(dmg2, user)
					out.append("%s's %s flares for %d!" % [f.name, st_name.capitalize(), dmg2])
	if float(sp.get("growing", 0.0)) > 0.0:
		for t in foes_t:
			for e3 in skill.status_effects:
				if e3 != Skill.StatusEffect.NONE and t.has_status_effect(e3):
					t.status_manager.growth[e3] = {"step": float(sp.growing), "n": 0}
	if float(sp.get("ally_damage", 0.0)) > 0.0 and String(sp.get("kind", "")) == "ground":
		for a in allies_of(user):
			a.set_meta("ground_ally_dmg", float(sp.ally_damage))
	if bool(sp.get("no_dodge", false)):
		for t in targets:
			if t != null and t.is_alive() and BattleFormulas.is_hero_side(t) != BattleFormulas.is_hero_side(user):
				t.set_meta("no_dodge", true)
				t.set_meta("no_dodge_turns", max(1, int(skill.duration)))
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
## Clear Water, Elandria's Ward: talents that fire per status `user` cleansed.
static func after_cleanse(user: CharacterData, t: CharacterData, removed: Array) -> void:
	if user == null or user.talents == null or removed.is_empty():
		return
	var hp := user.talents.sval("on_cleanse", "hp")
	if hp > 0.0:
		t.heal(int(round(t.max_hp * hp * removed.size())))
	var imm := int(user.talents.sval("on_cleanse", "immune"))
	if imm > 0:
		var im: Dictionary = t.get_meta("immune_turns", {})
		for e in removed:
			im[Skill.StatusEffect.keys()[e]] = imm
		t.set_meta("immune_turns", im)

## Ally Dodge (Guardian Crane): extra miss chance for blows at `c`.
static func ally_dodge(c: CharacterData) -> float:
	var t := 0.0
	for h in allies_of(c):
		if h != c and h.talents:
			t += h.talents.sval("ally_dodge", "chance")
	return t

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
	if _redirecting or not (g is CharacterData) or g == c or not g.is_alive() or not is_guarding(g) or amount <= 0:
		return amount
	var vt: Dictionary = g.talents.fx("vow") if g.talents else {}
	var share := amount * clampf((float(c.get_meta("guard_share", 0.5)) + float(vt.get("share", 0.0))) * BattleBonds.vow_mult(g, c), 0.0, 0.9)
	var mult := 1.0
	if g.talents:
		mult = g.talents.defense_mult({"attacker": attacker, "physical": true, "elements": []})
	mult *= max(0.1, 1.0 + float(vt.get("taken", 0.0)))   # Devoted
	_redirecting = true
	g.take_damage(share * mult, null)
	_redirecting = false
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
## Strike back at `attacker` for `power` x a basic hit. Returns the damage.
static func counter_strike(c: CharacterData, attacker: CharacterData, power: float, why: String) -> int:
	if _countering or attacker == null or not attacker.is_alive() or not c.is_alive():
		return 0
	_countering = true
	var dmg := BattleFormulas.finalize(BattleFormulas.hit_damage(c, attacker, true) * power)
	attacker.take_damage(dmg, c)
	_countering = false
	note("%s %s %s for %d!" % [c.name, why, attacker.name, dmg])
	return dmg

## A dodge (attack or skill): Feather Step restores, Crane Kick / Riposte counter.
static func on_dodged(c: CharacterData, attacker: CharacterData) -> String:
	if c == null or not c.is_alive():
		return ""
	var out: Array = []
	var od: Dictionary = c.talents.fx("on_dodge") if c.talents else {}
	if not od.is_empty():
		var got: String = c.talents.restore(od)
		if got != "":
			out.append("%s's footwork restores %s." % [c.name, got])
	var power := float(od.get("counter", 0.0))
	if int(c.get_meta("dodge_counter_turns", 0)) > 0:
		power = max(power, 1.0)
	if power > 0.0 and attacker != null and BattleFormulas.is_hero_side(attacker) != BattleFormulas.is_hero_side(c):
		counter_strike(c, attacker, power, "slips the blow and answers")
		out.append_array(take_notes())
	return "\n".join(out)

## Even out the party's HP percentages (Shared Burden).
static func _balance(user: CharacterData, self_bonus: float, heal: float) -> String:
	var party: Array = allies_of(user)
	if party.is_empty():
		return ""
	var avg := 0.0
	for a in party:
		avg += float(a.current_hp) / max(1, a.max_hp)
	avg /= party.size()
	for a in party:
		var f := avg + heal + (self_bonus if a == user else 0.0)
		a.current_hp = clampi(int(round(a.max_hp * f)), 1, a.max_hp)
	return "The ancestors share the party's wounds (%d%% each)." % int(round(avg * 100))

## take_damage, before anything else: blocks, redirects, mana shields.
static func before_hit(c: CharacterData, amount: float, attacker: CharacterData) -> float:
	if attacker == null or attacker == c or amount <= 0.0:
		return amount
	if int(c.get_meta("block_count", 0)) > 0:   # Shikigami Ward
		c.set_meta("block_count", int(c.get_meta("block_count")) - 1)
		note("A paper spirit stops the blow at %s." % c.name)
		return 0.0
	if attacker.get_meta("puppet", false) and not _countering:   # Shadow Puppet
		attacker.remove_meta("puppet")
		var others: Array = allies_of(attacker).filter(func(x): return x != attacker)
		if not others.is_empty():
			note("%s's shadow turns the blow onto %s!" % [attacker.name, others[0].name])
			others[0].take_damage(amount, null)
			return 0.0
	if c.get_meta("redirect_next", false) and not _countering:   # Redirect
		c.remove_meta("redirect_next")
		var others2: Array = allies_of(attacker).filter(func(x): return x != attacker)
		if not others2.is_empty():
			note("%s turns the blow onto %s!" % [c.name, others2[0].name])
			others2[0].take_damage(amount, null)
			return 0.0
	return amount

## Mana Shield: part of the blow comes out of MP.
static func mana_shield(c: CharacterData, amount: float) -> float:
	var share := float(c.get_meta("mana_shield", 0.0))
	if share <= 0.0 or amount <= 0.0 or int(c.get_meta("mana_shield_turns", 0)) <= 0:
		return amount
	var part := amount * share
	var cost := float(c.get_meta("mana_cost", 1.0))
	var paid := minf(part, float(c.current_mp) / max(0.01, cost))
	c.current_mp -= int(round(paid * cost))
	return amount - paid

static func after_hit(c: CharacterData, barrier_before: int, attacker: CharacterData, dealt := 0) -> void:
	if dealt > 0 and int(c.get_meta("shelter_turns", 0)) > 0 and float(c.get_meta("shelter_thorns", 0.0)) > 0.0 \
			and attacker and attacker != c and attacker.is_alive():   # Wall of Thorns
		var back := int(round(dealt * float(c.get_meta("shelter_thorns"))))
		if back > 0:
			attacker.take_damage(back, null)
			note("Thorns of light: %s takes %d back." % [attacker.name, back])
	# Counter Stance, Blood for Blood: strike back (not at status ticks or allies)
	if dealt > 0 and c.current_hp > 0 and attacker and attacker != c and not _countering \
			and BattleFormulas.is_hero_side(attacker) != BattleFormulas.is_hero_side(c):
		var cpow := 0.0
		if int(c.get_meta("counter_turns", 0)) > 0:
			cpow = float(c.get_meta("counter_power", 0.6))
		elif c.talents:
			var ct: Dictionary = c.talents.fx("counter")
			if float(ct.get("chance", 0.0)) > 0.0 and RandomManager.randf() < float(ct.chance):
				cpow = float(ct.get("power", 0.7))
		if cpow > 0.0:
			counter_strike(c, attacker, cpow, "counters")
	var foe_hit: bool = dealt > 0 and attacker != null and attacker != c and BattleFormulas.is_hero_side(attacker) != BattleFormulas.is_hero_side(c)
	if foe_hit and not _countering and c.talents and c.talents.sval("thorns", "share") > 0.0 and attacker.is_alive():   # Elder Hide
		var tb := int(round(dealt * c.talents.sval("thorns", "share")))
		if tb > 0:
			attacker.take_damage(tb, null)
	if foe_hit and attacker.talents:
		var ex := attacker.talents.sval("execute", "below")   # Assassinate
		if ex > 0.0 and c.current_hp > 0 and not is_boss(c) and float(c.current_hp) / max(1, c.max_hp) < ex:
			c.current_hp = 0
			note("[color=#ff6b6b]%s finishes %s![/color]" % [attacker.name, c.name])
		var dc := attacker.talents.sval("dispel", "chance")   # Light Purges
		if dc > 0.0 and c.current_hp > 0 and RandomManager.randf() < dc:
			var gone := strip_buffs(c, 1)
			if not gone.is_empty():
				note("%s's blow strips %s's %s." % [attacker.name, c.name, Skill.StatusEffect.keys()[gone[0]].capitalize()])
	if dealt > 0 and int(c.get_meta("shelter_turns", 0)) > 0 and c.has_meta("shelter_tstatus") and foe_hit and attacker.is_alive():   # Mud Wall
		var tst := String(c.get_meta("shelter_tstatus"))
		if Skill.StatusEffect.has(tst):
			attacker.apply_status_effect(Skill.StatusEffect[tst], 1)
	var lf = _ref(c, "linked_foe")   # Soul Chain
	if dealt > 0 and lf != null and lf.is_alive() and lf != attacker:
		lf.take_damage(int(round(dealt * float(c.get_meta("link_share", 0.0)))), null)
	if dealt > 0 and c.has_meta("delayed"):   # Doom counts what it takes meanwhile
		for d in c.get_meta("delayed"):
			d["taken"] = int(d.get("taken", 0)) + dealt
	# Seed of Life, Guardian Angel: a seeded ally who falls rises
	if c.current_hp <= 0 and int(c.get_meta("seed_turns", 0)) > 0:
		c.current_hp = max(1, int(round(c.max_hp * float(c.get_meta("seed_hp", 0.3)))))
		c.remove_meta("seed_turns")
		note("[color=#95d5b2]The seed in %s blooms: they rise again![/color]" % c.name)
	# Death Before Dishonour: a once-per-battle save on yourself
	if c.current_hp <= 0 and int(c.get_meta("sanctuary_turns", 0)) <= 0 and c.talents:
		var ss: Dictionary = c.talents.fx("self_save")
		if int(ss.get("count", 0)) > int(c.get_meta("self_saves_used", 0)):
			c.set_meta("self_saves_used", int(c.get_meta("self_saves_used", 0)) + 1)
			c.current_hp = max(1, int(round(c.max_hp * float(ss.get("hp", 0.0)))))
			note("[color=#ffd166]%s refuses to fall![/color]" % c.name)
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
	# Lich Form: rise for a few turns, then fall (after every save had its chance)
	if c.current_hp <= 0 and int(c.get_meta("sanctuary_turns", 0)) <= 0 and c.talents \
			and int(c.talents.sval("last_stand", "turns")) > 0 and not c.get_meta("last_stand_used", false):
		c.set_meta("last_stand_used", true)
		c.set_meta("lich_turns", int(c.talents.sval("last_stand", "turns")))
		c.current_hp = max(1, int(round(c.max_hp * max(0.1, c.talents.sval("last_stand", "hp")))))
		note("[color=#b197fc]%s rises from death, terrible and brief![/color]" % c.name)
	if barrier_before > 0 and int(c.get_meta("barrier", 0)) <= 0:
		var bsrc = _ref(c, "barrier_from")
		if bsrc != null and bsrc.talents:
			var bstat := String(bsrc.talents.sfx("barrier").get("break_status", ""))
			if bstat != "" and Skill.StatusEffect.has(bstat) and attacker and attacker != c and attacker.is_alive():   # Seal of Silence
				attacker.apply_status_effect(Skill.StatusEffect[bstat], 1)
			var rf: float = bsrc.talents.sval("barrier", "reform")   # Unbreakable Seal
			if rf > 0.0 and not c.get_meta("reformed", false) and c.current_hp > 0:
				c.set_meta("reformed", true)
				c.set_meta("barrier", int(round(float(c.get_meta("barrier_max", barrier_before)) * rf)))
				note("%s's broken barrier knits itself back together." % c.name)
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
			for m in ["ground_turns", "ground_dmg", "ground_reduce", "ground_heal", "ground_blind", "ground_ally_dmg"]:
				if c.has_meta(m):
					c.remove_meta(m)
		else:
			c.set_meta("ground_turns", g)
	if c.has_meta("immune_turns"):
		var im: Dictionary = c.get_meta("immune_turns")
		for k in im.keys():
			im[k] = int(im[k]) - 1
			if int(im[k]) <= 0:
				im.erase(k)
		if im.is_empty():
			c.remove_meta("immune_turns")
	if c.has_meta("delayed"):   # Explosive Tag, Doom
		var keep: Array = []
		for d in c.get_meta("delayed"):
			d["turns"] = int(d.get("turns", 1)) - 1
			if int(d.turns) > 0:
				keep.append(d)
				continue
			var boom := int(d.get("dmg", 0)) + int(round(int(d.get("taken", 0)) * float(d.get("share", 0.0))))
			if c.is_alive() and boom > 0:
				c.take_damage(boom, null)
				out += "%s goes off on %s for %d!\n" % [String(d.get("name", "The delayed blow")), c.name, boom]
			var spl := float(d.get("splash", 0.0))
			if spl > 0.0:
				for o in allies_of(c):
					if o != c:
						o.take_damage(int(round(boom * spl)), null)
		if keep.is_empty():
			c.remove_meta("delayed")
		else:
			c.set_meta("delayed", keep)
	if int(c.get_meta("barrier", 0)) > 0 and c.is_alive() and c.current_hp < c.max_hp:   # Sacred Ground
		var rg := 0.0
		for h in allies_of(c):
			if h.talents:
				rg += h.talents.sval("barrier", "regen")
		if rg > 0.0:
			out += "%s's barrier mends them (%d HP).\n" % [c.name, c.heal(int(round(c.max_hp * rg)))]
	if c.has_meta("lich_turns"):
		var lt := int(c.get_meta("lich_turns")) - 1
		if lt <= 0:
			c.remove_meta("lich_turns")
			c.current_hp = 0
			out += "%s's borrowed life runs out.\n" % c.name
		else:
			c.set_meta("lich_turns", lt)
	for pair in [["resist_turns", ["resist"]], ["act_punish_turns", ["act_punish_dmg"]], ["untargetable_turns", []],
			["seed_turns", ["seed_hp"]], ["mana_shield_turns", ["mana_shield", "mana_cost"]], ["link_turns", ["linked_foe", "link_share"]],
			["heal_buff_turns", ["heal_buff"]]]:
		if c.has_meta(pair[0]):
			var left2 := int(c.get_meta(pair[0])) - 1
			if left2 <= 0:
				for m2 in [pair[0]] + pair[1]:
					if c.has_meta(m2):
						c.remove_meta(m2)
			else:
				c.set_meta(pair[0], left2)
	for m in ["counter_turns", "dodge_counter_turns", "no_dodge_turns"]:
		if c.has_meta(m):
			var left := int(c.get_meta(m)) - 1
			if left <= 0:
				c.remove_meta(m)
			else:
				c.set_meta(m, left)
	if c.has_meta("no_dodge") and not c.has_status_effect(Skill.StatusEffect.BRANDED) and not c.has_meta("no_dodge_turns"):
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
