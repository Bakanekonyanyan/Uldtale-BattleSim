# res://tests/smoke/smoke_base.gd
# Shared state and helpers for the smoke test: check(), make_player() and item/bounty helpers.
# Part of the smoke test (tests/battle_smoke_test.gd): each part extends the one
# before it, so every check can call the shared helpers directly.
extends Node

var failures: Array[String] = []
var passes := 0
var kills_seen := 0  # GameEvents.enemy_killed count

func check(cond: bool, label: String) -> void:
	if cond:
		passes += 1
		print("PASS: ", label)
	else:
		failures.append(label)
		print("FAIL: ", label)

func make_player(hp_override: int = -1) -> CharacterData:
	var p = CharacterFactory.create_character("Hero", "Hume", "Paladin", true)
	if hp_override == -2:  # strong hero for victory runs
		p.vitality += 200; p.strength += 400; p.dexterity += 100; p.agility += 200
		p.calculate_secondary_attributes()
		hp_override = -1
	p.current_hp = p.max_hp if hp_override < 0 else hp_override
	p.current_mp = p.max_mp
	p.current_sp = p.max_sp
	return p

func _give(p: CharacterData, id: String, qty: int) -> void:
	p.stash.add_item(ItemManager.get_item(id), qty)

func _make_gear(rarity: String, weapon := true) -> Equipment:
	var id = ItemManager.get_random_weapon() if weapon else ItemManager.get_random_armor()
	var e: Equipment = ItemManager.create_equipment_for_floor(id, 1)
	e.rarity = rarity
	e.item_level = 3
	if weapon and e.damage <= 0: e.damage = 12
	if not weapon and e.armor_value <= 0: e.armor_value = 6
	return e

func _bounty(p: CharacterData, tid: String, type: String, target: Dictionary, count: int) -> Dictionary:
	var b = GuildManager._instantiate(tid, p)
	b.type = type; b.target = target; b.count = count; b.progress = 0; b.deadline = 3
	GuildManager.state(p).active.append(b)
	return b
