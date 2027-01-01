# SceneManager.gd - REFACTORED
# Unified navigation system with consistent patterns

extends Node

# ===== NAVIGATION TYPES =====
enum TransitionType {
	REPLACE,  # Replace current scene
	PUSH,     # Save current, navigate to new
	POP       # Return to previous
}

enum ScenePath {
	MAIN_MENU,
	CHARACTER_SELECT,
	TOWN,
	SHOP,
	EQUIPMENT,
	STATUS,
	INVENTORY,
	STASH,
	ARENA_LOBBY,
	DUNGEON,
	BATTLE,
	REWARDS,
	ALCHEMIST,
	BLACKSMITH,
	ENCHANTER,
	GUILD,
	TALENTS,
	DEFEAT,
	TAVERN,
	CHARACTER_CREATION,
	EXPLORE,
	COMPANIONS
}

# Scene path lookup
const SCENE_PATHS = {
	ScenePath.MAIN_MENU: "res://scenes/ui/MainMenu.tscn",
	ScenePath.CHARACTER_SELECT: "res://scenes/ui/CharacterSelection.tscn",
	ScenePath.TOWN: "res://scenes/TownScene.tscn",
	ScenePath.SHOP: "res://scenes/ShopScene.tscn",
	ScenePath.EQUIPMENT: "res://scenes/EquipmentScene.tscn",
	ScenePath.STATUS: "res://scenes/StatusScene.tscn",
	ScenePath.INVENTORY: "res://scenes/InventoryScene.tscn",
	ScenePath.STASH: "res://scenes/StashScene.tscn",
	ScenePath.ARENA_LOBBY: "res://scenes/arena/ArenaLobby.tscn",
	ScenePath.DUNGEON: "res://scenes/DungeonScene.tscn",
	ScenePath.BATTLE: "res://scenes/battle/Battle.tscn",
	ScenePath.REWARDS: "res://scenes/RewardScene.tscn",
	ScenePath.ALCHEMIST: "res://scenes/town/AlchemistScene.tscn",
	ScenePath.BLACKSMITH: "res://scenes/town/BlacksmithScene.tscn",
	ScenePath.ENCHANTER: "res://scenes/town/EnchanterScene.tscn",
	ScenePath.GUILD: "res://scenes/town/GuildScene.tscn",
	ScenePath.TALENTS: "res://scenes/town/TalentScene.tscn",
	ScenePath.COMPANIONS: "res://scenes/CompanionsScene.tscn",
	ScenePath.DEFEAT: "res://scenes/town/DefeatScene.tscn",
	ScenePath.TAVERN: "res://scenes/town/TavernScene.tscn",
	ScenePath.CHARACTER_CREATION: "res://scenes/ui/CharacterCreation.tscn",
	ScenePath.EXPLORE: "res://scenes/explore/ExploreScene.tscn"
}

# ===== STATE =====
var current_scene: Node = null
var scene_stack: Array[Dictionary] = []

# ===== INIT =====
func _ready() -> void:
	var root = get_tree().root
	current_scene = root.get_child(root.get_child_count() - 1)
	Log.debug("scenes", "SceneManager: Initialized with scene: %s" % current_scene.name)

# ===== CORE NAVIGATION API =====

func navigate(scene: ScenePath, transition: TransitionType = TransitionType.REPLACE, character: CharacterData = null, data: Dictionary = {}) -> void:
	"""
	Unified navigation method
	
	Examples:
	  navigate(ScenePath.TOWN, TransitionType.REPLACE, player)
	  navigate(ScenePath.SHOP, TransitionType.PUSH, player)
	  navigate(ScenePath.MAIN_MENU, TransitionType.POP)
	"""
	var path = SCENE_PATHS.get(scene, "")
	if path.is_empty():
		push_error("SceneManager: Invalid scene enum: %d" % scene)
		return
	
	match transition:
		TransitionType.REPLACE:
			_navigate_replace(path, character, data)
		TransitionType.PUSH:
			_navigate_push(path, character, data)
		TransitionType.POP:
			_navigate_pop()

# ===== INTERNAL TRANSITION LOGIC =====

func _navigate_replace(path: String, character: CharacterData, data: Dictionary) -> void:
	"""Replace current scene. The back-stack only tracks PUSH/POP pairs, so a
	REPLACE starts it over (screens left via change_to_town used to pile up)."""
	scene_stack.clear()
	if character:
		SaveManager.save_game(character)
	
	call_deferred("_deferred_load", path, character, data)

func _navigate_push(path: String, character: CharacterData, data: Dictionary) -> void:
	"""Push current scene to stack, navigate to new"""
	if character:
		SaveManager.save_game(character)
	
	# Save current state
	var state = {
		"path": current_scene.scene_file_path if current_scene else "",
		"character": character,
		"data": data.duplicate()
	}
	
	scene_stack.push_back(state)
	Log.debug("scenes", "SceneManager: Pushed to stack (depth: %d)" % scene_stack.size())
	
	call_deferred("_deferred_load", path, character, data)

func _navigate_pop() -> void:
	"""Return to previous scene"""
	if scene_stack.is_empty():
		push_warning("SceneManager: Cannot pop - stack is empty")
		return
	
	var state = scene_stack.pop_back()
	Log.debug("scenes", "SceneManager: Popped from stack (depth: %d)" % scene_stack.size())
	
	var path = state.get("path", "")
	var character = state.get("character", null)
	var data = state.get("data", {})
	
	call_deferred("_deferred_load", path, character, data)

# ===== SCENE LOADING =====

func _deferred_load(path: String, character: CharacterData, data: Dictionary) -> void:
	"""Load and instantiate scene"""
	Log.debug("scenes", "SceneManager: Loading scene: %s" % path)
	
	# Cleanup current
	if current_scene:
		current_scene.queue_free()
		current_scene = null
	
	# Load new
	var scene_resource = load(path)
	if not scene_resource:
		push_error("SceneManager: Failed to load: %s" % path)
		return
	
	current_scene = scene_resource.instantiate()
	get_tree().root.add_child(current_scene)
	get_tree().current_scene = current_scene
	Motion.fade_in()
	
	# Wait for scene to stabilize
	await get_tree().process_frame
	
	# Apply character if provided
	if character:
		_apply_character_to_scene(character)
	
	# Apply custom data
	if not data.is_empty():
		_apply_data_to_scene(data)
	
	Log.debug("scenes", "SceneManager: Scene loaded successfully")

func _apply_character_to_scene(character: CharacterData) -> void:
	"""Set character on scene if it has the method"""
	if current_scene.has_method("set_player"):
		current_scene.set_player(character)
	elif current_scene.has_method("set_player_character"):
		current_scene.set_player_character(character)

func _apply_data_to_scene(data: Dictionary) -> void:
	"""Apply custom data to scene"""
	# Example: Battle data, dungeon info, etc.
	if data.has("battle_data") and current_scene.has_method("setup_battle"):
		current_scene.setup_battle(data["battle_data"])
	if data.get("dungeon_start", false) and current_scene.has_method("start_dungeon"):
		current_scene.start_dungeon(DungeonStateManager.advance_wave())
	if data.has("shop_mode") and current_scene.has_method("set_mode"):
		current_scene.set_mode(String(data["shop_mode"]))

## Wait until `path` is the loaded scene and has had its first frame (a
## fixed frame count could resolve before the deferred load on the web).
func _scene_ready(path: String) -> void:
	for i in range(120):
		await get_tree().process_frame
		if current_scene and is_instance_valid(current_scene) and current_scene.scene_file_path == path and current_scene.is_node_ready():
			await get_tree().process_frame   # _deferred_load sets the player after one frame
			return
	push_warning("SceneManager: %s took too long to load" % path)

# ===== HIGH-LEVEL NAVIGATION (Backwards Compatibility) =====

func change_to_town(character: CharacterData) -> void:
	MomentumSystem.reset_momentum()
	DungeonStateManager.end_dungeon(true)
	RewardsManager.clear_saved_state()  # Managed by RewardsManager now
	navigate(ScenePath.TOWN, TransitionType.REPLACE, character)

## mode "bazaar" opens the shop screen as the Wandering Bazaar.
func change_to_shop(character: CharacterData, mode := "shop") -> void:
	navigate(ScenePath.SHOP, TransitionType.PUSH, character, {"shop_mode": mode} if mode != "shop" else {})

func change_to_alchemist(character: CharacterData) -> void:
	navigate(ScenePath.ALCHEMIST, TransitionType.PUSH, character)

func change_to_blacksmith(character: CharacterData) -> void:
	navigate(ScenePath.BLACKSMITH, TransitionType.PUSH, character)

func change_to_enchanter(character: CharacterData) -> void:
	navigate(ScenePath.ENCHANTER, TransitionType.PUSH, character)

func change_to_guild(character: CharacterData) -> void:
	navigate(ScenePath.GUILD, TransitionType.PUSH, character)

func change_to_tavern(character: CharacterData) -> void:
	navigate(ScenePath.TAVERN, TransitionType.PUSH, character)


func change_to_equipment(character: CharacterData) -> void:
	navigate(ScenePath.EQUIPMENT, TransitionType.PUSH, character)

func change_to_status(character: CharacterData) -> void:
	navigate(ScenePath.STATUS, TransitionType.PUSH, character)

func change_to_inventory(character: CharacterData) -> void:
	navigate(ScenePath.INVENTORY, TransitionType.PUSH, character)

func change_to_stash(character: CharacterData) -> void:
	navigate(ScenePath.STASH, TransitionType.PUSH, character)

func change_to_arena(character: CharacterData) -> void:
	navigate(ScenePath.ARENA_LOBBY, TransitionType.PUSH, character)

func change_to_main_menu() -> void:
	MomentumSystem.reset_momentum()
	DungeonStateManager.end_dungeon(true)
	navigate(ScenePath.MAIN_MENU, TransitionType.REPLACE)

func change_to_character_selection() -> void:
	navigate(ScenePath.CHARACTER_SELECT, TransitionType.REPLACE)

func change_to_character_creation() -> void:
	navigate(ScenePath.CHARACTER_CREATION, TransitionType.REPLACE)

func return_to_previous_scene() -> void:
	navigate(ScenePath.MAIN_MENU, TransitionType.POP)  # Enum ignored for POP

## Swap the current screen for another in place, keeping the back-stack
## (the Character tabs: Status / Equipment / Inventory / Talents).
func swap_to(scene: ScenePath, character: CharacterData) -> void:
	if character:
		SaveManager.save_game(character)
	call_deferred("_deferred_load", SCENE_PATHS.get(scene, ""), character, {})

## Leave a screen that may be opened from town or mid-expedition: back to
## wherever it was opened from, or to town.
func leave_screen(character: CharacterData) -> void:
	if scene_stack.is_empty():
		change_to_town(character)
	else:
		return_to_previous_scene()

# ===== DUNGEON FLOW =====

func start_dungeon_from_floor(player: CharacterData, floor: int, location_id: String = "the_dungeon") -> void:
	"""Start an expedition at a location/floor and transition to the dungeon scene"""
	floor = clamp(floor, 1, RankManager.start_floor_limit(player, location_id))
	# Reset player state
	player.current_hp = player.max_hp
	player.current_mp = player.max_mp
	player.current_sp = player.max_sp
	player.status_manager.clear_all_effects()
	player.skill_manager.clear_cooldowns()
	
	# Initialize dungeon
	DungeonStateManager.start_dungeon(player, floor, location_id)
	
	# Exploration locations: walk the floor's map instead of a wave list
	if DungeonStateManager.exploring:
		MapManager.start_run(player, DungeonStateManager.current_location, floor)
		navigate(ScenePath.EXPLORE, TransitionType.REPLACE, player)
		return
	
	enter_dungeon_scene(player)

## The "You descend..." screen, then the next wave. The wave starts once the
## scene has really loaded (_apply_data_to_scene): waiting a frame and calling
## current_scene could reach the old scene on the web, leaving you stuck here.
func enter_dungeon_scene(player: CharacterData) -> void:
	navigate(ScenePath.DUNGEON, TransitionType.REPLACE, player, {"dungeon_start": true})

func start_battle(battle_data: Dictionary) -> void:
	"""Transition to battle with data"""
	Log.debug("scenes", "SceneManager: Starting battle - Floor %d, Wave %d" % [
		battle_data["current_floor"],
		battle_data["current_wave"]
	])
	
	navigate(ScenePath.BATTLE, TransitionType.REPLACE, battle_data["player_character"], {
		"battle_data": battle_data
	})
	
	await _scene_ready(SCENE_PATHS[ScenePath.BATTLE])
	_setup_battle_scene(battle_data)

func _setup_battle_scene(battle_data: Dictionary) -> void:
	"""Configure battle scene after load"""
	if not current_scene or not current_scene.has_method("set_player"):
		push_error("SceneManager: Battle scene not ready")
		return
	
	current_scene.set_player(battle_data["player_character"])
	
	# Handle enemies (multi or single)
	if battle_data.has("enemies") and not battle_data["enemies"].is_empty():
		current_scene.set_enemies(battle_data["enemies"])
	elif battle_data.has("enemy") and battle_data["enemy"]:
		current_scene.set_enemies([battle_data["enemy"]])
	else:
		push_error("SceneManager: No enemies in battle_data!")
		return
	
	# Your party fights beside you
	if current_scene.has_method("set_allies"):
		current_scene.set_allies([] if battle_data.get("solo", false) else PartyManager.battle_allies())
	# Something may happen on the way to this wave (EncounterManager)
	if current_scene.has_method("set_encounter") and not battle_data.get("no_encounter", false):
		current_scene.set_encounter(EncounterManager.roll(battle_data))
	
	# Set dungeon info
	current_scene.set_dungeon_info(
		battle_data["is_boss_fight"],
		battle_data["current_wave"],
		battle_data["current_floor"],
		battle_data["max_floor"],
		battle_data.get("description", "")
	)
	
	# Connect battle completion
	if not current_scene.battle_completed.is_connected(_on_battle_completed):
		current_scene.battle_completed.connect(_on_battle_completed)


# ===== BATTLE COMPLETION =====

func _on_battle_completed(player_won: bool, xp_gained: int) -> void:
	Log.debug("scenes", "SceneManager: Battle completed - Won: %s, XP: %d" % [player_won, xp_gained])
	if AscensionManager.in_battle():   # an Ascension Trial or title duel: no defeat consequences
		AscensionManager.on_battle_completed(player_won)
		return
	
	if not player_won:
		MomentumSystem.reset_momentum()
		MomentumSystem.clear_accumulated_loot()  # banked Press-On rewards are lost
		var fallen = DungeonStateManager.active_player
		var boss = DungeonStateManager.is_boss_fight
		if fallen:
			fallen.set_meta("fell_at", DungeonStateManager.current_location)
		DungeonStateManager.end_dungeon(false)
		if fallen == null:
			change_to_character_selection()
			return
		# The Guild recovers you: fee, injury, gear to Lost & Found (DefeatManager)
		var summary = DefeatManager.apply_defeat(fallen, boss)
		fallen.set_meta("last_defeat", summary)
		if summary.get("died", false):
			SaveManager.save_game(fallen)   # the shared world records them as fallen...
			SaveManager.delete_character(fallen.name)   # ...then the save goes; the Legend remains
		else:
			SaveManager.save_game(fallen)
		navigate(ScenePath.DEFEAT, TransitionType.REPLACE, fallen)
		return
	
	var location_id = DungeonStateManager.current_location
	GameEvents.battle_won.emit(location_id, DungeonStateManager.current_floor,
		DungeonStateManager.current_wave, DungeonStateManager.is_boss_fight)
	
	# Boss down: unlock the next floor at THIS location
	if DungeonStateManager.is_boss_fight:
		var cleared_floor = DungeonStateManager.current_floor
		var player = DungeonStateManager.active_player
		GameEvents.floor_cleared.emit(player, location_id, cleared_floor)
		
		if cleared_floor + 1 > player.get_max_floor(location_id):
			player.unlock_floor(location_id, cleared_floor + 1)
			SaveManager.save_game(player)
	
	# Exploration: back to the map (rewards are carried until you rest)
	if DungeonStateManager.exploring:
		var hero = DungeonStateManager.active_player
		var loc = DungeonStateManager.current_location
		var fl = DungeonStateManager.current_floor
		match DungeonStateManager.explore_kind:
			"elite": MapManager.mark_elite_beaten(hero, loc, fl, DungeonStateManager.explore_tile)
			"stalker": MapManager.mark_stalker_beaten()
			"boss":
				MapManager.mark_boss_beaten(hero, loc, fl)
				BondManager.react_to_news(hero, "boss_win")
		var won := RewardsManager.bank_wave_rewards(DungeonStateManager.get_battle_data())
		RewardsManager.last_spoils["rewards"] = won   # ExploreScene shows the spoils card
		MomentumSystem.apply_momentum_effects(hero)
		DungeonStateManager.explore_kind = ""
		SaveManager.save_game(hero)
		return_to_explore(hero)
		return
	
	# Companions react to how you play (BondManager opinions)
	var you = DungeonStateManager.active_player
	if DungeonStateManager.is_boss_fight:
		BondManager.react_to_news(you, "boss_win")
	BondManager.react_to_news(you, "press_on" if xp_gained == -1 else "breather")
	# Press on (-1) or take breather (xp)
	if xp_gained == -1:
		RewardsManager.bank_wave_rewards(DungeonStateManager.get_battle_data())
		_continue_with_momentum()
	else:
		_show_rewards(xp_gained)

func _continue_with_momentum() -> void:
	"""Player pressed on - apply momentum and advance"""
	var player = DungeonStateManager.active_player
	MomentumSystem.apply_momentum_effects(player)
	
	if DungeonStateManager.is_boss_fight:
		# Boss defeated - advance floor
		if not DungeonStateManager.advance_floor():
			change_to_town(player)
			return
		
		enter_dungeon_scene(player)
	else:
		# Regular wave - next wave
		var battle_data = DungeonStateManager.advance_wave()
		start_battle(battle_data)

# ===== EXPLORATION =====

func return_to_explore(player: CharacterData) -> void:
	navigate(ScenePath.EXPLORE, TransitionType.REPLACE, player)

## A fight found on the map (ExploreScene).
func start_explore_battle(kind: String, tile: Vector2i = Vector2i(-1, -1)) -> void:
	start_battle(DungeonStateManager.explore_battle(kind, tile))

## Rest at a campfire (or on the way out): pay out what you carried, then the
## reward screen's Continue goes back to the map, Return to Town goes home.
func explore_rest() -> void:
	_show_rewards(0, true)

## Take the stairs down (the floor boss is beaten).
func explore_descend(player: CharacterData) -> bool:
	if not DungeonStateManager.advance_floor():
		return false
	MapManager.start_run(player, DungeonStateManager.current_location, DungeonStateManager.current_floor)
	SaveManager.save_game(player)
	return_to_explore(player)
	return true

func _show_rewards(xp_gained: int, camp := false) -> void:
	"""Show reward scene"""
	var battle_data = DungeonStateManager.get_battle_data()
	battle_data["xp_gained"] = xp_gained
	battle_data["camp"] = camp
	
	# Momentum is still the streak's value here; the payout bonus needs it,
	# so only reset AFTER rewards are calculated (it used to be reset first,
	# which meant the bonus never applied).
	var rewards = RewardsManager.calculate_battle_rewards(battle_data)
	MomentumSystem.reset_momentum()
	
	var reward_data = {
		"rewards": rewards,
		"xp_gained": xp_gained,
		"player_character": DungeonStateManager.active_player,
		"is_boss_fight": DungeonStateManager.is_boss_fight,
		"current_floor": DungeonStateManager.current_floor,
		"current_wave": DungeonStateManager.current_wave,
		"max_floor": DungeonStateManager.max_floor,
		"description": DungeonStateManager.get_dungeon_description() if DungeonStateManager.has_method("get_dungeon_description") else ""
	}
	
	# Save state in RewardsManager (not SceneManager)
	RewardsManager.save_state(rewards, xp_gained, false, {}, false)
	
	navigate(ScenePath.REWARDS, TransitionType.REPLACE, DungeonStateManager.active_player, {
		"reward_data": reward_data
	})
	
	# Wait for scene to load, then setup
	await _scene_ready(SCENE_PATHS[ScenePath.REWARDS])
	
	if not current_scene:
		push_error("SceneManager: Reward scene failed to load")
		return
	
	# Set all data on reward scene
	if current_scene.has_method("set_player_character"):
		current_scene.set_player_character(reward_data["player_character"])
	
	if current_scene.has_method("set_rewards"):
		current_scene.set_rewards(reward_data["rewards"])
	
	if current_scene.has_method("set_xp_gained"):
		current_scene.set_xp_gained(reward_data["xp_gained"])
	
	if current_scene.has_method("set_dungeon_info"):
		current_scene.set_dungeon_info(
			reward_data["is_boss_fight"],
			reward_data["current_wave"],
			reward_data["current_floor"],
			reward_data["max_floor"],
			reward_data["description"]
		)
	
	# NOW trigger display
	if current_scene.has_method("initialize_display"):
		current_scene.initialize_display()
		Log.debug("scenes", "SceneManager: Reward scene display initialized")
	else:
		push_warning("SceneManager: Reward scene missing initialize_display() - display may not work")

