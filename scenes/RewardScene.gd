# RewardScene.gd - REFACTORED - COMPLETE
# Uses RewardsManager for state, maintains all original functionality

extends Control

var rewards: Dictionary = {}
var player_character: CharacterData
var is_boss_fight: bool = false
var current_floor: int = 1
var current_wave: int = 1
var max_floor: int = 25
var xp_gained: int = 0
var dungeon_description: String = ""
var collected_items: Dictionary = {}
var auto_rewards_given: bool = false

@onready var reward_label: RichTextLabel = $UI/RewardLabel
@onready var continue_button: Button = $UI/ContinueButton
@onready var quit_button: Button = $UI/QuitButton
@onready var next_floor_button: Button = $UI/NextFloorButton
@onready var equip_button = $UI/EquipmentButton
@onready var use_consumable_button = $UI/InventoryButton
@onready var reward_items_list: ItemList = $UI/CollectionContainer/RewardItemsList
@onready var item_info_label: RichTextLabel = $UI/CollectionContainer/ItemInfoLabel
@onready var accept_button: Button = $UI/CollectionContainer/ButtonContainer/AcceptButton
@onready var accept_all_button: Button = $UI/CollectionContainer/ButtonContainer/AcceptAllButton
@onready var dispose_button: Button = $UI/CollectionContainer/ButtonContainer/DisposeButton
@onready var dispose_all_button: Button = $UI/CollectionContainer/ButtonContainer/DisposeAllButton
@onready var auto_rewards_label: RichTextLabel = $UI/AutoRewardsLabel
@onready var collection_container: Control = $UI/CollectionContainer

func _ready():
	Log.debug("reward", "RewardScene: _ready called")
	
	# Restore saved state from RewardsManager
	var saved_state = RewardsManager.get_saved_state()
	if not saved_state.is_empty():
		Log.debug("reward", "RewardScene: Restoring saved state from RewardsManager")
		rewards = saved_state.get("rewards", {})
		xp_gained = saved_state.get("xp_gained", 0)
		collected_items = saved_state.get("collected_items", {})
		auto_rewards_given = saved_state.get("auto_rewards_given", false)
		is_boss_fight = saved_state.get("is_boss_fight", false)
		current_floor = saved_state.get("current_floor", 1)
		current_wave = saved_state.get("current_wave", 1)
		max_floor = saved_state.get("max_floor", 25)
	
	_apply_chrome()
	setup_ui_signals()
	update_button_visibility()

var chrome: ScreenChrome
var camp_text: RichTextLabel
var camp_lines: Array = []   # picked once, so they don't change on every refresh

func _apply_chrome():
	# No single "back": the way out is Continue / Next Floor / Back to Town.
	chrome = ScreenChrome.attach(self, "Victory")
	ScreenChrome.place(auto_rewards_label, Rect2(32, 72, 524, 120))
	reward_label.visible = false
	$UI/ActionLabel.visible = false
	var loot_caption = $UI/CollectionContainer/CollectionLabel
	loot_caption.text = "Loot to Collect"
	ScreenChrome.place(loot_caption, Rect2(32, 204, 300, 24))
	ScreenChrome.place(reward_items_list, Rect2(32, 232, 300, 392))
	ScreenChrome.place($UI/CollectionContainer/ButtonContainer, Rect2(348, 232, 208, 196))
	ScreenChrome.place(item_info_label, Rect2(572, 72, 372, 300))
	# around the fire: the rest, and a word from the party
	var camp_panel := Panel.new()
	ScreenChrome.place(camp_panel, Rect2(572, 388, 372, 236))
	$UI.add_child(camp_panel)
	camp_text = RichTextLabel.new()
	camp_text.bbcode_enabled = true
	ScreenChrome.place(camp_text, Rect2(12, 10, 348, 216))
	camp_panel.add_child(camp_text)
	ScreenChrome.place(use_consumable_button, Rect2(968, 72, 200, 44))
	ScreenChrome.place(equip_button, Rect2(968, 124, 200, 44))
	var progress = $UI/ProgressLabel
	progress.text = "Onward"
	progress.add_theme_color_override("font_color", ScreenChrome.MUTED)
	ScreenChrome.place(progress, Rect2(968, 196, 200, 24))
	ScreenChrome.place(continue_button, Rect2(968, 224, 200, 48))
	ScreenChrome.place(next_floor_button, Rect2(968, 280, 200, 48))
	ScreenChrome.place(quit_button, ScreenChrome.BACK_RECT)
	if has_node("UI/AcceptRewardButton"):
		$UI/AcceptRewardButton.visible = false

func setup_ui_signals():
	if continue_button:
		continue_button.pressed.connect(_on_continue_pressed)
	if quit_button:
		quit_button.pressed.connect(_on_quit_pressed)
	if next_floor_button:
		next_floor_button.pressed.connect(_on_next_floor_pressed)
	if equip_button:
		equip_button.pressed.connect(_on_equip_pressed)
	if use_consumable_button:
		use_consumable_button.pressed.connect(_on_use_consumable_pressed)
	if reward_items_list:
		reward_items_list.item_selected.connect(_on_item_selected)
		reward_items_list.item_clicked.connect(_on_item_clicked)
	if accept_button:
		accept_button.pressed.connect(_on_accept_selected_pressed)
	if accept_all_button:
		accept_all_button.pressed.connect(_on_accept_all_pressed)
	if dispose_button:
		dispose_button.pressed.connect(_on_dispose_selected_pressed)
	if dispose_all_button:
		dispose_all_button.pressed.connect(_on_dispose_all_pressed)

# === SETTERS ===
func set_rewards(new_rewards: Dictionary):
	rewards = new_rewards

func set_xp_gained(xp: int):
	xp_gained = xp

func set_dungeon_info(boss_fight: bool, wave: int, floor: int, max_floor_val: int, description: String = ""):
	is_boss_fight = boss_fight
	current_wave = wave
	current_floor = floor
	max_floor = max_floor_val
	dungeon_description = description

func set_player_character(character: CharacterData):
	player_character = character

func initialize_display():
	Log.debug("reward", "RewardScene: initialize_display called")
	display_rewards()
	update_button_visibility()
	_check_and_auto_collect()

func _check_and_auto_collect():
	if not _has_collectable_items() and not auto_rewards_given:
		await _add_auto_rewards()
		display_rewards()

func _has_collectable_items() -> bool:
	for item_id in rewards:
		if item_id not in ["currency", "xp", "equipment_instances"]:
			return true
	if rewards.has("equipment_instances") and rewards["equipment_instances"].size() > 0:
		return true
	return false

# === DISPLAY ===
func display_rewards():
	if not player_character:
		return
	if chrome:
		chrome.set_title("Floor %d Cleared" % current_floor if is_boss_fight else "A Breather")
	if camp_text:
		camp_text.text = _camp_text()
	
	# Auto-rewards label
	if auto_rewards_label:
		var auto_text = "[b][color=#dfa226]Rewards[/color][/b]\n"
		if xp_gained > 0:
			auto_text += "[color=#88FF88]+%d XP[/color]\n" % xp_gained
		if rewards.has("currency"):
			auto_text += "[color=#FFD700]+%d Gold[/color]\n" % rewards["currency"]
		if RewardsManager.last_party_share > 0:
			auto_text += "[color=#b8c0ff]Party's share: %s[/color]\n" % Currency.format_copper(RewardsManager.last_party_share)
		for line in RewardsManager.last_ally_levels:
			auto_text += "[color=#9fd18b]%s[/color]\n" % line
		RewardsManager.last_ally_levels = []
		if RewardsManager.last_momentum_bonus > 0.0:
			auto_text += "[color=#FF9944]Momentum bonus: +%d%% gold and items[/color]\n" % int(round(RewardsManager.last_momentum_bonus * 100))
		if auto_rewards_given:
			auto_text += "\n[color=#66DD66][i]Collected[/i][/color]"
		else:
			auto_text += "\n[color=#FFAA44][i]Will be collected when you proceed[/i][/color]"
		auto_rewards_label.bbcode_enabled = true
		auto_rewards_label.text = auto_text
	
	# Collection list
	var has_collectable = _has_collectable_items()
	if collection_container:
		collection_container.visible = has_collectable
	
	if not has_collectable:
		return
	
	if reward_items_list:
		reward_items_list.clear()
		
		# Add consumables/materials
		for item_id in rewards:
			if item_id in ["currency", "xp", "equipment_instances"]:
				continue
			
			var is_collected = collected_items.has(item_id)
			var item = ItemManager.get_item(item_id)
			if item:
				var display_text = ScreenChrome.item_row(item, rewards[item_id])
				if is_collected:
					display_text += "  (collected)"
				
				reward_items_list.add_item(display_text)
				var idx = reward_items_list.get_item_count() - 1
				
				if is_collected:
					reward_items_list.set_item_custom_fg_color(idx, Color(0.5, 0.5, 0.5))
					reward_items_list.set_item_disabled(idx, true)
				
				reward_items_list.set_item_metadata(idx, {
					"type": "consumable",
					"id": item_id,
					"item": item,
					"quantity": rewards[item_id],
					"collected": is_collected
				})
		
		# Add equipment
		if rewards.has("equipment_instances"):
			for i in range(rewards["equipment_instances"].size()):
				var equip_key = "equip_%d" % i
				var is_collected = collected_items.has(equip_key)
				var equipment = rewards["equipment_instances"][i]
				
				if equipment is Equipment:
					var display_text = ScreenChrome.item_row(equipment)
					if is_collected:
						display_text += "  (collected)"
					
					reward_items_list.add_item(display_text)
					var idx = reward_items_list.get_item_count() - 1
					
					if is_collected:
						reward_items_list.set_item_custom_fg_color(idx, Color(0.5, 0.5, 0.5))
						reward_items_list.set_item_disabled(idx, true)
					else:
						reward_items_list.set_item_custom_fg_color(idx, ScreenChrome.rarity_color(equipment))
					
					reward_items_list.set_item_metadata(idx, {
						"type": "equipment",
						"key": equip_key,
						"item": equipment,
						"collected": is_collected
					})
	
	# Reset button states - START ENABLED
	if accept_button:
		accept_button.disabled = true  # Disabled until selection
	if dispose_button:
		dispose_button.disabled = true
	if accept_all_button:
		accept_all_button.disabled = _all_items_collected()
	if dispose_all_button:
		dispose_all_button.disabled = _all_items_collected()

func update_button_visibility():
	if DungeonStateManager.exploring:
		chrome.set_title("Campfire")
		if continue_button:
			continue_button.visible = true
			continue_button.text = "Back to the Map"
		if next_floor_button:
			next_floor_button.visible = false
		return
	if continue_button:
		continue_button.visible = not is_boss_fight
	if next_floor_button:
		next_floor_button.visible = is_boss_fight and current_floor < max_floor
		# Adventurer rank caps how deep you may go (RankManager)
		if next_floor_button.visible and player_character and RankManager.is_floor_capped(player_character, current_floor + 1):
			next_floor_button.disabled = true
			next_floor_button.text = "Rank %s: floor %d max" % [RankManager.get_rank(player_character), RankManager.floor_cap(player_character)]
			next_floor_button.tooltip_text = "Get promoted at the Adventurers' Guild to go deeper."

# === ITEM SELECTION ===
func _on_item_selected(index: int):
	var metadata = reward_items_list.get_item_metadata(index)
	if not metadata:
		return
	
	var is_collected = metadata.get("collected", false)
	
	# Enable/disable buttons based on collection status
	if accept_button:
		accept_button.disabled = is_collected
	if dispose_button:
		dispose_button.disabled = is_collected

func _on_item_clicked(index: int, at_position: Vector2, mouse_button_index: int):
	if not item_info_label:
		return
	
	var metadata = reward_items_list.get_item_metadata(index)
	if not metadata:
		return
	
	var info_text = ""
	var item = metadata["item"]
	
	# `item` is an Item / Equipment resource (not a Dictionary: .has() doesn't exist on it)
	if item is Equipment:
		info_text = item.get_full_description()
	elif item is Item:
		info_text = "[b]%s[/b]\n%s\n\nQuantity: %d" % [item.display_name, item.description, int(metadata.get("quantity", 1))]
	
	if metadata.get("collected", false):
		info_text += "\n[color=green]COLLECTED[/color]"
	
	item_info_label.bbcode_enabled = true
	item_info_label.text = info_text

# === COLLECTION ACTIONS ===
func _on_accept_selected_pressed():
	var selected = reward_items_list.get_selected_items()
	if selected.is_empty():
		return
	
	var index = selected[0]
	var metadata = reward_items_list.get_item_metadata(index)
	
	if metadata.get("collected", false):
		return
	
	if metadata["type"] == "consumable":
		var item = metadata["item"]
		var quantity = metadata["quantity"]
		player_character.add_to_pack(item, quantity, true)  # over the carry limit -> stash; over the pack -> Overburdened
		collected_items[metadata["id"]] = true
	elif metadata["type"] == "equipment":
		var equipment = metadata["item"]
		player_character.inventory.add_item(equipment, 1, true)
		collected_items[metadata["key"]] = true
	
	_save_state()
	display_rewards()
	if item_info_label:
		item_info_label.text = "[center][color=#888888][i]Select an item[/i][/color][/center]" + _burden_note()

## Loot over the pack's limit is carried, not lost - but say what it costs.
func _burden_note() -> String:
	var ob := Packs.describe(player_character)
	if ob == "":
		return ""
	player_character.calculate_secondary_attributes()
	return "\n\n[center][color=#FF6B6B]%s[/color]\n[color=#a89cb0]Stash or sell to lighten the load, or buy a bigger pack at the shop.[/color][/center]" % ob

func _on_accept_all_pressed():
	for item_id in rewards:
		if item_id in ["currency", "xp", "equipment_instances"]:
			continue
		if not collected_items.has(item_id):
			var item = ItemManager.get_item(item_id)
			if item:
				player_character.add_to_pack(item, rewards[item_id], true)
				collected_items[item_id] = true
	
	if rewards.has("equipment_instances"):
		for i in range(rewards["equipment_instances"].size()):
			var equip_key = "equip_%d" % i
			if not collected_items.has(equip_key):
				var equipment = rewards["equipment_instances"][i]
				if equipment is Equipment:
					player_character.inventory.add_item(equipment, 1, true)
					collected_items[equip_key] = true
	
	_save_state()
	display_rewards()
	if item_info_label:
		item_info_label.text = "[center][color=#66FF66][b]All collected![/b][/color][/center]" + _burden_note()

func _on_dispose_selected_pressed():
	var selected = reward_items_list.get_selected_items()
	if selected.is_empty():
		return
	
	var index = selected[0]
	var metadata = reward_items_list.get_item_metadata(index)
	
	if metadata.get("collected", false):
		return
	
	if metadata["type"] == "consumable":
		collected_items[metadata["id"]] = true
	elif metadata["type"] == "equipment":
		collected_items[metadata["key"]] = true
	
	_save_state()
	display_rewards()

func _on_dispose_all_pressed():
	for item_id in rewards:
		if item_id in ["currency", "xp", "equipment_instances"]:
			continue
		collected_items[item_id] = true
	
	if rewards.has("equipment_instances"):
		for i in range(rewards["equipment_instances"].size()):
			collected_items["equip_%d" % i] = true
	
	_save_state()
	display_rewards()

# === NAVIGATION ===
func _on_continue_pressed():
	if not _all_items_collected():
		_show_collection_prompt("continue")
		return
	
	await _add_auto_rewards()
	_cleanup_and_continue()

func _on_next_floor_pressed():
	if not _all_items_collected():
		_show_collection_prompt("advance to the next floor")
		return
	
	await _add_auto_rewards()
	_cleanup_and_next_floor()

func _on_quit_pressed():
	if not _all_items_collected():
		_on_accept_all_pressed()
	
	await _add_auto_rewards()
	_cleanup()
	SaveManager.save_game(player_character)
	SceneManager.change_to_town(player_character)

func _on_equip_pressed():
	_save_state()
	SceneManager.change_to_equipment(player_character)

func _on_use_consumable_pressed():
	_save_state()
	SceneManager.change_to_inventory(player_character)

# === HELPERS ===
func _all_items_collected() -> bool:
	if not _has_collectable_items():
		return true
	
	for item_id in rewards:
		if item_id not in ["currency", "xp", "equipment_instances"]:
			if not collected_items.has(item_id):
				return false
	
	if rewards.has("equipment_instances"):
		for i in range(rewards["equipment_instances"].size()):
			if not collected_items.has("equip_%d" % i):
				return false
	
	return true

## Gold and XP. A level-up shows the level-up screen first (the Breather path
## never did - only Press On, inside the battle, showed it).
func _add_auto_rewards():
	if auto_rewards_given:
		return
	auto_rewards_given = true
	
	if rewards.has("currency"):
		player_character.currency.add(rewards["currency"])
	
	if xp_gained > 0:
		var level_before = player_character.level
		player_character.gain_xp(xp_gained)
		if player_character.level > level_before:
			await _show_level_up()

func _show_level_up() -> void:
	var layer = CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	var scene = load("res://scenes/LevelUpScene.tscn").instantiate()
	layer.add_child(scene)
	scene.setup(player_character)
	await scene.level_up_complete
	layer.queue_free()
	SaveManager.save_game(player_character)

func _save_state():
	RewardsManager.save_state(rewards, xp_gained, _all_items_collected(), collected_items, auto_rewards_given)
	SaveManager.save_game(player_character)

func _cleanup():
	rewards.clear()
	collected_items.clear()
	auto_rewards_given = false
	RewardsManager.clear_saved_state()

func _cleanup_and_continue():
	_cleanup()
	SaveManager.save_game(player_character)
	
	player_character.current_hp = player_character.max_hp
	PartyManager.restore_allies()
	player_character.current_mp = player_character.max_mp
	player_character.current_sp = player_character.max_sp
	player_character.status_manager.clear_all_effects()
	
	if DungeonStateManager.exploring:
		SceneManager.return_to_explore(player_character)
		return
	
	if DungeonStateManager.is_boss_fight:
		if not DungeonStateManager.advance_floor():
			SceneManager.change_to_town(player_character)
			return
		
		SceneManager.enter_dungeon_scene(player_character)
	else:
		var battle_data = DungeonStateManager.advance_wave()
		SceneManager.start_battle(battle_data)

func _cleanup_and_next_floor():
	_cleanup()
	SaveManager.save_game(player_character)
	
	# Reset player state
	player_character.current_hp = player_character.max_hp
	PartyManager.restore_allies()
	player_character.current_mp = player_character.max_mp
	player_character.current_sp = player_character.max_sp
	player_character.status_manager.clear_all_effects()
	
	if not DungeonStateManager.advance_floor():
		SceneManager.change_to_town(player_character)
		return
	
	# Generate battle data and go DIRECTLY to battle
	var battle_data = DungeonStateManager.advance_wave()
	SceneManager.start_battle(battle_data)

func _show_collection_prompt(action: String):
	UiKit.info(self, "Items Remaining", "You must collect or dispose of all items before you can %s!" % action, 420)

## The rest, the party's condition, and a line or two from companions.
func _camp_text() -> String:
	var c = player_character
	var t = "[b][color=#dfa226]Around the fire[/color][/b]\n"
	t += "[color=#a89cb0]You rest: HP, MP and SP are restored when you move on.[/color]\n\n"
	t += "%s  HP %d/%d\n" % [c.name, c.current_hp, c.max_hp]
	var members = PartyManager.members(c)
	if camp_lines.is_empty():
		for n in members:
			var l = PersonalityManager.say(n, "breather", c)
			if l != "":
				camp_lines.append(l)
		camp_lines.shuffle()
		camp_lines = camp_lines.slice(0, 2)
	for n in members:
		t += "%s  [color=#a89cb0]%s[/color]\n" % [String(n.name), PersonalityManager.archetype_name(n)]
	if not camp_lines.is_empty():
		t += "\n"
		for l in camp_lines:
			t += "[i]%s[/i]\n" % l
	elif members.is_empty():
		t += "\n[i][color=#a89cb0]The fire crackles. It's quiet, alone.[/color][/i]\n"
	if DungeonStateManager.exploring:
		t += "\n[color=#a89cb0]%s[/color]" % MapManager.completion_text(c, DungeonStateManager.current_location, DungeonStateManager.current_floor, false)
		return t
	var next = "floor %d" % (current_floor + 1) if is_boss_fight else ("the floor's boss" if current_wave >= DungeonStateManager.waves_per_floor else "wave %d" % (current_wave + 1))
	t += "\n[color=#a89cb0]Next: %s.[/color]" % next
	return t
