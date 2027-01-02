# res://scenes/town/BlacksmithScene.gd
# Blacksmith screen: upgrade gear (with optional reinforcement), salvage it, or
# forge named gear from monster trophies.
# All rules live in BlacksmithManager; this script only builds and updates the UI.
# Uses the shop background until dedicated art exists.
extends Control

enum Mode { UPGRADE, SALVAGE, FORGE }

var player_character: CharacterData
var mode: Mode = Mode.UPGRADE
var gear: Array = []            # entries from BlacksmithManager.list_gear (filtered)
var selected: Equipment = null

# UI (built in code)
var money_label: Label
var upgrade_tab: Button
var salvage_tab: Button
var forge_tab: Button
var forge_ids: Array = []
var forge_index := 0
var gear_list: ItemList
var details: RichTextLabel
var reinforce_label: Label
var reinforce_spin: SpinBox
var action_button: Button
var status_label: Label
var confirm_dialog: ConfirmationDialog

func _ready():
	call_deferred("_town_greet")
	_build_ui()
	if player_character == null:
		player_character = CharacterManager.get_current_character()
	_refresh()

## Called by SceneManager when navigating here.
func set_player(character: CharacterData) -> void:
	player_character = character
	if is_node_ready():
		_refresh()

# === UI CONSTRUCTION ===

func _build_ui() -> void:
	var ui: CanvasLayer = $UI
	money_label = ScreenChrome.attach(self, "Blacksmith", _on_back_pressed).info_label

	upgrade_tab = _button(ui, "Upgrade", Vector2(32, 72), func(): _set_mode(Mode.UPGRADE), Vector2(140, 36))
	salvage_tab = _button(ui, "Salvage", Vector2(182, 72), func(): _set_mode(Mode.SALVAGE), Vector2(140, 36))
	forge_tab = _button(ui, "Forge", Vector2(332, 72), func(): _set_mode(Mode.FORGE), Vector2(140, 36))
	upgrade_tab.toggle_mode = true
	salvage_tab.toggle_mode = true
	forge_tab.toggle_mode = true

	gear_list = ItemList.new()
	ScreenChrome.place(gear_list, ScreenChrome.LIST_RECT)
	gear_list.item_selected.connect(_on_gear_selected)
	ui.add_child(gear_list)

	var panel = Panel.new()
	panel.position = Vector2(496, 72)
	panel.size = Vector2(672, 440)
	ui.add_child(panel)
	details = RichTextLabel.new()
	details.bbcode_enabled = true
	details.position = Vector2(16, 12)
	details.size = Vector2(640, 416)
	panel.add_child(details)

	reinforce_label = _label(ui, "Reinforce:", Vector2(496, 532), 16)
	reinforce_spin = SpinBox.new()
	reinforce_spin.position = Vector2(580, 526)
	reinforce_spin.custom_minimum_size = Vector2(100, 36)
	reinforce_spin.min_value = 0
	reinforce_spin.value_changed.connect(func(_v): _update_details())
	ui.add_child(reinforce_spin)

	action_button = _button(ui, "Upgrade", Vector2(700, 526), _on_action_pressed)
	# sell your ore, hides and trophies (CrafterTrade)
	_button(ui, "Sell Materials", Vector2(1010, 526), _on_sell_pressed, Vector2(160, 40))

	# salvage everything of one rarity (favourites ★ and worn gear are kept)
	bulk_rarity = OptionButton.new()
	for r in BULK_RARITIES:
		bulk_rarity.add_item(r.capitalize())
	bulk_rarity.position = Vector2(496, 640)
	bulk_rarity.custom_minimum_size = Vector2(150, 40)
	ui.add_child(bulk_rarity)
	bulk_stash = CheckBox.new()
	bulk_stash.text = "Include stash"
	bulk_stash.button_pressed = true
	bulk_stash.position = Vector2(656, 644)
	ui.add_child(bulk_stash)
	bulk_button = _button(ui, "Salvage All", Vector2(800, 640), _on_bulk_pressed, Vector2(190, 40))
	bulk_button.tooltip_text = "Salvage every piece of this rarity you aren't wearing. Favourites (★) are kept."
	bulk_dialog = ConfirmationDialog.new()
	bulk_dialog.title = "Salvage All"
	bulk_dialog.confirmed.connect(_do_bulk_salvage)
	ui.add_child(bulk_dialog)

	status_label = _label(ui, "", Vector2(496, 580), 16)
	status_label.size = Vector2(670, 50)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD

	confirm_dialog = ConfirmationDialog.new()
	confirm_dialog.title = "Salvage"
	confirm_dialog.confirmed.connect(_do_salvage)
	ui.add_child(confirm_dialog)

func _label(parent: Node, text: String, pos: Vector2, font_size: int) -> Label:
	var l = Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_size_override("font_size", font_size)
	parent.add_child(l)
	return l

func _button(parent: Node, text: String, pos: Vector2, handler: Callable, min_size := Vector2(150, 40)) -> Button:
	var b = Button.new()
	b.text = text
	b.position = pos
	b.custom_minimum_size = min_size
	b.pressed.connect(handler)
	parent.add_child(b)
	return b

# === REFRESH ===

func _set_mode(new_mode: Mode) -> void:
	mode = new_mode
	status_label.text = ""
	_refresh()

func _refresh() -> void:
	if player_character == null or gear_list == null:
		return
	upgrade_tab.button_pressed = mode == Mode.UPGRADE
	salvage_tab.button_pressed = mode == Mode.SALVAGE
	forge_tab.button_pressed = mode == Mode.FORGE
	for c in [bulk_rarity, bulk_stash, bulk_button]:
		c.visible = mode == Mode.SALVAGE
	money_label.text = "Money: %s" % player_character.currency.get_formatted()
	if mode == Mode.FORGE:
		_refresh_forge()
		return

	gear.clear()
	gear_list.clear()
	for entry in BlacksmithManager.list_gear(player_character):
		if mode == Mode.SALVAGE and entry.where == "equipped":
			continue  # can't salvage what you're wearing
		var item: Equipment = entry.item
		var tag = "Equipped" if entry.where == "equipped" else entry.where.capitalize()
		var text = "[%s] %s%s" % [tag, "★ " if item.favorite else "", item.display_name]
		if mode == Mode.UPGRADE:
			text += "  (+%d/+%d)" % [item.upgrade_level, BlacksmithManager.get_max_level(item)]
		var idx = gear_list.add_item(text)
		# Lighten rarity colors so dark ones (uncommon blue) stay readable
		gear_list.set_item_custom_fg_color(idx, _readable(item.get_rarity_color()))
		gear.append(entry)

	var keep = -1
	for i in range(gear.size()):
		if gear[i].item == selected:
			keep = i
	if keep < 0 and not gear.is_empty():
		keep = 0
	if keep >= 0:
		gear_list.select(keep)
		selected = gear[keep].item
	else:
		selected = null
	_update_details()

func _update_details() -> void:
	var upgrading = mode == Mode.UPGRADE
	reinforce_label.visible = upgrading
	reinforce_spin.visible = upgrading
	action_button.text = "Upgrade" if upgrading else "Salvage"

	if selected == null:
		details.text = "[i]You have no gear to %s.[/i]" % ("upgrade" if upgrading else "salvage")
		action_button.disabled = true
		return

	var item = selected
	var t = "[b][font_size=22]%s[/font_size][/b]\n" % item.display_name
	t += "[color=#%s]%s[/color]   Item level %d\n\n" % [_readable(item.get_rarity_color()).to_html(false), item.rarity.capitalize(), item.item_level]

	if upgrading:
		t += _upgrade_text(item)
	else:
		var p = BlacksmithManager.get_salvage_preview(item)
		var ore = ItemManager.get_item(p.ore_id)
		t += "[b]Salvage yields:[/b]\n  %d-%d x %s\n" % [p.ore_min, p.ore_max, ore.display_name if ore else p.ore_id]
		if p.core_chance > 0.0:
			t += "  %d%% chance of a Monster Core\n" % int(round(p.core_chance * 100))
		if item.upgrade_level > 0:
			t += "\n[color=orange]This item is +%d - its upgrades are lost when salvaged.[/color]\n" % item.upgrade_level
		action_button.disabled = false
	details.text = t

func _upgrade_text(item: Equipment) -> String:
	var t = "[b]Upgrade level:[/b] +%d / +%d\n" % [item.upgrade_level, BlacksmithManager.get_max_level(item)]
	if not BlacksmithManager.can_upgrade(item):
		action_button.disabled = true
		reinforce_spin.max_value = 0
		return t + "\n[color=gold]Fully upgraded.[/color]"

	var max_steps = BlacksmithManager.steps_to_guarantee(item, player_character)
	reinforce_spin.max_value = max_steps
	reinforce_spin.editable = max_steps > 0
	var steps = int(reinforce_spin.value)

	# Before / after preview (same math as Equipment.set_upgrade_level)
	item.ensure_upgrade_base()
	var next = item.upgrade_level + 1
	if item.base_damage > 0:
		t += "[b]Damage:[/b] %d -> [color=lime]%d[/color]\n" % [item.damage, int(round(item.base_damage * (1.0 + Equipment.UPGRADE_STEP * next)))]
	if item.base_armor > 0:
		t += "[b]Armor:[/b] %d -> [color=lime]%d[/color]\n" % [item.armor_value, int(round(item.base_armor * (1.0 + Equipment.UPGRADE_STEP * next)))]
	# Caster off-hands etc.: attribute bonuses scale with upgrades too
	var now_b = item.get_flat_bonuses()
	var saved_level = item.upgrade_level
	item.upgrade_level = next
	var next_b = item.get_flat_bonuses()
	item.upgrade_level = saved_level
	for stat in now_b:
		if _fmt(now_b[stat]) != _fmt(next_b.get(stat, 0.0)):  # hide lines that don't visibly change
			t += "[b]%s:[/b] +%s -> [color=lime]+%s[/color]\n" % [stat.capitalize(), _fmt(now_b[stat]), _fmt(next_b[stat])]

	var cost = BlacksmithManager.get_upgrade_cost(item, steps, player_character)
	t += "\n[b]Cost for +%d%s:[/b]\n" % [next, "" if steps == 0 else " (reinforced x%d)" % steps]
	var gold_ok = player_character.currency.copper >= cost.gold
	t += "  [color=%s]%s[/color]\n" % ["lime" if gold_ok else "salmon", Currency.format_copper(cost.gold)]
	for id in cost.materials:
		var have = player_character.count_owned(id)
		var mat = ItemManager.get_item(id)
		t += "  [color=%s]%s  %d / %d[/color]\n" % ["lime" if have >= cost.materials[id] else "salmon", mat.display_name if mat else id, have, cost.materials[id]]

	var chance = BlacksmithManager.get_success_chance(item, steps, player_character)
	var color = "lime" if chance >= 1.0 else ("yellow" if chance >= 0.6 else "orange")
	t += "\n[b]Success chance:[/b] [color=%s]%d%%[/color]" % [color, int(round(chance * 100))]
	if item.tempered > 0:
		t += "   [color=cyan](Tempered x%d included)[/color]" % item.tempered
	if max_steps > 0:
		t += "\n[color=gray]Each reinforcement step pays +25%% of the cost for +10%% success (%d step%s = guaranteed).[/color]" % [max_steps, "" if max_steps == 1 else "s"]
	if item.upgrade_level >= int(BlacksmithManager.cfg.get("downgrade_from_level", 7)) and chance < 1.0:
		t += "\n[color=orange]Warning: failing at +%d drops this item to +%d.[/color]" % [item.upgrade_level, item.upgrade_level - 1]

	action_button.disabled = not BlacksmithManager.can_afford(player_character, cost)
	return t

## Rarity colors lightened so dark ones (uncommon blue) stay readable on the backdrop.
func _readable(rarity_color: String) -> Color:
	return Color(rarity_color).lerp(Color.WHITE, 0.35) if rarity_color != "" else Color("e6dccb")

func _fmt(v: float) -> String:
	return str(int(round(v))) if v >= 1.0 else "%.0f%%" % (v * 100.0)

# === FORGE ===

func _refresh_forge() -> void:
	gear.clear()
	gear_list.clear()
	forge_ids = BlacksmithManager.forge_ids()
	for id in forge_ids:
		var r = BlacksmithManager.forge_recipe(id)
		var idx = gear_list.add_item(String(r.get("name", id)))
		if not BlacksmithManager.can_forge(player_character, id):
			gear_list.set_item_custom_fg_color(idx, Color(0.62, 0.58, 0.64))
	reinforce_label.visible = false
	reinforce_spin.visible = false
	action_button.text = "Forge"
	if forge_ids.is_empty():
		details.text = "[i]The smith has no designs.[/i]"
		action_button.disabled = true
		return
	forge_index = clamp(forge_index, 0, forge_ids.size() - 1)
	gear_list.select(forge_index)
	var id: String = forge_ids[forge_index]
	var r = BlacksmithManager.forge_recipe(id)
	var base = ItemManager.get_equipment_template(String(r.get("base", "")))
	var t = "[b][font_size=22]%s[/font_size][/b]\n[i]%s[/i]\n\n" % [r.get("name", id), r.get("flavor", "")]
	t += "[b]Built on:[/b] %s, at least [b]%s[/b], made for the deepest floor you have reached (%d).\n" % [String(base.get("name", r.get("base", "?"))), String(r.get("min_rarity", "common")).capitalize(), max(1, int(player_character.max_floor_unlocked))]
	var bits: Array = []
	for k in r.get("bonus", {}):
		bits.append("+%d %s" % [int(r.bonus[k]), String(k).capitalize()])
	if not bits.is_empty():
		t += "Extra: %s\n" % ", ".join(bits)
	t += "\n[b]Needs:[/b]\n"
	var gold_ok = player_character.currency.copper >= int(r.get("fee", 0))
	t += "  [color=%s]%s[/color]\n" % ["lime" if gold_ok else "salmon", Currency.format_copper(int(r.get("fee", 0)))]
	for m in r.get("ingredients", {}):
		var have = player_character.count_owned(String(m))
		var mat = ItemManager.get_item(String(m))
		t += "  [color=%s]%s  %d / %d[/color]\n" % ["lime" if have >= int(r.ingredients[m]) else "salmon", mat.display_name if mat else m, have, int(r.ingredients[m])]
	t += "\n[color=gray]Trophies drop from the enemies they come from; the Wandering Bazaar sometimes sells them.[/color]"
	details.text = t
	action_button.disabled = not BlacksmithManager.can_forge(player_character, id)

# === ACTIONS ===

func _on_gear_selected(index: int) -> void:
	if mode == Mode.FORGE:
		forge_index = index
		_refresh_forge()
		return
	if index >= 0 and index < gear.size():
		selected = gear[index].item
		reinforce_spin.value = 0
		_update_details()

func _on_action_pressed() -> void:
	if mode != Mode.FORGE and selected == null:
		return
	if mode == Mode.FORGE:
		if forge_index < forge_ids.size():
			var fr = BlacksmithManager.forge(player_character, String(forge_ids[forge_index]))
			status_label.text = fr.reason
			if fr.ok:
				Sound.play("level_up")
		_refresh()
		return
	if mode == Mode.UPGRADE:
		var result = BlacksmithManager.upgrade(player_character, selected, int(reinforce_spin.value))
		status_label.text = result.reason
		reinforce_spin.value = 0
		_refresh()
	else:
		confirm_dialog.dialog_text = "Salvage %s? This destroys the item." % selected.display_name
		confirm_dialog.popup_centered()

func _do_salvage() -> void:
	var result = BlacksmithManager.salvage(player_character, selected)
	status_label.text = result.reason
	selected = null
	_refresh()

const BULK_RARITIES := ["common", "uncommon", "magic", "rare", "epic", "legendary"]
var bulk_rarity: OptionButton
var bulk_stash: CheckBox
var bulk_button: Button
var bulk_dialog: ConfirmationDialog

func _bulk_pick() -> String:
	return String(BULK_RARITIES[max(0, bulk_rarity.selected)])

func _on_bulk_pressed() -> void:
	var r := _bulk_pick()
	var n := BlacksmithManager.salvage_rarity_items(player_character, r, bulk_stash.button_pressed).size()
	if n == 0:
		status_label.text = "No %s gear to salvage (worn gear and favourites ★ are kept)." % r
		return
	bulk_dialog.dialog_text = "Salvage all %d %s piece%s%s?\nWorn gear and favourites (★) are kept. This destroys the items." % [
		n, r, "" if n == 1 else "s", "" if bulk_stash.button_pressed else " in your pack"]
	bulk_dialog.popup_centered()

func _do_bulk_salvage() -> void:
	var res := BlacksmithManager.salvage_rarity(player_character, _bulk_pick(), bulk_stash.button_pressed)
	status_label.text = res.reason
	selected = null
	SaveManager.save_game(player_character)
	_refresh()

func _on_sell_pressed() -> void:
	CrafterSellCard.open(self, player_character, "blacksmith", func(msg: String):
		status_label.text = msg
		_refresh())

func _on_back_pressed() -> void:
	SaveManager.save_game(player_character)
	SceneManager.change_to_town(player_character)

## The keeper greets you by your town standing (TownStanding).
func _town_greet() -> void:
	if player_character and status_label and status_label.text == "":
		status_label.text = TownStanding.greet(player_character, "blacksmith")
