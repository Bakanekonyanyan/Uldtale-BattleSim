# res://scripts/resources/SpiritHost.gd
# Spirit Hosting (Beastmaster): data/spirits.json.
#
# A host skill ("special": {"kind": "host", "spirit": "fenrisulfr"}) lets one
# beast spirit into the hero's body for the battle. Hosting another spirit
# ends the first; casting the host skill of the spirit you already host
# releases it and refunds part of its Kinship as MP.
#
# Kinship: +1 pip at the start of each of the host's turns, up to max_kinship.
# The spirit's gifts grow with it: at 0 pips they work at half strength, at
# full Kinship at full strength. Its listed skills get stronger per pip.
#
# Every spirit costs MP each turn (upkeep; it leaves when you can't pay) and
# has drawbacks (no_defend, acts_last, weak_magic, weak_physical) that
# Spirit's Due (talent) lifts at full Kinship and Calming Drum lifts for a time.
#
# State lives in metas on the hero, cleared when a battle starts (clear).
class_name SpiritHost
extends RefCounted

const METAS := ["host_spirit", "kinship", "host_second", "host_second_turns", "avatar_turns",
		"calm_turns", "spirit_echo", "echo_turns", "host_potency"]

static func data() -> Dictionary:
	var d = DataRegistry.get_data("spirits")
	return d if d is Dictionary else {}

static func settings() -> Dictionary:
	return data().get("settings", {})

static func def(id: String) -> Dictionary:
	return data().get("spirits", {}).get(id, {})

static func hosted(c: CharacterData) -> String:
	return String(c.get_meta("host_spirit", "")) if c else ""

static func kinship(c: CharacterData) -> int:
	return int(c.get_meta("kinship", 0)) if c else 0

static func max_kinship() -> int:
	return int(settings().get("max_kinship", 5))

## Every spirit the hero carries right now (Great Hunt adds a second).
static func spirits(c: CharacterData) -> Array:
	var out: Array = []
	if c == null:
		return out
	if hosted(c) != "":
		out.append(hosted(c))
	if int(c.get_meta("host_second_turns", 0)) > 0 and String(c.get_meta("host_second", "")) != "":
		out.append(String(c.get_meta("host_second")))
	return out

## How strongly the spirits work: half at 0 Kinship, full at max (x potency,
## x2 while an Avatar).
static func strength(c: CharacterData) -> float:
	var k: float = float(kinship(c)) / float(maxi(1, max_kinship()))
	var s: float = (0.5 + 0.5 * k) * float(c.get_meta("host_potency", 1.0))
	if int(c.get_meta("avatar_turns", 0)) > 0:
		s *= 2.0
	return s

## A spirit's drawback is in force (not lifted by Spirit's Due or a calming drum).
static func drawback(c: CharacterData, key: String) -> float:
	if int(c.get_meta("calm_turns", 0)) > 0:
		return 0.0
	var due := int(_talent(c, "no_drawback_at"))
	if due > 0 and kinship(c) >= due:
		return 0.0
	var v := 0.0
	for id in spirits(c):
		var dv = def(id).get("drawbacks", {}).get(key, 0)
		v = max(v, float(dv) if not dv is bool else (1.0 if dv else 0.0))
	return v

static func _talent(c: CharacterData, key: String) -> float:
	return float(c.talents.spirit_fx(key)) if c and c.talents else 0.0

# ------------------------------------------------------------------ skills

static func apply(skill, user: CharacterData, sp: Dictionary) -> String:
	match String(sp.get("kind", "")):
		"host":
			return host(user, String(sp.get("spirit", "")), sp)
		"drum":
			return _drum(skill, user, sp)
		"great_hunt":
			return _great_hunt(user, sp)
	return ""

## Take `id` into the body (or release it if it is already there).
static func host(c: CharacterData, id: String, sp: Dictionary = {}) -> String:
	var d := def(id)
	if d.is_empty():
		return ""
	if hosted(c) == id:
		return release(c)
	var keep := 0
	if hosted(c) != "":   # Two Hearts keeps part of the old bond
		keep = int(floor(kinship(c) * _talent(c, "keep_on_switch")))
	var start := int(_talent(c, "kinship_start")) + int(sp.get("kinship", 0))
	c.set_meta("host_spirit", id)
	c.set_meta("kinship", clampi(max(keep, start), 0, max_kinship()))
	c.set_meta("host_potency", float(sp.get("potency", 1.0)))
	c.calculate_secondary_attributes()
	return "%s lets %s in: %s" % [c.name, String(d.get("name", id)), String(d.get("change", "the body changes."))]

## Let the spirit go: part of its Kinship comes back as MP.
static func release(c: CharacterData) -> String:
	var id := hosted(c)
	if id == "":
		return ""
	var mp := int(round(c.max_mp * float(settings().get("release_refund", 0.04)) * kinship(c)))
	c.current_mp = min(c.max_mp, c.current_mp + mp)
	for m in ["host_spirit", "kinship", "host_potency", "host_second", "host_second_turns", "avatar_turns"]:
		if c.has_meta(m):
			c.remove_meta(m)
	c.calculate_secondary_attributes()
	return "%s releases %s (+%d MP)." % [c.name, String(def(id).get("name", id)), mp]

static func _drum(skill, user: CharacterData, sp: Dictionary) -> String:
	if hosted(user) == "":
		return "The drum beats, but no spirit answers."
	user.set_meta("kinship", min(max_kinship(), kinship(user) + int(sp.get("kinship", 2))))
	var bits: Array = ["Kinship %d" % kinship(user)]
	var b = Summons.ctx()
	if b:
		for h in b.get_living_heroes():
			if h != user:
				h.set_meta("spirit_echo", hosted(user))
				h.set_meta("echo_turns", int(sp.get("echo_turns", 2)))
		if bool(sp.get("stagger", false)):   # Thunder Drum
			for e in b.get_living_enemies():
				e.apply_status_effect(Skill.StatusEffect.STAGGERED, 1)
			bits.append("every foe staggers")
	if int(sp.get("calm", 0)) > 0:           # Calming Drum
		user.set_meta("calm_turns", int(sp.calm))
		bits.append("the spirit's price is eased")
	return "%s beats the spirit drum: %s." % [user.name, ", ".join(bits)]

static func _great_hunt(user: CharacterData, sp: Dictionary) -> String:
	var turns := int(sp.get("turns", 3))
	if bool(sp.get("avatar", false)):        # Avatar: one spirit, full bond, twice as strong
		if hosted(user) == "":
			host(user, String(settings().get("default_spirit", "fenrisulfr")))
		user.set_meta("kinship", max_kinship())
		user.set_meta("avatar_turns", turns)
		return "%s becomes the avatar of %s!" % [user.name, String(def(hosted(user)).get("name", ""))]
	if hosted(user) == "":
		host(user, String(settings().get("default_spirit", "fenrisulfr")))
	var second := ""
	for id in data().get("spirits", {}):
		if id != hosted(user) and bool(def(id).get("hunt", true)):
			second = id
			break
	user.set_meta("host_second", second)
	user.set_meta("host_second_turns", turns)
	user.calculate_secondary_attributes()
	var line := "%s hosts %s and %s at once!" % [user.name, String(def(hosted(user)).get("name", "")), String(def(second).get("name", ""))]
	if bool(sp.get("pack", false)):          # Pack Spirit: the party shares it
		var b = Summons.ctx()
		if b:
			for h in b.get_living_heroes():
				if h != user:
					h.set_meta("spirit_echo", hosted(user))
					h.set_meta("echo_turns", turns)
		line += " The party runs with the pack."
	return line

# ------------------------------------------------------------------ battle hooks

## Start of the hero's turn: pay the upkeep, grow the bond, count down.
static func on_turn_start(c: CharacterData) -> String:
	var out := ""
	for m in ["host_second_turns", "avatar_turns", "calm_turns", "echo_turns"]:
		if int(c.get_meta(m, 0)) > 0:
			c.set_meta(m, int(c.get_meta(m)) - 1)
	if int(c.get_meta("echo_turns", 0)) <= 0 and c.has_meta("spirit_echo"):
		c.remove_meta("spirit_echo")
	var id := hosted(c)
	if id == "":
		return out
	var cost: int = max(0, int(def(id).get("upkeep_mp", 4)) - int(_talent(c, "upkeep")))
	if c.current_mp < cost:
		return " " + release(c).replace("releases", "can't feed") + " "
	c.current_mp -= cost
	c.set_meta("kinship", min(max_kinship(), kinship(c) + 1))
	var regen := float(def(id).get("regen", 0.0))
	if regen > 0.0:
		var h := c.heal(int(round(c.max_hp * regen * strength(c))))
		if h > 0:
			out += " %s's spirit mends %d HP." % [c.name, h]
	return out

## Flat stat bonuses while hosting (crit, dodge, agility...), for
## CharacterData.get_all_flat_bonuses.
static func flat(c: CharacterData) -> Dictionary:
	var out := {}
	var s := strength(c)
	for id in spirits(c):
		var st: Dictionary = def(id).get("stats", {})
		for k in st:
			out[k] = out.get(k, 0.0) + float(st[k]) * s
	return out

## Damage dealt multiplier (the spirit's power; the drum's echo for allies).
static func damage_mult(attacker: CharacterData, physical: bool) -> float:
	if attacker == null:
		return 1.0
	var m := 1.0
	var s := strength(attacker)
	for id in spirits(attacker):
		var d := def(id)
		m += float(d.get("damage", 0.0)) * s
		if physical:
			m += float(d.get("physical_damage", 0.0)) * s
	if attacker.has_meta("spirit_echo"):
		var echo := def(String(attacker.get_meta("spirit_echo")))
		var bonus := float(echo.get("damage", 0.0)) + (float(echo.get("physical_damage", 0.0)) if physical else 0.0)
		m += bonus * float(settings().get("echo_share", 0.5))
	return m

## Damage taken multiplier (Behemoth's hide; Manticore and Roc weaknesses).
static func taken_mult(target: CharacterData, physical: bool) -> float:
	if target == null or spirits(target).is_empty():
		return 1.0
	var m := 1.0
	for id in spirits(target):
		m -= float(def(id).get("reduce", 0.0)) * strength(target)
	m += drawback(target, "weak_physical" if physical else "weak_magic")
	return max(0.3, m)

## A skill the spirit knows hits harder with every pip of Kinship.
static func skill_mult(skill, user: CharacterData) -> float:
	if user == null or skill == null:
		return 1.0
	for id in spirits(user):
		if skill.name in def(id).get("skills", []):
			return 1.0 + float(settings().get("skill_per_kinship", 0.06)) * kinship(user) * float(user.get_meta("host_potency", 1.0))
	return 1.0

## After a basic attack lands: the spirit's own wound (bleed, venom...).
static func on_attack_hit(attacker: CharacterData, target: CharacterData) -> String:
	if attacker == null or target == null or not target.is_alive():
		return ""
	for id in spirits(attacker):
		var hit: Dictionary = def(id).get("on_hit", {})
		if hit.is_empty() or not Skill.StatusEffect.has(String(hit.get("status", ""))):
			continue
		var chance := float(hit.get("chance", 0.3)) + float(hit.get("per_kinship", 0.05)) * kinship(attacker)
		if RandomManager.randf() < chance:
			var st = Skill.StatusEffect[String(hit.status)]
			target.apply_status_effect(st, int(hit.get("turns", 3)))
			return " and %s's spirit inflicts %s" % [attacker.name, String(hit.status)]
	return ""

## Whether the hosted spirit forbids this action (Fenrisulfr: no Defend, no items).
static func forbids(c: CharacterData, action_type: int) -> bool:
	if c == null or drawback(c, "no_defend") <= 0.0:
		return false
	return action_type in [BattleAction.ActionType.DEFEND, BattleAction.ActionType.ITEM]

## Behemoth: the host acts last in the round.
static func acts_last(c: CharacterData) -> bool:
	return c != null and drawback(c, "acts_last") > 0.0

## HUD text, e.g. "Fenrisulfr ●●●○○".
static func describe(c: CharacterData) -> String:
	if hosted(c) == "":
		return ""
	var pips := ""
	for i in max_kinship():
		pips += "●" if i < kinship(c) else "○"
	var names: Array = []
	for id in spirits(c):
		names.append(String(def(id).get("name", id)))
	return "%s %s" % [" + ".join(names), pips]

static func clear(c: CharacterData) -> void:
	var had := hosted(c) != ""
	for m in METAS:
		if c.has_meta(m):
			c.remove_meta(m)
	if had:
		c.calculate_secondary_attributes()
