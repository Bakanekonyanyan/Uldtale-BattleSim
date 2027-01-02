# SaveManager.gd
extends Node

const SAVE_DIR = "user://saves/"
const SAVE_FILE_EXTENSION = ".json"

func _ready():
	create_save_directory()

func create_save_directory():
	if not DirAccess.dir_exists_absolute(SAVE_DIR):
		DirAccess.make_dir_absolute(SAVE_DIR)

func get_save_file_path(character_name: String) -> String:
	return SAVE_DIR + character_name + ".json"

func save_exists(character_name: String) -> bool:
	return FileAccess.file_exists(get_save_file_path(character_name))

## Bump when the save layout changes; add a step to _migrate() for it.
## v1: original (no version key). v2: per-location progress, carry limit, town block.
const SAVE_VERSION := 2

func save_game(player: CharacterData):
	var save_data = {
		"save_version": SAVE_VERSION,
		"name": player.name,
		"race": player.race,
		"character_class": player.character_class,
		"level": player.level,
		"vitality": player.vitality,
		"strength": player.strength,
		"dexterity": player.dexterity,
		"intelligence": player.intelligence,
		"faith": player.faith,
		"mind": player.mind,
		"endurance": player.endurance,
		"arcane": player.arcane,
		"agility": player.agility,
		"fortitude": player.fortitude,
		"max_hp": player.max_hp,
		"current_hp": player.current_hp,
		"max_mp": player.max_mp,
		"current_mp": player.current_mp,
		"currency": player.currency.copper,
		"attack_power_type": player.attack_power_type,
		"spell_power_type": player.spell_power_type,
		"skills": player.skills,
		"skill_levels": player.skill_manager.skill_levels,
		"talents": player.talents.get_save_data() if player.talents else {},
		"equipped_skills": player.equipped_skills,
		"inventory": {},
		"stash": {},
		"equipment": {},
		"xp": player.xp,
		"attribute_points": player.attribute_points,
		"max_floor_unlocked": player.max_floor_unlocked,
		"location_progress": player.location_progress,
		"last_location": player.last_location,
		"carry_limit": player.carry_limit,
		# Alchemist / Blacksmith / Guild state (filled in by later phases)
		"town": WorldShare.save_split(player)   # the world goes to its own file (shared worlds)

	}
	
	# Save inventory - with FIXED stat_modifiers conversion
	for item_key in player.inventory.items:
		var item_data = player.inventory.items[item_key]
		var item = item_data.item
		
		if item is Equipment:
			var equip_save_data = {
				"quantity": item_data.quantity,
				"is_equipment": true,
				"base_id": item.id,
				"name": item.display_name,
				"rarity": item.rarity,
				"rarity_applied": item.rarity_applied,
				"damage": item.damage,
				"armor_value": item.armor_value
			}
			equip_save_data.merge(item.get_upgrade_save_data())
			
			# CRITICAL FIX: Convert enum keys to strings for JSON
			if "stat_modifiers" in item and not item.stat_modifiers.is_empty():
				var converted_mods = {}
				for stat_enum in item.stat_modifiers:
					# Convert enum to string key
					var stat_name = Skill.AttributeTarget.keys()[stat_enum]
					converted_mods[stat_name] = item.stat_modifiers[stat_enum]
				equip_save_data["stat_modifiers"] = converted_mods
			
			if "status_effect_chance" in item:
				equip_save_data["status_effect_chance"] = item.status_effect_chance
			if "status_effect_type" in item:
				equip_save_data["status_effect_type"] = item.status_effect_type
			if "bonus_damage" in item:
				equip_save_data["bonus_damage"] = item.bonus_damage
			if "secondary_modifiers" in item and not item.secondary_modifiers.is_empty():
				equip_save_data["secondary_modifiers"] = item.secondary_modifiers.duplicate()
			if "talent_affixes" in item and not item.talent_affixes.is_empty():
				equip_save_data["talent_affixes"] = item.talent_affixes.duplicate(true)
			if "item_prefix" in item:
				equip_save_data["item_prefix"] = item.item_prefix
			if "item_suffix" in item:
				equip_save_data["item_suffix"] = item.item_suffix
			if "flavor_text" in item:
				equip_save_data["flavor_text"] = item.flavor_text
			
			save_data["inventory"][item_key] = equip_save_data
		else:
			save_data["inventory"][item_key] = {
				"quantity": item_data.quantity,
				"is_equipment": false,
				"favorite": item.favorite
			}
	
	# Save stash - same fix
	for item_key in player.stash.items:
		var item_data = player.stash.items[item_key]
		var item = item_data.item
		
		if item is Equipment:
			var equip_save_data = {
				"quantity": item_data.quantity,
				"is_equipment": true,
				"base_id": item.id,
				"name": item.display_name,
				"rarity": item.rarity,
				"rarity_applied": item.rarity_applied,
				"damage": item.damage,
				"armor_value": item.armor_value
			}
			equip_save_data.merge(item.get_upgrade_save_data())
			
			# CRITICAL FIX: Convert enum keys to strings
			if "stat_modifiers" in item and not item.stat_modifiers.is_empty():
				var converted_mods = {}
				for stat_enum in item.stat_modifiers:
					var stat_name = Skill.AttributeTarget.keys()[stat_enum]
					converted_mods[stat_name] = item.stat_modifiers[stat_enum]
				equip_save_data["stat_modifiers"] = converted_mods
			
			if "status_effect_chance" in item:
				equip_save_data["status_effect_chance"] = item.status_effect_chance
			if "status_effect_type" in item:
				equip_save_data["status_effect_type"] = item.status_effect_type
			if "bonus_damage" in item:
				equip_save_data["bonus_damage"] = item.bonus_damage
			if "secondary_modifiers" in item and not item.secondary_modifiers.is_empty():
				equip_save_data["secondary_modifiers"] = item.secondary_modifiers.duplicate()
			if "talent_affixes" in item and not item.talent_affixes.is_empty():
				equip_save_data["talent_affixes"] = item.talent_affixes.duplicate(true)
			if "item_prefix" in item:
				equip_save_data["item_prefix"] = item.item_prefix
			if "item_suffix" in item:
				equip_save_data["item_suffix"] = item.item_suffix
			if "flavor_text" in item:
				equip_save_data["flavor_text"] = item.flavor_text
			
			save_data["stash"][item_key] = equip_save_data
		else:
			save_data["stash"][item_key] = {
				"quantity": item_data.quantity,
				"is_equipment": false,
				"favorite": item.favorite
			}
	
	# Save equipped items - same fix
	save_data["equipment"] = {}
	for slot in player.equipment:
		if player.equipment[slot]:
			var equipped_item = player.equipment[slot]
			var equip_data = {
				"id": equipped_item.id,
				"name": equipped_item.display_name,
				"rarity": equipped_item.rarity,
				"rarity_applied": equipped_item.rarity_applied,
				"damage": equipped_item.damage,
				"armor_value": equipped_item.armor_value,
				"inventory_key": equipped_item.inventory_key
			}
			equip_data.merge(equipped_item.get_upgrade_save_data())
			
			# CRITICAL FIX: Convert enum keys to strings
			if "stat_modifiers" in equipped_item and not equipped_item.stat_modifiers.is_empty():
				var converted_mods = {}
				for stat_enum in equipped_item.stat_modifiers:
					var stat_name = Skill.AttributeTarget.keys()[stat_enum]
					converted_mods[stat_name] = equipped_item.stat_modifiers[stat_enum]
				equip_data["stat_modifiers"] = converted_mods
			
			if "status_effect_chance" in equipped_item:
				equip_data["status_effect_chance"] = equipped_item.status_effect_chance
			if "status_effect_type" in equipped_item:
				equip_data["status_effect_type"] = equipped_item.status_effect_type
			if "bonus_damage" in equipped_item:
				equip_data["bonus_damage"] = equipped_item.bonus_damage
			if "secondary_modifiers" in equipped_item and not equipped_item.secondary_modifiers.is_empty():
				equip_data["secondary_modifiers"] = equipped_item.secondary_modifiers.duplicate()
			if "talent_affixes" in equipped_item and not equipped_item.talent_affixes.is_empty():
				equip_data["talent_affixes"] = equipped_item.talent_affixes.duplicate(true)
			if "item_prefix" in equipped_item:
				equip_data["item_prefix"] = equipped_item.item_prefix
			if "item_suffix" in equipped_item:
				equip_data["item_suffix"] = equipped_item.item_suffix
			if "flavor_text" in equipped_item:
				equip_data["flavor_text"] = equipped_item.flavor_text
			
			save_data["equipment"][slot] = equip_data
			save_data["proficiency_data"] = player.proficiency_manager.get_save_data()
			
	var file = FileAccess.open(get_save_file_path(player.name), FileAccess.WRITE)
	file.store_string(JSON.stringify(save_data))
	file.close()
	Log.debug("save", "Character saved: ", player.name)

func load_game(character_name: String) -> CharacterData:
	var save_file = get_save_file_path(character_name)
	if not FileAccess.file_exists(save_file):
		Log.debug("save", "Save file does not exist: ", save_file)
		return null

	var file = FileAccess.open(save_file, FileAccess.READ)
	if file == null:
		Log.debug("save", "Error: Could not open file for reading: ", save_file)
		return null

	var json_string = file.get_as_text()
	file.close()

	var save_data = JSON.parse_string(json_string)
	if save_data == null:
		Log.debug("save", "Error: Could not parse save data for character: ", character_name)
		return null

	var player = CharacterData.new()
	player.name = save_data.get("name", "")
	player.race = save_data.get("race", "")
	player.character_class = save_data.get("character_class", "")
	player.level = save_data.get("level", 1)
	player.vitality = save_data.get("vitality", 0)
	player.strength = save_data.get("strength", 0)
	player.dexterity = save_data.get("dexterity", 0)
	player.intelligence = save_data.get("intelligence", 0)
	player.faith = save_data.get("faith", 0)
	player.mind = save_data.get("mind", 0)
	player.endurance = save_data.get("endurance", 0)
	player.arcane = save_data.get("arcane", 0)
	player.agility = save_data.get("agility", 0)
	player.fortitude = save_data.get("fortitude", 0)
	player.max_hp = save_data.get("max_hp", 0)
	player.current_hp = save_data.get("current_hp", 0)
	player.max_mp = save_data.get("max_mp", 0)
	player.current_mp = save_data.get("current_mp", 0)
	player.currency.copper = save_data.get("currency", 0)
	player.attack_power_type = save_data.get("attack_power_type", "strength")
	player.spell_power_type = save_data.get("spell_power_type", "intelligence")
	player.xp = save_data.get("xp", 0)
	player.attribute_points = save_data.get("attribute_points", 0)
	player.max_floor_unlocked = int(save_data.get("max_floor_unlocked", save_data.get("max_floor_cleared", 0)))   # old saves: same value, old name
	_migrate(save_data)
	player.location_progress = save_data.get("location_progress", {})
	player.last_location = save_data.get("last_location", "the_dungeon")
	player.carry_limit = int(save_data.get("carry_limit", 5))
	player.town_state = save_data.get("town", {})
	WorldShare.load_merge(player)   # put the shared world back around the character
	if not player.town_state.has("world"):
		WorldClock.migrate_old_save(player)   # timers were in expeditions before the world clock
	RankManager.apply_perks(player)   # rank perks (carry limit, recipes) for older saves
	player.is_player = true
	
	# Handle skills separately
	if "skills" in save_data and save_data["skills"] is Array:
		player.add_skills(save_data["skills"])
	else:
		Log.debug("save", "Warning: Skills data not found or invalid for character: ", character_name)
	
	if "skill_levels" in save_data and typeof(save_data["skill_levels"]) == TYPE_DICTIONARY:
		player.skill_manager.skill_levels = save_data["skill_levels"]  #  Use skill_manager
		Log.debug("save", "Loaded skill levels: ", player.skill_manager.skill_levels)

	# Handle skills separately - this will now use the loaded skill_levels
	if "skills" in save_data and save_data["skills"] is Array:
		player.add_skills(save_data["skills"])
	else:
		Log.debug("save", "Warning: Skills data not found or invalid")
	
	# Class skills by level (progression.json class_skill_levels): learn any
	# added since the save was made, and take back any the character isn't
	# high enough for yet (an older version of this step gave the whole list
	# on load, ignoring levels). Talents load below and re-grant their own.
	var cls_data = DataRegistry.get_data("classes")
	var class_skills: Array = cls_data.get("playable", {}).get(player.character_class, {}).get("skills", []) if cls_data is Dictionary else []
	var prog = DataRegistry.get_data("progression")
	var at: Array = prog.get("class_skill_levels", [1, 1, 1]) if prog is Dictionary else [1, 1, 1]
	for i in range(class_skills.size()):
		var need := player.class_skill_level(class_skills, i, at)
		if player.level < need and player.skills.has(String(class_skills[i])):
			player.remove_skill(String(class_skills[i]))
	player.learn_class_skills()
	
	# Talents (spent points; unlock their skills) and the battle loadout
	if player.talents:
		player.talents.load_save_data(save_data.get("talents", {}))
	player.set_equipped_skills(save_data.get("equipped_skills", []))
	
	# Handle Proficiencies
	if "proficiency_data" in save_data:
		player.proficiency_manager.load_save_data(save_data["proficiency_data"])
		WeaponArts.check_unlocks(player)   # arts earned before they existed
	
	# Load inventory
	if "inventory" in save_data:
		for item_key in save_data["inventory"]:
			var item_data = save_data["inventory"][item_key]
			
			if item_data.get("is_equipment", false):
				var base_item = ItemManager.get_item(item_data["base_id"])
				if base_item and base_item is Equipment:
					base_item.rarity = item_data.get("rarity", base_item.rarity)
					base_item.rarity_applied = item_data.get("rarity_applied", false)
					base_item.damage = item_data.get("damage", base_item.damage)
					base_item.armor_value = item_data.get("armor_value", base_item.armor_value)
					base_item.inventory_key = item_key
					base_item.apply_upgrade_save_data(item_data)
					
					# CRITICAL FIX: Convert string keys back to enum
					if "stat_modifiers" in item_data:
						base_item.stat_modifiers = {}
						for stat_name in item_data["stat_modifiers"]:
							if Skill.AttributeTarget.has(stat_name):
								var enum_val = Skill.AttributeTarget[stat_name]
								base_item.stat_modifiers[enum_val] = item_data["stat_modifiers"][stat_name]
					
					if "status_effect_chance" in item_data:
						base_item.status_effect_chance = item_data["status_effect_chance"]
					if "status_effect_type" in item_data:
						base_item.status_effect_type = item_data["status_effect_type"]
					if "bonus_damage" in item_data:
						base_item.bonus_damage = item_data["bonus_damage"]
					base_item.secondary_modifiers = item_data.get("secondary_modifiers", {}).duplicate()
					base_item.talent_affixes = Array(item_data.get("talent_affixes", [])).duplicate(true)
					if "item_prefix" in item_data:
						base_item.item_prefix = item_data["item_prefix"]
					if "item_suffix" in item_data:
						base_item.item_suffix = item_data["item_suffix"]
					if "flavor_text" in item_data:
						base_item.flavor_text = item_data["flavor_text"]
					if "name" in item_data:
						base_item.display_name = item_data["name"]
					
					player.inventory.items[item_key] = {
						"item": base_item,
						"quantity": item_data["quantity"]
					}
					Log.debug("save", "Loaded equipment to inventory: ", base_item.display_name, " with stat_modifiers: ", base_item.stat_modifiers)
			else:
				var item = ItemManager.get_item(item_key)
				if item:
					player.inventory.add_item(item, item_data["quantity"])
					item.favorite = bool(item_data.get("favorite", false))
	
	# Load stash - same fix
	if "stash" in save_data:
		for item_key in save_data["stash"]:
			var item_data = save_data["stash"][item_key]
			
			if item_data.get("is_equipment", false):
				var base_item = ItemManager.get_item(item_data["base_id"])
				if base_item and base_item is Equipment:
					base_item.rarity = item_data.get("rarity", base_item.rarity)
					base_item.rarity_applied = item_data.get("rarity_applied", false)
					base_item.damage = item_data.get("damage", base_item.damage)
					base_item.armor_value = item_data.get("armor_value", base_item.armor_value)
					base_item.inventory_key = item_key
					base_item.apply_upgrade_save_data(item_data)
					
					# CRITICAL FIX: Convert string keys back to enum
					if "stat_modifiers" in item_data:
						base_item.stat_modifiers = {}
						for stat_name in item_data["stat_modifiers"]:
							if Skill.AttributeTarget.has(stat_name):
								var enum_val = Skill.AttributeTarget[stat_name]
								base_item.stat_modifiers[enum_val] = item_data["stat_modifiers"][stat_name]
					
					if "status_effect_chance" in item_data:
						base_item.status_effect_chance = item_data["status_effect_chance"]
					if "status_effect_type" in item_data:
						base_item.status_effect_type = item_data["status_effect_type"]
					if "bonus_damage" in item_data:
						base_item.bonus_damage = item_data["bonus_damage"]
					base_item.secondary_modifiers = item_data.get("secondary_modifiers", {}).duplicate()
					base_item.talent_affixes = Array(item_data.get("talent_affixes", [])).duplicate(true)
					if "item_prefix" in item_data:
						base_item.item_prefix = item_data["item_prefix"]
					if "item_suffix" in item_data:
						base_item.item_suffix = item_data["item_suffix"]
					if "flavor_text" in item_data:
						base_item.flavor_text = item_data["flavor_text"]
					if "name" in item_data:
						base_item.display_name = item_data["name"]
					
					player.stash.items[item_key] = {
						"item": base_item,
						"quantity": item_data["quantity"]
					}
					Log.debug("save", "Loaded equipment to stash: ", base_item.display_name)
			else:
				var item = ItemManager.get_item(item_key)
				if item:
					player.stash.add_item(item, item_data["quantity"])
					item.favorite = bool(item_data.get("favorite", false))
	
	# Load equipped items - same fix
	if "equipment" in save_data:
		for slot in save_data["equipment"]:
			var equip_data = save_data["equipment"][slot]
			if typeof(equip_data) == TYPE_DICTIONARY:
				var item = ItemManager.get_item(equip_data["id"])
				if item and item is Equipment:
					item.rarity = equip_data.get("rarity", item.rarity)
					item.rarity_applied = equip_data.get("rarity_applied", false)
					item.damage = equip_data.get("damage", item.damage)
					item.armor_value = equip_data.get("armor_value", item.armor_value)
					item.inventory_key = equip_data.get("inventory_key", item.id)
					item.apply_upgrade_save_data(equip_data)
					
					# CRITICAL FIX: Convert string keys back to enum
					if "stat_modifiers" in equip_data:
						item.stat_modifiers = {}
						for stat_name in equip_data["stat_modifiers"]:
							if Skill.AttributeTarget.has(stat_name):
								var enum_val = Skill.AttributeTarget[stat_name]
								item.stat_modifiers[enum_val] = equip_data["stat_modifiers"][stat_name]
					
					if "status_effect_chance" in equip_data:
						item.status_effect_chance = equip_data["status_effect_chance"]
					if "status_effect_type" in equip_data:
						item.status_effect_type = equip_data["status_effect_type"]
					if "bonus_damage" in equip_data:
						item.bonus_damage = equip_data["bonus_damage"]
					item.secondary_modifiers = equip_data.get("secondary_modifiers", {}).duplicate()
					item.talent_affixes = Array(equip_data.get("talent_affixes", [])).duplicate(true)
					if "item_prefix" in equip_data:
						item.item_prefix = equip_data["item_prefix"]
					if "item_suffix" in equip_data:
						item.item_suffix = equip_data["item_suffix"]
					if "flavor_text" in equip_data:
						item.flavor_text = equip_data["flavor_text"]
					if "name" in equip_data:
						item.display_name = equip_data["name"]
					
					player.equipment[slot] = item
					item.apply_effects(player)
					if item.has_method("apply_stat_modifiers"):
						item.apply_stat_modifiers(player)
					Log.debug("save", "Loaded equipped item: ", item.display_name, " with stat_modifiers: ", item.stat_modifiers)
	
	Log.debug("save", "Loaded inventory items: ", player.inventory.items.keys())
	Log.debug("save", "Loaded stash items: ", player.stash.items.keys())
	
	# Consumables over the carry limit live in the stash (also migrates old saves)
	var moved = player.enforce_carry_limit()
	if moved > 0:
		Log.debug("save", "SaveManager: moved %d consumables over the carry limit to the stash" % moved)
	
	#  ADD THIS AFTER ALL CHARACTER DATA IS LOADED:
	# Initialize elemental resistances if not already present
	if player.elemental_resistances == null:
		player.elemental_resistances = ElementalResistanceManager.new(player)
	
	# Initialize racial elementals (this will populate the elemental data)
	if player.race != "":
		player.initialize_racial_elementals(true)
	
	# Recalculate stats to ensure everything is up to date
	StarterKits.grant_existing(player)   # characters from before starter kits: once, empty slots only
	Packs.sync(player)   # the pack's limit comes from data + your backpack (old saves were 30)
	player.calculate_secondary_attributes()
	
	return player

## Upgrade older save dictionaries in place to the current layout.
func _migrate(save_data: Dictionary) -> void:
	var version = int(save_data.get("save_version", 1))
	if version < 2:
		# v1 had a single progress number from the (then only) mixed dungeon
		var old_max = max(1, int(save_data.get("max_floor_cleared", 1)))
		save_data["location_progress"] = {"the_dungeon": old_max}
		Log.debug("save", "SaveManager: migrated v1 save (floor %d -> The Dungeon)" % old_max)
	save_data["save_version"] = SAVE_VERSION

func get_all_characters() -> Array:
	var characters = []
	var dir = DirAccess.open(SAVE_DIR)
	if dir:
		dir.list_dir_begin()
		var file_name = dir.get_next()
		while file_name != "":
			if not dir.current_is_dir() and file_name.ends_with(".json"):
				var character = load_game(file_name.get_basename())
				if character:
					#  ENSURE ELEMENTAL SYSTEM IS INITIALIZED
					if character.elemental_resistances == null:
						character.elemental_resistances = ElementalResistanceManager.new(character)
				
					if character.race != "":
						character.initialize_racial_elementals(true)
						
					characters.append(character)
			file_name = dir.get_next()
	return characters

func delete_character(character_name: String):
	var file_name = SAVE_DIR + character_name + ".json"
	if FileAccess.file_exists(file_name):
		# leave the shared world's register (a world no one lives in is removed)
		var mine = _read_town(character_name)
		var others: Array = []
		for f in DirAccess.get_files_at(SAVE_DIR):
			if f.ends_with(".json") and f.get_basename() != character_name:
				others.append(_read_town(f.get_basename()))
		WorldShare.on_delete(mine, character_name, others)
		var dir = DirAccess.open(SAVE_DIR)
		if dir:
			dir.remove(file_name)
			Log.debug("save", "Character deleted: ", character_name)
	else:
		Log.debug("save", "Character file not found: ", character_name)

# === EQUIPMENT <-> SAVE DICT (shared helpers; used by the Guild's Lost & Found) ===

func equipment_to_save(item: Equipment) -> Dictionary:
	var d = {
		"base_id": item.id, "name": item.display_name, "rarity": item.rarity, "rarity_applied": item.rarity_applied,
		"damage": item.damage, "armor_value": item.armor_value,
		"status_effect_chance": item.status_effect_chance, "status_effect_type": item.status_effect_type,
		"bonus_damage": item.bonus_damage, "item_prefix": item.item_prefix, "item_suffix": item.item_suffix,
		"flavor_text": item.flavor_text,
	}
	d.merge(item.get_upgrade_save_data())
	var mods = {}
	for stat_enum in item.stat_modifiers:
		mods[Skill.AttributeTarget.keys()[stat_enum]] = item.stat_modifiers[stat_enum]
	d["stat_modifiers"] = mods
	if not item.secondary_modifiers.is_empty():
		d["secondary_modifiers"] = item.secondary_modifiers.duplicate()
	if not item.talent_affixes.is_empty():
		d["talent_affixes"] = item.talent_affixes.duplicate(true)
	return d

func equipment_from_save(d: Dictionary) -> Equipment:
	var item = ItemManager.get_item(String(d.get("base_id", "")))
	if not (item is Equipment):
		return null
	item.rarity = d.get("rarity", item.rarity)
	item.rarity_applied = d.get("rarity_applied", false)
	item.damage = d.get("damage", item.damage)
	item.armor_value = d.get("armor_value", item.armor_value)
	item.apply_upgrade_save_data(d)
	item.stat_modifiers = {}
	for stat_name in d.get("stat_modifiers", {}):
		if Skill.AttributeTarget.has(stat_name):
			item.stat_modifiers[Skill.AttributeTarget[stat_name]] = d["stat_modifiers"][stat_name]
	item.secondary_modifiers = d.get("secondary_modifiers", {}).duplicate()
	item.talent_affixes = Array(d.get("talent_affixes", [])).duplicate(true)
	for k in ["status_effect_chance", "status_effect_type", "bonus_damage", "item_prefix", "item_suffix", "flavor_text"]:
		if d.has(k):
			item.set(k, d[k])
	if d.has("name"):
		item.display_name = d["name"]
	return item

## The raw "town" part of a save (no world merged in).
func _read_town(character_name: String) -> Dictionary:
	var p = get_save_file_path(character_name)
	if not FileAccess.file_exists(p):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(p))
	return d.get("town", {}) if d is Dictionary else {}
