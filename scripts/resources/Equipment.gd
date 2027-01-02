# Equipment.gd - REFACTORED
# Responsibility: Core equipment data and basic operations
# Delegates: Rarity → RarityGenerator, Naming → EquipmentNamer, Scaling → EquipmentScaler

extends Item
class_name Equipment

# === CORE PROPERTIES ===
var key: String = ""  # Unique identifier for proficiency tracking (e.g., "short_sword", "buckler")
var damage: int = 0
var armor_value: int = 0
var attribute_target: Variant
var attribute_increase: Variant
var type: String
var slot: String
var class_restriction: Array
var effects: Dictionary
var inventory_key: String = ""
## Off-hand sources (tome, talisman...) list "spell_power" in the item data.
## It used to be read by nothing; now it's a flat bonus (scaled by upgrades).
var spell_power_bonus: int = 0

# === DUAL WIELD & BLOCKING ===
var dual_wieldable: bool = false
var dual_wield_classes: Array = []
var preferred_slot: String = "main_hand"
var blocks_offhand: bool = false
var offhand_exceptions: Array = []

# === RARITY SYSTEM ===
var rarity: String = "common"
var rarity_applied: bool = false
var _force_rarity := ""
var stat_modifiers: Dictionary = {}
## Secondary-stat affixes ({"critical_hit_rate": 0.02, "dodge": 0.015}); fractions,
## added through get_flat_bonuses() like a talisman's dodge.
var secondary_modifiers: Dictionary = {}
## Talent affixes (Talents v2): [{"class": "Paladin", "node": "bulwark/bastion", "ranks": 2}].
## They add ranks to a node the wearer has learned, past its maximum, at full value.
var talent_affixes: Array = []
var status_effect_chance: float = 0.0
var status_effect_type: Skill.StatusEffect = Skill.StatusEffect.NONE
var bonus_damage: int = 0

# === NAMING ===
var item_prefix: String = ""
var item_suffix: String = ""
var flavor_text: String = ""

# === SCALING ===
var item_level: int = 1
var base_item_level: int = 1

# Blacksmith upgrades: damage/armor = base x (1 + UPGRADE_STEP x upgrade_level).
# Base values are captured once (before the first upgrade) so repeated upgrades
# never compound rounding.
const UPGRADE_STEP := 0.08
var upgrade_level: int = 0
var base_damage: int = -1   # -1 = not captured yet
var base_armor: int = -1
## Consecutive failed upgrade attempts; each adds a success bonus ("Tempered")
var tempered: int = 0

# Enchanter (EnchantManager): names of applied enchantments, and failed
# attempts since the last success (each adds a bonus: "Attuned").
var enchants: Array = []
var enchant_fails: int = 0

# === MANAGERS (delegate complex operations) ===
var rarity_generator: RarityGenerator
var equipment_namer: EquipmentNamer
var equipment_scaler: EquipmentScaler


func _init(data: Dictionary):
	# Initialize managers
	rarity_generator = RarityGenerator.new()
	equipment_namer = EquipmentNamer.new()
	equipment_scaler = EquipmentScaler.new()
	
	# Set base properties
	_load_base_data(data)
	
	# Determine generation path
	if _is_saved_equipment(data):
		_load_from_save(data)
	elif _is_already_generated(data):
		_load_generated(data)
	else:
		_generate_new(data)

# === INITIALIZATION PATHS ===

func _is_saved_equipment(data: Dictionary) -> bool:
	"""Check if this is loaded from save file"""
	return data.has("stat_modifiers") and not data["stat_modifiers"].is_empty()

func _is_already_generated(data: Dictionary) -> bool:
	"""Check if this was already generated"""
	return data.get("rarity_applied", false) == true

func _load_generated(data: Dictionary):
	"""Load already-generated equipment"""
	Log.debug("items", "Equipment: Already generated - %s" % display_name)
	rarity = data.get("rarity", "common")
	rarity_applied = true
	damage = data.get("damage", damage)
	armor_value = data.get("armor_value", armor_value)
	
	if "stat_modifiers" in data:
		_load_from_save(data)

func generate_for_floor(floor: int, min_rarity_tier: int = 0):
	"""Generate equipment for specific floor - delegates to managers"""
	base_item_level = floor
	
	# 1. Assign rarity (with optional minimum, or forced)
	rarity = _force_rarity if _force_rarity != "" else rarity_generator.roll_rarity(min_rarity_tier)
	
	# 2. Calculate item level with rarity bonus
	item_level = equipment_scaler.calculate_item_level(floor, rarity)
	
	# 3. Apply rarity modifiers (scaled by ilvl)
	var mods = rarity_generator.generate_modifiers(rarity, item_level)
	stat_modifiers = mods.stat_modifiers
	secondary_modifiers = mods.get("secondary_modifiers", {})
	status_effect_type = mods.status_effect
	status_effect_chance = mods.status_chance
	bonus_damage = mods.bonus_damage
	talent_affixes = TalentManager.roll_gear_talents(rarity, _owner_class())
	
	# 4. Scale base stats
	damage = equipment_scaler.scale_damage(damage, item_level, rarity)
	armor_value = equipment_scaler.scale_armor(armor_value, item_level, rarity)
	value = equipment_scaler.scale_value(value, item_level, rarity)
	
	# 5. Generate name
	var naming_data = {
		"base_name": display_name,
		"rarity": rarity,
		"stat_modifiers": stat_modifiers,
		"secondary_modifiers": secondary_modifiers,
		"status_effect": status_effect_type,
		"type": type
	}
	var names = equipment_namer.generate_name(naming_data)
	display_name = names.full_name
	flavor_text = names.flavor_text
	
	rarity_applied = true
	Log.debug("items", "Equipment: Generated ilvl %d %s (%s)" % [item_level, display_name, rarity])

## The class a talent affix favours: whoever is adventuring now.
func _owner_class() -> String:
	var p = DungeonStateManager.active_player if DungeonStateManager else null
	return String(p.character_class) if p is CharacterData else ""

## "+2 Bastion (Paladin)" lines for tooltips.
func talent_affix_lines() -> Array:
	var out: Array = []
	for a in talent_affixes:
		var parts := String(a.get("node", "")).split("/")
		var nd: Dictionary = TalentManager.data().get("nodes", {}).get(String(a.get("class", "")), {}).get(parts[0], {}).get(parts[1] if parts.size() > 1 else "", {})
		out.append("+%d %s (%s)" % [int(a.get("ranks", 1)), String(nd.get("name", a.get("node", "?"))), String(a.get("class", ""))])
	return out

func _generate_new(data: Dictionary):
	"""Generate fresh equipment"""
	Log.debug("items", "Equipment: Generating new - %s" % display_name)
	
	var floor = data.get("floor_number", item_level)
	var min_rarity = data.get("min_rarity_tier", 0)
	_force_rarity = String(data.get("force_rarity", ""))   # starter kits: always plain
	
	if floor > 1 or min_rarity > 0:
		generate_for_floor(floor, min_rarity)
	else:
		generate_for_floor(1, 0)

# === EQUIPMENT OPERATIONS ===

func can_equip(character: CharacterData) -> bool:
	# armour and shields: anyone can wear them; untrained pieces carry penalties (ArmorTraining)
	if String(type) in ["cloth", "leather", "mail", "plate", "shield"]:
		return true
	if class_restriction.is_empty():
		return true
	return character.character_class in class_restriction

func can_dual_wield(character: CharacterData) -> bool:
	"""Check if character can dual wield this weapon"""
	if not dual_wieldable:
		return false
	if dual_wield_classes.is_empty():
		return true
	return character.character_class in dual_wield_classes

func allows_offhand(character: CharacterData, offhand_item: Equipment) -> bool:
	"""Check if this main hand allows the offhand item"""
	if not blocks_offhand:
		return true
	
	# Check class-specific exceptions (e.g., Paladin + great_shield)
	if offhand_item and not offhand_exceptions.is_empty():
		# Try matching by type first (shield, source, etc)
		if offhand_item.type in offhand_exceptions:
			# For shields, only Paladin can use with two-handed
			if offhand_item.type == "shield" and character.character_class == "Paladin":
				return true
		
		# Also check by key for specific items
		if offhand_item.key in offhand_exceptions:
			if character.character_class == "Paladin":
				return true
	
	return false

## Flat bonuses this item gives while equipped: {stat_name: amount}.
## - `effects` (e.g. {"dodge": 0.03}) for secondary stats
## - attribute_target/attribute_increase pairs (caster off-hands: "+3 intelligence,
##   +5 spell_ward"), scaled by Blacksmith upgrades like damage/armor.
## CharacterData.calculate_secondary_attributes() reads these every time, so they
## can't be lost on recalculation. (Previously `effects` were added onto the stat
## once and wiped by the next recalculation, and attribute_increase was never applied.)
func get_flat_bonuses() -> Dictionary:
	var bonuses := {}
	for stat in effects:
		bonuses[stat] = bonuses.get(stat, 0.0) + float(effects[stat])
	for stat in secondary_modifiers:
		bonuses[String(stat)] = bonuses.get(String(stat), 0.0) + float(secondary_modifiers[stat])
	var targets: Array = attribute_target if attribute_target is Array else ([attribute_target] if attribute_target is String and attribute_target != "" else [])
	var amounts: Array = attribute_increase if attribute_increase is Array else ([attribute_increase] if attribute_increase is int or attribute_increase is float else [])
	var upgrade_mult = 1.0 + UPGRADE_STEP * upgrade_level
	if spell_power_bonus > 0:
		bonuses["spell_power"] = bonuses.get("spell_power", 0.0) + spell_power_bonus * upgrade_mult
	for i in range(min(targets.size(), amounts.size())):
		var stat = String(targets[i]).to_lower()
		if stat == "" or stat == "none":
			continue
		bonuses[stat] = bonuses.get(stat, 0.0) + float(amounts[i]) * upgrade_mult
	return bonuses

## Kept for callers (equip/unequip/load): bonuses are computed in
## calculate_secondary_attributes(), so this just refreshes the character.
func apply_effects(character: CharacterData):
	character.calculate_secondary_attributes()

func remove_effects(character: CharacterData):
	character.calculate_secondary_attributes()

func apply_stat_modifiers(character: CharacterData):
	"""Apply equipment stat bonuses to separate equipment_bonuses dict"""
	for stat in stat_modifiers:
		var stat_name = Skill.AttributeTarget.keys()[stat].to_lower()
		if stat_name in character:
			if not character.equipment_bonuses.has(stat_name):
				character.equipment_bonuses[stat_name] = 0
			character.equipment_bonuses[stat_name] += stat_modifiers[stat]
			Log.debug("items", "[EQUIPMENT] Added +%d to %s (total equipment bonus: %d)" % [
				stat_modifiers[stat],
				stat_name,
				character.equipment_bonuses[stat_name]
			])

func remove_stat_modifiers(character: CharacterData):
	"""Remove equipment stat bonuses from equipment_bonuses dict"""
	for stat in stat_modifiers:
		var stat_name = Skill.AttributeTarget.keys()[stat].to_lower()
		if stat_name in character:
			if character.equipment_bonuses.has(stat_name):
				character.equipment_bonuses[stat_name] -= stat_modifiers[stat]
				Log.debug("items", "[EQUIPMENT] Removed +%d from %s (total equipment bonus: %d)" % [
					stat_modifiers[stat],
					stat_name,
					character.equipment_bonuses[stat_name]
				])

func try_apply_status_effect(target: CharacterData) -> bool:
	if status_effect_type != Skill.StatusEffect.NONE and RandomManager.randf() < status_effect_chance:
		target.apply_status_effect(status_effect_type, 3)
		return true
	return false

# === DISPLAY ===

# === BLACKSMITH UPGRADES ===

func ensure_upgrade_base() -> void:
	if base_damage < 0:
		base_damage = damage
	if base_armor < 0:
		base_armor = armor_value

## Set the upgrade level and recompute damage/armor and the "+N" name.
func set_upgrade_level(level: int) -> void:
	ensure_upgrade_base()
	upgrade_level = max(0, level)
	damage = int(round(base_damage * (1.0 + UPGRADE_STEP * upgrade_level)))
	armor_value = int(round(base_armor * (1.0 + UPGRADE_STEP * upgrade_level)))
	display_name = ("+%d " % upgrade_level if upgrade_level > 0 else "") + get_base_name()

## Display name without any "+N " upgrade prefix.
func get_base_name() -> String:
	var rx = RegEx.new()
	rx.compile("^\\+\\d+ ")
	return rx.sub(display_name, "")

func is_weapon() -> bool:
	return slot in ["main_hand", "off_hand"] and damage > 0

## Fields the save file needs for upgrades (also item_level/value, which
## weren't saved before, so reloaded gear lost its level and price).
func get_upgrade_save_data() -> Dictionary:
	ensure_upgrade_base()
	return {
		"favorite": favorite,
		"upgrade_level": upgrade_level,
		"base_damage": base_damage,
		"base_armor": base_armor,
		"tempered": tempered,
		"enchants": enchants.duplicate(),
		"enchant_fails": enchant_fails,
		"item_level": item_level,
		"value": value
	}

## Restore upgrade fields. Old saves have none: the current stats become the base.
func apply_upgrade_save_data(data: Dictionary) -> void:
	item_level = int(data.get("item_level", item_level))
	favorite = bool(data.get("favorite", false))
	value = int(data.get("value", value))
	base_damage = int(data.get("base_damage", damage))
	base_armor = int(data.get("base_armor", armor_value))
	tempered = int(data.get("tempered", 0))
	enchants = Array(data.get("enchants", []))
	enchant_fails = int(data.get("enchant_fails", 0))
	upgrade_level = int(data.get("upgrade_level", 0))
	if upgrade_level > 0:
		set_upgrade_level(upgrade_level)

func get_rarity_color() -> String:
	return rarity_generator.get_color(rarity)

func get_full_description() -> String:
	"""Generate rich description with all stats"""
	var desc = "[b]%s[/b]\n" % display_name
	
	# QOL: Show slot prominently
	desc += "[color=cyan][b]Slot: %s[/b][/color]\n" % _get_slot_display_name()
	
	desc += "[color=gray]Item Level: %d[/color]\n" % item_level
	if upgrade_level > 0:
		desc += "[color=gold]Upgraded +%d[/color]\n" % upgrade_level
	# lightened like the item lists (ScreenChrome.rarity_color): plain blue is unreadable on the dark panels
	var rc := get_rarity_color()
	desc += "[color=#%s]%s[/color]\n" % [Color(rc).lerp(Color.WHITE, 0.35).to_html(false) if rc != "" else "e6dccb", rarity.capitalize()]
	if not enchants.is_empty():
		desc += "[color=#c77dff]Enchanted: %s[/color]\n" % ", ".join(enchants)
	desc += "\n%s\n" % description
	
	if damage > 0:
		desc += "\n[b]Damage:[/b] %d" % damage
		if bonus_damage > 0:
			desc += " [color=orange](+%d bonus)[/color]" % bonus_damage
		desc += "\n"
	
	if armor_value > 0:
		desc += "[b]Armor:[/b] %d\n" % armor_value
	if spell_power_bonus > 0:
		desc += "[b]Spell power:[/b] +%d\n" % int(round(spell_power_bonus * (1.0 + UPGRADE_STEP * upgrade_level)))
	
	# Physical damage types (data/damage_types.json)
	if is_weapon():
		desc += "[b]Damage type:[/b] %s\n" % DamageTypes.type_name(DamageTypes.weapon_type(self))
	elif slot in DamageTypes.ARMOR_SLOTS:
		var aff = DamageTypes.cfg().get("armor", {}).get(type, {})
		if not aff.is_empty():
			desc += "[color=gray]Full %s set: %s[/color]\n" % [type, DamageTypes.describe(aff)]
	
	# Show equipment type (weapon/armor type)
	if type:
		desc += "[color=gray]Type: %s[/color]\n" % type.capitalize()
	
	if not stat_modifiers.is_empty():
		desc += "\n[color=green][b]Attribute Bonuses:[/b][/color]\n"
		var sorted = []
		for stat in stat_modifiers:
			sorted.append({"stat": stat, "value": stat_modifiers[stat]})
		sorted.sort_custom(func(a, b): return a["value"] > b["value"])
		
		for mod in sorted:
			desc += "  [color=lime]+%d %s[/color]\n" % [
				mod["value"],
				Skill.AttributeTarget.keys()[mod["stat"]].capitalize()
			]
	
	if not secondary_modifiers.is_empty():
		if stat_modifiers.is_empty():
			desc += "\n[color=green][b]Attribute Bonuses:[/b][/color]\n"
		for stat in secondary_modifiers:
			desc += "  [color=lime]+%.1f%% %s[/color]\n" % [float(secondary_modifiers[stat]) * 100.0, rarity_generator.secondary_label(String(stat))]
	for tl in talent_affix_lines():
		desc += "  [color=#ffd479]%s[/color]\n" % tl
	
	if status_effect_type != Skill.StatusEffect.NONE:
		var effect_color = equipment_namer.get_status_color(status_effect_type)
		desc += "\n[color=%s][b]Special Effect:[/b][/color]\n" % effect_color
		desc += "  [color=%s]%.0f%% chance to inflict %s[/color]\n" % [
			effect_color,
			status_effect_chance * 100,
			Skill.StatusEffect.keys()[status_effect_type]
		]
	
	# Show class restrictions if any
	if not class_restriction.is_empty():
		# only the heroes' classes: enemy kinds (Minion, Brute...) share these lists
		var playable: Dictionary = DataRegistry.get_data("classes").get("playable", {})
		var shown: Array = class_restriction.filter(func(c): return playable.is_empty() or playable.has(c))
		if not shown.is_empty():
			desc += "\n[color=yellow]Classes: %s[/color]\n" % ", ".join(shown)
	
	if flavor_text:
		desc += "\n[i][color=gray]%s[/color][/i]\n" % flavor_text
	
	return desc

func _get_slot_display_name() -> String:
	"""Get user-friendly slot name"""
	match slot:
		"main_hand":
			return "Main Hand (Weapon)"
		"off_hand":
			return "Off Hand (Shield/Source)"
		"head":
			return "Head (Helmet)"
		"chest":
			return "Chest (Armor)"
		"hands":
			return "Hands (Gloves)"
		"legs":
			return "Legs (Greaves)"
		"feet":
			return "Feet (Boots)"
		_:
			return slot.capitalize()

# Add this to Equipment.gd _load_base_data() method

func _load_base_data(data: Dictionary):
	"""Load common base properties"""
	id = data.get("id", "")
	display_name = data.get("name", "")
	description = data.get("description", "")
	value = data.get("value", 0)
	damage = data.get("damage", 0)
	armor_value = data.get("armor_value", 0)
	attribute_target = data.get("attribute_target", "")
	attribute_increase = data.get("attribute_increase", 0)
	type = data.get("type", "")
	slot = data.get("slot", "")
	class_restriction = data.get("class_restriction", [])
	effects = data.get("effects", {})
	spell_power_bonus = int(data.get("spell_power", 0))
	inventory_key = data.get("inventory_key", "")
	item_level = data.get("item_level", 1)
	base_item_level = data.get("base_item_level", 1)
	
	# === DUAL WIELD & BLOCKING ===
	dual_wieldable = data.get("dual_wieldable", false)
	dual_wield_classes = data.get("dual_wield_classes", [])
	preferred_slot = data.get("preferred_slot", "main_hand")
	blocks_offhand = data.get("blocks_offhand", type == "two_handed")
	offhand_exceptions = data.get("offhand_exceptions", [])
	
	# === CRITICAL: Always set proficiency key ===
	# Priority: data["key"] > inventory_key > id (cleaned) > derived from name
	key = data.get("key", "")
	
	if key == "":
		# Try inventory_key
		if inventory_key != "" and inventory_key != null:
			key = inventory_key
		# Try id (strip prefixes)
		elif id != "" and id != null:
			key = id.replace("weapon_", "").replace("armor_", "").replace("shield_", "").replace("source_", "")
		else:
			# Last resort: derive from name
			var clean_name = display_name.to_lower().replace(" ", "_")
			# Remove common prefixes/suffixes
			clean_name = clean_name.replace("the_", "").replace("a_", "").replace("an_", "")
			key = clean_name
	
	Log.debug("items", "Equipment: Set proficiency key '%s' for '%s' (id: %s, inv_key: %s)" % [key, display_name, id, inventory_key])
	
	item_type = Item.ItemType.WEAPON if type == "weapon" else Item.ItemType.ARMOR

# Also update _load_from_save to preserve the key
func _load_from_save(data: Dictionary):
	"""Restore from save data"""
	Log.debug("items", "Equipment: Loading from save - %s (ilvl %d)" % [display_name, item_level])
	rarity = data.get("rarity", "common")
	rarity_applied = true
	damage = data.get("damage", damage)
	armor_value = data.get("armor_value", armor_value)
	
	# NEW: Restore the key
	if "key" in data and data["key"] != "":
		key = data["key"]
	
	# Restore modifiers (convert string keys to enum)
	if "stat_modifiers" in data:
		stat_modifiers = {}
		for stat_key in data["stat_modifiers"]:
			if typeof(stat_key) == TYPE_STRING and Skill.AttributeTarget.has(stat_key):
				stat_modifiers[Skill.AttributeTarget[stat_key]] = data["stat_modifiers"][stat_key]
			elif typeof(stat_key) == TYPE_INT:
				stat_modifiers[stat_key] = data["stat_modifiers"][stat_key]
	
	# Restore other properties
	status_effect_chance = data.get("status_effect_chance", 0.0)
	status_effect_type = data.get("status_effect_type", Skill.StatusEffect.NONE)
	bonus_damage = data.get("bonus_damage", 0)
	secondary_modifiers = data.get("secondary_modifiers", {}).duplicate()
	talent_affixes = Array(data.get("talent_affixes", [])).duplicate(true)
	item_prefix = data.get("item_prefix", "")
	item_suffix = data.get("item_suffix", "")
	flavor_text = data.get("flavor_text", "")
	if "name" in data:
		display_name = data["name"]

# Update get_save_data to include key
func get_save_data() -> Dictionary:
	return {
		"id": id,
		"name": display_name,
		"key": key,  # NEW: Save the proficiency key
		"rarity": rarity,
		"rarity_applied": rarity_applied,
		"item_level": item_level,
		"base_item_level": base_item_level,
		"damage": damage,
		"armor_value": armor_value,
		"stat_modifiers": stat_modifiers,
		"status_effect_chance": status_effect_chance,
		"status_effect_type": status_effect_type,
		"bonus_damage": bonus_damage,
		"secondary_modifiers": secondary_modifiers,
		"talent_affixes": talent_affixes,
		"item_prefix": item_prefix,
		"item_suffix": item_suffix,
		"flavor_text": flavor_text
	}

func get_effects_description() -> String:
	"""Get formatted description of equipment effects"""
	if effects.is_empty():
		return ""
	
	var desc = "\n[color=cyan][b]Effects:[/b][/color]\n"
	
	for property_name in effects:
		var value = effects[property_name]
		var display_name = _format_property_name(property_name)
		var color = "lime" if value > 0 else "red"
		var sign = "+" if value > 0 else ""
		
		# Format based on value size (percentages vs flat values)
		if abs(value) < 1.0:
			# Likely a percentage (0.05 = 5%)
			desc += "  [color=%s]%s%.1f%% %s[/color]\n" % [color, sign, value * 100, display_name]
		else:
			# Flat value
			desc += "  [color=%s]%s%.0f %s[/color]\n" % [color, sign, value, display_name]
	
	return desc

func _format_property_name(property_name: String) -> String:
	"""Convert property_name to human-readable format"""
	# Replace underscores with spaces and capitalize words
	return property_name.replace("_", " ").capitalize()
