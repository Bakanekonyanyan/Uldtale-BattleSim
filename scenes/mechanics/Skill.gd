# scenes/mechanics/Skill.gd
class_name Skill
extends Resource


enum SkillType { DAMAGE, HEAL, BUFF, DEBUFF, RESTORE, INFLICT_STATUS, DRAIN, REVIVE }
enum TargetType { SELF, ALLY, ENEMY, ALL_ALLIES, ALL_ENEMIES }
enum AttributeTarget { 
	NONE, 
	VITALITY, 
	STRENGTH, 
	DEXTERITY, 
	INTELLIGENCE, 
	FAITH, 
	MIND, 
	ENDURANCE, 
	ARCANE, 
	AGILITY, 
	FORTITUDE 
}
enum StatusEffect { 
	NONE, 
	POISON,       # Earth element
	BURN,         # Fire element
	FREEZE,       # Ice element
	BLEED,        # Wind element
	SHOCK,        # Lightning element
	CONFUSED,     # Holy element
	BLIND,        # Holy/Dark element
	SLEEP,        # Dark element
	REGENERATION, # Buff effect
	ENRAGED,      # Buff effect
	REFLECT,      # Buff effect
	EVASIVE,      # Buff effect: flat dodge bonus (append new effects at the end - saves store the number)
	SOAKED,       # Water element: drenched (combos: Conduction, Flash Freeze)
	STAGGERED,    # off balance (shield bashes, heavy kicks): combo set-up
	MARKED,       # hunted / studied (marks, pins): combo set-up
	SEALED,       # spirit bound by a seal (Kannagi): combo set-up
	BRANDED       # Solara's mark (Crusader's Brand): takes more holy damage (status_effects.json holy_taken)
}
enum AbilityType { PHYSICAL, MAGICAL }
enum DrainTarget { HP, MP, SP }
enum ElementType {
	NONE,
	EARTH,
	FIRE,
	ICE,
	WIND,
	LIGHTNING,
	HOLY,
	DARK,
	PHYSICAL,
	WATER       # appended last: saves store the number
}

@export var element: ElementType = ElementType.NONE
@export var elements: Array = []

@export var ability_type: AbilityType
@export var name: String
@export var description: String
@export var type: SkillType
@export var target: TargetType

@export var attribute_targets: Array = []
@export var status_effects: Array = []

# === DRAIN SYSTEM (Enhanced) ===
@export var drain_source: DrainTarget = DrainTarget.HP  # What to drain FROM target
@export var drain_restore: DrainTarget = DrainTarget.HP  # What to restore TO user
@export var drain_efficiency: float = 0.5  # Conversion rate (0.0 to 1.0+)
## Physical damage type (DamageTypes.Type); FROM_WEAPON (-1) = use the attacker's weapon
@export var damage_type: int = -1
## Bonus when wielding certain gear: {weapon id or type: multiplier}, e.g.
## {"two_handed": 1.25} (Berserker Cleave) or {"shield": 1.2} (Paladin Holy Strike).
## Matches the main hand's or off hand's id or type; the best match applies.
@export var weapon_bonus: Dictionary = {}
## BASIC / ADVANCED / LINK / ULTIMATE... (docs/lore/ABILITY_TYPES.md); talents can key off it
@export var category: String = ""
## Turn order (BattleRules): > 0 pushes enemy targets back that many places,
## < 0 pulls an ally target forward to act next.
@export var turn_delay: int = 0
## Fraction of the user's max HP paid on use (Necromancer blood magic). Never kills.
@export var hp_cost: float = 0.0
## Weapon art: needs a weapon of this family in hand (WeaponArts.gd); "" = any.
@export var weapon_family: String = ""
## Talent upgrades {power, cooldown, duration, mp_cost, sp_cost} (set by SkillProgressionManager)
## Effects beyond damage/heal/status (SkillSpecials.gd), e.g. {"kind": "ward"}.
@export var special: Dictionary = {}
@export var base_special: Dictionary = {}
## Class mechanic tags read by the class's ClassMech ({"grace": "spend"},
## {"seal": "tiger"}...): data/skills.json "mech".
@export var mech: Dictionary = {}
var talent_mods: Dictionary = {}
## Talent mutation (TalentManager "mutate"): shape changes, power_mult, after_use.
var mutation: Dictionary = {}

@export var power: int
@export var duration: int
@export var mp_cost: int
@export var sp_cost: int
@export var cooldown: int

# Skill leveling
@export var level: int = 1
@export var uses: int = 0
@export var base_power: int
@export var base_mp_cost: int
@export var base_sp_cost: int
@export var base_cooldown: int
@export var base_duration: int

const LEVEL_THRESHOLDS = [5, 15, 30, 60, 120]

static func create_from_dict(data: Dictionary) -> Skill:
	var skill = Skill.new()
	skill.name = data.name
	skill.description = data.description
	skill.ability_type = AbilityType[data.ability_type.to_upper()]
	skill.type = SkillType[data.type.to_upper()]
	skill.target = TargetType[data.target.to_upper()]
	skill.damage_type = DamageTypes.parse(String(data.get("damage_type", "")))
	skill.weapon_bonus = data.get("weapon_bonus", {})
	skill.category = String(data.get("category", "")).to_upper()
	skill.turn_delay = int(data.get("turn_delay", 0))
	skill.hp_cost = float(data.get("hp_cost", 0.0))
	skill.weapon_family = String(data.get("weapon_family", ""))
	skill.base_special = data.get("special", {}).duplicate(true)
	skill.special = skill.base_special.duplicate(true)
	skill.mech = data.get("mech", {}).duplicate(true)
	
	# Parse elements
	skill.elements = []
	if data.has("elements") and data.elements is Array:
		for elem_str in data.elements:
			if elem_str != "" and elem_str != "NONE" and ElementType.has(elem_str.to_upper()):
				skill.elements.append(ElementType[elem_str.to_upper()])
	elif data.has("element"):
		# "element" may be one string or (e.g. Blazing Ice Spear) a list - both
		# count. Lists were silently ignored before, leaving such skills elementless.
		var elem_list = data.element if data.element is Array else [data.element]
		for elem_data in elem_list:
			if elem_data is String and elem_data != "" and elem_data != "NONE":
				if ElementType.has(elem_data.to_upper()):
					skill.elements.append(ElementType[elem_data.to_upper()])
	
	# Parse attribute_targets
	skill.attribute_targets = []
	if data.has("attribute_targets") and data.attribute_targets is Array:
		for attr_str in data.attribute_targets:
			if attr_str != "" and AttributeTarget.has(attr_str.to_upper()):
				skill.attribute_targets.append(AttributeTarget[attr_str.to_upper()])
	elif data.has("attribute_target"):
		var attr_data = data.attribute_target
		if attr_data is Array:
			for attr_str in attr_data:
				if attr_str != "" and attr_str != "NONE" and AttributeTarget.has(attr_str.to_upper()):
					skill.attribute_targets.append(AttributeTarget[attr_str.to_upper()])
		elif attr_data is String:
			if attr_data != "" and attr_data != "NONE" and AttributeTarget.has(attr_data.to_upper()):
				skill.attribute_targets.append(AttributeTarget[attr_data.to_upper()])
	
	# Parse status_effects
	skill.status_effects = []
	if data.has("status_effects") and data.status_effects is Array:
		for effect_str in data.status_effects:
			if effect_str != "" and StatusEffect.has(effect_str.to_upper()):
				skill.status_effects.append(StatusEffect[effect_str.to_upper()])
	elif data.has("status_effect"):
		var effect_data = data.status_effect
		if effect_data is Array:
			for effect_str in effect_data:
				if effect_str != "" and effect_str != "NONE" and StatusEffect.has(effect_str.to_upper()):
					skill.status_effects.append(StatusEffect[effect_str.to_upper()])
		elif effect_data is String:
			if effect_data != "" and effect_data != "NONE" and StatusEffect.has(effect_data.to_upper()):
				skill.status_effects.append(StatusEffect[effect_data.to_upper()])
	
	# === NEW: Parse drain system properties ===
	if data.has("drain_source"):
		skill.drain_source = DrainTarget[data.drain_source.to_upper()]
	else:
		skill.drain_source = DrainTarget.HP  # Default
	
	if data.has("drain_restore"):
		skill.drain_restore = DrainTarget[data.drain_restore.to_upper()]
	else:
		skill.drain_restore = DrainTarget.HP  # Default
	
	if data.has("drain_efficiency"):
		skill.drain_efficiency = data.drain_efficiency
	
	skill.base_power = data.power
	skill.base_mp_cost = data.get("mp_cost", 0)
	skill.base_sp_cost = data.get("sp_cost", 0)
	skill.base_cooldown = data.cooldown
	skill.base_duration = data.duration
	
	skill.level = 1
	skill.uses = 0
	
	skill.power = skill.base_power
	skill.mp_cost = skill.base_mp_cost
	skill.sp_cost = skill.base_sp_cost
	skill.cooldown = skill.base_cooldown
	skill.duration = skill.base_duration
	
	return skill

## Costs: a skill charges every cost it lists (MP and SP, plus hp_cost).
## Untrained armour makes SP costs heavier (ArmorTraining).
func sp_cost_for(user: CharacterData) -> int:
	if user == null or sp_cost <= 0:
		return sp_cost
	return int(ceil(BattleFormulas.skill_cost(user, sp_cost) * user.armor_sp_mult))

## MP cost for `user` (heroes pay the combat rhythm's price).
func mp_cost_for(user: CharacterData) -> int:
	return BattleFormulas.skill_cost(user, mp_cost) if user else mp_cost

## A weapon art needs a weapon of its family in hand.
func has_weapon_for(user: CharacterData) -> bool:
	return weapon_family == "" or user == null or weapon_family in WeaponArts.held_families(user)

func can_afford(user: CharacterData) -> bool:
	return user.current_mp >= mp_cost_for(user) and user.current_sp >= sp_cost_for(user) and has_weapon_for(user) \
		and ClassMechanic.can_use(self, user)

func pay_costs(user: CharacterData) -> void:
	user.current_mp -= mp_cost_for(user)
	user.current_sp -= sp_cost_for(user)
	if hp_cost > 0.0:   # blood magic, never lethal
		user.current_hp = max(1, user.current_hp - int(round(user.max_hp * hp_cost)))

## "20 MP, 10 SP" style cost text for UI ("Free" if none); for `user` if given.
func cost_text(user: CharacterData = null) -> String:
	var parts: Array = []
	if mp_cost > 0: parts.append("%d MP" % (mp_cost_for(user) if user else mp_cost))
	if sp_cost > 0: parts.append("%d SP" % (sp_cost_for(user) if user else sp_cost))
	if hp_cost > 0.0: parts.append("%d%% HP" % int(round(hp_cost * 100)))
	return ", ".join(parts) if not parts.is_empty() else "Free"

## Damage multiplier from weapon_bonus for what `user` is wielding (1.0 = none).
func weapon_multiplier(user: CharacterData) -> float:
	if weapon_bonus.is_empty() or user == null:
		return 1.0
	var best := 1.0
	for slot in ["main_hand", "off_hand"]:
		var item = user.equipment.get(slot)
		if item is Equipment:
			for k in [item.key, item.type]:
				if weapon_bonus.has(k):
					best = max(best, float(weapon_bonus[k]))
	return best

## e.g. "x1.25 with two-handed" for UI text ("" when no bonus).
func weapon_bonus_text() -> String:
	var parts: Array = []
	for k in weapon_bonus:
		parts.append("x%.2f with %s" % [float(weapon_bonus[k]), String(k).replace("_", " ")])
	return ", ".join(parts)

func get_level_string() -> String:
	return "Max" if level >= 6 else str(level)

func get_uses_for_next_level() -> int:
	return LEVEL_THRESHOLDS[level - 1] if level <= 5 else -1

func check_level_up() -> bool:
	if level >= 6:
		return false
	
	var threshold_index = level - 1
	if uses >= LEVEL_THRESHOLDS[threshold_index]:
		level_up()
		return true
	return false

func level_up():
	level += 1
	calculate_level_bonuses()
	
func calculate_level_bonuses():
	var power_multipliers = [1.0, 1.1, 1.25, 1.45, 1.7, 2.0]
	var cost_multipliers = [1.0, 0.95, 0.9, 0.85, 0.75, 0.6]
	var cooldown_reductions = [0, 0, 1, 1, 2, 3]
	var duration_bonuses = [0, 1, 1, 2, 2, 3]
	
	var level_index = min(level - 1, 5)
	
	if type in [SkillType.DAMAGE, SkillType.HEAL, SkillType.RESTORE, SkillType.DRAIN]:
		power = int(base_power * power_multipliers[level_index])
	elif type in [SkillType.BUFF, SkillType.DEBUFF]:
		power = int(base_power * power_multipliers[level_index])
		duration = base_duration + duration_bonuses[level_index]
	elif type == SkillType.INFLICT_STATUS:
		duration = base_duration + duration_bonuses[level_index]
	
	# Only floor at 1 when the skill actually costs that resource; a 0-cost
	# resource must stay 0 (otherwise every skill showed "MP: 1 | SP: 1").
	mp_cost = max(1, int(base_mp_cost * cost_multipliers[level_index])) if base_mp_cost > 0 else 0
	sp_cost = max(1, int(base_sp_cost * cost_multipliers[level_index])) if base_sp_cost > 0 else 0
	cooldown = max(0, base_cooldown - cooldown_reductions[level_index])
	
	# Talent upgrades on top (TalentManager "skill" effects)
	if not talent_mods.is_empty():
		power = max(0, power + int(talent_mods.get("power", 0)))
		duration = max(0, duration + int(talent_mods.get("duration", 0)))
		cooldown = max(0, cooldown + int(talent_mods.get("cooldown", 0)))
		if mp_cost > 0:
			mp_cost = max(1, mp_cost + int(talent_mods.get("mp_cost", 0)))
		if sp_cost > 0:
			sp_cost = max(1, sp_cost + int(talent_mods.get("sp_cost", 0)))
		if float(talent_mods.get("power_pct", 0.0)) != 0.0:   # overload / gear ranks on a skill node
			power = max(0, int(round(power * (1.0 + float(talent_mods.power_pct)))))
		var cp := float(talent_mods.get("cost_pct", 0.0))
		if cp != 0.0:
			mp_cost = max(1, int(round(mp_cost * (1.0 + cp)))) if mp_cost > 0 else 0
			sp_cost = max(1, int(round(sp_cost * (1.0 + cp)))) if sp_cost > 0 else 0
	if not mutation.is_empty() and abs(float(mutation.get("power_mult", 1.0)) - 1.0) > 0.001:
		power = max(1, int(round(power * float(mutation.power_mult))))

## Reset the shape to `base` (the skill as defined in data) and apply this
## instance's talent mutation on top. Power changes apply in calculate_level_bonuses.
func apply_mutation(base: Skill) -> void:
	if base:
		target = base.target
		status_effects = base.status_effects.duplicate()
		elements = base.elements.duplicate()
		turn_delay = base.turn_delay
		hp_cost = base.hp_cost
		base_special = base.base_special.duplicate(true)
		mech = base.mech.duplicate(true)
	special = base_special.duplicate(true)
	if mutation.is_empty():
		return
	for k in mutation.get("special", {}):
		special[k] = mutation.special[k]
	if mutation.has("target") and TargetType.has(String(mutation.target)):
		target = TargetType[String(mutation.target)]
	if mutation.has("set_status"):
		status_effects = []
		for s in mutation.set_status:
			if StatusEffect.has(String(s)):
				status_effects.append(StatusEffect[String(s)])
	for s in mutation.get("add_status", []):
		if StatusEffect.has(String(s)) and not StatusEffect[String(s)] in status_effects:
			status_effects.erase(StatusEffect.NONE)
			status_effects.append(StatusEffect[String(s)])
	if mutation.has("add_element") and ElementType.has(String(mutation.add_element)):
		var el = ElementType[String(mutation.add_element)]
		if not el in elements:
			elements.append(el)
	turn_delay = turn_delay + int(mutation.get("turn_delay", 0))
	if mutation.has("hp_cost"):
		hp_cost = float(mutation.hp_cost)

## Mutation names on this skill (for tooltips), e.g. ["Concussive Rim"].
func mutation_names() -> Array:
	return mutation.get("names", [])

## After-use effects of a mutation: heal / restore / a status on the user.
func _after_use(user: CharacterData) -> String:
	var au: Dictionary = mutation.get("after_use", {})
	if au.is_empty() or user == null or not user.is_alive():
		return ""
	var bits: Array = []
	if au.has("heal_pct"):
		var h = user.heal(int(round(user.max_hp * float(au.heal_pct))))
		if h > 0: bits.append("%d HP" % h)
	if au.has("mp_pct"):
		var m = user.restore_mp(int(round(user.max_mp * float(au.mp_pct))))
		if m > 0: bits.append("%d MP" % m)
	if au.has("sp_pct"):
		var s = user.restore_sp(int(round(user.max_sp * float(au.sp_pct))))
		if s > 0: bits.append("%d SP" % s)
	if au.has("self_status") and StatusEffect.has(String(au.self_status)):
		user.apply_status_effect(StatusEffect[String(au.self_status)], int(au.get("self_turns", 2)))
		bits.append(String(au.self_status).capitalize())
	return (" %s gains %s." % [user.name, ", ".join(bits)]) if not bits.is_empty() else ""

func on_skill_used():
	uses += 1
	if check_level_up():
		return "Skill leveled up to " + get_level_string() + "!"
	return ""

func use(user: CharacterData, targets: Array) -> Dictionary:
	# a spread mutation (every foe / every ally at reduced power) only pays its
	# cost when it actually reaches more than one target
	var spread_mult = float(mutation.get("power_mult", 1.0))
	var restore_power := -1
	if mutation.has("target") and String(mutation.target) in ["ALL_ENEMIES", "ALL_ALLIES"] and spread_mult < 1.0 and targets.size() <= 1:
		restore_power = power
		power = int(round(power / spread_mult))
	var pre := SkillSpecials.before_use(self, user) if not special.is_empty() else {"mult": 1.0, "message": ""}
	pre.mult = float(pre.mult) * SpiritHost.skill_mult(self, user)   # Kinship
	var cm := {}   # class mechanic (Grace, Chi, seals...): power, new targets, notes
	pre.mult = float(pre.mult) * ClassMechanic.before_skill(self, user, targets, cm)
	if cm.has("targets"):
		targets = cm.targets
	if float(pre.mult) != 1.0:
		if restore_power < 0:
			restore_power = power
		power = int(round(power * float(pre.mult)))
	# a word of power (Kannagi) is spoken now and lands next turn: cm.cancel
	var reach: bool = not (SkillSpecials.is_pure(self) or cm.get("cancel", false))
	if reach and bool(special.get("needs_corpse", false)) and Summons.take_corpse() == null:   # Corpse Explosion
		if restore_power >= 0:
			power = restore_power
		return {"message": "%s finds no corpse to use." % name, "damage": 0, "healing": 0}
	if reach and special.has("consume") and Skill.StatusEffect.has(String(special.consume)):   # Flash Freeze
		var ce: int = Skill.StatusEffect[String(special.consume)]
		var used_up := false
		for t in targets:
			if t != null and t.is_alive() and t.has_status_effect(ce):
				t.remove_status_effect(ce)
				used_up = true
		if used_up:
			if restore_power < 0:
				restore_power = power
			power = int(round(power * (1.0 + float(special.get("consume_mult", 0.5)))))
	if reach and special.has("delayed") and type == SkillType.DAMAGE:   # Explosive Tag, Doom
		var dl := _delay_hits(user, targets)
		if restore_power >= 0:
			power = restore_power
		return dl
	if reach and int(special.get("random_hits", 0)) > 0:   # Reaver's Arc
		var rr := {"message": "", "damage": 0, "healing": 0}
		for i in int(special.random_hits):
			var pool: Array = SkillSpecials.foes_of(user)
			if pool.is_empty():
				break
			_merge_result(rr, _scaled_use(user, [pool[RandomManager.randi() % pool.size()]], float(special.get("hit_mult", 1.0))))
		if restore_power >= 0:
			power = restore_power
		return rr
	var hits := int(special.get("hits", 1)) if reach else 1
	if hits > 1:   # Feeding Frenzy, Raging Tiger: several blows at a share of the power
		if restore_power < 0:
			restore_power = power
		power = maxi(1, int(round(power * float(special.get("hit_mult", 1.0)))))
	var r = {"message": "", "damage": 0, "healing": 0} if not reach else _use(user, targets)
	if reach and (hits > 1 or int(special.get("extra_targets", 0)) > 0 or int(special.get("bounce", 0)) > 0):
		_extra_reach(user, targets, r, hits)
	if reach and float(special.get("to_barrier", 0.0)) > 0.0 and int(r.get("damage", 0)) > 0:   # Righteous Charge
		var add := int(round(int(r.damage) * float(special.to_barrier)))
		user.set_meta("barrier", int(user.get_meta("barrier", 0)) + add)
		r["message"] = String(r.get("message", "")) + " %s gains a %d barrier." % [user.name, add]
	if reach and user.talents and ability_type == AbilityType.MAGICAL and type in [SkillType.DAMAGE, SkillType.HEAL] \
			and user.talents.sval("echo", "chance") > 0.0 and RandomManager.randf() < user.talents.sval("echo", "chance"):   # Spell Echo
		var alive := targets.filter(func(t): return t != null and t.is_alive())
		if not alive.is_empty():
			var ex := _use(user, alive)
			ex["message"] = "The spell echoes! " + String(ex.get("message", ""))
			_merge_result(r, ex)
	if reach and float(special.get("echo_last", 0.0)) > 0.0:   # Echo of Creation
		var last: Skill = user.get_skill_instance(String(user.get_meta("last_skill", ""))) if user.has_meta("last_skill") else null
		if last != null and last != self and last.name != name:
			var last_off: bool = last.target in [TargetType.ENEMY, TargetType.ALL_ENEMIES]
			var this_off: bool = target in [TargetType.ENEMY, TargetType.ALL_ENEMIES]
			var lt: Array = targets if last_off == this_off else []
			if last.target == TargetType.ALL_ENEMIES:
				lt = SkillSpecials.foes_of(user)
			elif last.target == TargetType.ALL_ALLIES:
				lt = SkillSpecials.allies_of(user)
			if not lt.is_empty():
				var ee := last._scaled_use(user, lt, float(special.echo_last))
				ee["message"] = "%s echoes: %s" % [last.name, String(ee.get("message", ""))]
				_merge_result(r, ee)
	if float(special.get("echo_last", 0.0)) == 0.0:
		user.set_meta("last_skill", name)
	if String(pre.message) != "":
		r["message"] = (String(pre.message) + " " + String(r.get("message", ""))).strip_edges()
	if not special.is_empty():
		var sm = SkillSpecials.apply(self, user, targets)
		if sm != "":
			r["message"] = (String(r.get("message", "")) + " " + sm).strip_edges()
		elif String(r.get("message", "")) == "" and String(cm.get("message", "")) == "":
			r["message"] = "%s had no effect!" % name
	if String(cm.get("message", "")) != "":
		r["message"] = (String(cm.message) + " " + String(r.get("message", ""))).strip_edges()
	var cmx := ClassMechanic.after_skill(self, user, targets, r, cm)
	if cmx != "":
		r["message"] = String(r.get("message", "")) + cmx
	if restore_power >= 0:
		power = restore_power
	var extra = _after_use(user)
	if extra != "" and r is Dictionary:
		r["message"] = String(r.get("message", "")) + extra
	return r

## Hits, extra targets and bounces (special "hits", "extra_targets", "bounce";
## see SkillSpecials.gd). Adds to `r` in place.
## Explosive Tag / Doom: the hit is worked out now and lands at the start of
## the target's turn N turns later (SkillSpecials.on_turn_start).
func _delay_hits(user: CharacterData, targets: Array) -> Dictionary:
	var d: Dictionary = special.delayed
	var names: Array = []
	for t in targets:
		if t == null or not t.is_alive():
			continue
		var dmg := BattleFormulas.finalize(BattleFormulas.hit_damage(user, t, ability_type == AbilityType.PHYSICAL, power, damage_type, self) * weapon_multiplier(user))
		var lst: Array = t.get_meta("delayed", [])
		lst.append({"dmg": dmg, "turns": int(d.get("turns", 1)), "splash": float(d.get("splash", 0.0)), "share": float(d.get("share", 0.0)), "name": name, "taken": 0})
		t.set_meta("delayed", lst)
		names.append(t.name)
	return {"message": "%s marks %s." % [name, ", ".join(names)] if not names.is_empty() else "%s finds no target." % name, "damage": 0, "healing": 0}

func _extra_reach(user: CharacterData, targets: Array, r: Dictionary, hits: int) -> void:
	var offensive := type in [SkillType.DAMAGE, SkillType.DEBUFF, SkillType.DRAIN, SkillType.INFLICT_STATUS]
	for i in range(1, hits):
		var alive := targets.filter(func(t): return t != null and t.is_alive())
		if alive.is_empty():
			break
		_merge_result(r, _use(user, alive))
	var hit: Array = targets.duplicate()
	var et := int(special.get("extra_targets", 0))
	if et > 0 and target in [TargetType.ENEMY, TargetType.ALLY]:
		for t in _next_targets(user, offensive, hit, et):
			hit.append(t)
			_merge_result(r, _scaled_use(user, [t], float(special.get("extra_mult", 1.0))))
	var mult := 1.0
	for i in int(special.get("bounce", 0)):
		mult *= 1.0 - float(special.get("falloff", 0.2))
		var nxt := _next_targets(user, offensive, hit, 1)
		if nxt.is_empty():
			break
		hit.append(nxt[0])
		var x := _scaled_use(user, nxt, mult)
		x["message"] = "It leaps to %s: %s" % [nxt[0].name, String(x.get("message", ""))]
		_merge_result(r, x)

## Up to `n` more targets not in `exclude`: foes (the most hurt first) for
## offensive skills, else allies (the most hurt first).
func _next_targets(user: CharacterData, offensive: bool, exclude: Array, n: int) -> Array:
	var pool: Array = (SkillSpecials.foes_of(user) if offensive else SkillSpecials.allies_of(user)).filter(func(c): return not c in exclude)
	pool.sort_custom(func(a, b): return float(a.current_hp) / max(1, a.max_hp) < float(b.current_hp) / max(1, b.max_hp))
	return pool.slice(0, n)

func _scaled_use(user: CharacterData, targets: Array, mult: float) -> Dictionary:
	var p0 := power
	power = maxi(1, int(round(power * mult)))
	var res := _use(user, targets)
	power = p0
	return res

static func _merge_result(r: Dictionary, x: Dictionary) -> void:
	for k in ["damage", "healing", "mp_restored", "sp_restored"]:
		if x.has(k):
			r[k] = int(r.get(k, 0)) + int(x[k])
	if String(x.get("message", "")) != "":
		r["message"] = (String(r.get("message", "")) + "\n" + String(x.message)).strip_edges()

func _use(user: CharacterData, targets: Array) -> Dictionary:
	"""
	Returns a dictionary with:
	- message: String (display text)
	- damage: int (total damage dealt)
	- healing: int (total healing done)
	- mp_restored: int
	- sp_restored: int
	"""
	match type:
		SkillType.DAMAGE:
			return deal_damage(user, targets)
		SkillType.HEAL:
			return heal(user, targets)
		SkillType.BUFF:
			return apply_buff(user, targets)
		SkillType.DEBUFF:
			return apply_debuff(user, targets)
		SkillType.RESTORE:
			return restore(user, targets)
		SkillType.INFLICT_STATUS:
			return inflict_status(user, targets)
		SkillType.DRAIN:
			return drain(user, targets)
		SkillType.REVIVE:
			return revive(user, targets)
	
	return {"message": "Unknown skill type", "damage": 0, "healing": 0}

## Bring knocked-out allies back with `power`% of their max HP (+ any listed
## status, e.g. Regeneration). The battle loop puts them back in the turn order.
func revive(_user: CharacterData, targets: Array) -> Dictionary:
	var raised: Array = []
	var total := 0
	for t in targets:
		if t == null or t.current_hp > 0:
			continue
		if t.status_manager:
			t.status_manager.clear_all_effects()
		t.current_hp = max(1, int(t.max_hp * power / 100.0))
		total += t.current_hp
		for effect in status_effects:
			if effect != StatusEffect.NONE:
				t.apply_status_effect(effect, max(1, duration))
		raised.append(t.name)
	if raised.is_empty():
		return {"message": "%s finds no one to raise." % name, "damage": 0, "healing": 0}
	return {"message": "%s raises %s! (%d HP)" % [name, ", ".join(raised), total], "damage": 0, "healing": total}

# ===== UPDATE ALL SKILL METHODS TO RETURN DICTIONARY =====

## Every strike that lands (or misses) during one action, in order:
## [{target, damage, crit, miss}]. ActionExecutor clears it before an action
## and replays multi-hit strikes one by one (a swing and a number each).
static var strike_log: Array = []
## Only the battle screen records (and clears after); sims and tests stay clean.
static var strike_log_on := false

static func log_strike(t: CharacterData, dmg: int, crit := false, miss := false) -> void:
	if not strike_log_on:
		return
	strike_log.append({"target": t, "damage": dmg, "crit": crit, "miss": miss})

func deal_damage(user: CharacterData, targets: Array) -> Dictionary:
	var total_damage = 0
	var target_results = []  #  Track per-target outcomes
	# Convert elements (keep existing code)
	var elemental_types = []
	for elem in elements:
		if elem != ElementType.NONE and elem != ElementType.PHYSICAL:
			match elem:
				ElementType.EARTH: elemental_types.append(ElementalDamage.Element.EARTH)
				ElementType.FIRE: elemental_types.append(ElementalDamage.Element.FIRE)
				ElementType.ICE: elemental_types.append(ElementalDamage.Element.ICE)
				ElementType.WIND: elemental_types.append(ElementalDamage.Element.WIND)
				ElementType.LIGHTNING: elemental_types.append(ElementalDamage.Element.LIGHTNING)
				ElementType.HOLY: elemental_types.append(ElementalDamage.Element.HOLY)
				ElementType.DARK: elemental_types.append(ElementalDamage.Element.DARK)
				ElementType.WATER: elemental_types.append(ElementalDamage.Element.WATER)
	
	var applied_effects := {}  # names of status effects that actually landed
	
	var mech_notes: Array = []   # counters and parries (ClassMechanic)
	#  PROCESS EACH TARGET (don't early return)
	for t in targets:
		var accuracy_check = RandomManager.randf() < user.accuracy
		var dodge_check = RandomManager.randf() < t.dodge + SkillSpecials.ally_dodge(t) and not t.get_meta("no_dodge", false)
		
		#  Handle miss/dodge per target
		if not accuracy_check:
			target_results.append({"target": t.name, "missed": true})
			log_strike(t, 0, false, true)
			continue
		
		if dodge_check:
			target_results.append({"target": t.name, "dodged": true})
			log_strike(t, 0, false, true)
			var answer := ClassMechanic.on_dodged(t, user)   # Samurai counter
			if answer != "":
				mech_notes.append(answer)
			var answer2 := SkillSpecials.on_dodged(t, user)   # Feather Step, Riposte
			if answer2 != "":
				mech_notes.append(answer2)
			continue
		
		# Basic-attack math boosted by skill power (see BattleFormulas)
		var damage = BattleFormulas.hit_damage(user, t, ability_type == AbilityType.PHYSICAL, power, damage_type, self) * weapon_multiplier(user)
		# Set-up / payoff combo (data/combos.json): checked before this hit's own statuses land
		var combo = Combos.find(t, Combos.hit_from_skill(user, self))
		if not combo.is_empty():
			damage *= combo.multiplier
		var type_tag = ""
		if ability_type == AbilityType.PHYSICAL:
			var dt = DamageTypes.attack_type(user, damage_type)
			type_tag = DamageTypes.log_tag(DamageTypes.multiplier(t, dt), dt)
		
		# Elemental Overload: strike as whatever this foe resists least, +20%
		if user.get_meta("best_element", false) and t.elemental_resistances:
			var best := 1.0
			for el in ElementalDamage.Element.values():
				var er = ElementalDamage.calculate_elemental_damage(1.0, el, user.get_elemental_damage_bonus(el), t.get_elemental_resistance(el), t.get_elemental_weakness(el))
				best = max(best, float(er.multiplier))
			damage *= best * 1.2
		# Apply elemental (keep existing code)
		elif not elemental_types.is_empty() and t.elemental_resistances:
			var total_multiplier = 1.0
			for elemental_type in elemental_types:
				var attacker_bonus = user.get_elemental_damage_bonus(elemental_type)
				var target_resistance = t.get_elemental_resistance(elemental_type)
				var target_weakness = t.get_elemental_weakness(elemental_type)
				var elem_result = ElementalDamage.calculate_elemental_damage(1.0, elemental_type, attacker_bonus, target_resistance, target_weakness)
				total_multiplier *= elem_result.multiplier
			damage *= total_multiplier
		
		# Crit check
		var crit_mult = BattleFormulas.roll_crit(user)
		var crit_check = crit_mult > 1.0
		damage = BattleFormulas.finalize(damage * crit_mult)
		
		# A parry (Samurai) may cut a single-target blow
		if targets.size() == 1:
			var parry := ClassMechanic.resolve_hit(user, t, int(damage))
			damage = int(parry.damage)
			if parry.message != "":
				mech_notes.append(parry.message)
		
		# Reflection
		var reflection_info = _track_reflection_damage(user, t, damage)
		
		# Apply damage
		t.take_damage(damage, user)
		total_damage += damage
		log_strike(t, int(damage), crit_check)
		Combos.consume(t, combo)
		BattleFormulas.apply_lifesteal(user, t, damage, ability_type == AbilityType.PHYSICAL, self, damage_type)
		
		# Status riders on damage skills only proc some of the time
		for effect in status_effects:
			if effect != StatusEffect.NONE and t.is_alive() and BattleFormulas.status_procs(true, user):
				t.apply_status_effect(effect, duration)
				applied_effects[StatusEffect.keys()[effect]] = true
		
		#  Record successful hit
		target_results.append({
			"target": t.name,
			"damage": int(damage),
			"crit": crit_check,
			"type_tag": type_tag,
			"combo_msg": Combos.log_line(t, combo) if not combo.is_empty() else "",
			"reflected": reflection_info.reflected,
			"reflection_msg": ("[color=cyan]%s's barrier reflects %d damage back![/color]" % [t.name, reflection_info.amount]) if reflection_info.reflected else ""
		})
	
	if user.has_meta("best_element"):
		user.remove_meta("best_element")
	#  BUILD MESSAGE FROM RESULTS
	var result_msg = ""
	var hit_count = 0
	var miss_count = 0
	var dodge_count = 0
	
	for res in target_results:
		if res.has("missed"):
			miss_count += 1
		elif res.has("dodged"):
			dodge_count += 1
		else:
			hit_count += 1
	
	# Show hits first
	if hit_count > 0:
		result_msg = "%s dealt %d damage to %d target(s)" % [name, total_damage, hit_count]
		
		# Combos
		for res in target_results:
			if res.get("combo_msg", "") != "":
				result_msg += "\n  " + res.combo_msg
		
		# Weak spots / resisted damage types
		for res in target_results:
			if res.get("type_tag", "") != "":
				result_msg += "\n  %s%s" % [res.target, res.type_tag]
		
		# Show individual crits
		for res in target_results:
			if res.has("crit") and res.crit:
				result_msg += "\n  CRITICAL on %s!" % res.target
		
		# Show reflections
		for res in target_results:
			if res.has("reflected") and res.reflected:
				result_msg += "\n  " + res.reflection_msg
	
	# Show misses/dodges
	if miss_count > 0:
		for res in target_results:
			if res.has("missed"):
				result_msg += ("\n" if result_msg else "") + "%s missed %s!" % [user.name, res.target]
	
	if dodge_count > 0:
		for res in target_results:
			if res.has("dodged"):
				result_msg += ("\n" if result_msg else "") + "%s dodged!" % res.target
	
	# Show status effects
	if not applied_effects.is_empty():
		result_msg += "\nApplied: " + ", ".join(PackedStringArray(applied_effects.keys()))
	for note in mech_notes:
		result_msg += ("\n" if result_msg else "") + String(note)
	
	return {"message": result_msg, "damage": int(total_damage), "healing": 0}

# ===== UPDATE ALL OTHER SKILL METHODS =====

func heal(user: CharacterData, targets: Array) -> Dictionary:
	var total_heal = 0
	for t in targets:
		var heal_amount = BattleFormulas.heal_amount(user, power)
		if user.talents:   # Radiance, Alraune's Favour: more on the badly hurt
			heal_amount = int(heal_amount * (1.0 + user.talents.heal_cond_bonus(t)))
		heal_amount = int(heal_amount * BattleBonds.heal_mult(user, t))   # healing someone you're bonded with
		var got: int = t.heal(heal_amount)
		total_heal += got
		BattleFormulas.after_heal_talents(user, t, heal_amount, got)   # Green Thumb, Burning Light
		if user.talents and not user.talents.sfx("on_heal").is_empty():   # Kinship of Souls, Spirit Bond
			var oh: Dictionary = user.talents.sfx("on_heal")
			if float(oh.get("mp", 0.0)) > 0.0:
				user.restore_mp(int(round(user.max_mp * float(oh.mp))))
			if float(oh.get("damage", 0.0)) > 0.0:
				t.set_meta("heal_buff", float(oh.damage))
				t.set_meta("heal_buff_turns", maxi(1, int(oh.get("turns", 2))))  # count actual HP restored, not overheal
		# listed statuses (Regeneration, Reflect...) land on the healed
		for effect in status_effects:
			if effect != StatusEffect.NONE and t.is_alive():
				t.apply_status_effect(effect, max(1, duration))
	Summons.after_heal(user, targets, BattleFormulas.heal_amount(user, power))   # Verdant Bond
	
	return {
		"message": "%s healed %d HP to %d target(s)" % [name, total_heal, targets.size()],
		"damage": 0,
		"healing": total_heal
	}

func apply_buff(_user: CharacterData, targets: Array) -> Dictionary:
	# Apply status effects FIRST
	if not status_effects.is_empty():
		for t in targets:
			for effect in status_effects:
				if effect != StatusEffect.NONE:
					t.apply_status_effect(effect, BattleFormulas.effect_duration(duration))
	
	# Then apply attribute buffs
	if not attribute_targets.is_empty():
		for t in targets:
			for attribute in attribute_targets:
				if attribute != AttributeTarget.NONE:
					t.apply_buff(attribute, BattleFormulas.buff_amount(t, attribute, power), BattleFormulas.effect_duration(duration))
	
	# Build message
	var result_parts = []
	
	if not status_effects.is_empty():
		var effect_names = []
		for effect in status_effects:
			if effect != StatusEffect.NONE:
				effect_names.append(StatusEffect.keys()[effect])
		if not effect_names.is_empty():
			result_parts.append("granted " + ", ".join(effect_names))
	
	if not attribute_targets.is_empty():
		var attr_names = []
		for attr in attribute_targets:
			if attr != AttributeTarget.NONE:
				attr_names.append(AttributeTarget.keys()[attr])
		if not attr_names.is_empty():
			result_parts.append("buffed " + ", ".join(attr_names) + " by +%d%%" % power)
	
	if result_parts.is_empty():
		return {"message": "%s had no effect!" % name, "damage": 0, "healing": 0}
	
	return {
		"message": "%s %s on %s for %d turns" % [
			name,
			" and ".join(result_parts),
			targets[0].name if targets.size() == 1 else "%d target(s)" % targets.size(),
			duration
		],
		"damage": 0,
		"healing": 0
	}

func apply_debuff(user: CharacterData, targets: Array) -> Dictionary:
	# Debuffs also land a weaker hit so casting one is never a wasted turn
	var total_damage := 0
	var combo_lines: Array = []
	for t in targets:
		if t.is_alive() and BattleFormulas.DEBUFF_HIT_SCALE > 0.0:
			var raw = BattleFormulas.hit_damage(user, t, ability_type == AbilityType.PHYSICAL, 0.0, damage_type, self) * BattleFormulas.DEBUFF_HIT_SCALE * weapon_multiplier(user)
			var combo = Combos.find(t, Combos.hit_from_skill(user, self))
			if not combo.is_empty():
				raw *= combo.multiplier
				combo_lines.append(Combos.log_line(t, combo))
			var hit = BattleFormulas.finalize(raw)
			t.take_damage(hit, user)
			total_damage += hit
			Combos.consume(t, combo)
			BattleFormulas.apply_lifesteal(user, t, hit, ability_type == AbilityType.PHYSICAL, self, damage_type)
		
		for effect in status_effects:
			if effect != StatusEffect.NONE:
				t.apply_status_effect(effect, BattleFormulas.effect_duration(duration))
		
		for attribute in attribute_targets:
			if attribute != AttributeTarget.NONE:
				t.apply_debuff(attribute, BattleFormulas.buff_amount(t, attribute, power), BattleFormulas.effect_duration(duration))
	
	var result_parts = []
	
	if not status_effects.is_empty():
		var effect_names = []
		for effect in status_effects:
			if effect != StatusEffect.NONE:
				effect_names.append(StatusEffect.keys()[effect])
		if not effect_names.is_empty():
			result_parts.append("inflicted " + ", ".join(effect_names))
	
	if not attribute_targets.is_empty():
		var attr_names = []
		for attr in attribute_targets:
			if attr != AttributeTarget.NONE:
				attr_names.append(AttributeTarget.keys()[attr])
		if not attr_names.is_empty():
			result_parts.append("debuffed " + ", ".join(attr_names) + " by -%d%%" % power)
	
	if result_parts.is_empty():
		return {"message": "%s had no effect!" % name, "damage": 0, "healing": 0}
	
	var msg = "%s %s on %d target(s) for %d turns" % [
		name,
		" and ".join(result_parts),
		targets.size(),
		duration
	]
	if total_damage > 0:
		msg = "%s dealt %d damage and %s" % [name, total_damage, msg.trim_prefix(name + " ")]
	for line in combo_lines:
		msg += "\n  " + line
	return {"message": msg, "damage": total_damage, "healing": 0}

func restore(user: CharacterData, targets: Array) -> Dictionary:
	var total_restore = 0
	for t in targets:
		var restore_amount = power + user.spell_power
		t.restore_mp(restore_amount)
		total_restore += restore_amount
	
	return {
		"message": "%s restored %d MP to %d target(s)" % [name, total_restore, targets.size()],
		"damage": 0,
		"healing": 0,
		"mp_restored": total_restore
	}

func inflict_status(_user: CharacterData, targets: Array) -> Dictionary:
	for t in targets:
		for effect in status_effects:
			if effect != StatusEffect.NONE:
				t.apply_status_effect(effect, duration)
	
	var effect_names = []
	for effect in status_effects:
		if effect != StatusEffect.NONE:
			effect_names.append(StatusEffect.keys()[effect])
	
	if effect_names.is_empty():
		return {"message": "%s had no effect!" % name, "damage": 0, "healing": 0}
	
	return {
		"message": "%s inflicted %s on %d target(s) for %d turns" % [
			name, 
			", ".join(effect_names), 
			targets.size(),
			duration
		],
		"damage": 0,
		"healing": 0
	}

func drain(user: CharacterData, targets: Array) -> Dictionary:
	var total_drained = 0
	var total_restored = 0
	var drain_combo_lines: Array = []
	
	for t in targets:
		var drain_amount = 0
		
		match drain_source:
			DrainTarget.HP:
				var raw_drain = BattleFormulas.hit_damage(user, t, ability_type == AbilityType.PHYSICAL, power, damage_type, self) * weapon_multiplier(user)
				var combo = Combos.find(t, Combos.hit_from_skill(user, self))
				if not combo.is_empty():
					raw_drain *= combo.multiplier
					drain_combo_lines.append(Combos.log_line(t, combo))
				drain_amount = BattleFormulas.finalize(raw_drain)
				drain_amount = min(drain_amount, t.current_hp)
				t.take_damage(drain_amount, user)
				Combos.consume(t, combo)
			
			DrainTarget.MP:
				drain_amount = min(power, t.current_mp)
				t.current_mp = max(0, t.current_mp - drain_amount)
			
			DrainTarget.SP:
				drain_amount = min(power, t.current_sp)
				t.current_sp = max(0, t.current_sp - drain_amount)
		
		total_drained += drain_amount
		
		var restore_amount = int(drain_amount * drain_efficiency)
		
		match drain_restore:
			DrainTarget.HP:
				user.heal(restore_amount)
			DrainTarget.MP:
				user.restore_mp(restore_amount)
			DrainTarget.SP:
				user.restore_sp(restore_amount)
		
		total_restored += restore_amount
	
	var source_name = DrainTarget.keys()[drain_source]
	var restore_name = DrainTarget.keys()[drain_restore]
	var source_color = _get_resource_color(drain_source)
	var restore_color = _get_resource_color(drain_restore)
	
	var result = "%s drained [color=%s]%d %s[/color] from %s" % [
		name,
		source_color,
		total_drained,
		source_name,
		targets[0].name if targets.size() == 1 else "%d target(s)" % targets.size()
	]
	
	if drain_source != drain_restore or drain_efficiency != 1.0:
		result += " and restored [color=%s]%d %s[/color] to %s" % [
			restore_color,
			total_restored,
			restore_name,
			user.name
		]
		
		if drain_efficiency != 1.0:
			result += " (%.0f%% efficiency)" % (drain_efficiency * 100)
	else:
		result += " and restored [color=%s]%d %s[/color] to %s" % [
			restore_color,
			total_restored,
			restore_name,
			user.name
		]
	
	for line in drain_combo_lines:
		result += "\n  " + line
	return {
		"message": result,
		"damage": total_drained if drain_source == DrainTarget.HP else 0,
		"healing": total_restored if drain_restore == DrainTarget.HP else 0
	}

func _get_resource_color(resource: DrainTarget) -> String:
	"""Get color for resource type"""
	match resource:
		DrainTarget.HP:
			return "red"
		DrainTarget.MP:
			return "cyan"
		DrainTarget.SP:
			return "yellow"
		_:
			return "white"

func _track_reflection_damage(user: CharacterData, target: CharacterData, damage: float) -> Dictionary:
	"""Predict reflection for the log. take_damage() applies it (applying it here too doubled it)."""
	return ReflectionInfo.predict(user, target, damage)
