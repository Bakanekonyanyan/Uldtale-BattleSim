# res://scripts/resources/ClassMechanic.gd
# Class signature mechanics: Grace, Arsenal, Draw and Parry, Bloodlust,
# Stances and Chi, Hand Seals, Talismans and Kotodama, Attunement.
# Data: data/class_mechanics.json. Design: docs/design/CLASS_SIGNATURES.md.
#
# Each class names a "kind"; the kind's script (scripts/resources/mechanics/)
# extends ClassMech and overrides the hooks it needs. The battle code calls
# the static wrappers here, which do nothing for a class without a mechanic.
#
# A skill can carry a "mech" block in data/skills.json that its class's
# mechanic reads (e.g. {"grace": "spend", "per_pip": 0.15}).
class_name ClassMechanic
extends RefCounted

const KINDS := {
	"grace": preload("res://scripts/resources/mechanics/GraceMech.gd"),
	"arsenal": preload("res://scripts/resources/mechanics/ArsenalMech.gd"),
	"draw": preload("res://scripts/resources/mechanics/SamuraiMech.gd"),
	"bloodlust": preload("res://scripts/resources/mechanics/BloodlustMech.gd"),
	"stances": preload("res://scripts/resources/mechanics/MonkMech.gd"),
	"seals": preload("res://scripts/resources/mechanics/SealsMech.gd"),
	"talismans": preload("res://scripts/resources/mechanics/TalismanMech.gd"),
	"attunement": preload("res://scripts/resources/mechanics/AttunementMech.gd"),
}

static var _cache: Dictionary = {}
static var _notes: Array = []

## Log text from hooks that can't return any (a talisman firing when an ally
## is struck); CombatEngine appends it to the action's message.
static func note(text: String) -> void:
	if text != "":
		_notes.append(text)

static func take_notes() -> String:
	var t := "\n".join(PackedStringArray(_notes))
	_notes.clear()
	return t

static func data() -> Dictionary:
	var d = DataRegistry.get_data("class_mechanics")
	return d if d is Dictionary else {}

static func cfg(cls: String) -> Dictionary:
	return data().get("classes", {}).get(cls, {})

## The class whose mechanic a character uses: its own, or the tree an enemy
## archetype borrows.
static func class_of(c: CharacterData) -> String:
	if c == null:
		return ""
	if not cfg(String(c.character_class)).is_empty():
		return String(c.character_class)
	if c.talents and c.talents.tree() != "" and not cfg(c.talents.tree()).is_empty():
		return c.talents.tree()
	return ""

## The mechanic for a character, or null.
static func of(c: CharacterData) -> ClassMech:
	var cls := class_of(c)
	if cls == "":
		return null
	if _cache.has(cls):
		return _cache[cls]
	var conf := cfg(cls)
	var script = KINDS.get(String(conf.get("kind", "")))
	if script == null:
		return null
	var m: ClassMech = script.new()
	m.kind = String(conf.kind)
	m.cfg = conf.get("rules", {}).duplicate(true)   # the numbers
	m.conf = conf                                     # the whole entry (lists, tables)
	_cache[cls] = m
	return m

## Drop cached mechanics (data reloaded, tests).
static func reset_cache() -> void:
	_cache.clear()

# ------------------------------------------------------------------ battle

## A battle starts: clear what the last one left, set the opening state.
static func start(c: CharacterData) -> void:
	clear(c)
	var m := of(c)
	if m:
		m.start(c)

static func clear(c: CharacterData) -> void:
	if c == null:
		return
	for k in c.get_meta_list():
		if String(k).begins_with("cm_"):
			c.remove_meta(k)

static func on_turn_start(c: CharacterData) -> String:
	var m := of(c)
	if m:
		c.set_meta("cm_attacks_made", 0)
		c.set_meta("cm_free_used", [])
		return m.on_turn_start(c)
	return ""

static func blocks_skill(skill, c: CharacterData) -> String:
	var m := of(c)
	return m.blocks_skill(skill, c) if m else ""

static func can_use(skill, c: CharacterData) -> bool:
	return blocks_skill(skill, c) == ""

static func before_skill(skill, c: CharacterData, targets: Array, state: Dictionary) -> float:
	var m := of(c)
	return m.before_skill(skill, c, targets, state) if m else 1.0

static func after_skill(skill, c: CharacterData, targets: Array, r: Dictionary, state: Dictionary) -> String:
	var m := of(c)
	return m.after_skill(skill, c, targets, r, state) if m else ""

static func on_attack_hit(c: CharacterData, target: CharacterData, damage: int) -> String:
	var m := of(c)
	return m.on_attack_hit(c, target, damage) if m else ""

## `c` lost HP: its own mechanic hears it, and so do its allies' (Bloodlust
## grows when a friend is hit).
static func on_damaged(c: CharacterData, amount: int, attacker: CharacterData) -> void:
	if c == null or amount <= 0:
		return
	var m := of(c)
	if m:
		m.on_damaged(c, amount, attacker)
	_tell_allies(c, "hit" if c.is_alive() else "fell")

static func _tell_allies(c: CharacterData, event: String) -> void:
	if Summons.ctx() == null or Summons.is_summon(c):
		return
	for a in ClassMech.allies_of(c):
		if a != c:
			var am := of(a)
			if am:
				am.on_ally_event(a, c, event)

static func damage_mult(attacker: CharacterData, target: CharacterData, physical: bool, skill = null) -> float:
	var v := 1.0
	var m := of(attacker)
	if m:
		v *= m.damage_mult(attacker, target, physical, skill)
	var t := of(target)
	if t:
		v *= t.taken_mult(target, attacker, physical)
	# party auras (Samurai Bushido): the attacker's side and the target's side
	if Summons.ctx() != null:
		if attacker:
			for a in ClassMech.allies_of(attacker):
				var am := of(a)
				if am:
					v *= am.aura_damage(a, attacker)
		if target:
			for a in ClassMech.allies_of(target):
				var tm := of(a)
				if tm:
					v *= tm.aura_taken(a, target)
	# companions' bonds: rivals hit harder, friends take less (BattleBonds)
	v *= BattleBonds.damage_mult(attacker, target)
	# a foe whose armour a Myrmidon's axe sundered takes more from everyone
	if physical and target and target.has_meta("cm_sundered"):
		v *= 1.0 + float(target.get_meta("cm_sunder_each", 0.05)) * int(target.get_meta("cm_sundered", 0))
	return v

static func flat(c: CharacterData) -> Dictionary:
	var m := of(c)
	return m.flat(c) if m else {}

static func forbids(c: CharacterData, action_type: int) -> bool:
	var m := of(c)
	return m.forbids(c, action_type) if m else false

# ------------------------------------------------------------------ actions

## Basic attacks still allowed this turn after the ones made.
static func attacks_left(c: CharacterData) -> int:
	var m := of(c)
	if m == null:
		return 0
	return maxi(0, 1 + m.extra_attacks(c) - int(c.get_meta("cm_attacks_made", 0)))

## Count a basic attack; true when the turn goes on (another attack allowed).
static func note_attack(c: CharacterData) -> bool:
	var m := of(c)
	if m == null:
		return false
	c.set_meta("cm_attacks_made", int(c.get_meta("cm_attacks_made", 0)) + 1)
	return attacks_left(c) > 0

static func free_actions(c: CharacterData) -> Array:
	var m := of(c)
	if m == null:
		return []
	var used: Array = c.get_meta("cm_free_used", [])
	var out: Array = []
	for a in m.free_actions(c):
		if not String(a.get("id", "")) in used:
			out.append(a)
	return out

static func do_free_action(c: CharacterData, id: String) -> String:
	var m := of(c)
	if m == null:
		return ""
	var used: Array = c.get_meta("cm_free_used", []).duplicate()
	used.append(id)
	c.set_meta("cm_free_used", used)
	return m.do_free_action(c, id)

# ------------------------------------------------------------------ targeting

## The strongest pull among `side` (characters foes could hit): who draws
## fire and how strongly. {"who": c or null, "pull": 0..1}
static func draw_fire(side: Array) -> Dictionary:
	var best: CharacterData = null
	var pull := 0.0
	for c in side:
		if c == null or not c.is_alive():
			continue
		var m := of(c)
		if m:
			var p := m.draw_fire(c)
			if p > pull:
				pull = p
				best = c
	return {"who": best, "pull": pull}

## A single-target blow from `attacker` is about to land on `target`: any
## ally of the target may step in (Samurai parry). Returns a damage multiplier
## and fills state (who, counter).
static func intercept(target: CharacterData, attacker: CharacterData, state: Dictionary) -> float:
	if target == null or attacker == null or Summons.ctx() == null:
		return 1.0
	for a in ClassMech.allies_of(target):
		var m := of(a)
		if m == null or not a.is_alive():
			continue
		var mult := m.intercept(a, target, attacker, state)
		if mult != 1.0 or state.has("who"):
			state["who"] = a
			return mult
	return 1.0

## A single blow from `attacker` is about to land on `target` for `damage`
## (after the dodge roll): a parry may cut it. {"damage", "message"}
static func resolve_hit(attacker: CharacterData, target: CharacterData, damage: int) -> Dictionary:
	var out := {"damage": damage, "message": ""}
	var st := {}
	var mult := intercept(target, attacker, st)
	if mult != 1.0:
		out.damage = maxi(0, int(round(damage * mult)))
	out.message = String(st.get("message", ""))
	# a Spite talisman (Kannagi) on the attacker blunts the blow and bites back
	if attacker != null and attacker.has_meta("cm_spite"):
		var sp: Dictionary = attacker.get_meta("cm_spite")
		attacker.remove_meta("cm_spite")
		var cut := int(round(int(out.damage) * float(sp.get("cut", 0.5))))
		out.damage = int(out.damage) - cut
		var bite := maxi(1, int(round(cut * float(sp.get("recoil", 0.5)))))
		attacker.take_damage(bite, null)
		var line := "The Spite talisman on %s flares: the blow is blunted by %d and burns it for %d." % [attacker.name, cut, bite]
		out.message = (String(out.message) + "\n" + line).strip_edges()
	# a companion may throw themself in front of it (BattleBonds)
	var cov := BattleBonds.cover(attacker, target, int(out.damage))
	if String(cov.message) != "":
		out.damage = int(cov.damage)
		out.message = (String(out.message) + "\n" + String(cov.message)).strip_edges()
	return out

## `target` dodged `attacker`'s blow: its mechanic may answer (counter).
static func on_dodged(target: CharacterData, attacker: CharacterData) -> String:
	var m := of(target)
	return m.on_dodged(target, attacker) if m and target.is_alive() else ""

# ------------------------------------------------------------------ ties to Break, Guard, Link

## A foe was Broken: every standing hero on the other side surges.
static func on_foe_broken(foe: CharacterData) -> String:
	if Summons.ctx() == null or foe == null:
		return ""
	var bits: Array = []
	for h in ClassMech.foes_of(foe):
		var m := of(h)
		if m and h.is_alive() and not Summons.is_summon(h):
			var t := m.surge(h, "break")
			if t != "":
				bits.append(t)
	return "" if bits.is_empty() else "Surge: " + "; ".join(PackedStringArray(bits)) + "."

## A battle starts with the party's Momentum high (Press On): every hero's
## mechanic starts with a surge (ties.momentum_surge_at).
static func on_momentum(b, momentum: int) -> void:
	var at := int(data().get("ties", {}).get("momentum_surge_at", 2))
	if b == null or at <= 0 or momentum < at:
		return
	var bits: Array = []
	for h in b.get_living_heroes():
		var m := of(h)
		if m and not Summons.is_summon(h):
			var t := m.surge(h, "momentum")
			if t != "":
				bits.append(t)
	if not bits.is_empty():
		note("[color=#ffd166]Momentum %d: %s.[/color]" % [momentum, "; ".join(PackedStringArray(bits))])

## `guard` made a Perfect Guard: its mechanic surges.
static func on_perfect_guard(guard: CharacterData) -> String:
	var m := of(guard)
	if m == null:
		return ""
	var t := m.surge(guard, "guard")
	return "" if t == "" else "Surge: %s." % t

## A mechanic reached its peak (a full-Grace heal, Frenzy, a fusion...): the
## party's Link gauge fills (data/class_mechanics.json "ties.peak_link").
static func peak(c: CharacterData, what: String) -> void:
	var b = Summons.ctx()
	if b == null or c == null or not BattleFormulas.is_hero_side(c) or Summons.is_summon(c):
		return
	var n := float(data().get("ties", {}).get("peak_link", 10))
	if b.rules and n > 0.0:
		b.rules.add_link(n)
		note("[color=#ffd166]%s's %s fills the Link gauge (+%d).[/color]" % [c.name, what, int(n)])

static func describe(c: CharacterData) -> String:
	var m := of(c)
	return m.describe(c) if m else ""

static func ai_pick(c: CharacterData, ctx) -> String:
	var m := of(c)
	return m.ai_pick(c, ctx) if m else ""

static func ai_free(c: CharacterData, ctx) -> Array:
	var m := of(c)
	return m.ai_free(c, ctx) if m else []
