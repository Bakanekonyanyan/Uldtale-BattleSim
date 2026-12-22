# res://scripts/resources/StarterKits.gd
# What a new hero sets out with (data/starter_kits.json): a class weapon (and
# off-hand), plain armour in a weight they're trained in, and a few potions
# for everyone. Given once, at character creation (CharacterCreation._create).
class_name StarterKits
extends RefCounted

static func cfg() -> Dictionary:
	var d = DataRegistry.get_data("starter_kits")
	return d if d is Dictionary else {}

static func kit(cls: String) -> Dictionary:
	return cfg().get("classes", {}).get(cls, {})

## Equip the class kit and pack the shared items. Returns what was given.
static func apply(player: CharacterData) -> Array:
	var given: Array = []
	if not bool(cfg().get("settings", {}).get("enabled", true)):
		return given
	var k := kit(player.character_class)
	for id in k.get("equip", []):
		var it := ItemManager.create_starter_equipment(String(id))
		if it == null:
			continue
		player.inventory.add_item(it, 1)
		if it.can_equip(player):
			player.equip_item(it)
		given.append(it.display_name)
	for id in k.get("pack", []):   # spares (a Myrmidon's second weapon)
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
	player.current_hp = player.max_hp
	player.current_mp = player.max_mp
	player.current_sp = player.max_sp
	return given
