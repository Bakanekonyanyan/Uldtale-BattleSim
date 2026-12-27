# res://scripts/resources/TalentManager.gd
# Per-character talent trees. Data: data/talents.json (design: docs/design/TALENTS.md).
#
# Rules
#   - 1 point per level from settings.first_point_level (level 2): points = level - 1
#   - Each class has 3 branches of 5 tiers. A node in tier T needs
#     settings.tier_points[T-1] points already spent in that branch.
#   - Nodes have max_rank ranks. A node with "skill" unlocks that active skill.
#   - Respec refunds everything for settings.respec_gold_per_level x level copper.
#
# Effects (each node's "effects" list; numbers are per rank):
#   {"type": "stats", "stats": {"vitality": 2, "dodge": 0.02, ...}}
#   {"type": "damage", "mult": 0.05, <conditions>}        +5% damage dealt
#   {"type": "defense", "reduce": 0.04, <conditions>}     -4% damage taken
#   {"type": "heal_bonus", "mult": 0.06}                  +6% healing done
#   {"type": "lifesteal", "fraction": 0.03, <conditions>} heal 3% of damage dealt
#   {"type": "summons", "bonus": 1}                       keep 1 more summon at once
#       also (any mix): "power": 0.1 (summon attributes +10%), "turns": 1 (summons
#       stay 1 turn longer), "skill": "Chilling Claw" (every summon knows it),
#       "drain_share": 0.5 (your lifesteal heals your summons by half as much),
#       "guard_share": 0.2 (summons take 20% of the damage you take),
#       "armor": 0.04 (-4% damage taken per living summon),
#       "heal_share": 0.5 (your heals also heal your summons by half),
#       "fall_cleanse": 1 (a summon of yours that falls cleanses the party)
#   {"type": "spirit", ...}                               Spirit Hosting (SpiritHost):
#       "kinship_start": 1 (a new spirit starts with 1 Kinship), "upkeep": 1
#       (1 MP less per turn), "keep_on_switch": 0.5 (switching keeps half the
#       Kinship), "no_drawback_at": 5 (drawbacks lifted at 5 Kinship)
#   {"type": "mechanic", "grace_max": 1, ...}             the class's signature mechanic
#       (ClassMechanic, data/class_mechanics.json): any numeric keys, summed per
#       rank, read by the class's mechanic (grace_max, extra_attacks, parries...).
#       "text": how the node's description sheet words it.
#   {"type": "skill", "skill": "Iaido", "power": 10, "cooldown": -1, "duration": 1, "mp_cost": -5, "sp_cost": -5}
#   {"type": "combo", "combo": "open_wound", "bonus": 0.1} combo multiplier +0.1
#   {"type": "status_chance", "chance": 0.05}             damage-skill status riders +5%
#   {"type": "regen", "hp": 0.01, "mp": 0.02, "sp": 0.02} per turn, fraction of max
#   {"type": "mutate", "skill": "Shield Bash", ...}       change how a skill works:
#       target ("ALL_ENEMIES", "ALL_ALLIES", "ENEMY", "ALLY", "SELF"), power_mult,
#       add_status [..], set_status [..], add_element, turn_delay (delta), hp_cost,
#       after_use {heal_pct, mp_pct, sp_pct, self_status, self_turns}
# Forks: nodes with the same "choice" id in a branch are mutually exclusive
#   (learning one locks the others until a respec). "requires": a node id in the
#   same branch that must be learned first (mutations need their skill).
# Conditions (all optional, all must hold):
#   with (weapon id/type in main or off hand), element / elements (any), damage_type,
#   ability (PHYSICAL/MAGICAL), skill, category (BASIC/ADVANCED/ULTIMATE...),
#   target_status, user_hp_below, target_hp_below, weak_spot (true),
#   guarding (true: while this character's Guardian's Vow is on an ally),
#   defending (true), user_hp_above, user_mp_above, user_sp_above (0.99 = full),
#   area (true: all-enemies skills), first_action (true: your first action of
#   the battle), first_hit (true: your first hit on that foe), target_not_acted
#   (true: the foe hasn't acted this round).
# Scaling (damage / defense effects): "per_round": true (x the round number),
#   "focus": true (x your hits in a row on that foe), "per_status": true (x the
#   statuses on the target; on yourself for defense); "max" caps the multiplier.
# Trigger effects (Talents v2):
#   {"type": "on_kill", "hp", "mp", "sp", "extra_action": true, "cooldown":
#       {"skill": "Iaido", "cut": 99, "by": "Iaido"}}  also: act again at once
#       (once a round); cut a skill's cooldown ("by": only kills with that skill)
#   {"type": "on_crit", "hp", "mp", "sp", "party_sp"}  a critical hit restores
#   {"type": "on_dodge", "hp", "mp", "sp", "counter": 1.0}  a dodge restores /
#       counters at that power
#   {"type": "counter", "chance": 0.15, "power": 0.7}  strike back when hit
#   {"type": "extra_hit", "chance": 0.15, "mult": 0.6} a basic attack may strike again
#   {"type": "next_crit", "first_action": true}        your first hit of a battle crits
#   {"type": "status_power", "status": "BURN", "mult": 0.1, "leech": 0.25}
#       statuses YOU inflict tick harder (and heal you a share); also "statuses": [..]
#   {"type": "status_duration", "statuses": ["BLEED"], "turns": 1}
#   {"type": "dot_spread", "statuses": ["BURN"]}       your status passes on
#       when its bearer dies
#   {"type": "heal_bonus", "mult": 0.2, "target_hp_below": 0.3}  conditional healing
#   {"type": "save", "self": true}                     the save covers yourself
#
# Heroes and enemies share this code; enemies simply have no ranks yet.
class_name TalentManager
extends RefCounted


## Weak back-reference: the character owns this manager, so a strong
## reference here would be a cycle and neither would ever be freed.
var _character_ref: WeakRef
var character: CharacterData:
	get: return _character_ref.get_ref() if _character_ref else null
	set(value): _character_ref = weakref(value) if value else null
var ranks: Dictionary = {}          # "Branch/node" -> rank
var _fx: Dictionary = {}            # aggregated effects, rebuilt on change
## Enemies spend points in a hero class's tree (EnemyArchetypes): tree_class
## names that class, points_override replaces the per-level point count.
var tree_class: String = ""
## Attribute-threshold passives currently on (data/thresholds.json), by id.
var thresholds_on: Array = []
var points_override: int = -1
## While batching (building heroes and enemies), learn() skips the rebuild;
## end_batch() does it once.
var _batching := false

func begin_batch() -> void:
	_batching = true

func end_batch() -> void:
	_batching = false
	_rebuild()
	_apply()

func _init(owner_character: CharacterData):
	character = owner_character
	_rebuild()

# ------------------------------------------------------------------ data

static func data() -> Dictionary:
	var d = DataRegistry.get_data("talents")
	return d if d is Dictionary and not d.is_empty() else {"settings": {}, "branches": {}, "nodes": {}}

static func settings() -> Dictionary:
	return data().get("settings", {})

## {branch_id: {name, description, order}} for a class, sorted by order.
static func branches_for(cls: String) -> Array:
	var b: Dictionary = data().get("branches", {}).get(cls, {})
	var ids = b.keys()
	ids.sort_custom(func(x, y): return int(b[x].get("order", 0)) < int(b[y].get("order", 0)))
	var out: Array = []
	for id in ids:
		var e = b[id].duplicate()
		e["id"] = id
		out.append(e)
	return out

## Nodes of one branch sorted by tier: [{id, key, name, tier, max_rank, ...}]
static func nodes_for(cls: String, branch: String) -> Array:
	var n: Dictionary = data().get("nodes", {}).get(cls, {}).get(branch, {})
	var out: Array = []
	for id in n:
		if String(id).begins_with("_"):
			continue
		var e = n[id].duplicate()
		e["id"] = id
		e["key"] = "%s/%s" % [branch, id]
		e["branch"] = branch
		out.append(e)
	# by tier; on a tier, plain nodes before forks (a mutation needs its skill first)
	out.sort_custom(func(a, b):
		var ta = int(a.get("tier", 1)) * 2 + (1 if a.has("choice") and not a.has("fork_alt") and String(a.get("choice")) != "t4" else 0)
		var tb = int(b.get("tier", 1)) * 2 + (1 if b.has("choice") and not b.has("fork_alt") and String(b.get("choice")) != "t4" else 0)
		if ta != tb:
			return ta < tb
		return String(a.id) < String(b.id))
	return out

func tree() -> String:
	return tree_class if tree_class != "" else character.character_class

func node(key: String) -> Dictionary:
	var parts = key.split("/")
	if parts.size() != 2:
		return {}
	var n = data().get("nodes", {}).get(tree(), {}).get(parts[0], {}).get(parts[1], {})
	if n.is_empty():
		return {}
	var e = n.duplicate()
	e["id"] = parts[1]
	e["key"] = key
	e["branch"] = parts[0]
	return e

# ------------------------------------------------------------------ points

func total_points() -> int:
	if points_override >= 0:
		return points_override
	var first = int(settings().get("first_point_level", 2))
	return max(0, (character.level - first + 1) * int(settings().get("points_per_level", 1)))

func spent_points() -> int:
	var s := 0
	for k in ranks:
		s += int(ranks[k])
	return s

func available_points() -> int:
	return total_points() - spent_points()

func spent_in_branch(branch: String) -> int:
	var s := 0
	for k in ranks:
		if String(k).begins_with(branch + "/"):
			s += int(ranks[k])
	return s

func rank(key: String) -> int:
	return int(ranks.get(key, 0))

func tier_requirement(tier: int) -> int:
	var t: Array = settings().get("tier_points", [0, 2, 4, 6, 8])
	return int(t[clamp(tier - 1, 0, t.size() - 1)])

## "" if the node can take another rank now, else the reason.
func why_not(key: String) -> String:
	var n = node(key)
	if n.is_empty():
		return "Unknown talent."
	if rank(key) >= int(n.get("max_rank", 1)):
		return "Already at max rank."
	if available_points() <= 0:
		return "No talent points left (1 per level)."
	var lock = locked_by(key)
	if lock != "":
		return "Locked: you chose %s (respec to change)." % lock
	if n.has("requires") and rank("%s/%s" % [n.branch, n.requires]) <= 0:
		var req = node("%s/%s" % [n.branch, n.requires])
		return "Needs %s first." % req.get("name", n.requires)
	var need = tier_requirement(int(n.get("tier", 1)))
	var have = spent_in_branch(n.branch)
	# points spent in this node itself don't count toward its own tier
	if have - rank(key) < need:
		return "Needs %d points in this branch (has %d)." % [need, have - rank(key)]
	return ""

## The name of the node in the same fork that was chosen instead ("" if none).
func locked_by(key: String) -> String:
	var n = node(key)
	if n.is_empty() or not n.has("choice"):
		return ""
	for o in nodes_for(tree(), n.branch):
		if o.key != key and String(o.get("choice", "")) == String(n.choice) and rank(o.key) > 0:
			return String(o.name)
	return ""

func can_learn(key: String) -> bool:
	return why_not(key) == ""

func learn(key: String) -> bool:
	if not can_learn(key):
		return false
	ranks[key] = rank(key) + 1
	var n = node(key)
	if n.has("skill") and rank(key) == 1:
		# keep the current loadout (implicitly "first N known" if never chosen)
		if character.equipped_skills.is_empty():
			character.equipped_skills = character.get_battle_skills().duplicate()
		character.add_skills([String(n.skill)])
		if character.equipped_skills.size() < loadout_size() and not String(n.skill) in character.equipped_skills:
			character.equipped_skills.append(String(n.skill))
	if not _batching:
		_rebuild()
		_apply()
	return true

func respec_cost() -> int:
	return int(settings().get("respec_gold_per_level", 100)) * character.level

## Refund every point. Pays respec_cost() unless free = true. Returns false if unaffordable.
func respec(free := false) -> bool:
	if not free:
		if character.currency.copper < respec_cost():
			return false
		character.currency.subtract(respec_cost())
	for skill_name in talent_skills():
		character.remove_skill(skill_name)
		character.equipped_skills.erase(skill_name)
	ranks.clear()
	_rebuild()
	_apply()
	return true

## Active skills unlocked by learned nodes.
func talent_skills() -> Array:
	var out: Array = []
	for key in ranks:
		if int(ranks[key]) > 0:
			var n = node(key)
			if n.has("skill"):
				out.append(String(n.skill))
	return out

static func loadout_size() -> int:
	return int(settings().get("loadout_size", 6))

# ------------------------------------------------------------------ save

func get_save_data() -> Dictionary:
	return ranks.duplicate()

func load_save_data(saved: Dictionary) -> void:
	ranks.clear()
	for k in saved:
		if not node(k).is_empty():
			ranks[k] = int(saved[k])
	# skills a class no longer has (class reworks): drop them, and give the
	# class's current starting skills to characters made before the change
	var retired: Array = settings().get("retired_skills", {}).get(tree(), [])
	for s in retired:
		if character.skills.has(s):
			character.remove_skill(s)
		character.equipped_skills.erase(s)
	if not retired.is_empty() and character.has_method("learn_class_skills"):
		character.learn_class_skills()   # the class's current skills, by level
	# skills granted by talents (older saves may not have them yet)
	var missing = talent_skills().filter(func(s): return not character.skills.has(s))
	if not missing.is_empty():
		character.add_skills(missing)
	_rebuild()
	_apply()

# ------------------------------------------------------------------ effects

func _rebuild() -> void:
	_fx = {"stats": {}, "damage": [], "defense": [], "heal_bonus": 0.0, "lifesteal": [],
		"summons": {"bonus": 0, "power": 0.0, "turns": 0, "skills": [], "drain_share": 0.0, "guard_share": 0.0, "armor": 0.0, "heal_share": 0.0, "fall_cleanse": 0},
		"spirit": {"kinship_start": 0, "upkeep": 0, "keep_on_switch": 0.0, "no_drawback_at": 0},
		"mechanic": {},
		"skill": {}, "combo": {}, "status_chance": 0.0, "regen": {"hp": 0.0, "mp": 0.0, "sp": 0.0}, "mutate": {},
		"stats_cond": [], "on_kill": {"hp": 0.0, "mp": 0.0, "sp": 0.0}, "on_defend": {"hp": 0.0, "mp": 0.0, "sp": 0.0},
		"on_block": 0.0, "ally_low": {"below": 0.0, "mult": 0.0, "turns": 0}, "intercept": {"below": 0.0, "share": 0.0},
		"save": {"count": 0, "hp": 0.0}, "vow": {"taken": 0.0, "share": 0.0, "mp_on_taken": 0.0, "regen_hp": 0.0, "ally_damage": 0.0},
		"immune": [], "on_crit": {"hp": 0.0, "mp": 0.0, "sp": 0.0, "party_sp": 0.0},
		"on_dodge": {"hp": 0.0, "mp": 0.0, "sp": 0.0, "counter": 0.0}, "counter": {"chance": 0.0, "power": 0.0},
		"extra_hit": {"chance": 0.0, "mult": 0.0}, "next_crit": 0, "kill_extra": 0, "kill_cd": [],
		"status_power": {}, "status_duration": {}, "dot_spread": [], "heal_cond": [], "self_save": {"count": 0, "hp": 0.0}}
	if character == null:
		return
	for p in threshold_passives():
		if String(p.id) in thresholds_on:
			for e in p.get("effects", []):
				_add_effect(e, 1)
	if tree() == "":
		return
	for key in ranks:
		var r = int(ranks[key])
		if r <= 0:
			continue
		for e in node(key).get("effects", []):
			_add_effect(e, r)

func _add_effect(e: Dictionary, r: int) -> void:
	match String(e.get("type", "")):
		"stats":
			if e.has("with"):   # only while wielding it: checked in stat_bonuses()
				var d = e.duplicate(); var st := {}
				for k in e.get("stats", {}):
					st[k] = float(e.stats[k]) * r
				d["stats"] = st
				_fx.stats_cond.append(d)
				return
			for s in e.get("stats", {}):
				_fx.stats[s] = _fx.stats.get(s, 0.0) + float(e.stats[s]) * r
		"on_kill", "on_defend", "on_crit", "on_dodge":
			var key := String(e.type)
			for p in _fx[key]:
				_fx[key][p] += float(e.get(p, 0.0)) * r
			if key == "on_kill":
				if bool(e.get("extra_action", false)):
					_fx.kill_extra += 1
				if e.has("cooldown"):
					var cd: Dictionary = e.cooldown.duplicate()
					cd["cut"] = int(cd.get("cut", 99)) * (r if int(cd.get("cut", 99)) < 99 else 1)
					_fx.kill_cd.append(cd)
		"counter", "extra_hit":
			var key2 := String(e.type)
			_fx[key2].chance += float(e.get("chance", 0.0)) * r
			_fx[key2][("power" if key2 == "counter" else "mult")] = max(float(_fx[key2].get("power" if key2 == "counter" else "mult")), float(e.get("power" if key2 == "counter" else "mult", 0.7)))
		"next_crit":
			_fx.next_crit += 1
		"status_power", "status_duration", "dot_spread":
			var sts: Array = e.get("statuses", [])
			if e.has("status"):
				sts = sts + [e.status]
			for st in sts:
				var k := String(st)
				if e.type == "dot_spread":
					if not k in _fx.dot_spread:
						_fx.dot_spread.append(k)
				elif e.type == "status_duration":
					_fx.status_duration[k] = int(_fx.status_duration.get(k, 0)) + int(e.get("turns", 1)) * r
				else:
					var sp: Dictionary = _fx.status_power.get(k, {"mult": 0.0, "leech": 0.0})
					sp.mult += float(e.get("mult", 0.0)) * r
					sp.leech += float(e.get("leech", 0.0)) * r
					_fx.status_power[k] = sp
		"on_block":
			_fx.on_block += float(e.get("next_damage", 0.0)) * r
		"ally_low":
			_fx.ally_low.mult += float(e.get("mult", 0.0)) * r
			_fx.ally_low.below = max(float(_fx.ally_low.below), float(e.get("below", 0.3)))
			_fx.ally_low.turns = max(int(_fx.ally_low.turns), int(e.get("turns", 3)))
		"intercept":
			_fx.intercept.share += float(e.get("share", 0.0)) * r
			_fx.intercept.below = max(float(_fx.intercept.below), float(e.get("below", 0.25)))
		"save":
			var sk := "self_save" if bool(e.get("self", false)) else "save"
			_fx[sk].count += int(e.get("count", 1)) * r
			_fx[sk].hp += float(e.get("hp", 0.0)) * r
		"vow":
			for k in ["taken", "share", "mp_on_taken", "regen_hp", "ally_damage"]:
				_fx.vow[k] += float(e.get(k, 0.0)) * r
		"immune":
			for st in e.get("statuses", []):
				if not String(st) in _fx.immune:
					_fx.immune.append(String(st))
		"damage":
			var d = e.duplicate(); d["mult"] = float(e.get("mult", 0.0)) * r
			_fx.damage.append(d)
		"defense":
			var d = e.duplicate(); d["reduce"] = float(e.get("reduce", 0.0)) * r
			_fx.defense.append(d)
		"heal_bonus":
			if e.has("target_hp_below"):
				var hd = e.duplicate(); hd["mult"] = float(e.get("mult", 0.0)) * r
				_fx.heal_cond.append(hd)
			else:
				_fx.heal_bonus += float(e.get("mult", 0.0)) * r
		"summons":
			var sm: Dictionary = _fx.summons
			for k in ["bonus", "turns", "fall_cleanse"]:
				sm[k] += int(e.get(k, 0)) * r
			for k in ["power", "drain_share", "guard_share", "armor", "heal_share"]:
				sm[k] += float(e.get(k, 0.0)) * r
			if e.has("skill") and not String(e.skill) in sm.skills:
				sm.skills.append(String(e.skill))
		"spirit":
			var sf: Dictionary = _fx.spirit
			for k in ["kinship_start", "upkeep"]:
				sf[k] += int(e.get(k, 0)) * r
			sf.keep_on_switch = max(float(sf.keep_on_switch), float(e.get("keep_on_switch", 0.0)))
			if int(e.get("no_drawback_at", 0)) > 0:
				sf.no_drawback_at = int(e.no_drawback_at) if int(sf.no_drawback_at) == 0 else min(int(sf.no_drawback_at), int(e.no_drawback_at))
		"mechanic":
			for k in e:
				if k != "type" and k != "text" and (e[k] is float or e[k] is int):
					_fx.mechanic[k] = float(_fx.mechanic.get(k, 0.0)) + float(e[k]) * r
		"lifesteal":
			var d = e.duplicate(); d["fraction"] = float(e.get("fraction", 0.0)) * r
			_fx.lifesteal.append(d)
		"skill":
			var name = String(e.get("skill", ""))
			var m: Dictionary = _fx.skill.get(name, {})
			for f in ["power", "cooldown", "duration", "mp_cost", "sp_cost"]:
				if e.has(f):
					m[f] = m.get(f, 0) + int(e[f]) * r
			if e.has("cost_pct"):   # -0.2 = costs 20% less
				m["cost_pct"] = float(m.get("cost_pct", 0.0)) + float(e.cost_pct) * r
			_fx.skill[name] = m
		"combo":
			var c = String(e.get("combo", ""))
			_fx.combo[c] = _fx.combo.get(c, 0.0) + float(e.get("bonus", 0.0)) * r
		"status_chance":
			_fx.status_chance += float(e.get("chance", 0.0)) * r
		"regen":
			for p in ["hp", "mp", "sp"]:
				_fx.regen[p] += float(e.get(p, 0.0)) * r
		"mutate":
			var sname = String(e.get("skill", ""))
			var m: Dictionary = _fx.mutate.get(sname, {"power_mult": 1.0, "add_status": [], "turn_delay": 0, "after_use": {}, "names": []})
			if e.has("target"): m["target"] = String(e.target)
			if e.has("set_status"): m["set_status"] = e.set_status
			if e.has("add_element"): m["add_element"] = String(e.add_element)
			if e.has("hp_cost"): m["hp_cost"] = float(e.hp_cost)
			if e.has("special"):
				var spm: Dictionary = m.get("special", {})
				for k in e.special:
					spm[k] = e.special[k]
				m["special"] = spm
			m.power_mult = float(m.power_mult) * float(e.get("power_mult", 1.0))
			m.add_status = m.add_status + e.get("add_status", [])
			m.turn_delay = int(m.turn_delay) + int(e.get("turn_delay", 0))
			for k in e.get("after_use", {}):
				m.after_use[k] = e.after_use[k]
			if e.has("name"): m.names.append(String(e.name))
			_fx.mutate[sname] = m

# ------------------------------------------------------------------ attribute thresholds

## [{id, attribute, at, name, description, effects}] sorted by attribute, then threshold.
static func threshold_passives() -> Array:
	var d = DataRegistry.get_data("thresholds")
	var src: Dictionary = d.get("passives", {}) if d is Dictionary else {}
	var out: Array = []
	for id in src:
		var e = src[id].duplicate()
		e["id"] = id
		out.append(e)
	out.sort_custom(func(a, b): return [String(a.attribute), int(a.at)] < [String(b.attribute), int(b.at)])
	return out

## Raw attribute for thresholds: base + gear (not talents or buffs, so passives
## can't switch each other on).
func raw_attribute(attr: String) -> int:
	if character == null:
		return 0
	var v = int(character.get(attr))
	v += int(character.equipment_bonuses.get(attr, 0))
	v += int(round(float(character.get_equipment_flat_bonuses().get(attr, 0.0))))
	return v

## Re-check thresholds (called before stats are recalculated). Heroes only.
func refresh_thresholds() -> void:
	if character == null or not character.is_player:
		if not thresholds_on.is_empty():
			thresholds_on = []
			_rebuild()
		return
	var on: Array = []
	for p in threshold_passives():
		if raw_attribute(String(p.attribute)) >= int(p.at):
			on.append(String(p.id))
	if on != thresholds_on:
		thresholds_on = on
		_rebuild()

## Push changes to stats and skill instances.
func _apply() -> void:
	character.refresh_talent_skill_mods()
	character.calculate_secondary_attributes()

func stat_bonuses() -> Dictionary:
	var cond: Array = _fx.get("stats_cond", [])
	if cond.is_empty():
		return _fx.get("stats", {})
	var out: Dictionary = _fx.get("stats", {}).duplicate()
	for e in cond:
		if _matches(e, {}, character, null):
			for k in e.stats:
				out[k] = float(out.get(k, 0.0)) + float(e.stats[k])
	return out

## A trigger or vow effect total: fx("on_kill") -> {hp, mp, sp}, fx("save") -> {count, hp}...
func fx(key: String) -> Variant:
	return _fx.get(key, {})

## Statuses this character inflicts: {mult, leech} for one (status_power).
func status_power(status_name: String) -> Dictionary:
	return _fx.get("status_power", {}).get(status_name, {})

func status_duration_bonus(status_name: String) -> int:
	return int(_fx.get("status_duration", {}).get(status_name, 0))

func spreads(status_name: String) -> bool:
	return status_name in _fx.get("dot_spread", [])

## Extra healing on this target (heal_bonus with target_hp_below).
func heal_cond_bonus(target: CharacterData) -> float:
	var b := 0.0
	for e in _fx.get("heal_cond", []):
		if _matches(e, {}, character, target):
			b += float(e.mult)
	return b

func is_immune(status_name: String) -> bool:
	return status_name in _fx.get("immune", [])

func skill_mods(skill_name: String) -> Dictionary:
	return _fx.get("skill", {}).get(skill_name, {})

## How talents reshape `skill_name` ({} if not at all).
func mutation(skill_name: String) -> Dictionary:
	return _fx.get("mutate", {}).get(skill_name, {})

func combo_bonus(combo_id: String) -> float:
	return float(_fx.get("combo", {}).get(combo_id, 0.0))

func status_chance_bonus() -> float:
	return float(_fx.get("status_chance", 0.0))

## Extra summons this hero may keep at once (Summons.limit_for).
func summon_bonus() -> int:
	return int(summon_fx("bonus"))

## One of the "summons" effect totals (bonus, power, turns, skills, drain_share,
## guard_share, armor).
func spirit_fx(key: String) -> Variant:
	return _fx.get("spirit", {}).get(key, 0)

## A "mechanic" effect total (ClassMechanic), 0.0 when untrained.
func mechanic_fx(key: String) -> float:
	return float(_fx.get("mechanic", {}).get(key, 0.0))

func summon_fx(key: String) -> Variant:
	return _fx.get("summons", {}).get(key, 0)

func heal_bonus() -> float:
	return float(_fx.get("heal_bonus", 0.0))

## Hit context: {physical, damage_type, elements, skill, category, target, attacker}
func damage_mult(ctx: Dictionary) -> float:
	var m := 1.0
	for e in _fx.get("damage", []):
		if bool(e.get("guarding", false)) and not SkillSpecials.is_guarding(character):
			continue
		if bool(e.get("defending", false)) and not character.is_defending:
			continue
		if _matches(e, ctx, character, ctx.get("target")):
			m += float(e.mult) * _scale(e, character, ctx.get("target"), false)
	m += float(character.get_meta("block_bonus", 0.0))   # Reprisal: a blow taken while Defending
	if int(character.get_meta("ally_low_turns", 0)) > 0:   # Avenging Light
		m += float(_fx.get("ally_low", {}).get("mult", 0.0))
	return m

func defense_mult(ctx: Dictionary) -> float:
	var reduce := 0.0
	for e in _fx.get("defense", []):
		if bool(e.get("guarding", false)) and not SkillSpecials.is_guarding(character):
			continue
		if bool(e.get("defending", false)) and not character.is_defending:
			continue
		if _matches(e, ctx, ctx.get("attacker"), character):
			reduce += float(e.reduce) * _scale(e, character, ctx.get("attacker"), true)
	var armor := float(summon_fx("armor"))
	if armor > 0.0:   # Bone Armor: each living summon shields you
		reduce += armor * Summons.living(character).size()
	return max(0.3, 1.0 - reduce)     # talents never reduce damage taken below 30%

func lifesteal(ctx: Dictionary) -> float:
	var f := 0.0
	for e in _fx.get("lifesteal", []):
		if _matches(e, ctx, character, ctx.get("target")):
			f += float(e.fraction)
	return f

## Restore a share of max HP/MP/SP: {hp, mp, sp} fractions (on_kill, on_defend).
## Returns "12 HP, 5 MP" ("" if nothing).
func restore(f: Dictionary) -> String:
	var parts: Array = []
	var hp = int(round(character.max_hp * float(f.get("hp", 0.0))))
	var mp = int(round(character.max_mp * float(f.get("mp", 0.0))))
	var sp = int(round(character.max_sp * float(f.get("sp", 0.0))))
	if hp > 0 and character.current_hp < character.max_hp:
		parts.append("%d HP" % character.heal(hp))
	if mp > 0 and character.current_mp < character.max_mp:
		parts.append("%d MP" % character.restore_mp(mp))
	if sp > 0 and character.current_sp < character.max_sp:
		parts.append("%d SP" % character.restore_sp(sp))
	return ", ".join(parts)

## Turn-start regeneration. Returns a combat-log line ("" if none).
func on_turn_start() -> String:
	var r: Dictionary = _fx.get("regen", {})
	var parts: Array = []
	if int(character.get_meta("ally_low_turns", 0)) > 0:
		character.set_meta("ally_low_turns", int(character.get_meta("ally_low_turns")) - 1)
	var vow_regen := float(_fx.get("vow", {}).get("regen_hp", 0.0)) if SkillSpecials.is_guarding(character) else 0.0   # Martyr's Grace
	var hp = int(round(character.max_hp * (float(r.get("hp", 0.0)) + vow_regen)))
	var mp = int(round(character.max_mp * float(r.get("mp", 0.0))))
	var sp = int(round(character.max_sp * float(r.get("sp", 0.0))))
	if hp > 0 and character.current_hp < character.max_hp:
		parts.append("%d HP" % character.heal(hp))
	if mp > 0 and character.current_mp < character.max_mp:
		parts.append("%d MP" % character.restore_mp(mp))
	if sp > 0 and character.current_sp < character.max_sp:
		parts.append("%d SP" % character.restore_sp(sp))
	return ("%s's talents restore %s\n" % [character.name, ", ".join(parts)]) if not parts.is_empty() else ""

## The current round of battle (1 outside battle).
static func battle_round() -> int:
	var c = Summons.ctx()
	if c != null and c.rules != null and c.rules.queue != null:
		return int(c.rules.queue.round_number)
	return 1

static func status_count(c) -> int:
	if c == null or c.status_manager == null:
		return 0
	return c.status_manager.active_effects.size()

## Stacking multiplier of a damage/defense effect (1.0 if it doesn't stack).
static func _scale(e: Dictionary, me: CharacterData, other, defending: bool) -> float:
	var n := -1
	if bool(e.get("per_round", false)):
		n = battle_round()
	elif bool(e.get("focus", false)):
		n = int(me.get_meta("focus_count", 0)) if other != null and int(me.get_meta("focus_id", 0)) == other.get_instance_id() else 0
	elif bool(e.get("per_status", false)):
		n = status_count(me if defending else other)
	if n < 0:
		return 1.0
	return float(mini(n, int(e.get("max", 99))))

static func _matches(e: Dictionary, ctx: Dictionary, user: CharacterData, target) -> bool:
	if e.has("with"):
		var found := false
		if user:
			for slot in ["main_hand", "off_hand"]:
				var it = user.equipment.get(slot)
				if it is Equipment and (it.key == e.with or it.type == e.with):
					found = true
		if not found:
			return false
	if e.has("ability"):
		if (e.ability == "PHYSICAL") != bool(ctx.get("physical", false)):
			return false
	if e.has("damage_type"):
		var dt = int(ctx.get("damage_type", -1))
		if dt < 0 or DamageTypes.Type.keys()[dt] != e.damage_type:
			return false
	var els: Array = []
	if e.has("element"):
		els.append(e.element)
	els.append_array(e.get("elements", []))
	if not els.is_empty():
		var any := false
		for x in ctx.get("elements", []):
			if x in els:
				any = true
		if not any:
			return false
	if e.has("skill") and String(ctx.get("skill", "")) != e.skill:
		return false
	if e.has("category") and String(ctx.get("category", "")) != e.category:
		return false
	if e.has("user_hp_below") and (user == null or float(user.current_hp) / max(1, user.max_hp) >= float(e.user_hp_below)):
		return false
	if e.has("target_hp_below") and (target == null or float(target.current_hp) / max(1, target.max_hp) >= float(e.target_hp_below)):
		return false
	if e.has("user_hp_above") and (user == null or float(user.current_hp) / max(1, user.max_hp) <= float(e.user_hp_above)):
		return false
	if e.has("user_mp_above") and (user == null or float(user.current_mp) / max(1, user.max_mp) < float(e.user_mp_above)):
		return false
	if e.has("user_sp_above") and (user == null or float(user.current_sp) / max(1, user.max_sp) < float(e.user_sp_above)):
		return false
	if bool(e.get("area", false)) and not bool(ctx.get("area", false)):
		return false
	if bool(e.get("first_action", false)) and (user == null or int(user.get_meta("actions_taken", 0)) > 0):
		return false
	if bool(e.get("first_hit", false)) and (user == null or target == null or user.get_instance_id() in target.get_meta("hit_by", [])):
		return false
	if bool(e.get("target_not_acted", false)):
		var bc = Summons.ctx()
		if target == null or bc == null or bc.rules == null or bc.rules.queue == null or bc.rules.queue.has_acted(target):
			return false
	if e.has("target_status"):
		if target == null or target.status_manager == null or not Skill.StatusEffect.has(e.target_status) \
				or not target.status_manager.has_effect(Skill.StatusEffect[e.target_status]):
			return false
	if bool(e.get("weak_spot", false)):
		var dt2 = int(ctx.get("damage_type", -1))
		if target == null or dt2 < 0 or DamageTypes.multiplier(target, dt2) <= 1.01:
			return false
	return true

## Context for a hit by `user` (skill may be null for a basic attack).
static func hit_context(user: CharacterData, target: CharacterData, physical: bool, skill = null, damage_type: int = -1) -> Dictionary:
	var els: Array = []
	var cat := ""
	var name := ""
	if skill:
		for e in skill.elements:
			var n = Skill.ElementType.keys()[e]
			if n != "NONE" and n != "PHYSICAL":
				els.append(n)
		cat = String(skill.category)
		name = skill.name
	return {"physical": physical, "elements": els, "skill": name, "category": cat, "target": target, "attacker": user,
		"area": skill != null and skill.target == Skill.TargetType.ALL_ENEMIES,
		"damage_type": DamageTypes.attack_type(user, damage_type) if physical else -1}

## Human-readable lines for a node's effects at `r` ranks (UI).
static func describe_effects(n: Dictionary, r: int) -> Array:
	var out: Array = []
	r = max(1, r)
	for e in n.get("effects", []):
		var cond = _describe_conditions(e)
		match String(e.get("type", "")):
			"stats":
				var bits: Array = []
				for s in e.stats:
					var v = float(e.stats[s]) * r
					bits.append(("+%d%% " % int(round(v * 100)) if abs(v) < 1.0 else "+%d " % int(v)) + String(s).replace("_", " "))
				out.append(", ".join(bits) + cond)
			"damage": out.append("+%d%% damage%s" % [int(round(float(e.mult) * r * 100)), cond])
			"defense": out.append("-%d%% damage taken%s" % [int(round(float(e.reduce) * r * 100)), cond])
			"heal_bonus": out.append("+%d%% healing done%s" % [int(round(float(e.mult) * r * 100)), cond])
			"lifesteal": out.append("heal %d%% of damage dealt%s" % [int(round(float(e.fraction) * r * 100)), cond])
			"summons":
				if int(e.get("bonus", 0)) > 0: out.append("+%d summon%s at once" % [int(e.bonus) * r, "" if int(e.bonus) * r == 1 else "s"])
				if float(e.get("power", 0)) > 0: out.append("summons +%d%% stronger" % int(round(float(e.power) * r * 100)))
				if int(e.get("turns", 0)) > 0: out.append("summons stay %d turn%s longer" % [int(e.turns) * r, "" if int(e.turns) * r == 1 else "s"])
				if e.has("skill"): out.append("summons learn %s" % e.skill)
				if float(e.get("drain_share", 0)) > 0: out.append("your lifesteal heals your summons (%d%%)" % int(round(float(e.drain_share) * r * 100)))
				if float(e.get("guard_share", 0)) > 0: out.append("summons take %d%% of the damage you take" % int(round(float(e.guard_share) * r * 100)))
				if float(e.get("armor", 0)) > 0: out.append("-%d%% damage taken per summon" % int(round(float(e.armor) * r * 100)))
				if float(e.get("heal_share", 0)) > 0: out.append("your heals also heal your summons (%d%%)" % int(round(float(e.heal_share) * r * 100)))
				if int(e.get("fall_cleanse", 0)) > 0: out.append("a summon that falls cleanses the party")
			"spirit":
				if int(e.get("kinship_start", 0)) > 0: out.append("a hosted spirit starts with %d Kinship" % (int(e.kinship_start) * r))
				if int(e.get("upkeep", 0)) > 0: out.append("hosting costs %d MP less per turn" % (int(e.upkeep) * r))
				if float(e.get("keep_on_switch", 0)) > 0: out.append("switching spirits keeps %d%% of your Kinship" % int(round(float(e.keep_on_switch) * 100)))
				if int(e.get("no_drawback_at", 0)) > 0: out.append("no drawback at %d Kinship" % int(e.no_drawback_at))
			"mechanic":
				if e.has("text"):
					out.append(String(e.text))
			"skill":
				var bits: Array = []
				for f in ["power", "cooldown", "duration", "mp_cost", "sp_cost"]:
					if e.has(f):
						bits.append("%+d %s" % [int(e[f]) * r, f.replace("_", " ")])
				if e.has("cost_pct"):
					bits.append("%+d%% cost" % int(round(float(e.cost_pct) * r * 100)))
				out.append("%s: %s" % [e.skill, ", ".join(bits)])
			"combo": out.append("%s combo +%.2fx" % [String(e.combo).replace("_", " ").capitalize(), float(e.bonus) * r])
			"status_chance": out.append("+%d%% chance for damage skills to apply their status" % int(round(float(e.chance) * r * 100)))
			"regen":
				var bits: Array = []
				for p in ["hp", "mp", "sp"]:
					if float(e.get(p, 0)) > 0:
						bits.append("%d%% %s" % [int(round(float(e[p]) * r * 100)), p.to_upper()])
				out.append("regenerate %s each turn" % ", ".join(bits))
			"mutate":
				out.append_array(describe_mutation(e))
			"on_kill", "on_defend":
				var bits2: Array = []
				for p in ["hp", "mp", "sp"]:
					if float(e.get(p, 0)) > 0:
						bits2.append("%d%% %s" % [int(round(float(e[p]) * r * 100)), p.to_upper()])
				if not bits2.is_empty():
					out.append(("defeating a foe restores %s" if e.type == "on_kill" else "Defending restores %s") % ", ".join(bits2))
				if bool(e.get("extra_action", false)):
					out.append("a kill lets you act again at once (once a round)")
				if e.has("cooldown"):
					var cdd: Dictionary = e.cooldown
					var by := (" with %s" % cdd.by) if cdd.has("by") else ""
					out.append(("a kill%s resets %s" if int(cdd.get("cut", 99)) >= 99 else "a kill%s cuts %s's cooldown by %d") % ([by, cdd.get("skill", "?")] if int(cdd.get("cut", 99)) >= 99 else [by, cdd.get("skill", "?"), int(cdd.cut) * r]))
			"on_block": out.append("after a blow while Defending, your next attack deals +%d%%" % int(round(float(e.get("next_damage", 0)) * r * 100)))
			"ally_low": out.append("when an ally drops below %d%% HP, +%d%% damage for %d turns" % [int(float(e.get("below", 0.3)) * 100), int(round(float(e.get("mult", 0)) * r * 100)), int(e.get("turns", 3))])
			"intercept": out.append("when an ally would drop below %d%% HP, you take %d%% of the blow" % [int(float(e.get("below", 0.25)) * 100), int(round(float(e.get("share", 0)) * r * 100))])
			"save":
				var n2 := int(e.get("count", 1)) * r
				out.append("%s per battle, %s who would fall %s left at %s" % ["once" if n2 == 1 else "%d times" % n2,
					"you" if bool(e.get("self", false)) else "an ally", "are" if bool(e.get("self", false)) else "is",
					"1 HP" if float(e.get("hp", 0)) <= 0 else "%d%% HP" % int(round(float(e.hp) * r * 100))])
			"vow":
				if float(e.get("taken", 0)) != 0: out.append("%+d%% damage taken through your vows" % int(round(float(e.taken) * r * 100)))
				if float(e.get("share", 0)) != 0: out.append("your vows take %+d%% more of the blow" % int(round(float(e.share) * r * 100)))
				if float(e.get("mp_on_taken", 0)) > 0: out.append("damage taken through vows restores %d%% MP" % int(round(float(e.mp_on_taken) * r * 100)))
				if float(e.get("regen_hp", 0)) > 0: out.append("regenerate %d%% HP each turn while you shield an ally" % int(round(float(e.regen_hp) * r * 100)))
				if float(e.get("ally_damage", 0)) > 0: out.append("allies under your vow or ward deal +%d%% damage" % int(round(float(e.ally_damage) * r * 100)))
			"immune": out.append("immune to %s" % "/".join(e.get("statuses", []).map(func(x): return String(x).capitalize())))
			"on_crit", "on_dodge":
				var bits3: Array = []
				for p in ["hp", "mp", "sp"]:
					if float(e.get(p, 0)) > 0:
						bits3.append("%d%% %s" % [int(round(float(e[p]) * r * 100)), p.to_upper()])
				if float(e.get("party_sp", 0)) > 0:
					bits3.append("%d%% SP to the party" % int(round(float(e.party_sp) * r * 100)))
				var when := "a critical hit" if e.type == "on_crit" else "a dodge"
				if not bits3.is_empty():
					out.append("%s restores %s" % [when, ", ".join(bits3)])
				if float(e.get("counter", 0)) > 0:
					out.append("a dodge counters at %d%%" % int(round(float(e.counter) * 100)))
			"counter": out.append("when hit, %d%% chance to counter at %d%%" % [int(round(float(e.get("chance", 0)) * r * 100)), int(round(float(e.get("power", 0.7)) * 100))])
			"extra_hit": out.append("%d%% chance for a basic attack to strike again (%d%%)" % [int(round(float(e.get("chance", 0)) * r * 100)), int(round(float(e.get("mult", 0.7)) * 100))])
			"next_crit": out.append("your first hit of each battle is a critical hit")
			"status_power":
				var nm := "/".join((e.get("statuses", []) + ([e.status] if e.has("status") else [])).map(func(x): return String(x).capitalize()))
				var line := "%s you inflict deal +%d%%" % [nm, int(round(float(e.get("mult", 0)) * r * 100))]
				if float(e.get("leech", 0)) > 0:
					line += " and heal you %d%% of it" % int(round(float(e.leech) * r * 100))
				out.append(line)
			"status_duration": out.append("%s you inflict last %d turn%s longer" % ["/".join(e.get("statuses", []).map(func(x): return String(x).capitalize())), int(e.get("turns", 1)) * r, "" if int(e.get("turns", 1)) * r == 1 else "s"])
			"dot_spread": out.append("when a foe dies with your %s, it passes to another foe" % "/".join(e.get("statuses", []).map(func(x): return String(x).capitalize())))
	return out

const _TARGET_TEXT := {"ALL_ENEMIES": "hits every foe", "ALL_ALLIES": "reaches every ally", "ENEMY": "focuses on one foe", "ALLY": "targets one ally", "SELF": "affects only you"}

## Plain lines for a mutate effect ("Shield Bash: hits every foe at 70% power").
static func describe_mutation(e: Dictionary) -> Array:
	var bits: Array = []
	if e.has("target"): bits.append(_TARGET_TEXT.get(String(e.target), String(e.target)))
	var pm = float(e.get("power_mult", 1.0))
	if abs(pm - 1.0) > 0.001:
		bits.append(("%d%% power when it hits more than one" if pm < 1.0 and String(e.get("target", "")) in ["ALL_ENEMIES", "ALL_ALLIES"] else "%d%% power") % int(round(pm * 100)))
	if e.has("set_status"): bits.append("inflicts %s instead" % "/".join(e.set_status.map(func(x): return String(x).capitalize())))
	if not e.get("add_status", []).is_empty(): bits.append("also %s" % "/".join(e.add_status.map(func(x): return String(x).capitalize())))
	if e.has("add_element"): bits.append("becomes %s" % String(e.add_element).capitalize())
	var spx: Dictionary = e.get("special", {})
	if bool(spx.get("burn", false)): bits.append("burns whoever breaks it")
	if bool(spx.get("stagger", false)): bits.append("staggers foes that strike inside it")
	if spx.has("share"): bits.append("you take %d%% of their damage" % int(float(spx.share) * 100))
	if spx.has("taunt"): bits.append("draws attacks to you" if bool(spx.taunt) else "no longer draws attacks")
	if spx.has("thorns"): bits.append("attackers take %d%% back" % int(round(float(spx.thorns) * 100)))
	if spx.has("targets"): bits.append("binds %d allies" % int(spx.targets))
	if bool(spx.get("all", false)): bits.append("binds every ally")
	if spx.has("heal"): bits.append("allies regain %d%% HP each turn" % int(round(float(spx.heal) * 100)))
	if spx.has("damage_mult"): bits.append("%d%% ground damage" % int(round(float(spx.damage_mult) * 100)))
	if bool(spx.get("blind", false)): bits.append("can blind")
	if bool(spx.get("brand_jump", false)): bits.append("the brand passes on when its bearer dies")
	if bool(spx.get("brand_truth", false)): bits.append("branded foes can't dodge and lose a buff")
	if bool(spx.get("defend", false)): bits.append("you count as Defending")
	if spx.has("self_reduce"): bits.append("you take %d%% less until your next turn" % int(round(float(spx.self_reduce) * 100)))
	var td = int(e.get("turn_delay", 0))
	if td > 0: bits.append("knocks back %d more" % td)
	elif td < 0: bits.append("knocks back %d less" % -td)
	if e.has("hp_cost"): bits.append("costs %d%% HP" % int(round(float(e.hp_cost) * 100)))
	var au: Dictionary = e.get("after_use", {})
	if au.has("heal_pct"): bits.append("heals you %d%%" % int(round(float(au.heal_pct) * 100)))
	if au.has("mp_pct"): bits.append("restores %d%% MP" % int(round(float(au.mp_pct) * 100)))
	if au.has("sp_pct"): bits.append("restores %d%% SP" % int(round(float(au.sp_pct) * 100)))
	if au.has("self_status"): bits.append("gives you %s (%d turns)" % [String(au.self_status).capitalize(), int(au.get("self_turns", 2))])
	return ["%s: %s" % [e.get("skill", "?"), ", ".join(bits)]] if not bits.is_empty() else []

static func _describe_conditions(e: Dictionary) -> String:
	var c: Array = []
	if e.has("with"): c.append("with a %s" % String(e.with).replace("_", " "))
	if e.has("element"): c.append("with %s" % String(e.element).capitalize())
	if e.has("elements"): c.append("with %s" % "/".join(e.elements.map(func(x): return String(x).capitalize())))
	if e.has("damage_type"): c.append("with %s hits" % String(e.damage_type).capitalize())
	if e.has("ability"): c.append("with %s attacks" % String(e.ability).to_lower())
	if e.has("skill"): c.append("with %s" % e.skill)
	if e.has("category"): c.append("with %s skills" % String(e.category).to_lower())
	if e.has("target_status"): c.append("vs %s targets" % String(e.target_status).to_lower())
	if e.has("user_hp_below"): c.append("below %d%% HP" % int(float(e.user_hp_below) * 100))
	if e.has("target_hp_below"): c.append("vs targets below %d%% HP" % int(float(e.target_hp_below) * 100))
	if bool(e.get("weak_spot", false)): c.append("on weak spots")
	if bool(e.get("guarding", false)): c.append("while you shield an ally")
	if bool(e.get("defending", false)): c.append("while Defending")
	if e.has("user_hp_above"): c.append("above %d%% HP" % int(float(e.user_hp_above) * 100))
	if e.has("user_mp_above"): c.append("at full MP" if float(e.user_mp_above) >= 0.99 else "above %d%% MP" % int(float(e.user_mp_above) * 100))
	if e.has("user_sp_above"): c.append("at full SP" if float(e.user_sp_above) >= 0.99 else "above %d%% SP" % int(float(e.user_sp_above) * 100))
	if bool(e.get("area", false)): c.append("with area attacks")
	if bool(e.get("first_action", false)): c.append("on your first action of a battle")
	if bool(e.get("first_hit", false)): c.append("on your first hit against each foe")
	if bool(e.get("target_not_acted", false)): c.append("vs foes that haven't acted this round")
	if bool(e.get("per_round", false)): c.append("per round of battle")
	if bool(e.get("focus", false)): c.append("per hit in a row on the same foe")
	if bool(e.get("per_status", false)): c.append("per status on the target")
	if e.has("max") and (bool(e.get("per_round", false)) or bool(e.get("focus", false)) or bool(e.get("per_status", false))): c.append("(%d max)" % int(e.max))
	return (" " + " ".join(c)) if not c.is_empty() else ""
