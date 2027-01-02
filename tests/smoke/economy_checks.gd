# res://tests/smoke/economy_checks.gd
# Items and the town economy: locations and loot, rewards, alchemy, materials, enchanting, the blacksmith, Guild bounties, ranks, run modifiers.
# Part of the smoke test (tests/battle_smoke_test.gd): each part extends the one
# before it, so every check can call the shared helpers directly.
extends "res://tests/smoke/battle_runs.gd"

func _phase0_checks() -> void:
	# Gear "spell_power" bonuses (cloth armor) actually raise spell power
	var caster = make_player()
	var sp_before = caster.spell_power
	var robe = Equipment.new({"id": "test_robe", "name": "Test Robe", "type": "cloth", "slot": "chest",
		"armor_value": 1, "rarity": "common", "effects": {"spell_power": 5}})
	robe.effects = {"spell_power": 5}   # strip any rolled extras so the check is exact
	robe.stat_modifiers = {}
	robe.attribute_target = ""
	caster.equipment["chest"] = robe
	caster.calculate_secondary_attributes()
	check(is_equal_approx(caster.spell_power, sp_before + 5), "gear spell_power bonus applies (%.1f -> %.1f)" % [sp_before, caster.spell_power])
	caster.equipment["chest"] = null
	caster.calculate_secondary_attributes()
	check(is_equal_approx(caster.spell_power, sp_before), "gear spell_power bonus removed on unequip")

	_combo_checks()
	_element_and_class_checks()
	_philosophy_checks()
	_class_depth_checks()
	_class_rework_checks()
	_summon_checks()
	_necromancer_checks()
	_druid_checks()
	_beastmaster_checks()
	_signature_checks()
	_arts_and_armor_checks()
	_talent_checks()
	_defeat_checks()
	_archetype_checks()
	_rank_checks()
	call("_world_checks")   # defined further down the chain (world/social parts)
	call("_adventurer_checks")   # defined further down the chain (world/social parts)
	call("_party_checks")   # defined further down the chain (world/social parts)
	call("_revive_and_encounter_checks")   # defined further down the chain (world/social parts)
	_leak_checks()
	_data_registry_checks()
	_combat_rules_checks()
	_playtest_fix_checks()
	
	# Class-biased loot rolls (Breather drops pass the player's class)
	var biased_ok := true
	for i in 40:
		for cls in ["Paladin", "Elementalist", "NotAClass"]:
			var w = ItemManager.get_random_weapon_biased(cls)
			var ar = ItemManager.get_random_armor_biased(cls)
			var ar_head = ItemManager.get_random_armor_biased(cls, "head")
			var any = ItemManager.get_random_equipment_biased(cls)
			if w == "" or ar == "" or any == "" or ItemManager.get_equipment_template(ar_head).get("slot", "") != "head":
				biased_ok = false
	check(biased_ok, "class-biased weapon/armor/slot rolls return valid items")
	var drop_rewards = {"equipment_instances": []}
	for i in 30:
		RewardsManager.add_random_item_to_rewards(drop_rewards, "weapon", 1.0, 1, "Paladin")
		RewardsManager.add_random_item_to_rewards(drop_rewards, "armor", 1.0, 1, "Paladin")
	check(drop_rewards.equipment_instances.size() == 60, "Breather gear drops with a player class (%d/60)" % drop_rewards.equipment_instances.size())
	# The real Breather payout path, boss and regular waves, with a player class
	var breather_gear := 0
	for i in 60:
		var r = RewardsManager.calculate_battle_rewards({"current_wave": 1 + i % 6, "current_floor": 3, "is_boss_fight": i % 6 == 5,
			"momentum_level": i % 4, "player_class": "Paladin", "enemies": [], "xp_gained": 10})
		breather_gear += r.equipment_instances.size()
	check(breather_gear > 0, "Breather reward calculation runs with a player class (%d gear drops in 60)" % breather_gear)
	
	# Physical damage types: weapon/skill/unarmed source, race + armor affinities, clamp
	var troll = make_player(); troll.race = "Troll"
	for slot in DamageTypes.ARMOR_SLOTS: troll.equipment[slot] = null
	check(is_equal_approx(DamageTypes.multiplier(troll, DamageTypes.Type.SLASH), 1.2), "Troll takes +20% Slash")
	check(is_equal_approx(DamageTypes.multiplier(troll, DamageTypes.Type.BLUNT), 0.8), "Troll resists Blunt")
	var monk = CharacterFactory.create_character("M", "Hume", "Monk", true); monk.equipment["main_hand"] = null
	check(DamageTypes.attack_type(monk) == DamageTypes.Type.BLUNT, "Monk fists are Blunt (unarmed_by_class)")
	var brawler = make_player(); brawler.equipment["main_hand"] = null
	check(DamageTypes.attack_type(brawler) == DamageTypes.FROM_WEAPON and DamageTypes.multiplier(troll, DamageTypes.attack_type(brawler)) == 1.0, "unarmed hits are untyped (neutral)")
	check(DamageTypes.attack_type(brawler, DamageTypes.Type.PIERCE) == DamageTypes.Type.PIERCE, "skill damage_type overrides the weapon")
	var mace = Equipment.new(ItemManager.get_equipment_template("mace").duplicate(true))
	check(mace.key == "mace" and DamageTypes.weapon_type(mace) == DamageTypes.Type.BLUNT, "Mace deals Blunt")
	var knight = make_player(); knight.race = "Hume"
	for slot in DamageTypes.ARMOR_SLOTS:
		var piece = Equipment.new({"id": "test_plate_" + slot, "name": "Test Plate", "type": "plate", "slot": slot, "armor_value": 1, "rarity": "common"})
		knight.equipment[slot] = piece
	check(is_equal_approx(DamageTypes.multiplier(knight, DamageTypes.Type.BLUNT), 1.2) and is_equal_approx(DamageTypes.multiplier(knight, DamageTypes.Type.SLASH), 0.8), "full plate: weak to Blunt, resists Slash")
	knight.equipment["head"] = null
	check(is_equal_approx(DamageTypes.multiplier(knight, DamageTypes.Type.BLUNT), 1.16), "partial plate gives a partial effect")
	var crusher = make_player(); crusher.equipment["main_hand"] = null
	var slash_hit = BattleFormulas.hit_damage(crusher, troll, true, 0.0, DamageTypes.Type.SLASH)
	var blunt_hit = BattleFormulas.hit_damage(crusher, troll, true, 0.0, DamageTypes.Type.BLUNT)
	var wb = 1.0 + float(BattleRules.cfg().get("weakness_bonus", 0.0))
	check(is_equal_approx(slash_hit / blunt_hit, 1.5 * wb), "hit_damage applies the type multiplier and the weakness bonus (Slash/Blunt on Troll = 1.2/0.8 x %.1f)" % wb)
	check(is_equal_approx(BattleFormulas.hit_damage(crusher, troll, false, 0.0, DamageTypes.Type.SLASH), BattleFormulas.hit_damage(crusher, troll, false)), "magic ignores damage types")
	var iaido = Skill.create_from_dict({"name": "T", "description": "", "ability_type": "PHYSICAL", "type": "DAMAGE", "target": "ENEMY", "power": 10, "cooldown": 0, "duration": 0, "damage_type": "slash"})
	check(iaido.damage_type == DamageTypes.Type.SLASH, "skills read damage_type from data")
	
	# Armor penetration: gear sets it, recalculation doesn't stack it, physical hits ignore that much defense
	var striker = make_player(); var wall = make_player()
	wall.toughness = 100.0
	var axe = Equipment.new({"id": "test_axe", "name": "Test Axe", "type": "two_handed", "slot": "main_hand",
		"damage": 10, "rarity": "common"})
	axe.effects = {"armor_penetration": 0.2}
	axe.stat_modifiers = {}
	axe.attribute_target = ""
	var plain_hit = BattleFormulas.hit_damage(striker, wall, true)
	striker.equipment["main_hand"] = axe
	striker.calculate_secondary_attributes()
	striker.calculate_secondary_attributes()
	check(is_equal_approx(striker.armor_penetration, 0.2), "armor penetration from gear, not stacked by recalcs (%.2f)" % striker.armor_penetration)
	var expected = (BattleFormulas.physical_offense(striker) * BattleFormulas.BASE_SCALE) * BattleFormulas.mitigation(BattleFormulas.physical_defense(wall) * 0.8)
	check(is_equal_approx(BattleFormulas.hit_damage(striker, wall, true), expected), "physical hit ignores 20 percent of defense")
	check(is_equal_approx(BattleFormulas.hit_damage(striker, wall, false), BattleFormulas.magical_offense(striker) * BattleFormulas.BASE_SCALE * BattleFormulas.mitigation(BattleFormulas.magical_defense(wall))), "armor penetration doesn't affect magic")
	striker.armor_penetration = 5.0
	check(is_equal_approx(BattleFormulas.get_armor_penetration(striker), BattleFormulas.MAX_ARMOR_PENETRATION), "armor penetration capped")
	striker.equipment["main_hand"] = null
	striker.calculate_secondary_attributes()
	check(striker.armor_penetration == 0.0 and plain_hit > 0.0, "armor penetration removed on unequip")
	# Themed location: only that race (regular enemies and boss)
	EnemyFactory.set_location("goblin_forest")
	var all_goblin := true
	for i in range(15):
		if EnemyFactory.create_enemy(1, 1, 1).race != "Goblin": all_goblin = false
	check(all_goblin and EnemyFactory.create_boss(1, 6, 0).race == "Goblin", "Goblin Forest spawns only Goblins (incl. boss)")
	
	# Mixed location: several races
	EnemyFactory.set_location("the_dungeon")
	var seen := {}
	for i in range(40):
		seen[EnemyFactory.create_enemy(1, 1, 1).race] = true
	check(seen.size() >= 3, "The Dungeon mixes races (%s)" % str(seen.keys()))
	
	# Per-location progress
	var p = make_player()
	check(p.get_max_floor("orc_plains") == 1, "new location starts at floor 1")
	p.unlock_floor("orc_plains", 4)
	p.unlock_floor("orc_plains", 2)  # never lowers
	check(p.get_max_floor("orc_plains") == 4 and p.get_max_floor("troll_caves") == 1 and p.max_floor_unlocked >= 4,
		"floor progress is tracked per location")
	check(p.deepest_floor_cleared() == 3, "deepest floor cleared = highest unlocked - 1 (%d)" % p.deepest_floor_cleared())
	var old_save := {"max_floor_cleared": 6}
	var p_old = make_player()
	p_old.max_floor_unlocked = int(old_save.get("max_floor_unlocked", old_save.get("max_floor_cleared", 0)))
	check(p_old.max_floor_unlocked == 6, "old saves' max_floor_cleared loads as max_floor_unlocked")
	
	# v1 save migration
	var v1 := {"max_floor_cleared": 7}
	SaveManager._migrate(v1)
	check(v1.location_progress == {"the_dungeon": 7} and v1.save_version == SaveManager.SAVE_VERSION,
		"v1 save progress migrates to The Dungeon")
	
	# Carry limit: pack holds 5 of each consumable, rest to stash; materials unlimited
	var potion = ItemManager.get_item("health_potion")
	var res = p.add_to_pack(potion, 8)
	check(res.pack == 5 and res.stash == 3 and p.inventory.get_quantity("health_potion") == 5 and p.stash.get_quantity("health_potion") >= 3,
		"carry limit: 8 potions -> 5 pack + 3 stash")
	check(p.withdraw_from_stash("health_potion", 2) == 0, "can't withdraw past the carry limit")
	p.add_to_pack(ItemManager.get_item("iron_ore"), 12)
	check(p.inventory.get_quantity("iron_ore") == 12, "materials are not carry-limited")
	p.inventory.add_item(potion, 4)  # simulate an old save with 9 in the pack
	check(p.enforce_carry_limit() == 4 and p.inventory.get_quantity("health_potion") == 5, "enforce_carry_limit moves excess to stash")
	
	# Material drops follow the defeated enemies' race
	EnemyFactory.set_location("troll_caves")
	var trolls: Array[CharacterData] = [EnemyFactory.create_enemy(1, 1, 1), EnemyFactory.create_enemy(1, 1, 1)]
	var troll_mats = ["frostroot_chunk", "wood", "rawhide", "voltslate_pebble"]
	var only_troll := true
	var total := 0
	for i in range(30):
		var drops = RewardsManager.roll_material_drops({"current_floor": 1, "is_boss_fight": false, "enemies": trolls})
		for id in drops:
			if id == "troll_fang":
				continue   # trophies roll separately (per enemy), checked in _market_checks
			total += drops[id]
			if id not in troll_mats: only_troll = false
	check(only_troll and total >= 30 and total <= 60, "Troll waves drop 1-2 Troll materials each (%d over 30 waves)" % total)
	var boss_total := 0
	for i in range(20):
		var drops = RewardsManager.roll_material_drops({"current_floor": 1, "is_boss_fight": true, "enemies": trolls})
		for id in drops: boss_total += drops[id]
	check(boss_total >= 60, "boss waves drop 3+ materials (%d over 20)" % boss_total)
	
	# Save round trip keeps v2 fields
	p.name = "ZZ_SmokeTest_Save"
	p.last_location = "fairy_circles"
	SaveManager.save_game(p)
	var loaded = SaveManager.load_game(p.name)
	SaveManager.delete_character(p.name)
	check(loaded != null and loaded.get_max_floor("orc_plains") == 4 and loaded.last_location == "fairy_circles"
		and loaded.carry_limit == 5 and loaded.inventory.get_quantity("health_potion") == 5,
		"save v2 round trip keeps location progress, last location, carry limit, pack")
	EnemyFactory.set_location("the_dungeon")
	_reward_checks()
	_buff_checks()
	_alchemy_checks()
	_status_modifier_checks()
	_class_profile_checks()
	_sealed_status_checks()
	_blacksmith_checks()
	_material_checks()
	_market_checks()
	_backpack_checks()
	_enchant_checks()
	_run_state_checks()
	call("_bond_checks")   # defined further down the chain (world/social parts)
	call("_personality_checks")   # defined further down the chain (world/social parts)
	call("_memory_checks")   # defined further down the chain (world/social parts)
	call("_relations_checks")   # defined further down the chain (world/social parts)
	call("_drama_checks")   # defined further down the chain (world/social parts)
	call("_temperament_checks")   # defined further down the chain (world/social parts)
	call("_social_life_checks")   # defined further down the chain (world/social parts)
	call("_chronicle_checks")   # defined further down the chain (world/social parts)
	call("_worldgen_checks")   # defined further down the chain (world/social parts)
	call("_town_life_checks")   # defined further down the chain (world/social parts)
	call("_ledger_checks")   # defined further down the chain (world/social parts)
	call("_journal_checks")   # defined further down the chain (world/social parts)
	call("_compendium_checks")   # defined further down the chain (world/social parts)
	_guild_checks()

# ------------------------------------------------------------------ momentum + gear drops

func _reward_checks() -> void:
	# Bonus grows +10% per momentum level and caps at +50%
	check(MomentumSystem.get_reward_bonus(0) == 0.0 and is_equal_approx(MomentumSystem.get_reward_bonus(3), 0.3)
		and MomentumSystem.get_reward_bonus(5) == 0.5 and MomentumSystem.get_reward_bonus(9) == 0.5,
		"momentum reward bonus: +10%/level, capped at +50%")
	
	# Press-On waves are banked and paid out at the Breather with the bonus
	EnemyFactory.set_location("orc_plains")
	var foes: Array[CharacterData] = [EnemyFactory.create_enemy(1, 1, 1)]
	MomentumSystem.clear_accumulated_loot()
	MomentumSystem.bank_rewards({"currency": 100, "equipment_instances": [], "iron_ore": 4})
	MomentumSystem.bank_rewards({"currency": 100, "equipment_instances": [], "iron_ore": 4})
	var data = {"current_wave": 3, "current_floor": 1, "is_boss_fight": false, "enemies": foes, "momentum_level": 5}
	var payout = RewardsManager.calculate_battle_rewards(data)
	var wave_gold = int(round((40.0 + 3 * 6.0) * RewardsManager.floor_scale(1)))   # data/loot/gold.json
	check(payout.currency == int(round((200 + wave_gold) * 1.5)),
		"Breather pays banked + current gold with +50%% (%d)" % payout.currency)
	check(payout.get("iron_ore", 0) >= 12, "banked materials paid out with bonus (%d iron ore from 8 banked)" % payout.get("iron_ore", 0))
	check(MomentumSystem.momentum_loot_accumulated.currency == 0, "bank is empty after the payout")
	
	# No bonus without momentum
	var plain = RewardsManager.calculate_battle_rewards({"current_wave": 3, "current_floor": 1, "is_boss_fight": false, "enemies": foes, "momentum_level": 0})
	check(plain.currency == wave_gold and RewardsManager.last_momentum_bonus == 0.0, "no momentum = no bonus")
	
	# Enemy gear drops again (multi-enemy waves)
	var gear = ItemManager.create_equipment_for_floor(ItemManager.get_random_weapon(), 1)
	gear.rarity = "rare"
	var wearer = EnemyFactory.create_enemy(1, 1, 1)
	wearer.set_meta("equipped_items", [gear])
	var crowd: Array[CharacterData] = [EnemyFactory.create_enemy(1, 1, 1), wearer]
	var drops := 0
	for i in range(200):
		var r = RewardsManager.roll_wave_rewards({"current_wave": 1, "current_floor": 1, "is_boss_fight": false, "enemies": crowd, "momentum_level": 0})
		if gear in r.equipment_instances: drops += 1
	var rare_chance = RewardsManager.get_equipment_drop_chance("rare", false)
	check(drops >= int(200 * rare_chance * 0.4) and drops <= int(200 * rare_chance * 1.8) + 2, "rare enemy gear drops only sometimes (~%d%%: %d/200)" % [int(rare_chance * 100), drops])
	# at most one piece per enemy, and a boss always drops one
	var kit: Array = []
	for i in range(4):
		var piece = ItemManager.create_equipment_for_floor(ItemManager.get_random_weapon(), 1)
		piece.rarity = "legendary"
		kit.append(piece)
	var champ = EnemyFactory.create_enemy(1, 1, 1)
	champ.set_meta("equipped_items", kit)
	var most := 0
	for i in range(100):
		most = max(most, RewardsManager.roll_enemy_gear([champ], false, 3.0).size())
	check(most == 1, "an enemy drops at most one piece of its gear")
	var boss_ok := true
	for i in range(30):
		if RewardsManager.roll_enemy_gear([champ], true).size() != 1:
			boss_ok = false
	check(boss_ok, "a boss always drops one piece")
	EnemyFactory.set_location("the_dungeon")

# ------------------------------------------------------------------ buff / debuff rework

func _alchemy_checks() -> void:
	var p = make_player()
	p.currency.copper = 100
	check(AlchemyManager.is_known(p, "health_potion") and not AlchemyManager.is_known(p, "flame_flask")
		and not AlchemyManager.is_known(p, "ether"), "default recipes known; bought/floor recipes locked")
	
	# Ingredients come from pack first, then stash
	p.inventory.add_item(ItemManager.get_item("glowcap_mushroom"), 3)
	p.stash.add_item(ItemManager.get_item("glowcap_mushroom"), 2)
	p.stash.add_item(ItemManager.get_item("bloodvine_fiber"), 4)
	check(AlchemyManager.max_craftable(p, "health_potion") == 4, "max craftable counts pack + stash")
	var r = AlchemyManager.craft(p, "health_potion", 4)
	check(r.ok and p.inventory.get_quantity("health_potion") == 4 and p.currency.copper == 80
		and p.inventory.get_quantity("glowcap_mushroom") == 0 and p.stash.get_quantity("glowcap_mushroom") == 1
		and p.stash.get_quantity("bloodvine_fiber") == 0, "craft uses pack then stash, charges the fee")
	check(not AlchemyManager.craft(p, "health_potion", 1).ok, "can't craft without materials")
	
	# Output over the carry limit goes to the stash
	p.inventory.add_item(ItemManager.get_item("bogblossom_petal"), 8)
	r = AlchemyManager.craft(p, "antidote_herb", 4)
	check(r.ok and r.made == 8 and p.inventory.get_quantity("antidote_herb") == 5 and p.stash.get_quantity("antidote_herb") == 3,
		"crafted output respects the carry limit (8 -> 5 pack + 3 stash)")
	
	# Fee limits crafting too
	p.currency.copper = 0
	p.inventory.add_item(ItemManager.get_item("glowcap_mushroom"), 1)
	p.inventory.add_item(ItemManager.get_item("bloodvine_fiber"), 1)
	check(AlchemyManager.max_craftable(p, "health_potion") == 0, "no money for the fee = can't craft")
	
	# Buying a recipe book, and it persists through save/load
	check(not AlchemyManager.buy_recipe(p, "flame_flask").ok, "can't buy a recipe without money")
	p.currency.copper = 300
	r = AlchemyManager.buy_recipe(p, "flame_flask")
	check(r.ok and AlchemyManager.is_known(p, "flame_flask") and p.currency.copper == 0, "buy Flame Flask recipe for 300")
	check(not AlchemyManager.buy_recipe(p, "flame_flask").ok, "can't buy a known recipe twice")
	p.max_floor_unlocked = 5
	check(AlchemyManager.is_known(p, "ether"), "floor-gated recipe unlocks at floor 5")
	p.name = "ZZ_SmokeTest_Alchemy"
	SaveManager.save_game(p)
	var loaded = SaveManager.load_game(p.name)
	SaveManager.delete_character(p.name)
	check(loaded != null and AlchemyManager.is_known(loaded, "flame_flask") and not AlchemyManager.is_known(loaded, "venom_vial"),
		"known recipes survive save/load")
	
	# Mana potion restores MP only, Stamina SP only, Ether both
	var q = make_player()
	q.current_mp = 0; q.current_sp = 0
	ItemManager.get_item("mana_potion").use(q, [q])
	check(q.current_mp > 0 and q.current_sp == 0, "Mana Potion restores MP only")
	ItemManager.get_item("stamina_potion").use(q, [q])
	check(q.current_sp > 0, "Stamina Potion restores SP")
	q.current_mp = 0; q.current_sp = 0
	ItemManager.get_item("ether").use(q, [q])
	check(q.current_mp > 0 and q.current_sp > 0, "Ether restores MP and SP")
	
	# Craft-only items never drop as random loot
	var dropped_exclusive := false
	for i in range(400):
		if ItemManager.get_random_consumable() in ["greater_health_potion", "ether"]:
			dropped_exclusive = true
	check(not dropped_exclusive, "craft-only potions never drop as random loot")

# ------------------------------------------------------------------ status accuracy/dodge modifiers

## Cloth and leather armor use cloth and hide at the Blacksmith.
func _material_checks() -> void:
	for id in ["linen_cloth", "silk_cloth", "spellweave_cloth", "rawhide", "thick_hide", "drake_hide"]:
		check(ItemManager.get_item(id) != null, "material %s exists" % id)
	var robe = _make_gear("rare", false)
	robe.type = "cloth"
	var vest = _make_gear("rare", false)
	vest.type = "leather"
	var plate = _make_gear("rare", false)
	plate.type = "plate"
	check(BlacksmithManager.get_upgrade_cost(robe).materials.has("linen_cloth") and BlacksmithManager.get_upgrade_cost(vest).materials.has("rawhide")
		and BlacksmithManager.get_upgrade_cost(plate).materials.has("iron_ore"), "cloth armor upgrades with cloth, leather with hide, plate with ore")
	robe.set_upgrade_level(5)
	check(BlacksmithManager.get_upgrade_cost(robe).materials.has("silk_cloth"), "higher cloth upgrades need Silk")
	check(BlacksmithManager.get_salvage_preview(vest).ore_id == "rawhide", "salvaging leather armor gives hide")

## Revive tears, shop stock and amounts, upgraded shop gear, the Wandering
## Bazaar, monster trophies (drops, Guild sale, alchemy, the Forge).
func _market_checks() -> void:
	# --- revive items
	var tear = ItemManager.get_item("hels_tear")
	var nyx = ItemManager.get_item("nyxaras_tear")
	check(tear != null and nyx != null and tear.consumable_type == Item.ConsumableType.REVIVE, "Hel's Tear and Nyxara's Tear exist and revive")
	var drew := false
	for i in range(400):
		if ItemManager.get_random_consumable() in ["hels_tear", "nyxaras_tear"]:
			drew = true
	check(not drew, "revive tears are never random battle loot")
	var fallen = make_player()
	fallen.current_hp = 0
	var msg: String = tear.use(make_player(), [fallen])
	check(fallen.current_hp == int(fallen.max_hp * 0.3) and "raises" in msg, "Hel's Tear raises a fallen ally with 30%% HP (%d)" % fallen.current_hp)
	check(MapManager.item_helps(tear, make_player()) == false and MapManager.item_helps(nyx, fallen) == false, "a tear does nothing for the living")
	fallen.current_hp = 0
	check(MapManager.item_helps(nyx, fallen), "the Items menu offers a tear for a fallen ally")
	check("Revives" in ItemTips.effect_line(tear), "the item tip says it revives")

	# --- shop stock and amounts
	var p = make_player()
	p.name = "ZZ_SmokeTest_Market"
	p.currency.copper = 100000
	check(ShopManager.stock_left(p, "health_potion") == 20 and ShopManager.stock_left(p, "hels_tear") == 2, "the shop has weekly stock (20 potions, 2 Hel's Tears)")
	var price := ShopManager.get_consumable_price("health_potion", p)
	var r = ShopManager.buy_consumable(p, "health_potion", 5)
	check(r.ok and p.inventory.get_quantity("health_potion") + p.stash.get_quantity("health_potion") == 5 and p.currency.copper == 100000 - price * 5,
		"buying 5 potions at once costs 5 x the price")
	check(ShopManager.stock_left(p, "health_potion") == 15, "and takes 5 from the stock")
	r = ShopManager.buy_consumable(p, "health_potion", 50)
	check(r.ok and int(r.qty) == 15 and ShopManager.stock_left(p, "health_potion") == 0, "asking for more than the stock buys what's left")
	check(not ShopManager.buy_consumable(p, "health_potion", 1).ok, "then it's sold out")
	var gear: Array = ShopManager.gear_for_sale(p)
	var upgraded = gear.filter(func(g): return g.equipment.upgrade_level > 0)
	check(not upgraded.is_empty() and upgraded.all(func(g): return g.equipment.display_name.begins_with("+")), "the shop sells a few upgraded (+N) pieces (%d)" % upgraded.size())
	var n_gear := gear.size()
	var first: Equipment = gear[0].equipment
	check(ShopManager.buy_gear(p, 0).ok and ShopManager.gear_for_sale(p).size() == n_gear - 1, "bought gear leaves the shop (%s)" % first.display_name)
	var poor = make_player()
	poor.currency.copper = 0
	check(not ShopManager.buy_consumable(poor, "health_potion", 1).ok and not ShopManager.buy_gear(poor, 0).ok, "no money, no sale")
	# a new week refills everything
	WorldClock.advance(p, WorldClock.days_per_week() - ((WorldClock.day(p) - 1) % WorldClock.days_per_week()), "")
	var commons: int = ShopManager.gear_for_sale(p).filter(func(g): return g.equipment.upgrade_level == 0).size()
	check(ShopManager.stock_left(p, "health_potion") > 0 and commons >= n_gear - upgraded.size(), "the stock refills at the start of the week (%d potions: the Alchemist brews what town supply allows)" % ShopManager.stock_left(p, "health_potion"))

	# --- the Wandering Bazaar
	var bz: Dictionary = DataRegistry.get_data("bazaar")
	var wps := int(WorldClock.cfg.calendar.weeks_per_season)
	var bp = make_player()
	bp.max_floor_unlocked = 4
	check(not ShopManager.bazaar_open(bp), "the Bazaar isn't in town in week 1")
	WorldClock.state(bp).day = 1 + WorldClock.days_per_week() * (int(bz.week_of_season) - 1)
	check(ShopManager.bazaar_open(bp), "it opens in week %d of the season" % int(bz.week_of_season))
	var bgear: Array = ShopManager.gear_for_sale(bp, "bazaar")
	var names: Array = bz.unique.values().map(func(u): return String(u.name))
	check(bgear.size() == int(bz.gear_count) and bgear.all(func(g): return g.equipment.get_base_name() in names and ItemManager.RARITY_TIER.get(g.equipment.rarity, 0) >= 3),
		"it sells %d named pieces, rare or better" % bgear.size())
	var season_piece := bgear.any(func(g): return g.equipment.get_base_name() == "Bloomtide Staff")
	check(season_piece, "this season's own piece is always on offer (Bloomtide Staff)")
	var mats: Array = ShopManager.consumables_for_sale(bp, "bazaar")
	check(mats.size() == int(bz.materials_count) and mats.all(func(m): return m.item.item_type == Item.ItemType.MATERIAL and int(m.price) > int(m.item.value)),
		"and rare materials at a markup")
	WorldClock.state(bp).day += wps * WorldClock.days_per_week()   # next season, same week
	check(ShopManager.bazaar_open(bp) and not ShopManager.gear_for_sale(bp, "bazaar").any(func(g): return g.equipment.get_base_name() == "Bloomtide Staff"),
		"next season it's back with that season's stock")
	WorldClock.state(bp).day += WorldClock.days_per_week()
	check(not ShopManager.bazaar_open(bp), "and it leaves after a week")

	# --- monster trophies
	var gob = make_player()
	gob.race = "Goblin"
	var ears := 0
	for i in range(60):
		ears += int(RewardsManager.roll_material_drops({"current_floor": 1, "is_boss_fight": false, "enemies": [gob]}).get("goblin_ear", 0))
	check(ears > 5 and ears < 60, "goblins drop Goblin Ears some of the time (%d in 60)" % ears)
	var troll = make_player()
	troll.race = "Troll"
	check(int(RewardsManager.roll_material_drops({"current_floor": 1, "is_boss_fight": true, "enemies": [troll]}).get("troll_fang", 0)) == 2, "a troll boss always drops 2 Troll Fangs")
	var rand_trophy := false
	for i in range(400):
		if ItemManager.get_random_material() in ItemManager.trophy_materials:
			rand_trophy = true
	check(not rand_trophy and ItemManager.trophy_materials.size() == 4, "trophies only come from their race")
	var gp = make_player()
	gp.inventory.add_item(ItemManager.get_item("goblin_ear"), 10)
	var pts0 := GuildManager.get_points(gp)
	var c0: int = gp.currency.copper
	var quote := Market.quote(gp, "goblin_ear", 8.0, 10)   # the town market sets the pay (8c each at normal supply)
	var sale = GuildManager.sell_trophy(gp, "goblin_ear")
	check(sale.ok and gp.count_owned("goblin_ear") == 0 and gp.currency.copper == c0 + quote and quote > 40 and quote <= 80 and GuildManager.get_points(gp) == pts0 + 2,
		"the Guild buys 10 Goblin Ears at the market price (%dc; 80c before the glut) and 2 Guild Points" % quote)
	gp.inventory.add_item(ItemManager.get_item("troll_fang"), 100)
	GuildManager.sell_trophy(gp, "troll_fang")
	check(GuildManager.trophy_points_left(gp) == 0 and GuildManager.get_points(gp) == pts0 + 15, "trophy points are capped each week (%d)" % GuildManager.get_points(gp))
	var rec = AlchemyManager.get_recipe("nyxaras_tear")
	check(String(rec.get("output", "")) == "nyxaras_tear" and rec.ingredients.has("fairy_wing"), "the Alchemist brews Nyxara's Tear from fairy wings")
	var smith = make_player()
	smith.currency.copper = 5000
	smith.max_floor_unlocked = 3
	check(not BlacksmithManager.can_forge(smith, "goblin_cleaver"), "the Forge needs the trophies")
	for m in BlacksmithManager.forge_recipe("goblin_cleaver").ingredients:
		smith.inventory.add_item(ItemManager.get_item(String(m)), int(BlacksmithManager.forge_recipe("goblin_cleaver").ingredients[m]))
	var f = BlacksmithManager.forge(smith, "goblin_cleaver")
	var made = f.get("item")
	check(f.ok and made.display_name == "Goblin-Ear Cleaver" and ItemManager.RARITY_TIER.get(made.rarity, 0) >= 1 and smith.count_owned("goblin_ear") == 0,
		"the Forge makes a Goblin-Ear Cleaver (%s) from goblin ears" % (made.rarity if made else String(f.reason)))
	# the screens: Guild Trophies tab, Blacksmith Forge tab
	gp.inventory.add_item(ItemManager.get_item("orc_snout"), 3)
	var guild = load("res://scenes/town/GuildScene.tscn").instantiate()
	guild.set_player(gp)
	add_child(guild)
	guild._set_tab(guild.Tab.TROPHIES)
	check(guild.bounty_list.item_count == 1 and "Trophies" in String(guild.details.text), "the Guild's Trophies tab lists your trophies")
	guild._on_primary_pressed()
	check(gp.count_owned("orc_snout") == 0, "and sells them")
	guild.queue_free()
	var bs = load("res://scenes/town/BlacksmithScene.tscn").instantiate()
	bs.set_player(smith)
	add_child(bs)
	bs._set_mode(bs.Mode.FORGE)
	check(bs.gear_list.item_count == BlacksmithManager.forge_ids().size() and bs.action_button.text == "Forge", "the Blacksmith's Forge tab lists the designs")
	bs._on_gear_selected(1)
	bs._on_action_pressed()
	check(bs.status_label.text != "", "pressing Forge without materials explains why (%s)" % bs.status_label.text)
	bs.queue_free()

func _enchant_checks() -> void:
	var p = make_player()
	var sword = _make_gear("common")
	sword.status_effect_type = Skill.StatusEffect.NONE
	sword.stat_modifiers = {}
	p.inventory.add_item(sword, 1)
	p.currency.copper = 100000
	check(EnchantManager.next_rarity(sword) == "uncommon", "an enchant raises common to uncommon")
	var cost = EnchantManager.get_cost(sword, "ember")
	check(cost.materials.get("embershard_fragment", 0) == 3 and not cost.materials.has("monster_core"), "the enchant's material pays for it (%s)" % str(cost))
	check(not EnchantManager.can_afford(p, cost), "no materials = can't enchant")
	_give(p, "embershard_fragment", 40)
	_give(p, "monster_core", 5)
	var dmg = sword.damage
	sword.enchant_fails = 99   # force success for the effect check
	var r = EnchantManager.enchant(p, sword, "ember")
	check(r.ok and r.success and sword.rarity == "uncommon" and sword.enchants == ["Ember"], "a successful enchant raises the rarity and records the enchant (%s)" % r.reason)
	check(sword.damage > dmg and sword.stat_modifiers.get(Skill.AttributeTarget.STRENGTH, 0) > 0, "it rescales damage (%d -> %d) and adds Strength" % [dmg, sword.damage])
	check(sword.status_effect_type == Skill.StatusEffect.BURN and sword.status_effect_chance > 0.0, "an Ember weapon can Burn")
	check(p.count_owned("embershard_fragment") == 37 and sword.enchant_fails == 0, "materials spent, Attuned reset")
	# failure: payment lost, item unchanged, Attuned grows
	var helm = _make_gear("magic", false)
	p.inventory.add_item(helm, 1)
	var before = [helm.rarity, helm.armor_value, helm.stat_modifiers.duplicate()]
	var base_chance = EnchantManager.get_success_chance(helm, p)
	_give(p, "frostroot_chunk", 20)
	helm.enchant_fails = -20   # forces a 0% chance
	var frost_before = p.count_owned("frostroot_chunk")
	var res = EnchantManager.enchant(p, helm, "frost")
	check(res.ok and not res.success and helm.rarity == before[0] and helm.armor_value == before[1] and helm.stat_modifiers == before[2],
		"a failed enchant leaves the item unharmed")
	check(p.count_owned("frostroot_chunk") < frost_before and helm.enchant_fails == -19, "a failed enchant loses the materials and adds Attuned")
	helm.enchant_fails = 2
	check(is_equal_approx(EnchantManager.get_success_chance(helm, p), min(1.0, base_chance + 0.2)), "each earlier failure adds +10%% (Attuned x2: %d%%)" % int(EnchantManager.get_success_chance(helm, p) * 100))
	helm.enchant_fails = 99
	EnchantManager.enchant(p, helm, "frost")
	check(helm.rarity == "rare" and helm.enchants == ["Frost"], "magic -> rare with Frost")
	# cap: nothing above Epic
	var epic = _make_gear("epic")
	check(not EnchantManager.can_enchant(epic) and not EnchantManager.can_enchant(_make_gear("legendary")), "enchanting stops at Epic")
	# equipped items keep the character's bonuses in sync
	var ring = _make_gear("common", false)
	ring.stat_modifiers = {}
	ring.enchant_fails = 99
	p.equipment[ring.slot] = ring
	ring.apply_stat_modifiers(p)
	_give(p, "glowcap_mushroom", 5)
	var faith_before = int(p.equipment_bonuses.get("faith", 0))
	EnchantManager.enchant(p, ring, "glow")
	check(int(p.equipment_bonuses.get("faith", 0)) == faith_before + int(ring.stat_modifiers.get(Skill.AttributeTarget.FAITH, 0)), "enchanting worn gear updates the character's bonuses")
	p.equipment[ring.slot] = null
	# save round trip
	var d = sword.get_upgrade_save_data()
	var copy = _make_gear("common")
	copy.apply_upgrade_save_data(d)
	check(copy.enchants == ["Ember"], "enchants survive a save")

func _blacksmith_checks() -> void:
	var p = make_player()
	var sword = _make_gear("rare")
	var base_dmg = sword.damage
	var base_name = sword.display_name
	sword.set_upgrade_level(3)
	check(sword.damage == int(round(base_dmg * 1.24)) and sword.display_name == "+3 " + base_name,
		"+3 = +24%% damage and '+3' name (%d -> %d)" % [base_dmg, sword.damage])
	sword.set_upgrade_level(0)
	check(sword.damage == base_dmg and sword.display_name == base_name, "upgrade math never compounds (back to base at +0)")
	
	# Cost: gold = value x 0.25 x L, ore x L, +wood for weapons; reinforcement +25%/step
	var c1 = BlacksmithManager.get_upgrade_cost(sword, 0)
	var gpl = float(BlacksmithManager.cfg.get("gold_per_level", 0.5))
	check(c1.gold == max(10, int(round(sword.value * gpl))) and c1.materials.get("iron_ore", 0) == 1 and c1.materials.get("wood", 0) == 1,
		"+1 costs value x %d%%, 1 iron ore, 1 wood (%s)" % [int(gpl * 100), str(c1)])
	var c2 = BlacksmithManager.get_upgrade_cost(sword, 2)
	check(c2.gold == int(ceil(c1.gold * 1.5)) and c2.materials.iron_ore == 2, "2 reinforcement steps = +50%% cost (%s)" % str(c2))
	check(BlacksmithManager.get_success_chance(sword, 0) == 1.0, "+1..+3 always succeed")
	sword.set_upgrade_level(3)
	check(is_equal_approx(BlacksmithManager.get_success_chance(sword, 0), 0.9) and BlacksmithManager.steps_to_guarantee(sword) == 1,
		"+4 is 90%, one reinforcement step guarantees it")
	sword.set_upgrade_level(5)
	check(BlacksmithManager.get_upgrade_cost(sword, 0).materials.has("monster_core"), "+6 needs a Monster Core")
	
	# A guaranteed upgrade spends the payment (pack/stash) and levels up
	var armor = _make_gear("uncommon", false)
	armor.type = "mail"   # mail takes ore (cloth and leather are checked below)
	p.inventory.add_item(armor, 1)
	p.currency.copper = 1000
	_give(p, "iron_ore", 10)
	var r = BlacksmithManager.upgrade(p, armor, 0)
	check(r.ok and r.success and armor.upgrade_level == 1 and p.count_owned("iron_ore") == 9 and p.currency.copper < 1000,
		"successful upgrade spends ore/gold and gives +1")
	
	# Failure below +7: item kept, Tempered stacks, payment lost
	var mid = _make_gear("legendary")
	mid.set_upgrade_level(4)
	p.currency.copper = 1000000
	_give(p, "mithril_ore", 500); _give(p, "adamant_ore", 500); _give(p, "wood", 500); _give(p, "monster_core", 200)
	var failed_mid := false
	for i in range(60):
		mid.set_upgrade_level(4); mid.tempered = 0
		r = BlacksmithManager.upgrade(p, mid, 0)
		if not r.success:
			failed_mid = mid.upgrade_level == 4 and mid.tempered == 1
			break
	check(failed_mid, "failing +4 -> +5 keeps the item at +4 and adds Tempered")
	check(is_equal_approx(BlacksmithManager.get_success_chance(mid, 0), 0.85), "Tempered adds +5% to the next try")
	
	# Failure at +7 or higher drops a level
	var high = _make_gear("legendary")
	var dropped := false
	for i in range(80):
		high.set_upgrade_level(9); high.tempered = 0
		r = BlacksmithManager.upgrade(p, high, 0)
		if not r.success:
			dropped = high.upgrade_level == 8
			break
	check(dropped, "failing at +9 drops the item to +8")
	high.tempered = 3
	high.set_upgrade_level(1)
	r = BlacksmithManager.upgrade(p, high, 0)
	check(r.success and high.tempered == 0, "Tempered resets after a success")
	var capped = _make_gear("common"); capped.set_upgrade_level(3)
	check(not BlacksmithManager.can_upgrade(capped) and not BlacksmithManager.upgrade(p, capped, 0).ok, "common gear caps at +3")
	
	# Salvage: pack item -> ore by item level; equipped items refused
	var junk = _make_gear("magic")
	p.inventory.add_item(junk, 1)
	var iron_before = p.count_owned("iron_ore")
	r = BlacksmithManager.salvage(p, junk)
	check(r.ok and r.materials.get("iron_ore", 0) >= 3 and p.count_owned("iron_ore") >= iron_before + 3
		and not p.inventory.items.has(junk.inventory_key), "salvaging a magic item gives 3-4 iron ore and removes it")
	var worn = _make_gear("rare")
	p.equipment["main_hand"] = worn
	check(not BlacksmithManager.salvage(p, worn).ok, "can't salvage equipped gear")

	# Favourites (★) are never salvaged; Salvage All takes a rarity and keeps them
	var fp = make_player()   # a clean pack: the checks above leave gear behind
	var fav = _make_gear("uncommon"); fav.favorite = true
	var u1 = _make_gear("uncommon"); var u2 = _make_gear("uncommon")
	var other = _make_gear("rare")
	for g in [fav, u1, other]:
		fp.inventory.add_item(g, 1)
	fp.stash.add_item(u2, 1)
	check(not BlacksmithManager.salvage(fp, fav).ok, "a favourite can't be salvaged")
	check(BlacksmithManager.salvage_rarity_items(fp, "uncommon", false).size() == 1, "Salvage All without the stash takes only the pack")
	var bulk = BlacksmithManager.salvage_rarity(fp, "uncommon")
	check(bulk.count == 2 and bulk.kept == 1 and fp.inventory.items.has(fav.inventory_key)
		and fp.inventory.items.has(other.inventory_key) and not fp.stash.items.has(u2.inventory_key),
		"Salvage All breaks every uncommon piece, keeps the favourite and other rarities (%s)" % bulk.reason)
	check(ScreenChrome.item_row(fav).begins_with("★"), "favourites show a star in lists")
	var fav_save: Dictionary = fav.get_upgrade_save_data()
	var fav_back = _make_gear("uncommon"); fav_back.apply_upgrade_save_data(fav_save)
	check(fav_back.favorite, "the favourite mark is saved with the item")
	ItemFavorites.toggle([u1, fav])
	check(u1.favorite and fav.favorite, "toggling a mixed selection marks them all")
	ItemFavorites.toggle([u1, fav])
	check(not u1.favorite and not fav.favorite, "toggling an all-marked selection clears them")
	
	# Caster off-hand bonuses now apply, survive recalculation, and scale with upgrades
	var mage = make_player()
	var ward0 = mage.spell_ward
	var tome: Equipment = ItemManager.create_equipment_for_floor("tome", 1)
	mage.equipment["off_hand"] = tome
	tome.apply_effects(mage)
	var tome_ward = tome.get_flat_bonuses().get("spell_ward", 0.0)
	check(tome_ward > 0 and is_equal_approx(mage.spell_ward, ward0 + tome_ward), "equipped Tome adds its Spell Ward (+%.1f) - was never applied" % tome_ward)
	mage.apply_buff(Skill.AttributeTarget.STRENGTH, 2, 3)  # triggers a full recalculation
	check(is_equal_approx(mage.spell_ward, ward0 + tome_ward), "equipment bonus survives stat recalculation")
	tome.set_upgrade_level(3)
	mage.calculate_secondary_attributes()
	check(is_equal_approx(mage.spell_ward, ward0 + tome_ward * 1.24), "upgrading the Tome +3 scales its bonuses by +24%")
	
	# Upgrades survive save/load (pack and equipped), with item level and value
	worn.set_upgrade_level(2)
	worn.tempered = 1
	var worn_dmg = worn.damage
	armor.item_level = 7
	p.name = "ZZ_SmokeTest_Smith"
	SaveManager.save_game(p)
	var loaded = SaveManager.load_game(p.name)
	SaveManager.delete_character(p.name)
	var lw: Equipment = loaded.equipment.get("main_hand") if loaded else null
	var la: Equipment = null
	if loaded:
		for key in loaded.inventory.items:
			if loaded.inventory.items[key].item is Equipment and loaded.inventory.items[key].item.upgrade_level == 1:
				la = loaded.inventory.items[key].item
	check(lw != null and lw.upgrade_level == 2 and lw.damage == worn_dmg and lw.tempered == 1 and lw.display_name.begins_with("+2 "),
		"equipped +2 item survives save/load")
	check(la != null and la.item_level == 7, "pack item keeps upgrade and item level through save/load")
	# One more upgrade after load uses the saved base (no compounding)
	if lw:
		lw.set_upgrade_level(3)
		check(lw.damage == int(round(lw.base_damage * 1.24)), "upgrades after reload use the original base stats")

# ------------------------------------------------------------------ guild bounties

func _guild_checks() -> void:
	var p = make_player()
	p.name = "ZZ_SmokeTest_Guild"
	p.max_floor_unlocked = 3
	DungeonStateManager.active_player = p
	var messages: Array = []
	var on_msg = func(t): messages.append(t)
	GuildManager.progress_message.connect(on_msg)
	
	var board = GuildManager.get_board(p)
	var resolved := true
	for b in board:
		if "{" in b.title or b.title == "" or (b.target.has("location") and not LocationManager.has_location(b.target.location)):
			resolved = false
	check(board.size() == 3 and resolved, "board rolls 3 bounties with resolved placeholders (%s)" % ", ".join(board.map(func(b): return b.title)))
	var first_uid = int(board[0].uid)
	check(GuildManager.accept(p, first_uid).ok and GuildManager.get_active(p).size() == 1 and GuildManager.state(p).board.size() == 2,
		"accepting moves a bounty from the board to active")
	GuildManager.state(p).active.clear()
	
	# KILL filters: location + race; class (bosses count for their minion class)
	EnemyFactory.set_location("troll_caves")
	var troll = EnemyFactory.create_enemy(1, 1, 1)
	EnemyFactory.set_location("goblin_forest")
	var goblin = EnemyFactory.create_enemy(1, 1, 1)
	var purge = _bounty(p, "race_purge", "KILL", {"location": "troll_caves", "race": "Troll"}, 2)
	GameEvents.enemy_killed.emit(troll, "troll_caves", 1, false)
	GameEvents.enemy_killed.emit(troll, "the_dungeon", 1, false)   # wrong location
	GameEvents.enemy_killed.emit(goblin, "troll_caves", 1, false)  # wrong race
	check(int(purge.progress) == 1, "KILL counts only the right race at the right location")
	GameEvents.enemy_killed.emit(troll, "troll_caves", 1, false)
	check(GuildManager.is_complete(p, purge) and messages.any(func(m): return "complete" in m), "bounty completes and announces it in the combat log")
	
	var brutes = _bounty(p, "hunt_class", "KILL", {"location": "orc_plains", "class": "Brute"}, 5)
	var king = EnemyFactory.create_enemy(1, 1, 1); king.character_class = "King (Brute)"
	var mage = EnemyFactory.create_enemy(1, 1, 1); mage.character_class = "Mage"
	GameEvents.enemy_killed.emit(king, "orc_plains", 2, true)
	GameEvents.enemy_killed.emit(mage, "orc_plains", 2, false)
	check(int(brutes.progress) == 1, "a Brute King counts for a Brute bounty; a Mage doesn't")
	
	var boss = _bounty(p, "boss_hunt", "KILL_BOSS", {"location": "fairy_circles"}, 1)
	GameEvents.enemy_killed.emit(goblin, "fairy_circles", 2, false)
	check(int(boss.progress) == 0, "KILL_BOSS ignores regular enemies")
	GameEvents.enemy_killed.emit(king, "fairy_circles", 2, true)
	check(GuildManager.is_complete(p, boss), "KILL_BOSS completes on a boss kill at the location")
	
	var depth = _bounty(p, "depth_charge", "CLEAR_FLOOR", {"location": "orc_plains"}, 1)
	depth.floor = 2
	GameEvents.floor_cleared.emit(p, "orc_plains", 1)
	check(int(depth.progress) == 0, "clearing a lower floor doesn't count")
	GameEvents.floor_cleared.emit(p, "orc_plains", 2)
	check(GuildManager.is_complete(p, depth), "CLEAR_FLOOR completes when that floor is cleared")
	
	# Win streak; a Breather (momentum -> 0) resets it
	var streak = _bounty(p, "streak", "WIN_STREAK", {}, 3)
	GameEvents.expedition_started.emit("the_dungeon", 1)
	MomentumSystem.reset_momentum()
	GameEvents.battle_won.emit("the_dungeon", 1, 1, false)
	GameEvents.battle_won.emit("the_dungeon", 1, 2, false)
	MomentumSystem.gain_momentum(); MomentumSystem.reset_momentum()  # Breather
	GameEvents.battle_won.emit("the_dungeon", 1, 3, false)
	check(int(streak.progress) == 2 and not GuildManager.is_complete(p, streak), "a Breather resets the win streak (best %d/3)" % int(streak.progress))
	GameEvents.battle_won.emit("the_dungeon", 1, 4, false)
	GameEvents.battle_won.emit("the_dungeon", 1, 5, false)
	check(GuildManager.is_complete(p, streak), "3 wins in a row completes WIN_STREAK")
	
	# Turn in: gold + GP; DELIVER consumes items from pack/stash
	var gold0 = p.currency.copper
	var gp0 = GuildManager.get_points(p)
	var r = GuildManager.turn_in(p, int(purge.uid))
	check(r.ok and p.currency.copper == gold0 + int(purge.rewards.gold) and GuildManager.get_points(p) == gp0 + int(purge.rewards.points),
		"turn-in pays gold and Guild Points")
	check(not GuildManager.turn_in(p, int(brutes.uid)).ok, "unfinished bounties can't be turned in")
	var deliver = _bounty(p, "supply_run", "DELIVER", {}, 4)
	deliver.item = "wood"
	p.take_owned("wood", p.count_owned("wood"))   # earlier random rewards may have paid out wood
	check(not GuildManager.is_complete(p, deliver), "DELIVER isn't complete without the items")
	p.stash.add_item(ItemManager.get_item("wood"), 5)
	check(GuildManager.turn_in(p, int(deliver.uid)).ok and p.count_owned("wood") == 1, "DELIVER turn-in takes 4 wood from the stash")
	
	# Abandon: fee (no demerit) or demerit
	p.currency.copper = 100000
	var fee = GuildManager.get_abandon_fee(brutes)
	var dem0 = GuildManager.get_demerits(p)
	r = GuildManager.abandon(p, int(brutes.uid), true)
	check(r.ok and p.currency.copper == 100000 - fee and GuildManager.get_demerits(p) == dem0, "abandon with fee: pay 25%% of the gold, no demerit (%d)" % fee)
	var quit_me = _bounty(p, "hunt_class", "KILL", {"location": "orc_plains", "class": "Mage"}, 5)
	GuildManager.state(p).points = 30
	r = GuildManager.abandon(p, int(quit_me.uid), false)
	check(r.ok and GuildManager.get_demerits(p) == dem0 + 1 and GuildManager.get_points(p) == 30 - GuildManager.get_point_penalty(quit_me),
		"abandon without paying: demerit and -50% of its GP")
	
	# Deadlines: 3 expeditions, unfinished bounties fail; finished ones wait
	var late = _bounty(p, "hunt_class", "KILL", {"location": "orc_plains", "class": "Shaman"}, 9)
	var dem1 = GuildManager.get_demerits(p)
	for i in range(3):
		GameEvents.expedition_ended.emit("the_dungeon", true)
	check(not GuildManager.get_active(p).has(late) and GuildManager.get_demerits(p) == dem1 + 1, "missing the deadline (3 one-day expeditions) fails the bounty with a demerit")
	check(GuildManager.get_active(p).has(boss) and GuildManager.get_active(p).has(depth), "finished bounties don't expire before turn-in")
	check(GuildManager.state(p).board.size() == 3, "the board refreshes after 3 days")
	
	var fee_r = GuildManager.get_reroll_fee(p)
	var c0 = p.currency.copper
	check(GuildManager.reroll_board(p).ok and p.currency.copper == c0 - fee_r, "paid reroll (%d)" % fee_r)
	
	# Save/load keeps guild state
	SaveManager.save_game(p)
	var loaded = SaveManager.load_game(p.name)
	SaveManager.delete_character(p.name)
	check(loaded != null and GuildManager.get_points(loaded) == GuildManager.get_points(p) and GuildManager.get_demerits(loaded) == GuildManager.get_demerits(p)
		and GuildManager.get_active(loaded).size() == GuildManager.get_active(p).size() and GuildManager.state(loaded).board.size() == 3,
		"guild state survives save/load")
	if loaded:
		var lb = GuildManager.get_active(loaded)[0]
		DungeonStateManager.active_player = loaded
		check(GuildManager.is_complete(loaded, lb), "loaded bounties keep their progress")
	
	GuildManager.progress_message.disconnect(on_msg)
	DungeonStateManager.active_player = null
	EnemyFactory.set_location("the_dungeon")

# ------------------------------------------------------------------ full battles

## Adventurer ranks (data/ranks.json, RankManager.gd)
func _rank_checks() -> void:
	var p = make_player()
	p.name = "ZZ_SmokeTest_Rank"
	var prev_active = DungeonStateManager.active_player
	DungeonStateManager.active_player = p
	check(RankManager.get_rank(p) == "F" and RankManager.floor_cap(p) == 5, "new adventurers are F-Rank, floors capped at 5")
	p.location_progress["goblin_forest"] = 9
	check(RankManager.start_floor_limit(p, "goblin_forest") == 5, "the rank cap limits the starting floor (unlocked 9, start <= 5)")
	check(not AlchemyManager.is_known(p, "smoke_bomb"), "rank-gated recipe unknown at F")
	check(not RankManager.start_trial(p).ok, "no promotion trial without the Guild Points")
	var gs = GuildManager.state(p)
	gs.points = 40
	gs.demerits = 3
	check(RankManager.promotion_status(p).trial_state == "demerits" and not RankManager.start_trial(p).ok, "3 demerits block promotion")
	var work = _bounty(p, "hunt_class", "KILL", {}, 1)
	work.progress = 1
	check(GuildManager.turn_in(p, int(work.uid)).ok and GuildManager.get_demerits(p) == 2, "completing a bounty works off a demerit")
	gs.demerits = 0
	gs.points = 40
	check(RankManager.start_trial(p).ok and not RankManager.get_trial(p).is_empty(), "with 40 GP the E-Rank trial can be taken")
	check(GuildManager.active_count(p) == 0, "the trial doesn't use an active-bounty slot")
	var trial = RankManager.get_trial(p)
	for b in GuildManager.get_active(p):   # trials skip the deadline tick
		if b.get("trial", false):
			check(int(b.deadline) == 0, "trials have no deadline")
	EnemyFactory.set_location("goblin_forest")
	var boss = EnemyFactory.create_boss(2, 6, 0)
	GameEvents.enemy_killed.emit(boss, "goblin_forest", 2, true)
	check(not GuildManager.is_complete(p, trial), "a floor-2 boss doesn't satisfy a floor-3+ trial")
	GameEvents.enemy_killed.emit(boss, "orc_plains", 4, true)
	check(not GuildManager.is_complete(p, trial), "a boss elsewhere doesn't count")
	GameEvents.enemy_killed.emit(boss, "goblin_forest", 3, true)
	check(GuildManager.is_complete(p, trial), "the Goblin Forest floor-3 boss completes the trial")
	var money = p.currency.copper
	var r = GuildManager.turn_in(p, int(trial.uid))
	check(r.ok and RankManager.get_rank(p) == "E" and p.currency.copper > money, "turning in the trial promotes to E (%s)" % r.reason)
	check(RankManager.floor_cap(p) == 8 and AlchemyManager.is_known(p, "smoke_bomb"), "E-Rank: floors to 8 and the Smoke Bomb recipe")
	RankManager.promote(p, "D")
	check(p.carry_limit == 10 and GuildManager.board_size(p) == 4, "D-Rank: carry limit 10, 4 bounties on the board")
	GuildManager.refresh_board(p)
	check(GuildManager.get_board(p).size() == 4, "the board posts 4 bounties at D")
	check(not GuildManager.get_board(p).any(func(b): return b.template == "royal_writ"), "C-Rank bounties don't show at D")
	RankManager.promote(p, "A")
	check(RankManager.floor_cap(p) == 0 and not RankManager.is_floor_capped(p, 25), "A-Rank: no floor cap")
	check(not RankManager.promote(p, "C").begins_with("Promoted"), "promotion never lowers your rank")
	DungeonStateManager.active_player = prev_active
	EnemyFactory.set_location(LocationManager.DEFAULT_LOCATION)

## Omens (and boons) modify the current expedition only.
func _run_state_checks() -> void:
	RunState.clear()
	var foe = EnemyFactory.create_enemy(1, 2, 1)
	var dmg = foe.damage_multiplier
	var hp = foe.max_hp
	var need = BattleRules.break_max(foe, false)
	RunState.set_omens(["bloodmoon", "ironhide", "brittle", "discord"])
	check(RunState.omens.size() == int(RunState.omen_data().get("max_omens", 3)), "Omens are capped (%d)" % RunState.omens.size())
	check(is_equal_approx(RunState.reward_bonus(), 0.5), "Omen loot bonus adds up (+%d%%)" % int(RunState.reward_bonus() * 100))
	RunState.apply_to_enemies([foe])
	check(foe.damage_multiplier > dmg * 1.15 and foe.max_hp > hp and foe.current_hp == foe.max_hp, "Bloodmoon + Ironhide: harder-hitting, tougher enemies")
	RunState.apply_to_enemies([foe])
	check(is_equal_approx(foe.damage_multiplier, dmg * 1.2), "Omens apply to an enemy only once")
	check(BattleRules.break_max(foe, false) == max(1, need - 1) and BattleRules.break_max(foe, true) == max(1, int(BattleRules.cfg().break.hero_hits) - 1), "Brittle: one fewer hit to Break, for heroes too")
	var w = RewardsManager.roll_wave_rewards({"current_wave": 1, "current_floor": 1, "is_boss_fight": false, "enemies": [], "momentum_level": 0})
	RunState.clear()
	var w0 = RewardsManager.roll_wave_rewards({"current_wave": 1, "current_floor": 1, "is_boss_fight": false, "enemies": [], "momentum_level": 0})
	check(w.currency == int(round(w0.currency * 1.5)), "Omens boost wave gold (%d vs %d)" % [w.currency, w0.currency])
	RunState.set_omens(["dim_sight"])
	check(Bestiary.shown_weaknesses(make_player(), foe) == ["???"], "Dim Sight hides every weakness")
	RunState.clear()
	# Boons: picked after bosses, also run-long
	var offer = BoonPicker.offer()
	check(offer.size() == int(RunState.boon_data().get("offer_count", 3)), "a boss offers %d boons" % offer.size())
	RunState.add_boon("ruthless")
	RunState.add_boon("steadfast")
	check(not BoonPicker.offer(99).has("ruthless"), "boons you hold aren't offered again")
	check(BattleRules.break_max(foe, false) == max(1, need - 1) and BattleRules.break_max(foe, true) == int(BattleRules.cfg().break.hero_hits) + 1, "Ruthless and Steadfast shift Break thresholds")
	RunState.add_boon("keen_eye")
	check(not Bestiary.shown_weaknesses(make_player(), foe).has("???") or BattleRules.weaknesses(foe).is_empty(), "Keen Eye shows every weakness")
	RunState.add_boon("plunder")
	var wp = RewardsManager.roll_wave_rewards({"current_wave": 1, "current_floor": 1, "is_boss_fight": false, "enemies": [], "momentum_level": 0})
	check(wp.currency == int(round(w0.currency * 1.25)), "Plunder: +25% wave gold")
	GameEvents.expedition_ended.emit("the_dungeon", true)
	check(RunState.omens.is_empty() and RunState.boons.is_empty(), "Omens and boons end with the expedition")


## Packs (data/packs.json): base slots, backpacks, loot over the limit kept
## but Overburdened (Agility, Vitality, Fortitude).
func _backpack_checks() -> void:
	var p = CharacterFactory.create_character("Packer", "Hume", "Myrmidon", true)
	p.inventory.clear()
	Packs.sync(p)
	var base := int(Packs.cfg().get("base_capacity", 50))
	check(p.inventory.capacity == base, "pack: base capacity %d" % base)
	var eq_ids := ["short_sword", "plate_armor", "buckler"]
	var n := 0
	while p.inventory.items.size() < base:
		var e = ItemManager.create_equipment_for_floor(eq_ids[n % 3], 1)
		n += 1
		if e == null or not p.inventory.add_item(e, 1):
			break
	check(p.inventory.items.size() == base, "pack: fills to its limit")
	var extra = ItemManager.create_equipment_for_floor("short_sword", 1)
	check(not p.inventory.add_item(extra, 1), "pack: a full pack refuses a normal add")
	check(Packs.over(p) == 0 and Packs.flat(p).is_empty(), "pack: at the limit, not Overburdened")
	p.calculate_secondary_attributes()
	var agi0 := int(p.get_attribute_breakdown("agility").total)
	var vit0 := int(p.get_attribute_breakdown("vitality").total)
	for i in range(3):
		check(p.inventory.add_item(ItemManager.create_equipment_for_floor("buckler", 1), 1, true), "pack: loot is carried over the limit (%d)" % i)
	check(Packs.over(p) == 3, "pack: 3 over the limit")
	p.calculate_secondary_attributes()
	var per: Dictionary = Packs.cfg().get("overburdened", {}).get("per_slot", {})
	check(int(p.get_attribute_breakdown("agility").total) == agi0 + int(per.get("agility", 0)) * 3, "pack: Overburdened lowers agility")
	check(int(p.get_attribute_breakdown("vitality").total) == vit0 + int(per.get("vitality", 0)) * 3, "pack: Overburdened lowers vitality")
	check(Packs.describe(p).begins_with("Overburdened"), "pack: describes the burden")
	# a backpack: costs copper, raises the limit, lifts the burden
	p.currency.copper = 0
	check(not Packs.buy(p).ok, "pack: can't buy a backpack with no money")
	var t1: Dictionary = Packs.next(p)
	p.currency.copper = int(t1.price) + 5
	var r = Packs.buy(p)
	check(r.ok and p.currency.copper == 5, "pack: buying the %s costs its price" % t1.name)
	check(p.inventory.capacity == base + int(t1.slots), "pack: the backpack adds its slots")
	check(Packs.over(p) == 0 and Packs.flat(p).is_empty(), "pack: a bigger pack lifts the burden")
	p.calculate_secondary_attributes()
	check(int(p.get_attribute_breakdown("agility").total) == agi0, "pack: agility back once unburdened")
	check(Packs.next(p) != t1, "pack: the next tier is offered")
	for i in range(Packs.tiers().size()):
		p.currency.copper = 1000000
		Packs.buy(p)
	check(Packs.next(p).is_empty() and Packs.why_not_buy(p) != "", "pack: nothing past the best pack")
	# saves keep the backpack; old 30-slot limits are lifted on load
	var cap: int = p.inventory.capacity
	p.inventory.capacity = 30
	Packs.sync(p)
	check(p.inventory.capacity == cap, "pack: sync restores the limit from the backpack owned")
	# loot through add_to_pack(force) stays in the pack
	var q = CharacterFactory.create_character("Packer2", "Hume", "Myrmidon", true)
	q.inventory.clear()
	q.inventory.capacity = 1
	q.inventory.add_item(ItemManager.create_equipment_for_floor("buckler", 1), 1)
	var mat = ItemManager.get_item("iron_ore") if ItemManager.get_item("iron_ore") else null
	if mat:
		var placed = q.add_to_pack(mat, 2, true)
		check(int(placed.pack) == 2 and q.inventory.get_quantity(mat.id) == 2, "pack: forced loot goes in the pack, not home")
