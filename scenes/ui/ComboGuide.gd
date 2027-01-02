# res://scenes/ui/ComboGuide.gd
# Combo reference (data/combos.json): every set-up -> payoff pair, its bonus,
# and which of YOUR heroes' skills set it up or pay it off. In battle it also
# shows which enemies are primed for a combo right now.
# Open with ComboGuide.open(parent, heroes, enemies). Built in code.
class_name ComboGuide
extends CanvasLayer

var heroes: Array = []
var enemies: Array = []
var ids: Array = []
var list: ZineList
var details: CardSheet
var show_all := false

static func open(parent: Node, p_heroes: Array, p_enemies: Array = []) -> ComboGuide:
	var g = ComboGuide.new()
	g.heroes = p_heroes.filter(func(h): return h != null)
	g.enemies = p_enemies.filter(func(e): return e != null)
	parent.add_child(g)
	return g

func _ready() -> void:
	(func(): HudStyle.dress_modal(self)).call_deferred()   # zine look (HudStyle)
	layer = 60
	var dim = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.size = Vector2(1200, 720)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var panel = Panel.new()
	panel.position = Vector2(80, 50)
	panel.size = Vector2(1040, 620)
	add_child(panel)
	var title = Label.new()
	title.text = "Combos"
	title.position = Vector2(24, 12)
	title.add_theme_font_size_override("font_size", 24)
	panel.add_child(title)
	var hint = Label.new()
	hint.text = "Combos your party can use now. PRIMED: an enemy has the set-up. READY: you can set it up and pay it off."
	hint.position = Vector2(150, 20)
	hint.add_theme_font_size_override("font_size", 14)
	hint.modulate = Color(0.75, 0.72, 0.65)
	panel.add_child(hint)
	list = ZineList.new()
	list.position = Vector2(20, 66)
	list.size = Vector2(340, 484)
	list.selected.connect(_show)
	panel.add_child(list)
	var pane := ScrollContainer.new()   # the combo, as card blocks (CardSheet)
	pane.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pane.position = Vector2(384, 66)
	pane.size = Vector2(636, 484)
	panel.add_child(pane)
	details = CardSheet.new()
	details.text_width = 600
	pane.add_child(details)
	var all_box = Button.new()   # a toggle in the command-button style (a CheckBox loses its box there)
	all_box.toggle_mode = true
	all_box.text = "Show all combos: OFF"
	HudStyle.command_button(all_box, 18)
	all_box.custom_minimum_size = Vector2(240, 40)
	all_box.position = Vector2(20, 564)
	all_box.toggled.connect(func(on):
		show_all = on
		all_box.text = "Show all combos: " + ("ON" if on else "OFF")
		_fill())
	panel.add_child(all_box)
	var close = Button.new()
	close.text = "Close"
	close.custom_minimum_size = Vector2(150, 40)
	close.position = Vector2(870, 564)
	close.pressed.connect(queue_free)
	panel.add_child(close)
	_fill()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		queue_free()
		get_viewport().set_input_as_handled()

## Usable = you can pay it off, and your party can set it up or an enemy
## already carries the set-up status.
func is_available(c: Dictionary) -> bool:
	return not _payers(c).is_empty() and (not _setters(c).is_empty() or not _primed(c).is_empty())

func _fill() -> void:
	list.clear()
	var all = Combos.all()
	ids = all.keys().filter(func(k): return not String(k).begins_with("_") and (show_all or is_available(all[k])))
	# primed right now first, then ones your party can do, then the rest
	ids.sort_custom(func(a, b):
		var ka = _sort_key(a)
		var kb = _sort_key(b)
		return ka < kb if ka != kb else String(all[a].name) < String(all[b].name))
	for id in ids:
		var c: Dictionary = all[id]
		var name := String(c.get("name", id))
		if not _primed(c).is_empty():
			list.add_row(name, "primed", HudStyle.GOLD, HudStyle.GOLD, HudStyle.INK)
		elif not _setters(c).is_empty() and not _payers(c).is_empty():
			list.add_row(name, "ready", HudStyle.MOSS, HudStyle.ACID)
		else:
			list.add_row(name, "x%.1f" % float(c.get("multiplier", 1.0)), HudStyle.BRUISE)
	if not ids.is_empty():
		list.select(0)
	else:
		details.clear()
		details.heading("No combos yet", "Your party has no combo it can use right now.")
		details.text("Combos need a skill that sets up a status (Freeze, Bleed, Shock...) and one that pays it off. Turn on [b]Show all combos[/b] to see what to look for in talents and companions.", 15)

func _sort_key(id) -> int:
	var c: Dictionary = Combos.all()[id]
	if not _primed(c).is_empty():
		return 0
	if not _setters(c).is_empty() and not _payers(c).is_empty():
		return 1
	return 2

func _status_name(s: String) -> String:
	return s.capitalize()

## Skills (any hero) that inflict the set-up status: ["Mira: Frost Nova", ...]
func _setters(c: Dictionary) -> Array:
	var out: Array = []
	var want = String(c.setup)
	for h in heroes:
		for sn in h.get_battle_skills():
			var s: Skill = h.get_skill_instance(sn)
			if s == null:
				continue
			for st in s.status_effects:
				if Skill.StatusEffect.keys()[st] == want:
					out.append(_who(h, s.name))
					break
	return out

## Skills (any hero) whose hit pays the combo off, plus basic attacks.
func _payers(c: Dictionary) -> Array:
	var out: Array = []
	for h in heroes:
		if Combos._matches(c.get("payoff", {}), Combos.hit_from_attack(h)):
			out.append(_who(h, "Attack"))
		for sn in h.get_battle_skills():
			var s: Skill = h.get_skill_instance(sn)
			if s and s.type in [Skill.SkillType.DAMAGE, Skill.SkillType.DRAIN, Skill.SkillType.DEBUFF] \
					and Combos._matches(c.get("payoff", {}), Combos.hit_from_skill(h, s)):
				out.append(_who(h, s.name))
	return out

func _who(h: CharacterData, what: String) -> String:
	return what if heroes.size() <= 1 else "%s: %s" % [h.name.get_slice(" ", 0), what]

## Enemies that currently carry this combo's set-up status.
func _primed(c: Dictionary) -> Array:
	var out: Array = []
	var idx = Skill.StatusEffect.keys().find(String(c.setup))
	for e in enemies:
		if e.is_alive() and e.status_manager and idx >= 0 and e.status_manager.has_effect(idx):
			out.append(e.name)
	return out

## The payoff as chips: elements, damage types, hit kinds, named skills.
func _payoff_chips(p: Dictionary) -> Array:
	var out: Array = []
	for x in p.get("elements", []):
		out.append([String(x).to_upper() + " ELEMENT", HudStyle.ACCENT_DARK])
	for x in p.get("damage_types", []):
		out.append([String(x).to_upper() + " DAMAGE", HudStyle.ACCENT_DARK])
	for x in p.get("ability_types", []):
		out.append(["ANY " + String(x).to_upper() + " HIT", HudStyle.ACCENT_DARK])
	for x in p.get("skills", []):
		out.append([String(x), HudStyle.PURPLE])
	if out.is_empty():
		out.append(["?", HudStyle.BRUISE])
	return out

func _show(i: int) -> void:
	if i < 0 or i >= ids.size():
		return
	var c: Dictionary = Combos.all()[ids[i]]
	details.clear()
	details.heading(String(c.get("name", ids[i])), String(c.get("description", "")))
	var primed = _primed(c)
	if not primed.is_empty():
		var ready: Array = [["READY NOW", HudStyle.GOLD, HudStyle.INK]]
		for n in primed:
			ready.append([String(n), HudStyle.ACCENT])
		details.chips(ready)
	details.section("How it works")
	details.step("1  SET UP", HudStyle.GOLD, [[_status_name(String(c.setup)).to_upper(), HudStyle.GOLD, HudStyle.INK]])
	details.step("2  PAY OFF", HudStyle.ACCENT, _payoff_chips(c.get("payoff", {})))
	details.step("BONUS", HudStyle.ACID, [["x%.1f DAMAGE" % float(c.get("multiplier", 1.0)), HudStyle.MOSS],
		["USES UP THE STATUS" if c.get("consume", false) else "THE STATUS STAYS", HudStyle.BRUISE]])
	var setters = _setters(c)
	var payers = _payers(c)
	details.section("Your set-ups", HudStyle.MOSS)
	if setters.is_empty():
		details.text("[color=#a89cb0]None in your loadout - items, allies or the enemy may still apply it.[/color]", 15)
	else:
		details.chips(setters.map(func(x): return [String(x), HudStyle.MOSS]))
	details.section("Your payoffs", HudStyle.MOSS)
	if payers.is_empty():
		details.text("[color=#a89cb0]None in your loadout.[/color]", 15)
	else:
		details.chips(payers.map(func(x): return [String(x), HudStyle.MOSS]))
