# res://ui/ItemCard.gd
# An item's InfoCard, shared by the inventory, stash, equipment and shop
# screens: what it is, its numbers, its bonuses as chips and, for gear, how it
# compares with what `viewer` is wearing in that slot.
class_name ItemCard
extends RefCounted

const RARITY := {"common": Color("d8d0c0"), "uncommon": Color("5aa9ff"), "magic": Color("ffd166"),
	"rare": Color("ffd166"), "epic": Color("b07cff"), "legendary": Color("ff9a3c")}

static func open(parent: Node, item: Item, viewer: CharacterData = null, quantity: int = 1) -> InfoCard:
	if item == null:
		return null
	if item is Equipment:
		return _gear(parent, item, viewer)
	return _thing(parent, item, quantity)

static func _gear(parent: Node, e: Equipment, viewer: CharacterData) -> InfoCard:
	var rc: Color = RARITY.get(e.rarity, HudStyle.TEXT)
	var sub := "%s  -  item level %d%s" % [e._get_slot_display_name(), e.item_level, ("  -  upgraded +%d" % e.upgrade_level) if e.upgrade_level > 0 else ""]
	var card := InfoCard.open(parent, e.display_name, sub, rc)
	var kind: Array = [[e.rarity.to_upper(), rc, HudStyle.INK]]
	if e.type != "":
		kind.append([e.type.capitalize(), HudStyle.BRUISE])
	if e.is_weapon():
		kind.append([DamageTypes.type_name(DamageTypes.weapon_type(e)), HudStyle.ACCENT_DARK])
	for en in e.enchants:
		kind.append([String(en), HudStyle.PURPLE])
	card.chips(kind)
	if e.description != "":
		card.text("[color=#cfc6b8]%s[/color]" % e.description, 15)

	var nums: Array = []
	if e.damage > 0:
		nums.append(["Damage", str(e.damage) + (" (+%d)" % e.bonus_damage if e.bonus_damage > 0 else "")])
	if e.armor_value > 0:
		nums.append(["Armor", e.armor_value])
	if e.spell_power_bonus > 0:
		nums.append(["Spell", "+%d" % int(round(e.spell_power_bonus * (1.0 + Equipment.UPGRADE_STEP * e.upgrade_level)))])
	nums.append(["Value", Currency.format_short(e.value)])
	card.section("Numbers")
	card.grid(nums, 2)

	var bonus: Array = []
	for stat in e.stat_modifiers:
		bonus.append(["+%d %s" % [int(e.stat_modifiers[stat]), String(Skill.AttributeTarget.keys()[stat]).capitalize()], HudStyle.MOSS])
	for stat in e.secondary_modifiers:
		bonus.append(["+%.1f%% %s" % [float(e.secondary_modifiers[stat]) * 100.0, e.rarity_generator.secondary_label(String(stat))], HudStyle.MOSS])
	if e.status_effect_type != Skill.StatusEffect.NONE:
		bonus.append(["%.0f%% %s" % [e.status_effect_chance * 100, String(Skill.StatusEffect.keys()[e.status_effect_type]).capitalize()], HudStyle.ACCENT])
	var talents: Array = e.talent_affix_lines()
	if not bonus.is_empty() or not talents.is_empty():
		card.section("Bonuses", HudStyle.MOSS)
		card.chips(bonus)
		if not talents.is_empty():
			card.text("[color=#ffd479]%s[/color]" % "\n".join(talents), 15)
	if e.slot in DamageTypes.ARMOR_SLOTS:
		var aff = DamageTypes.cfg().get("armor", {}).get(e.type, {})
		if not aff.is_empty():
			card.text("[color=#a89cb0]Full %s set: %s[/color]" % [e.type, DamageTypes.describe(aff)], 14)

	if viewer:
		_compare(card, e, viewer)
	if not e.class_restriction.is_empty():
		card.section("Who can use it", HudStyle.PURPLE)
		var playable: Dictionary = DataRegistry.get_data("classes").get("playable", {})
		var who: Array = []
		for c in e.class_restriction:
			if not playable.is_empty() and not playable.has(String(c)):
				continue   # monster classes share gear lists; players don't need to see them
			var mine: bool = viewer != null and String(c) == viewer.character_class
			who.append([String(c), HudStyle.MOSS if mine else HudStyle.BRUISE])
		if viewer and not e.class_restriction.has(viewer.character_class):
			who.push_front(["NOT FOR " + viewer.character_class.to_upper(), HudStyle.ACCENT])
		card.chips(who)
	if e.flavor_text != "":
		card.text("[i][color=#a89cb0]%s[/color][/i]" % e.flavor_text, 14)
	return card

## "Compared to <worn item>": damage, armor and attribute differences.
static func _compare(card: InfoCard, e: Equipment, viewer: CharacterData) -> void:
	var worn = viewer.equipment.get(e.slot)
	if worn == e:
		card.chips([["EQUIPPED", HudStyle.GOLD, HudStyle.INK]])
		return
	if not (worn is Equipment):
		if e.slot != "":
			card.section("Compared to worn")
			card.text("[color=#a89cb0]Nothing in that slot now.[/color]", 14)
		return
	var diffs: Array = []
	var pairs := [["Damage", e.damage, worn.damage], ["Armor", e.armor_value, worn.armor_value], ["Spell", e.spell_power_bonus, worn.spell_power_bonus]]
	for p in pairs:
		var d: int = int(p[1]) - int(p[2])
		if d != 0:
			diffs.append(["%s %+d" % [p[0], d], HudStyle.MOSS if d > 0 else HudStyle.ACCENT])
	var stats := {}
	for s in e.stat_modifiers:
		stats[s] = int(stats.get(s, 0)) + int(e.stat_modifiers[s])
	for s in worn.stat_modifiers:
		stats[s] = int(stats.get(s, 0)) - int(worn.stat_modifiers[s])
	for s in stats:
		if int(stats[s]) != 0:
			diffs.append(["%s %+d" % [String(Skill.AttributeTarget.keys()[s]).capitalize(), int(stats[s])], HudStyle.MOSS if int(stats[s]) > 0 else HudStyle.ACCENT])
	card.section("Vs " + worn.display_name)
	if diffs.is_empty():
		card.text("[color=#a89cb0]About the same.[/color]", 14)
	else:
		card.chips(diffs)

static func _thing(parent: Node, item: Item, quantity: int) -> InfoCard:
	var kind_name := String(Item.ItemType.keys()[item.item_type]).replace("_", " ").capitalize()
	var sub := kind_name + (("  -  x%d" % quantity) if quantity > 1 else "")
	var card := InfoCard.open(parent, item.display_name, sub, HudStyle.GOLD)
	if item.description != "":
		card.text("[color=#cfc6b8]%s[/color]" % item.description, 15)
	if item.item_type == Item.ItemType.CONSUMABLE:
		card.section("Effect")
		var fx: Array = []
		match item.consumable_type:
			Item.ConsumableType.DAMAGE:
				fx.append(["%d damage" % item.effect_power, HudStyle.ACCENT])
			Item.ConsumableType.HEAL:
				fx.append([("%d%% HP" % int(item.effect_percent * 100)) if item.is_percentage_based else "%d HP" % item.effect_power, HudStyle.HP, HudStyle.INK])
			Item.ConsumableType.RESTORE:
				fx.append(["%d %s" % [item.effect_power, "MP/SP" if item.restore_resource == "BOTH" else item.restore_resource], HudStyle.MP])
			Item.ConsumableType.BUFF:
				fx.append(["%s +%d" % [item.buff_type.capitalize(), item.effect_power], HudStyle.MOSS])
			Item.ConsumableType.DEBUFF:
				fx.append(["%s -%d" % [item.buff_type.capitalize(), item.effect_power], HudStyle.ACCENT_DARK])
			Item.ConsumableType.CURE:
				fx.append(["Cures statuses", HudStyle.MOSS])
			Item.ConsumableType.REVIVE:
				fx.append(["Revives", HudStyle.GOLD, HudStyle.INK])
			Item.ConsumableType.WARP:
				fx.append(["Warp", HudStyle.PURPLE])
		if item.status_effect != Skill.StatusEffect.NONE:
			fx.append([String(Skill.StatusEffect.keys()[item.status_effect]).capitalize(), HudStyle.ACCENT])
		if item.effect_duration > 0:
			fx.append(["%d turns" % item.effect_duration, HudStyle.BRUISE])
		fx.append([String(Item.TargetType.keys()[item.target_type]).replace("_", " ").capitalize(), HudStyle.BRUISE])
		fx.append(["Usable in battle" if item.combat_usable else "Not in battle", HudStyle.BRUISE])
		card.chips(fx)
	card.section("Worth")
	card.grid([["Each", Currency.format_short(item.value)], ["Held", quantity]], 2)
	return card
