# res://scripts/resources/FieldStatus.gd
# Status effects while exploring. They carry over from a fight; each step is
# one turn: durations count down, and damage over time (Poison, Burn, Shock,
# Bleed) ticks at a share of its battle tick. A field tick never knocks anyone
# out (combat.json field_status). FieldStatus.open shows a hero's statuses.
class_name FieldStatus
extends RefCounted

## What each status does, for the card.
const TEXT := {
	"POISON": "Loses health every turn.",
	"BURN": "Loses health every turn; Strength lowered.",
	"SHOCK": "Loses health every turn; may be stunned in battle.",
	"FREEZE": "Vitality, Agility and Arcane lowered.",
	"BLEED": "Bleeds a little every turn; at 3 stacks it bursts in battle.",
	"CONFUSED": "May strike themselves in battle.",
	"BLIND": "Attacks miss more often.",
	"SLEEP": "Can't act in battle until woken.",
	"REGENERATION": "Recovers health every turn.",
	"ENRAGED": "Hits harder, guards less.",
	"REFLECT": "Reflects part of the damage taken.",
	"EVASIVE": "Dodges more often.",
	"SOAKED": "Weaker to lightning and ice.",
	"SEALED": "Can't use skills in battle.",
	"MARKED": "Takes extra damage.",
	"STAGGERED": "Off balance: easier to Break.",
	"BRANDED": "Burned by holy light.",
}

static func cfg() -> Dictionary:
	return DataRegistry.get_data("combat").get("field_status", {})

static func _name(effect: int) -> String:
	return Skill.StatusEffect.keys()[effect]

## Health a status takes per step (0 for none).
static func tick_damage(c: CharacterData, effect: int) -> int:
	if c.status_manager == null:
		return 0
	var sm = c.status_manager
	var dmg := 0.0
	if effect == Skill.StatusEffect.BLEED:
		dmg = c.max_hp * 0.03 * int(sm.effect_stacks.get(effect, 1))
	else:
		dmg = float(sm.estimate_tick(effect))
		var data: Dictionary = StatusEffects.get_effect_data(_name(effect)) if StatusEffects else {}
		if String(data.get("damage_type", "")) == "heal_percent":
			return 0
	if dmg <= 0.0:
		return 0
	return maxi(1, int(round(dmg * float(cfg().get("damage_mult", 0.5)))))

## One step for everyone in `crew`. Returns log lines.
static func step(crew: Array) -> Array:
	var lines: Array = []
	var floor_hp := int(cfg().get("min_hp", 1))
	for c in crew:
		if c == null or c.status_manager == null or not c.is_alive():
			continue
		var sm = c.status_manager
		for e in sm.active_effects.keys():
			var d := tick_damage(c, e)
			if d > 0 and c.current_hp > floor_hp:
				var lost := mini(d, c.current_hp - floor_hp)
				c.current_hp -= lost
				lines.append("%s takes %d %s damage." % [c.name.get_slice(" ", 0), lost, _name(e).to_lower()])
			elif e == Skill.StatusEffect.REGENERATION and c.current_hp < c.max_hp:
				c.current_hp = mini(c.max_hp, c.current_hp + maxi(1, int(c.max_hp * 0.025)))
			sm.active_effects[e] = int(sm.active_effects[e]) - 1
			if int(sm.active_effects[e]) <= 0:
				sm.remove_effect(e)
				lines.append("%s is no longer %s." % [c.name.get_slice(" ", 0), _name(e).to_lower()])
	return lines

## [{name, turns, text, tick}] for the card and the party panel.
static func describe(c: CharacterData) -> Array:
	var out: Array = []
	if c == null or c.status_manager == null:
		return out
	for e in c.status_manager.active_effects.keys():
		var n := _name(e)
		var label := n.capitalize()
		if e == Skill.StatusEffect.BLEED:
			label += " x%d" % int(c.status_manager.effect_stacks.get(e, 1))
		out.append({"name": label, "turns": int(c.status_manager.active_effects[e]),
			"text": String(TEXT.get(n, "")), "tick": tick_damage(c, e)})
	return out

## One short line: "Poison 3 · Bleed x2 4".
static func short(c: CharacterData) -> String:
	var bits: Array = []
	for d in describe(c):
		bits.append("%s %d" % [d.name, d.turns])
	return "  ·  ".join(bits)

## The hero's card: vitals and every status with its steps left.
static func open(parent: Node, c: CharacterData) -> InfoCard:
	var card := InfoCard.open(parent, c.name, "Level %d %s %s" % [c.level, c.race, c.character_class], HudStyle.ACID)
	card.section("Vitals", HudStyle.MOSS)
	card.bar_row("HP", c.current_hp, c.max_hp, HudStyle.HP)
	card.bar_row("MP", c.current_mp, c.max_mp, HudStyle.MP)
	card.bar_row("SP", c.current_sp, c.max_sp, HudStyle.SP)
	card.section("Status effects", HudStyle.MOSS)
	var list := describe(c)
	if list.is_empty():
		card.text("[i]None. All clear.[/i]")
	for d in list:
		var t := "[b]%s[/b]  [color=#bfb4c6]%d step%s left[/color]" % [d.name, d.turns, "" if d.turns == 1 else "s"]
		if d.tick > 0:
			t += "  [color=#f0956f]-%d HP a step[/color]" % d.tick
		if String(d.text) != "":
			t += "\n[color=#bfb4c6]%s[/color]" % d.text
		card.text(t)
	card.text("[color=#8f859a]While exploring, each step is one turn. Damage over time can't knock anyone out here; a cure or a rest clears it.[/color]", 13)
	return card
