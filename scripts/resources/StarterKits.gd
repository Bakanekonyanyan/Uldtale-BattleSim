# res://scripts/resources/StarterKits.gd
# What a new hero sets out with (data/starter_kits.json): a class weapon (and
# off-hand), plain armour in a weight they're trained in, and a few potions
# for everyone. Given once, at character creation (CharacterCreation._create);
# characters made before kits existed get it once on load (SaveManager), into
# empty slots only (fill_only): nothing they wear is replaced.
class_name StarterKits
extends RefCounted

static func cfg() -> Dictionary:
	var d = DataRegistry.get_data("starter_kits")
	return d if d is Dictionary else {}

static func kit(cls: String) -> Dictionary:
	return cfg().get("classes", {}).get(cls, {})

## Equip the class kit and pack the shared items. Returns what was given.
## fill_only: an existing character - only empty slots, no spares, HP kept.
static func apply(player: CharacterData, fill_only := false) -> Array:
	var given: Array = []
	player.town_state["starter_kit"] = true
	if not bool(cfg().get("settings", {}).get("enabled", true)):
		return given
	var k := kit(player.character_class)
	for id in k.get("equip", []):
		var it := ItemManager.create_starter_equipment(String(id))
		if it == null:
			continue
		if fill_only and not _fits(player, it):
			continue
		player.inventory.add_item(it, 1)
		if it.can_equip(player):
			player.equip_item(it)
		given.append(it.display_name)
	for id in ([] if fill_only else k.get("pack", [])):   # spares (a Myrmidon's second weapon)
		var sp := ItemManager.create_starter_equipment(String(id))
		if sp:
			player.inventory.add_item(sp, 1)
			given.append(sp.display_name)
	var items: Array = cfg().get("items", []).duplicate()
	items.append_array(k.get("items", []))
	for e in items:
		var item = ItemManager.get_item(String(e.id))
		if item:
			player.add_to_pack(item, int(e.get("qty", 1)))
			given.append("%s x%d" % [item.display_name, int(e.get("qty", 1))])
	player.calculate_secondary_attributes()
	if not fill_only:
		player.current_hp = player.max_hp
		player.current_mp = player.max_mp
		player.current_sp = player.max_sp
	return given

## Characters from before starter kits: once, into empty slots. Returns what was given.
static func grant_existing(player: CharacterData) -> Array:
	if player.town_state.has("starter_kit"):
		return []
	var given := apply(player, true)
	if not given.is_empty():
		WorldClock.add_news(player, "The Guild quartermaster issued you a starter kit: %s." % ", ".join(given), "guild")
	return given

## Would this piece go into an empty slot without taking anything off?
static func _fits(player: CharacterData, it: Equipment) -> bool:
	if not it.can_equip(player) or player.equipment.get(it.slot) != null:
		return false
	if it.slot == "off_hand":
		var main = player.equipment.get("main_hand")
		return main == null or not main.blocks_offhand or main.allows_offhand(player, it)
	if it.slot == "main_hand" and it.blocks_offhand and player.equipment.get("off_hand") != null:
		return it.allows_offhand(player, player.equipment.off_hand)
	return true
