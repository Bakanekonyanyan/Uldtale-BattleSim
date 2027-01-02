# Inventory.gd
class_name Inventory
extends Resource

@export var items: Dictionary = {}  # Dictionary of item_name: {item: Item, quantity: int}
static var _key_seq: int = 0

## A key no other entry in `taken` has. (The clock alone repeated within a
## millisecond: two drops shared a key and the second replaced the first.)
static func new_key(id: String, taken: Dictionary) -> String:
	var k := ""
	while k == "" or taken.has(k):
		_key_seq += 1
		k = "%s_%d_%d" % [id, Time.get_ticks_msec(), _key_seq]
	return k

@export var capacity: int = 50   # Packs.sync sets it from data/packs.json + your backpack

## `force`: carry it even over the limit (loot: you're Overburdened, see Packs).
func add_item(item: Item, quantity: int = 1, force: bool = false) -> bool:
	# Equipment should never stack - each piece is unique with its own rarity
	if item is Equipment:
		# Generate a unique key for this equipment piece
		var unique_key = new_key(item.id, items)
		
		# Store the key in the equipment so we can remove it later
		item.inventory_key = unique_key
		
		# Make sure we don't exceed capacity
		if items.size() >= capacity and not force:
			Log.debug("inventory", "✘ Inventory is full, can't add ", item.display_name)
			return false
		
		# Add as unique item with quantity 1
		items[unique_key] = {"item": item, "quantity": 1}
		Log.debug("inventory", " Added unique equipment: '%s' (rarity: %s, damage: %d, armor: %d, mods: %s) with key: %s" % [
			item.display_name, 
			item.rarity, 
			item.damage, 
			item.armor_value,
			item.stat_modifiers,
			unique_key
		])
		return true
	
	# Regular items can stack
	if items.size() >= capacity and item.id not in items and not force:
		Log.debug("inventory", "✘ Inventory is full, can't add ", item.display_name)
		return false
	
	if item.id in items:
		items[item.id].quantity += quantity
	else:
		items[item.id] = {"item": item, "quantity": quantity}
	
	Log.debug("inventory", " Added %dx %s to inventory" % [quantity, item.display_name])
	return true

func remove_item(item_id: String, quantity: int = 1) -> bool:
	if item_id not in items or items[item_id].quantity < quantity:
		Log.debug("inventory", "✘ Failed to remove item from inventory: ", item_id)
		return false
	
	items[item_id].quantity -= quantity
	if items[item_id].quantity == 0:
		items.erase(item_id)
	
	Log.debug("inventory", " Successfully removed %d of item %s from inventory" % [quantity, item_id])
	return true

func get_item(item_name: String) -> Item:
	return items[item_name].item if item_name in items else null

func get_quantity(item_name: String) -> int:
	return items[item_name].quantity if item_name in items else 0

func clear():
	items.clear()
