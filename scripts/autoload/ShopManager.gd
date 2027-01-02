# res://scripts/autoload/ShopManager.gd
# Manages persistent shop inventory across game sessions
extends Node

# Two vendors, each with stock that refills at the start of every week (WorldClock):
#   "shop"   - the Market shop: consumables (data/shop.json "stock" caps how many
#              of each per week), a common piece of each weapon and armour, and
#              a few upgraded (+N) pieces.
#   "bazaar" - the Wandering Bazaar (data/bazaar.json): open one week each
#              season, with named gear and rare crafting materials.
# Stock lives in player.town_state["vendors"][vendor] = {week, left: {id: n},
# prices: {id: copper}, gear: [{save, price}]}, so it is saved with the world.

## Consumable base prices (data/shop.json): {item_id: {"price"}}
var consumable_inventory: Dictionary:
	get:
		var out := {}
		var prices: Dictionary = DataRegistry.section("shop", "consumables")
		for id in prices:
			out[id] = {"price": int(prices[id])}
		return out

# NEW: Buyback system (cleared when floor changes)
var buyback_inventory: Dictionary = {}  # item_key -> {item: Item/Equipment, price: int, quantity: int}
var last_floor: int = 0

## Weapons and armour the shop always carries one common piece of.
const COMMON_WEAPONS := ["short_sword", "longsword", "katana", "wakizashi", "dagger",
	"mace", "axe", "spear", "scepter", "staff", "greatsword",
	"lance", "curved_greatsword", "great_katana", "great_hammer",
	"great_axe", "halberd", "great_staff", "buckler", "shield", "great_shield"]
const COMMON_ARMOR := ["cloth_cap", "cloth_robe", "cloth_gloves", "cloth_pants", "cloth_shoes",
	"leather_helm", "leather_armor", "leather_gloves", "leather_leggings", "leather_boots",
	"mail_coif", "mail_hauberk", "mail_gauntlets", "mail_chausses", "mail_boots",
	"plate_helm", "plate_armor", "plate_gauntlets", "plate_greaves", "plate_sabatons"]

## What the shop pays `player` for an item (data/shop.json sell_fraction):
## looted gear sells low - it's for wearing, not a gold mine (see
## tests/economy_sim.tscn). No player = no background bonus.
func sell_price(item: Item, player: CharacterData = null) -> int:
	var f: Dictionary = DataRegistry.get_data("shop").get("sell_fraction", {})
	var frac = float(f.get("equipment", 0.2)) if item is Equipment else float(f.get("other", 0.5))
	var base: float = item.value * frac * Backgrounds.sell_mult(player)
	if not (item is Equipment) and Market.tracks(item.id):
		return Market.quote(player, item.id, base, 1)   # the town market (scarcity)
	return int(base)

## Sell `qty` of `item` to the shop: the copper you get. Materials and parts go
## into the town market, each unit at the supply it meets (Market.sell).
func sell_total(item: Item, qty: int, player: CharacterData = null) -> int:
	if player != null and not (item is Equipment) and Market.tracks(item.id):
		var f: Dictionary = DataRegistry.get_data("shop").get("sell_fraction", {})
		return Market.sell(player, item.id, item.value * float(f.get("other", 0.5)) * Backgrounds.sell_mult(player), qty)
	return sell_price(item, player) * qty

func get_consumable_item(item_id: String) -> Item:
	return ItemManager.get_item(item_id)

## Price of a consumable for `player`: base x the scarcity of its ingredients
## in the town market (brews; others drift week to week) x its current event
## (WorldClock). No player = the base price.
func get_consumable_price(item_id: String, player: CharacterData = null) -> int:
	var base = int(consumable_inventory.get(item_id, {}).get("price", 0))
	if base <= 0:
		return 0
	var m := Market.recipe_mult(player, item_id) if Market.enabled() and Market.has_recipe(item_id) else WorldClock.price_drift(item_id, player)
	return max(1, int(round(base * m * WorldClock.modifier(player, "consumable_price"))))

# ------------------------------------------------------------------ weeks

func week_of(player: CharacterData) -> int:
	return (WorldClock.day(player) - 1) / WorldClock.days_per_week()

## Is the Wandering Bazaar in town this week?
func bazaar_open(player: CharacterData) -> bool:
	if player == null:
		return false
	var wps := int(WorldClock.cfg.get("calendar", {}).get("weeks_per_season", 4))
	var w := int(DataRegistry.get_data("bazaar").get("week_of_season", 3))
	return week_of(player) % max(1, wps) == clamp(w, 1, wps) - 1

## A vendor's stock this week ("shop" or "bazaar"), rolled when the week changes.
func vendor(player: CharacterData, which := "shop") -> Dictionary:
	if not player.town_state.has("vendors"):
		player.town_state["vendors"] = {}
	var all: Dictionary = player.town_state["vendors"]
	var v: Dictionary = all.get(which, {})
	if int(v.get("week", -1)) != week_of(player):
		v = _roll_bazaar(player) if which == "bazaar" else _roll_shop(player)
		v["week"] = week_of(player)
		all[which] = v
	return v

## Start of a week (WorldClock): fresh stock everywhere, bazaar news.
func restock(player: CharacterData = null) -> void:
	if player == null:
		return
	var all: Dictionary = player.town_state.get("vendors", {})
	all.erase("shop")
	all.erase("bazaar")
	for note in vendor(player, "shop").get("notes", []):   # a thin week at the alchemist
		WorldClock.add_news(player, String(note), "shop")
	var bz: Dictionary = DataRegistry.get_data("bazaar")
	var open_now := bazaar_open(player)
	if open_now:
		vendor(player, "bazaar")
		WorldClock.add_news(player, String(bz.get("news_open", "The Wandering Bazaar is in town.")), "shop")
	elif bool(player.town_state.get("bazaar_was_open", false)):
		WorldClock.add_news(player, String(bz.get("news_close", "The Wandering Bazaar has moved on.")), "shop")
	player.town_state["bazaar_was_open"] = open_now

# ------------------------------------------------------------------ consumables

## Your town standing shifts the shop's prices (not the Wandering Bazaar's).
func _standing(player: CharacterData, price: int, which: String) -> int:
	return maxi(1, int(round(price * TownStanding.price_mult(player)))) if which == "shop" and player else price

## Consumables for sale: [{id, item, price, left}] (left = this week's stock).
func consumables_for_sale(player: CharacterData, which := "shop") -> Array:
	var v := vendor(player, which)
	var out: Array = []
	for id in v.get("left", {}):
		var it = ItemManager.get_item(String(id))
		if it == null:
			continue
		var price := int(v.get("prices", {}).get(id, 0))
		if price <= 0:
			price = get_consumable_price(String(id), player)
		price = _standing(player, price, which)
		out.append({"id": String(id), "item": it, "price": price, "left": int(v.left[id])})
	return out

func stock_left(player: CharacterData, item_id: String, which := "shop") -> int:
	return int(vendor(player, which).get("left", {}).get(item_id, 0))

## Buy `qty` of a stackable item. Clamped to stock; fails if you can't pay.
func buy_consumable(player: CharacterData, item_id: String, qty: int, which := "shop") -> Dictionary:
	var v := vendor(player, which)
	var left := int(v.get("left", {}).get(item_id, 0))
	var it = ItemManager.get_item(item_id)
	if it == null or left <= 0:
		return {"ok": false, "reason": "Sold out until next week."}
	qty = clamp(qty, 1, left)
	var price := int(v.get("prices", {}).get(item_id, 0))
	if price <= 0:
		price = get_consumable_price(item_id, player)
	price = _standing(player, price, which)
	var cost := price * qty
	if player.currency.copper < cost:
		return {"ok": false, "reason": "That costs %s." % Currency.format_copper(cost)}
	player.currency.subtract(cost)
	player.add_to_pack(it, qty)    # over the carry limit -> stash
	v.left[item_id] = left - qty
	return {"ok": true, "reason": "Bought %d %s for %s." % [qty, it.display_name, Currency.format_copper(cost)], "qty": qty, "cost": cost}

# ------------------------------------------------------------------ gear

## Gear for sale: [{index, equipment, price}]
func gear_for_sale(player: CharacterData, which := "shop") -> Array:
	var out: Array = []
	var gear: Array = vendor(player, which).get("gear", [])
	for i in range(gear.size()):
		var e = SaveManager.equipment_from_save(gear[i].save)
		if e:
			out.append({"index": i, "equipment": e, "price": _standing(player, int(gear[i].price), which)})
	return out

func buy_gear(player: CharacterData, index: int, which := "shop") -> Dictionary:
	var gear: Array = vendor(player, which).get("gear", [])
	if index < 0 or index >= gear.size():
		return {"ok": false, "reason": "That's already gone."}
	var price := _standing(player, int(gear[index].price), which)
	if player.currency.copper < price:
		return {"ok": false, "reason": "That costs %s." % Currency.format_copper(price)}
	var e = SaveManager.equipment_from_save(gear[index].save)
	if e == null:
		return {"ok": false, "reason": "That's already gone."}
	player.currency.subtract(price)
	player.inventory.add_item(e, 1)
	gear.remove_at(index)
	return {"ok": true, "reason": "Bought %s for %s." % [e.display_name, Currency.format_copper(price)], "item": e}

## A plain common piece (the shop's own stock).
func _common(base_id: String) -> Equipment:
	var template = ItemManager.get_equipment_template(base_id)
	if template.is_empty():
		return null
	var d = template.duplicate(true)
	d["rarity"] = "common"
	d["rarity_applied"] = true
	d["item_level"] = 1
	d["floor_number"] = 1
	d["stat_modifiers"] = {}
	d["status_effect_type"] = Skill.StatusEffect.NONE
	d["status_effect_chance"] = 0.0
	d["bonus_damage"] = 0
	d["key"] = base_id
	return Equipment.new(d)

## Old shop pricing: weapons at value / 2.5, armour at value.
func _common_price(e: Equipment) -> int:
	return max(1, int(e.value / 2.5)) if e.slot in ["main_hand", "off_hand"] else max(1, e.value)

func _roll_shop(player: CharacterData) -> Dictionary:
	var cfg: Dictionary = DataRegistry.get_data("shop")
	var st: Dictionary = cfg.get("stock", {})
	var left := {}
	var usual := {}
	for id in consumable_inventory:
		usual[id] = int(st.get("items", {}).get(id, st.get("default", 10)))
		left[id] = Market.brew_stock(player, String(id), int(usual[id]))   # the alchemist brews from town supply
	var notes: Array = CrafterTrade.alchemist_week(player, left)   # extra brews from what you sold her
	var gear: Array = []
	var bases: Array = []
	for id in COMMON_WEAPONS + COMMON_ARMOR:
		var e := _common(id)
		if e:
			bases.append(id)
			gear.append({"save": SaveManager.equipment_to_save(e), "price": _common_price(e)})
	# a few upgraded pieces (+N), priced up per level
	var g: Dictionary = cfg.get("gear", {})
	var levels: Array = g.get("upgrade_levels", [1])
	var made := 0
	var want := Market.smith_count(player, int(g.get("upgraded_count", 0)))   # the blacksmith works from town supply
	var extra := CrafterTrade.smith_extra(player)   # and from what you sold him
	want += extra
	if extra > 0:
		notes.append(CrafterTrade.smith_note(extra))
	for i in range(want * 3):   # a piece whose material is short isn't made: try another
		if made >= want or bases.is_empty() or levels.is_empty():
			break
		var e := _common(String(bases[RandomManager.randi() % bases.size()]))
		if e == null:
			continue
		var lv := int(levels[RandomManager.randi() % levels.size()])
		e.set_upgrade_level(min(lv, BlacksmithManager.get_max_level(e)))
		if not Market.smith_make(player, e):
			continue
		made += 1
		var price := int(round(_common_price(e) * (1.0 + float(g.get("upgrade_price_per_level", 0.6)) * e.upgrade_level)))
		gear.append({"save": SaveManager.equipment_to_save(e), "price": price})
	return {"left": left, "prices": {}, "gear": gear, "notes": Market.thin_notes(player, left, usual) + notes}

func _roll_bazaar(player: CharacterData) -> Dictionary:
	var bz: Dictionary = DataRegistry.get_data("bazaar")
	var cal: Dictionary = WorldClock.cfg.get("calendar", {})
	var seasons: Array = cal.get("seasons", [])
	var wps := int(cal.get("weeks_per_season", 4))
	var season := String(seasons[(week_of(player) / max(1, wps)) % seasons.size()]) if not seasons.is_empty() else ""
	# named gear: this season's pieces first, then any without a season
	var pool: Array = []
	var seasonal: Array = []
	for id in bz.get("unique", {}):
		var u: Dictionary = bz.unique[id]
		var ss: Array = u.get("seasons", [])
		if ss.is_empty():
			pool.append(id)
		elif season in ss:
			seasonal.append(id)
	_shuffle(pool)
	var picks: Array = seasonal + pool
	var floor_lv: int = max(1, int(player.max_floor_unlocked))
	var gear: Array = []
	for id in picks.slice(0, int(bz.get("gear_count", 4))):
		var e := make_unique(String(id), floor_lv)
		if e:
			gear.append({"save": SaveManager.equipment_to_save(e), "price": max(1, int(round(e.value * float(bz.get("price_mult", 1.6))))), "unique": String(id)})
	# rare materials
	var mats: Array = bz.get("materials", []).filter(func(m): return ItemManager.get_item(String(m)) != null)
	_shuffle(mats)
	var left := {}
	var prices := {}
	var span: Array = bz.get("material_stock", [2, 5])
	for m in mats.slice(0, int(bz.get("materials_count", 5))):
		var it = ItemManager.get_item(String(m))
		left[m] = int(span[0]) + RandomManager.randi() % max(1, int(span[1]) - int(span[0]) + 1)
		prices[m] = max(1, int(round(it.value * float(bz.get("material_price_mult", 2.5)))))
	return {"left": left, "prices": prices, "gear": gear, "season": season}

## A named Bazaar piece (data/bazaar.json unique[id]) for a floor level.
func make_unique(id: String, floor_lv: int) -> Equipment:
	var bz: Dictionary = DataRegistry.get_data("bazaar")
	var u: Dictionary = bz.get("unique", {}).get(id, {})
	if u.is_empty():
		return null
	return ItemManager.make_named(u, floor_lv, String(bz.get("min_rarity", "rare")), int(bz.get("upgrade", 0)))

func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := RandomManager.randi() % (i + 1)
		var t = a[i]
		a[i] = a[j]
		a[j] = t

# === NEW: BUYBACK SYSTEM ===

func add_to_buyback(item: Variant, sell_price: int, quantity: int = 1):
	"""Add item to buyback inventory"""
	var buyback_key: String
	
	if item is Equipment:
		# Equipment: use inventory_key or generate unique key
		buyback_key = item.inventory_key if item.inventory_key != "" else Inventory.new_key(item.id, {})
	else:
		# Consumables/materials: use item ID
		buyback_key = item.id
	
	# Calculate buyback price (sell price * 1.5, rounded up)
	var buyback_price = int(ceil(sell_price * 1.5))
	
	if buyback_inventory.has(buyback_key):
		# Stack consumables/materials
		if not (item is Equipment):
			buyback_inventory[buyback_key]["quantity"] += quantity
	else:
		buyback_inventory[buyback_key] = {
			"item": item,
			"price": buyback_price,
			"quantity": quantity
		}
	
	Log.debug("shop", "ShopManager: Added to buyback - %s (x%d) for %d copper" % [item.display_name, quantity, buyback_price])

func get_buyback_list() -> Array:
	"""Get list of items available for buyback"""
	var items = []
	for key in buyback_inventory:
		items.append({
			"key": key,
			"item": buyback_inventory[key]["item"],
			"price": buyback_inventory[key]["price"],
			"quantity": buyback_inventory[key]["quantity"]
		})
	return items

func buyback_item(item_key: String, quantity: int = 1) -> Dictionary:
	"""Buy back an item from buyback inventory"""
	if not buyback_inventory.has(item_key):
		return {"success": false, "message": "Item not in buyback"}
	
	var buyback_data = buyback_inventory[item_key]
	
	if buyback_data["quantity"] < quantity:
		return {"success": false, "message": "Not enough quantity"}
	
	# Calculate total price
	var total_price = buyback_data["price"] * quantity
	
	# Reduce quantity
	buyback_data["quantity"] -= quantity
	
	# Remove if quantity reaches 0
	if buyback_data["quantity"] <= 0:
		buyback_inventory.erase(item_key)
	
	return {
		"success": true,
		"item": buyback_data["item"],
		"price": total_price,
		"quantity": quantity
	}

func clear_buyback_on_floor_change(new_floor: int):
	"""Clear buyback inventory when floor changes"""
	if new_floor != last_floor:
		Log.debug("shop", "ShopManager: Floor changed from %d to %d - clearing buyback" % [last_floor, new_floor])
		buyback_inventory.clear()
		last_floor = new_floor

