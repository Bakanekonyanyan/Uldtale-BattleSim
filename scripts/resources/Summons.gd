# res://scripts/resources/Summons.gd
# Creatures a hero calls into battle (Necromancer, Druid): data/summons.json.
#
# A summon fights on the heroes' side but is not a party member. It lives in
# BattleContext.summons, takes its own turns (Summons.choose_action), can be
# hit by enemies, and is gone when its turns run out, when it dies or when
# the battle ends (dismiss_all). It never counts for winning or losing.
#
# Summon skills: "special": {"kind": "summon", "id": "skeleton_warrior", "count": 1}
#
# A summon's attributes come from its caster: each one is the caster's power
# attribute (the one their spells scale from) times the summon's "attrs"
# value (0.5 for attributes it doesn't list), so summons grow with the caster.
#
# Behaviours:
#   attack   strike what the party is focused on, else the weakest enemy
#   guard    Defend and draw enemy attacks (taunt)
#   heal     heal the most hurt ally (below 85%); otherwise attack
#   cleanse  cleanse an ally with a harmful status; otherwise guard
class_name Summons
extends RefCounted

const ATTRS := ["vitality", "strength", "dexterity", "intelligence", "faith", "mind", "endurance", "arcane", "agility", "fortitude"]
const HARMFUL := [Skill.StatusEffect.POISON, Skill.StatusEffect.BURN, Skill.StatusEffect.FREEZE, Skill.StatusEffect.BLEED,
		Skill.StatusEffect.SHOCK, Skill.StatusEffect.CONFUSED, Skill.StatusEffect.BLIND, Skill.StatusEffect.SLEEP,
		Skill.StatusEffect.SOAKED, Skill.StatusEffect.STAGGERED, Skill.StatusEffect.MARKED, Skill.StatusEffect.SEALED]

## The battle being fought (set by BattleRules when a battle starts).
static var _ctx_ref: WeakRef

static func bind(ctx: BattleContext) -> void:
	_ctx_ref = weakref(ctx) if ctx else null

static func ctx() -> BattleContext:
	return _ctx_ref.get_ref() if _ctx_ref else null

static func data() -> Dictionary:
	var d = DataRegistry.get_data("summons")
	return d if d is Dictionary else {}

static func def(id: String) -> Dictionary:
	return data().get("summons", {}).get(id, {})

static func is_summon(c) -> bool:
	return c != null and c is CharacterData and c.has_meta("summon")

static func summoner(c: CharacterData) -> CharacterData:
	return c.get_meta("summoner").get_ref() if c and c.has_meta("summoner") else null

## Living summons in the current battle (all, or one caster's).
static func living(of: CharacterData = null) -> Array[CharacterData]:
	var out: Array[CharacterData] = []
	var b = ctx()
	if b == null:
		return out
	for s in b.summons:
		if s.is_alive() and (of == null or summoner(s) == of):
			out.append(s)
	return out

## How many summons a caster may keep at once (settings.limit + talents).
static func limit_for(caster: CharacterData) -> int:
	var n := int(data().get("settings", {}).get("limit", 2))
	if caster and caster.talents:
		n += int(caster.talents.summon_bonus())
	return n

# ------------------------------------------------------------------ calling

## Call `count` summons of `id` for `caster`. Returns the combat-log line.
## opts: no_limit (don't send older summons away), turns (override),
## explode (share of max HP dealt to every foe when it falls), name.
static func summon(caster: CharacterData, id: String, count: int = 1, opts: Dictionary = {}) -> String:
	var b = ctx()
	var d := def(id)
	if b == null or d.is_empty() or caster == null:
		return ""
	var called: Array = []
	for i in range(max(1, count)):
		var mine := living(caster)
		if not opts.get("no_limit", false) and mine.size() >= limit_for(caster):
			dismiss(mine[0], "makes way")   # the oldest goes
		var s := create(caster, id)
		if opts.has("turns"):
			s.set_meta("summon_turns", int(opts.turns))
		if float(opts.get("explode", 0.0)) > 0.0:
			s.set_meta("explode", float(opts.explode))
		if opts.has("name"):
			s.name = String(opts.name)
		add(s)
		called.append(s.name)
	return "%s calls %s!" % [caster.name, ", ".join(called)]

## Put a ready-made summon into the battle (and the turn order).
static func add(s: CharacterData) -> void:
	var b = ctx()
	if b == null:
		return
	b.summons.append(s)
	if b.rules and b.rules.queue:
		b.rules.queue.join(s, false)

## Build a summon for `caster` (not yet in any battle).
static func create(caster: CharacterData, id: String) -> CharacterData:
	var d := def(id)
	var s := CharacterData.new(String(d.get("name", id.capitalize())), String(d.get("race", "Spirit")), "Summon")
	var key := float(power_attribute(caster))
	if caster.talents:
		key *= 1.0 + float(caster.talents.summon_fx("power"))   # Death's Embrace
	# summons don't wear gear: a class profile can grow them with the caster's level
	# (class_profiles summon_power_per_level, e.g. Gravecaller as main tree)
	var per_lv := float(ClassProfile.of_character(caster).get("summon_power_per_level", 0.0))
	if per_lv > 0.0:
		key *= 1.0 + per_lv * max(0, int(caster.level) - 1)
	var attrs: Dictionary = d.get("attrs", {})
	for a in ATTRS:
		s.set(a, max(1, int(round(key * float(attrs.get(a, 0.5))))))
	s.hp_multiplier = float(d.get("hp_mult", 1.0))
	s.attack_power_type = String(d.get("attack_type", "strength"))
	s.spell_power_type = String(d.get("spell_type", caster.spell_power_type))
	s.level = caster.level
	var skills: Array = d.get("skills", []).duplicate()
	if caster.talents:
		for extra in caster.talents.summon_fx("skills"):   # e.g. Grave Chill
			if not extra in skills:
				skills.append(extra)
	if not skills.is_empty():
		s.skill_manager.add_skills(skills)
	s.calculate_secondary_attributes()
	s.current_hp = s.max_hp
	s.current_mp = s.max_mp
	s.current_sp = s.max_sp
	s.set_meta("summon", id)
	s.set_meta("summoner", weakref(caster))
	s.set_meta("hero_side", true)
	var turns := int(d.get("turns", -1))
	if turns > 0 and caster.talents:
		turns += int(caster.talents.summon_fx("turns"))
	s.set_meta("summon_turns", turns)
	if String(d.get("behaviour", "attack")) in ["guard", "cleanse"] or bool(d.get("taunt", false)):
		s.set_meta("taunt", true)
	if float(d.get("thorns", 0.0)) > 0.0:
		s.set_meta("thorns", float(d.thorns))
	if float(d.get("guards_caster", 0.0)) > 0.0:   # Death Knight: shields its master
		_guard(s, caster, float(d.guards_caster))
	return s

## `s` takes `share` of the damage meant for `caster` (a standing vow).
static func _guard(s: CharacterData, caster: CharacterData, share: float) -> void:
	caster.set_meta("guarded_by", s)
	caster.set_meta("guard_share", share)
	s.set_meta("vow_target", caster)
	s.set_meta("vow_turns", 9999)

## Bind a weakened foe (Bind Soul): it leaves the enemy side and fights for
## `caster` until the battle ends. `weaken` scales its attributes.
static func bind_foe(caster: CharacterData, foe: CharacterData, weaken := 1.0, harvest := 0.0) -> CharacterData:
	var s := CharacterData.new("Bound " + foe.name, foe.race, "Summon")
	for a in ATTRS:
		s.set(a, max(1, int(round(float(foe.get(a)) * weaken))))
	s.hp_multiplier = foe.hp_multiplier
	s.attack_power_type = foe.attack_power_type
	s.spell_power_type = foe.spell_power_type
	s.level = foe.level
	var names: Array = foe.skills.duplicate()
	if not names.is_empty():
		s.skill_manager.add_skills(names)
	s.calculate_secondary_attributes()
	s.current_hp = int(round(s.max_hp * float(data().get("settings", {}).get("bound_hp", 0.6))))
	s.current_mp = s.max_mp
	s.current_sp = s.max_sp
	s.set_meta("summon", "bound_soul")
	s.set_meta("summoner", weakref(caster))
	s.set_meta("hero_side", true)
	s.set_meta("summon_turns", -1)
	if harvest > 0.0:
		s.set_meta("harvest", harvest)
	foe.current_hp = 0
	foe.set_meta("corpse_used", true)   # its body is spoken for
	foe.set_meta("bound", true)
	var mine := living(caster)
	if mine.size() >= limit_for(caster):
		dismiss(mine[0], "makes way")
	add(s)
	return s

## The caster's attribute their spells (or, failing that, attacks) scale from.
static func power_attribute(caster: CharacterData) -> int:
	var stat := String(caster.spell_power_type if caster.spell_power >= caster.attack_power * 0.8 else caster.attack_power_type)
	if not stat in ATTRS:
		stat = "intelligence"
	return int(caster.get(stat)) + int(caster.equipment_bonuses.get(stat, 0))

# ------------------------------------------------------------------ leaving

## Remove a summon from the fight (`why` goes in the log line).
static func dismiss(s: CharacterData, why := "fades away") -> String:
	var b = ctx()
	s.current_hp = 0
	s.set_meta("dismissed", true)
	if b:
		b.summons.erase(s)
		if b.rules and b.rules.queue:
			b.rules.queue.remove(s)
	return "%s %s." % [s.name, why]

## Forget dead summons (after deaths are handled).
static func prune() -> void:
	var b = ctx()
	if b == null:
		return
	for s in b.summons.duplicate():
		if not s.is_alive():
			b.summons.erase(s)
			if b.rules and b.rules.queue:
				b.rules.queue.remove(s)

## The battle is over: every summon goes home.
static func dismiss_all(b: BattleContext = null) -> void:
	if b == null:
		b = ctx()
	if b == null:
		return
	for s in b.summons.duplicate():
		s.current_hp = 0
		if b.rules and b.rules.queue:
			b.rules.queue.remove(s)
	b.summons.clear()

## Start of a summon's turn: time-limited ones count down. Returns a log line.
static func on_turn_start(c: CharacterData) -> String:
	if not is_summon(c) or not c.is_alive():
		return ""
	var left := int(c.get_meta("summon_turns", -1))
	if left < 0:
		return ""
	if left == 0:
		return dismiss(c)
	c.set_meta("summon_turns", left - 1)
	return ""

# ------------------------------------------------------------------ acting

## What a summon does on its turn.
static func choose_action(s: CharacterData, b: BattleContext) -> BattleAction:
	var foes = b.get_living_enemies()
	if foes.is_empty():
		return null
	var d := def(String(s.get_meta("summon", "")))
	match String(d.get("behaviour", "attack")):
		"guard":
			return BattleAction.defend(s)
		"heal":
			var act = _heal(s, b)
			if act:
				return act
		"cleanse":
			var act = _cleanse(s, b)
			if act:
				return act
			return BattleAction.defend(s)
	var target := _target(b, foes, s)
	for sk in _skills(s):
		if sk.type == Skill.SkillType.DAMAGE and s.get_skill_cooldown(sk.name) <= 0 and sk.can_afford(s):
			return BattleAction.skill(s, sk, foes if sk.target == Skill.TargetType.ALL_ENEMIES else [target])
	return BattleAction.attack(s, target)

## Whom an attacking summon goes after: the party's focus, else the weakest.
static func _target(b: BattleContext, foes: Array, s: CharacterData = null) -> CharacterData:
	if s and s.has_meta("command_target"):   # Bone Spear: "strike that one"
		var ordered = s.get_meta("command_target").get_ref()
		if ordered is CharacterData and ordered in foes:
			return ordered
	var focus = b.get_meta("focus_target") if b.has_meta("focus_target") else null
	if focus is CharacterData and focus in foes:
		return focus
	var sorted = foes.duplicate()
	sorted.sort_custom(func(x, y): return x.current_hp < y.current_hp or (x.current_hp == y.current_hp and x.name < y.name))
	return sorted[0]

## The summon's skills as Skill instances (character.skills holds names).
static func _skills(s: CharacterData) -> Array[Skill]:
	var out: Array[Skill] = []
	for n in s.skills:
		var sk = s.get_skill_instance(n)
		if sk:
			out.append(sk)
	return out

static func _side(b: BattleContext) -> Array:
	return b.get_living_side()

static func _usable(s: CharacterData, types: Array) -> Skill:
	for sk in _skills(s):
		if sk.type in types and s.get_skill_cooldown(sk.name) <= 0 and sk.can_afford(s):
			return sk
	return null

static func _heal(s: CharacterData, b: BattleContext) -> BattleAction:
	var sk := _usable(s, [Skill.SkillType.HEAL])
	if sk == null:
		return null
	var hurt = _side(b).filter(func(h): return float(h.current_hp) / max(1, h.max_hp) < 0.85)
	if hurt.is_empty():
		return null
	hurt.sort_custom(func(x, y): return float(x.current_hp) / max(1, x.max_hp) < float(y.current_hp) / max(1, y.max_hp))
	return BattleAction.skill(s, sk, _side(b) if sk.target == Skill.TargetType.ALL_ALLIES else [hurt[0]])

static func _cleanse(s: CharacterData, b: BattleContext) -> BattleAction:
	var sk: Skill = null
	for x in _skills(s):
		if String(x.special.get("kind", "")) == "cleanse" and s.get_skill_cooldown(x.name) <= 0 and x.can_afford(s):
			sk = x
			break
	if sk == null:
		return null
	var afflicted = _side(b).filter(func(h): return has_harmful(h))
	if afflicted.is_empty():
		return null
	return BattleAction.skill(s, sk, _side(b) if sk.target == Skill.TargetType.ALL_ALLIES else [afflicted[0]])

static func has_harmful(c: CharacterData) -> bool:
	for e in HARMFUL:
		if c.status_manager.has_effect(e):
			return true
	return false

## Remove every harmful status from `c`. Returns how many were removed.
static func cleanse(c: CharacterData) -> int:
	var n := 0
	for e in HARMFUL:
		if c.status_manager.has_effect(e):
			c.status_manager.remove_effect(e)
			n += 1
	return n

## Short HUD line: "Skeleton Warrior 80/120 · 2 turns → Goblin".
## With a battle, it ends with what the summon will do next (its intent).
static func describe(s: CharacterData, b: BattleContext = null) -> String:
	var left := int(s.get_meta("summon_turns", -1))
	var t := "" if left < 0 else (" · leaving" if left == 0 else " · %d turn%s" % [left, "" if left == 1 else "s"])
	var next := preview(s, b) if b else ""
	return "%s %d/%d%s%s" % [s.name, max(0, s.current_hp), s.max_hp, t, (" → " + next) if next != "" else ""]

## What the summon will do on its turn, e.g. "Goblin", "guard", "Alraune's Kiss: Ayla".
static func preview(s: CharacterData, b: BattleContext) -> String:
	if int(s.get_meta("summon_turns", -1)) == 0:
		return ""
	var act = choose_action(s, b)
	if act == null:
		return ""
	match act.type:
		BattleAction.ActionType.DEFEND:
			return "guard"
		BattleAction.ActionType.SKILL:
			var who = act.targets[0].name if act.targets.size() == 1 else "all"
			return "%s: %s" % [act.skill_data.name, who]
	return act.targets[0].name if not act.targets.is_empty() else ""

# ------------------------------------------------------------------ deaths

## After deaths: cursed foes rise for their curser, falling summons explode
## (Grand Danse) or feed their master (Soul Harvest).
## Returns {"lines": [...], "dead": [foes killed by explosions]}.
static func after_deaths(b: BattleContext = null) -> Dictionary:
	var out := {"lines": [], "dead": []}
	if b == null:
		b = ctx()
	if b == null:
		return out
	for e in b.enemies:
		if e.is_alive() or not e.has_meta("rise_for") or e.get_meta("risen", false) or e.get_meta("corpse_used", false):
			continue
		e.set_meta("risen", true)
		var curser = e.get_meta("rise_for").get_ref()
		if curser is CharacterData and curser.is_alive() and not def("risen_dead").is_empty():
			e.set_meta("corpse_used", true)
			summon(curser, "risen_dead", 1, {"no_limit": true, "turns": int(e.get_meta("rise_turns", 2)), "name": "Risen " + e.name})
			out.lines.append("%s rises to fight for %s!" % [e.name, curser.name])
	for s in b.summons:
		if s.is_alive() or s.get_meta("dismissed", false) or s.get_meta("fell", false):
			continue
		s.set_meta("fell", true)
		var boom := float(s.get_meta("explode", 0.0))
		if boom > 0.0:
			var dmg := int(round(s.max_hp * boom))
			for e in b.get_living_enemies():
				e.take_damage(dmg, s)
				if not e.is_alive():
					out.dead.append(e)
			out.lines.append("%s bursts in a hail of bone (%d to every foe)!" % [s.name, dmg])
		var master := summoner(s)
		if master and master.talents and not master.talents.sfx("summon_fall").is_empty() and master.is_alive():   # Elandria's Chosen, Eternal Bond
			var sf: Dictionary = master.talents.sfx("summon_fall")
			if float(sf.get("party_hp", 0.0)) > 0.0:
				for h in b.get_living_side():
					h.heal(int(round(h.max_hp * float(sf.party_hp))))
			if float(sf.get("hp", 0.0)) > 0.0:
				master.heal(int(round(master.max_hp * float(sf.hp))))
			if float(sf.get("damage", 0.0)) > 0.0:
				master.set_meta("heal_buff", float(sf.damage))
				master.set_meta("heal_buff_turns", int(sf.get("turns", 3)))
			out.lines.append("%s's fall stirs %s." % [s.name, master.name])
		if master and master.talents and int(master.talents.summon_fx("fall_cleanse")) > 0:   # Wild Pact
			var washed: Array = []
			for h in b.get_living_side():
				if cleanse(h) > 0:
					washed.append(h.name)
			out.lines.append("%s returns to the earth and washes %s clean." % [s.name, ", ".join(washed) if not washed.is_empty() else "the party"])
		var harvest := float(s.get_meta("harvest", 0.0))
		if harvest > 0.0 and master and master.is_alive():
			var mp := int(round(master.max_mp * harvest))
			master.current_mp = min(master.max_mp, master.current_mp + mp)
			out.lines.append("%s reaps %d MP from %s's soul." % [master.name, mp, s.name])
	return out

## Master's Due: the hero's summons take part of the damage meant for them.
static func share_damage(c: CharacterData, amount: float) -> float:
	if amount <= 0.0 or c.talents == null or is_summon(c):
		return amount
	var share := float(c.talents.summon_fx("guard_share"))
	if share <= 0.0:
		return amount
	var mine := living(c)
	if mine.is_empty():
		return amount
	mine.sort_custom(func(x, y): return x.current_hp > y.current_hp)
	var part := amount * share
	mine[0].take_damage(part, null)
	return amount - part

## A summon with thorns (Thornbark) hurts whoever strikes it.
static func on_hit(c: CharacterData, dealt: int, attacker: CharacterData) -> void:
	if dealt <= 0 or attacker == null or attacker == c or not attacker.is_alive() or not c.has_meta("thorns"):
		return
	attacker.take_damage(max(1, int(round(dealt * float(c.get_meta("thorns"))))), null)

## Verdant Bond: a hero's heal also heals their summons (those not healed already).
static func after_heal(healer: CharacterData, targets: Array, amount: int) -> void:
	if healer == null or healer.talents == null or is_summon(healer):
		return
	var share := float(healer.talents.summon_fx("heal_share"))
	if share <= 0.0:
		return
	for s in living(healer):
		if not s in targets:
			s.heal(int(round(amount * share)))

## Bone Spear: every summon of `caster` goes for `target` next.
static func command(caster: CharacterData, target: CharacterData) -> int:
	var mine := living(caster)
	for s in mine:
		s.set_meta("command_target", weakref(target))
	return mine.size()

## After lifesteal healed `attacker` by `healed`: Sanguine Bond heals their
## summons too; a summon that feeds its master (Hel's Chosen) heals them.
static func after_drain(attacker: CharacterData, dealt: float, healed: int) -> void:
	if is_summon(attacker):
		var feed := float(def(String(attacker.get_meta("summon", ""))).get("feeds_caster", 0.0))
		var master := summoner(attacker)
		if feed > 0.0 and master and master.is_alive():
			master.heal(int(round(dealt * feed)))
		return
	if attacker.talents and healed > 0:
		var share := float(attacker.talents.summon_fx("drain_share"))
		if share > 0.0:
			for s in living(attacker):
				s.heal(int(round(healed * share)))

# ------------------------------------------------------------------ corpses

## Fallen foes whose bodies are still unused this battle (Necromancer raising).
static func corpses(b: BattleContext = null) -> Array[CharacterData]:
	var out: Array[CharacterData] = []
	if b == null:
		b = ctx()
	if b == null:
		return out
	for e in b.enemies:
		if not e.is_alive() and not e.get_meta("corpse_used", false) and not is_summon(e):
			out.append(e)
	return out

## Use up a corpse. Returns it, or null when there is none.
static func take_corpse(b: BattleContext = null) -> CharacterData:
	var list := corpses(b)
	if list.is_empty():
		return null
	list[0].set_meta("corpse_used", true)
	return list[0]
